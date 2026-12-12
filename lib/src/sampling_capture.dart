part of '../main.dart';

const samplingCapturePreference = 'saveMaiaSamplingDataV1';

/// Opt-in local capture, independent of inference and RNG.
class SamplingCapture extends ChangeNotifier {
  SamplingCapture({
    this.directory,
    this.metadata,
    this.limitBytes = 64 * 1024 * 1024,
    this.limitGames = 10,
  });
  static SamplingCapture instance = SamplingCapture();
  static int _sequence = 0;
  static final _process = DateTime.now().microsecondsSinceEpoch.toString();
  static String newId() =>
      '$_process-${(++_sequence).toString().padLeft(8, '0')}';
  final Directory? directory;
  final Map<String, Object?>? metadata;
  final int limitBytes, limitGames;
  bool enabled = false, failed = false;
  int records = 0;
  bool _busy = false, _documentExport = false;
  bool _storageErrorObserved = false;
  bool get busy => _busy || _documentExport;
  bool get hasStorage => _path != null;
  String? _path;
  Map<String, Object?> _metadata = const {};
  final Map<String, Map<String, Object?>> _summaries = {};
  Future<void>? _initializing, _preparing;
  Future<void> _writes = Future.value();

  bool _initialized = false;
  Future<void> initialize() async {
    if (_initialized) return;
    await (_initializing ??= _initialize());
    _initialized = true;
  }

  Future<void> _initialize() async {
    enabled =
        (await SharedPreferences.getInstance()).get(
          samplingCapturePreference,
        ) ==
        true;
    if (enabled) await _prepare();
  }

  Future<void> _prepare() async {
    if (_path != null && _preparing == null) return;
    final pending = _preparing ??= _prepareStorage();
    try {
      await pending;
    } finally {
      if (identical(_preparing, pending)) _preparing = null;
    }
  }

  Future<void> _prepareStorage() async {
    try {
      final path =
          directory?.path ??
          '${await maiaEngineChannel.invokeMethod<String>('dataDirectory')}/sampling-data';
      if (path.startsWith('null/')) {
        throw const FileSystemException('Sampling storage unavailable');
      }
      final root = Directory(path), games = Directory('$path/games');
      // Owner-approved reset (#432): remove old per-decision files, with no legacy reader.
      if (await File('$path/retention.json').exists() ||
          (await games.exists() &&
              await games.list().any((entry) => entry is Directory))) {
        await root.delete(recursive: true);
      }
      await games.create(recursive: true);
      _metadata = Map.unmodifiable(
        metadata ??
            await maiaEngineChannel.invokeMapMethod<String, Object?>(
              'samplingMetadata',
            ) ??
            {},
      );
      _path = path;
      records = 0;
      // Counting reads every capture file (up to 64 MiB), so Play shouldn't
      // wait for it at launch. Queued first, it still runs before any write.
      _enqueue(() async {
        var total = 0;
        for (final file in await _games()) {
          total += await _count(file);
        }
        records = total;
        await _prune();
      });
    } catch (_) {
      failed = true;
    }
  }

  Future<void> loadStoredData() async {
    await initialize();
    await _prepare();
    await _writes; // the queued record count
    notifyListeners();
  }

  Future<void> setEnabled(bool value) async {
    await initialize();
    await (await SharedPreferences.getInstance()).setBool(
      samplingCapturePreference,
      value,
    );
    enabled = value;
    if (value) await _prepare();
    notifyListeners();
  }

  CapturedDecision? begin({
    required String gameId,
    required int generation,
    required int ply,
    required String fen,
    required List<String> positions,
    required List<String> prefix,
    required bool history,
    required int elo,
    required Float32List tokens,
    required String backend,
    Map<String, Object?>? game,
  }) {
    if (!enabled || failed || _path == null) return null;
    if (game != null) _remember(gameId, game);
    return CapturedDecision._(_save, {
      'schema': 1,
      'algorithm': 'mobile-maia-sampler-v1',
      'requestId': newId(),
      'gameId': gameId,
      'generation': generation,
      'ply': ply,
      'fen': fen,
      'side': fen.split(' ')[1],
      'fullMove': int.parse(fen.split(' ')[5]),
      'startedAt': DateTime.now().toUtc().toIso8601String(),
      'context': _metadata,
      if (game != null) 'game': Map<String, Object?>.from(game),
      'sourceRevision': const String.fromEnvironment('MAIA_SOURCE_REVISION'),
      'inferenceBackend': backend,
      'cache': 'no-play-policy-cache',
      'selfElo': elo,
      'opponentElo': elo,
      'historyEnabled': history,
      'positions': List<String>.of(positions),
      'continuationPrefix': List<String>.of(prefix),
      'historyWindow': MaiaEncoding.historyWindow(
        positions,
        useMoveHistory: history,
      ),
      'tokens': _copySamplingFloats(tokens),
      'outcome': 'pending',
      // The option can be enabled midway, records can be evicted or lost on
      // process death. Never label a capture as a complete game by inference.
      'coverage': 'captured-decisions-only',
    });
  }

  void _enqueue(Future<void> Function() action) {
    _writes = _writes
        .then((_) => action())
        .catchError((Object _) {
          failed = true;
        })
        .whenComplete(notifyListeners);
  }

  void _save(Map<String, Object?> record) {
    final data = Map<String, Object?>.from(record);
    final summary = _summaries[data['gameId']];
    if (summary != null) data['game'] = summary;
    _enqueue(() async {
      final file = _game(data['gameId'] as String);
      await file.parent.create(recursive: true);
      await file.writeAsString(
        '\n${jsonEncode(_encodeSamplingRecord(data))}\n',
        mode: FileMode.append,
      );
      records++;
      await _prune();
    });
  }

  void _remember(String id, Map<String, Object?> summary) {
    final previous = _summaries[id];
    _summaries[id] = {
      ...?previous,
      ...summary,
      if (previous?['startedAt'] != null) 'startedAt': previous!['startedAt'],
    };
    if (_summaries.length > limitGames) {
      _summaries.remove(_summaries.keys.first);
    }
  }

  void updateGame(String gameId, Map<String, Object?> summary) {
    if (!hasStorage || failed) return;
    _remember(gameId, summary);
    final data = Map<String, Object?>.from(summary);
    _enqueue(() async {
      final file = _game(gameId);
      if (!await file.exists()) return;
      // Summary events share the game's append-only file; they are not decisions.
      await file.writeAsString(
        '\n${jsonEncode({'type': 'game', 'game': data})}\n',
        mode: FileMode.append,
      );
      await _prune();
    });
  }

  File _game(String id) {
    if (!RegExp(r'^\d+-\d+$').hasMatch(id)) {
      throw const FormatException('Invalid capture identifier');
    }
    return File('$_path/games/$id.jsonl');
  }

  Future<List<File>> _games() async {
    final games = Directory('$_path/games');
    if (!await games.exists()) return [];
    return (await games
          .list()
          .where((e) => e is File && e.path.endsWith('.jsonl'))
          .cast<File>()
          .toList())
      ..sort((a, b) => a.path.compareTo(b.path));
  }

  Future<int> _count(File file) => file
      .openRead()
      .transform(const Utf8Decoder(allowMalformed: true))
      .transform(const LineSplitter())
      .where((line) => line.isNotEmpty && !line.startsWith('{"type":"game"'))
      .length;
  Future<void> _prune() async {
    final files = await _games();
    var bytes = 0;
    for (final file in files) {
      bytes += await file.length();
    }
    while (files.isNotEmpty &&
        (files.length > limitGames || bytes > limitBytes)) {
      final oldest = files.removeAt(0);
      bytes -= await oldest.length();
      records -= await _count(oldest);
      await oldest.delete();
    }
  }

  Future<void> flush() => _writes;

  Future<void> clear() async {
    if (busy) return;
    await loadStoredData();
    if (_path == null) return;
    _busy = true;
    notifyListeners();
    _enqueue(() async {
      final root = Directory(_path!);
      if (await root.exists()) await root.delete(recursive: true);
      _summaries.clear();
      records = 0;
      failed = false;
      _storageErrorObserved = false;
    });
    try {
      await _writes;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Export a fixed snapshot while subsequent game decisions keep recording.
  Future<T> _withSnapshot<T>(Future<T> Function(File) action) async {
    if (busy) throw StateError('Sampling export already open');
    _documentExport = true;
    notifyListeners();
    File? file;
    try {
      file = await _export();
      return await action(file);
    } finally {
      try {
        if (file != null) {
          for (final path in [file.path, '${file.parent.path}/report.html']) {
            final temporary = File(path);
            if (await temporary.exists()) await temporary.delete();
          }
        }
      } finally {
        _documentExport = false;
        notifyListeners();
      }
    }
  }

  Future<void> saveDocument({
    required BuildContext context,
    bool share = false,
    bool readable = false,
    Map<String, String>? text,
    String locale = 'en',
    Map<String, String> pieceImages = const {},
  }) => _withSnapshot((file) async {
    if (readable) {
      await Isolate.run(
        _samplingHtmlTask(file.path, text!, locale, pieceImages),
      );
    }
    final output = readable ? File('${file.parent.path}/report.html') : file;
    final mime = readable ? 'text/html' : 'application/x-ndjson';
    final name = 'mobile-maia-sampling.${readable ? 'html' : 'jsonl'}';
    if (share) {
      if (!context.mounted) return;
      await launchShareDialog(
        context,
        ShareParams(
          files: [XFile(output.path, mimeType: mime)],
          fileNameOverrides: [name],
          title: text?['title'],
        ),
      );
    } else {
      await FilePicker.saveFileFromStream(
        fileName: name,
        mimeType: mime,
        data: output.openRead().map(Uint8List.fromList),
      );
    }
  });

  Future<File> export() {
    if (_documentExport) throw StateError('Sampling document picker is open');
    return _export();
  }

  Future<File> _export() async {
    await loadStoredData();
    if (_path == null || _busy) throw StateError('Sampling export unavailable');
    _busy = true;
    notifyListeners();
    final done = Completer<File>();
    _enqueue(() async {
      try {
        done.complete(await _snapshot());
      } catch (e, st) {
        done.completeError(e, st);
      }
    });
    try {
      return await done.future;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Stream<Map<String, Object?>> _lines(File file) async* {
    await for (final line
        in file
            .openRead()
            .transform(const Utf8Decoder(allowMalformed: true))
            .transform(const LineSplitter())) {
      if (line.isNotEmpty) {
        try {
          final data = jsonDecode(line);
          if (data is! Map<String, dynamic>) {
            throw const FormatException('Invalid capture record');
          }
          yield data;
        } on FormatException {
          // Android can kill an append halfway through a line. Preserve every
          // complete record, including those written after a resumed game.
          _storageErrorObserved = true;
        }
      }
    }
  }

  Future<File> _snapshot() async {
    final files = (await _games()).reversed.toList();
    final summaries = <String, Object?>{};
    for (final file in files) {
      final id = file.uri.pathSegments.last.replaceAll('.jsonl', '');
      await for (final data in _lines(file)) {
        final game = data['game'];
        if (game is Map) {
          final previous = summaries[id] as Map?;
          summaries[id] = {
            ...game,
            if (previous?['startedAt'] != null)
              'startedAt': previous!['startedAt'],
          };
        }
      }
    }
    final file = File('$_path/export.jsonl');
    await file.parent.create(recursive: true);
    final out = await file.open(mode: FileMode.write);
    final hashes = <crypto.Digest>[];
    final digest = crypto.sha256.startChunkedConversion(
      _SamplingDigestSink(hashes),
    );
    var count = 0;
    Future<void> write(Object line) async {
      final bytes = utf8.encode('${jsonEncode(line)}\n');
      await out.writeFrom(bytes);
      digest.add(bytes);
    }

    try {
      await write({
        'type': 'manifest',
        'schema': 1,
        'algorithm': 'mobile-maia-sampler-v1',
        'coverage': 'captured-decisions-only',
        'prunedGames': 0,
        'storageErrorObserved': failed || _storageErrorObserved,
        'droppedRecords': 0,
        'pendingMeans':
            'no terminal outcome durably observed; possibly interrupted',
        'createdAt': DateTime.now().toUtc().toIso8601String(),
        'games': summaries,
        'gameOrder': 'newest-first',
      });
      for (final source in files) {
        await for (final data in _lines(source)) {
          if (data['type'] == 'game') continue;
          data.remove('game');
          final payload = jsonEncode(data);
          await write({
            'sha256': crypto.sha256.convert(utf8.encode(payload)).toString(),
            'record': payload,
          });
          count++;
        }
      }
      digest.close();
      await out.writeString(
        '${jsonEncode({'type': 'footer', 'records': count, 'contentSha256': hashes.single.toString()})}\n',
      );
    } finally {
      await out.close();
    }
    return file;
  }
}

class CapturedDecision {
  CapturedDecision._(this.save, this.data);
  final void Function(Map<String, Object?>) save;
  final Map<String, Object?> data;
  bool _finished = false;
  void output(Float32List? logits) {
    if (logits != null) data['logits'] = _copySamplingFloats(logits);
  }

  void sampling(Map<String, Object?> trace) => data['sampling'] = trace;
  void finish(
    String outcome, {
    String? committedFen,
    String? move,
    String? error,
  }) {
    if (_finished) return;
    _finished = true;
    data.addAll({
      'outcome': outcome,
      'finishedAt': DateTime.now().toUtc().toIso8601String(),
      'committedFen': ?committedFen,
      'committedMove': ?move,
      'error': ?error,
    });
    save(data);
  }
}

Float32List _copySamplingFloats(Float32List values) => Float32List.view(
  Uint8List.fromList(
    values.buffer.asUint8List(values.offsetInBytes, values.lengthInBytes),
  ).buffer,
);

Map<String, Object> _samplingFloats(Float32List values) {
  final raw = Uint8List.fromList(
    values.buffer.asUint8List(values.offsetInBytes, values.lengthInBytes),
  );
  if (Endian.host != Endian.little) {
    for (var i = 0; i < raw.length; i += 4) {
      final a = raw[i];
      final b = raw[i + 1];
      raw[i] = raw[i + 3];
      raw[i + 1] = raw[i + 2];
      raw[i + 2] = b;
      raw[i + 3] = a;
    }
  }
  return {
    'encoding': 'float32-le-base64',
    'length': values.length,
    'sha256': crypto.sha256.convert(raw).toString(),
    'data': base64Encode(raw),
  };
}

Map<String, Object?> _encodeSamplingRecord(Map<String, Object?> data) {
  // Raw legal policy is derived from the exact output snapshot off the UI
  // isolate. The sampler's actual weighted order/draw is retained separately.
  if (data['sampling'] case final Map<String, Object?> trace) {
    if (data['logits'] case final Float32List logits) {
      final legal = (trace['legalOrder'] as List).cast<Map<String, Object?>>();
      final scores = legal.map((m) => logits[m['index'] as int]).toList();
      final peak = scores.reduce(max);
      final weights = scores.map((s) => exp(s - peak)).toList();
      final total = weights.reduce((a, b) => a + b);
      data['rawLegalPolicy'] = [
        for (var i = 0; i < legal.length; i++)
          {'uci': legal[i]['uci'], 'probability': weights[i] / total},
      ];
    }
  }
  for (final name in ['tokens', 'logits']) {
    if (data[name] case final Float32List values) {
      data[name] = _samplingFloats(values);
    }
  }
  data['fenSha256'] = crypto.sha256
      .convert(utf8.encode(data['fen'] as String))
      .toString();
  if (data['committedFen'] case final String fen) {
    data['committedFenSha256'] = crypto.sha256
        .convert(utf8.encode(fen))
        .toString();
  }
  return data;
}

class _SamplingDigestSink implements Sink<crypto.Digest> {
  _SamplingDigestSink(this.values);
  final List<crypto.Digest> values;
  @override
  void add(crypto.Digest value) => values.add(value);
  @override
  void close() {}
}

// Keep the isolate closure limited to report data; it must not capture the share UI's BuildContext.
Future<void> Function() _samplingHtmlTask(
  String path,
  Map<String, String> text,
  String locale,
  Map<String, String> pieceImages,
) => () async {
  final report = await SamplingReport.read(File(path));
  await writeSamplingReportHtml(
    report,
    File('${File(path).parent.path}/report.html'),
    text,
    locale,
    pieceImages,
  );
};
