part of '../main.dart';

typedef PgnCollectionParser = Future<PgnCollection> Function(
  String source, {
  void Function(PgnImportProgress)? onProgress,
});

enum PgnDestination { automatic, analysis, recentGames }

class _PgnParseCanceled implements Exception {
  const _PgnParseCanceled();
}

// Factories are outside UI methods so worker closures capture only parse input.
PgnCollection Function(SendPort) _collectionParser(String source, bool moves) =>
    (port) => PgnCollection._parse(source, port, moves);
(AnalysisSession, NativeTree) Function(SendPort) _sessionParser(
  String source,
) => (_) {
  final parsed = pg.readPgnGame(source, importing: true).game;
  final tree = NativeTree._fromParsedPgn(parsed);
  return (AnalysisSession.fromTree(tree, pgn: parsed.makePgn().trim()), tree);
};

void _runPgnParser<T>((T Function(SendPort), SendPort) request) {
  final (parse, port) = request;
  try {
    Isolate.exit(port, (parse(port),));
  } catch (error, stack) {
    Isolate.exit(port, (error, stack));
  }
}

/// One cancelable owner for both collection and selected-game parse phases.
class _PgnParser {
  bool canceled = false;
  VoidCallback? _cancelActive;

  void cancel() {
    canceled = true;
    _cancelActive?.call();
  }

  Future<T> run<T>(
    T Function(SendPort) parse, {
    void Function(PgnImportProgress)? onProgress,
  }) {
    if (canceled) return Future.error(const _PgnParseCanceled());
    final messages = ReceivePort();
    final result = Completer<T>();
    Isolate? worker;
    _cancelActive = () {
      if (!result.isCompleted) {
        result.completeError(const _PgnParseCanceled());
      }
      worker?.kill(priority: Isolate.immediate);
    };
    final subscription = messages.listen((dynamic message) {
      if (result.isCompleted) return;
      if (message is List<int>) {
        onProgress?.call(PgnImportProgress(message[0], message[1]));
      } else if (message is (T,)) {
        result.complete(message.$1);
      } else if (message is (Object, StackTrace)) {
        result.completeError(message.$1, message.$2);
      } else {
        result.completeError(StateError('PGN parser exited without a result.'));
      }
    });
    unawaited(
      Isolate.spawn(
        _runPgnParser<T>,
        (parse, messages.sendPort),
        onError: messages.sendPort,
        onExit: messages.sendPort,
      ).then(
        (isolate) {
          worker = isolate;
          // Cancellation/result can arrive before the spawn handshake completes.
          if (canceled || result.isCompleted) {
            isolate.kill(priority: Isolate.immediate);
          }
        },
        onError: (Object error, StackTrace stack) {
          if (!result.isCompleted) result.completeError(error, stack);
        },
      ),
    );
    return result.future.whenComplete(() {
      _cancelActive = null;
      worker?.kill(priority: Isolate.immediate);
      messages.close();
      unawaited(subscription.cancel());
    });
  }
}

class PgnFiles {
  static PgnCollectionParser? _testParser;

  @visibleForTesting
  static void setTestParser(PgnCollectionParser? parser) {
    assert(() {
      _testParser = parser;
      return true;
    }());
  }

  static Future<void> export(
    BuildContext context,
    String pgn, {
    bool share = false,
    String? failureMessage,
    bool includeAnalysis = true,
  }) async {
    try {
      if (!includeAnalysis) pgn = await _withoutAnalysis(pgn);
      if (!context.mounted) return;
      final bytes = utf8.encode(pgn);
      if (bytes.length > 5 * 1024 * 1024) {
        throw const FormatException('PGN exceeds 5 MB');
      }
      final name = gameFileName(pgn);
      final bool saved;
      if (share) {
        await launchShareDialog(
          context,
          ShareParams(
            files: [XFile.fromData(bytes, mimeType: 'application/x-chess-pgn')],
            fileNameOverrides: [name],
            title: l10n(context).sharePgn,
          ),
        );
        saved = false;
      } else {
        saved =
            await FilePicker.saveFile(
              fileName: name,
              bytes: bytes,
              mimeType: 'application/x-chess-pgn',
            ) !=
            null;
      }
      if (context.mounted && !share && saved == true) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n(context).pgnSaved)));
      }
    } catch (error, stack) {
      unawaited(AppDiagnostics.record('pgn-export', error, stack));
      if (context.mounted) _showExportFailure(context, failureMessage);
    }
  }

  /// Today, for file names; tests fix it.
  @visibleForTesting
  static DateTime Function() today = DateTime.now;

  static String _two(int n) => n.toString().padLeft(2, '0');

  /// One game's file name, as Lichess names a game's PGN download
  /// (`GameApiV2.filename`): `mobile-maia_pgn_2026.12.11_White_vs_Black.pgn`.
  /// The date is the game's own (today's when it has none), a player without
  /// a name is "Anonymous", and spaces and commas become `_`, as in Lichess;
  /// characters a file name can't hold become `_` too. Lichess's trailing
  /// game id is left out: games here have no short id.
  static String gameFileName(String pgn) {
    final headers = <String, String>{
      for (final match in RegExp(
        r'^\[(\w+)\s+"((?:[^"\\]|\\.)*)"\]',
        multiLine: true,
      ).allMatches(pgn.length > 4096 ? pgn.substring(0, 4096) : pgn))
        match[1]!: match[2]!.replaceAll(r'\"', '"').replaceAll(r'\\', r'\'),
    };
    final now = today();
    final date =
        RegExp(r'^\d{4}\.\d{2}\.\d{2}$').hasMatch(headers['Date'] ?? '')
        ? headers['Date']!
        : '${now.year}.${_two(now.month)}.${_two(now.day)}';
    String player(String color) {
      final original = headers[color]?.trim() ?? '';
      if (original.isEmpty || original == '?') return 'Anonymous';
      final name = original.replaceAll(
        RegExp(r'[\s,/\\:*?"<>|\x00-\x1f\x7f]'),
        '_',
      );
      // Two 100-byte names leave room for the date, separators and extension
      // within Android's 255-byte filename limit. Iterate Unicode scalars so
      // neither a surrogate pair nor a UTF-8 character can be split.
      final result = StringBuffer();
      var bytes = 0, characters = 0;
      for (final rune in name.runes) {
        final character = String.fromCharCode(rune);
        final size = utf8.encode(character).length;
        if (characters == 40 || bytes + size > 100) break;
        result.write(character);
        bytes += size;
        characters++;
      }
      return result.toString();
    }

    return 'mobile-maia_pgn_${date}_${player('White')}_vs_${player('Black')}.pgn'
        .replaceAll(RegExp(r'[\s,/\\:*?"<>|]'), '_');
  }

  /// The name of file [index] of a Recent export split into [count] files,
  /// as Lichess names a game export with its date (`lichess_<user>_<date>.pgn`):
  /// `mobile-maia_2026-12-12.pgn`, or `mobile-maia_2026-12-12_1-of-3.pgn`.
  static String exportName(int index, int count, DateTime date) {
    final day = '${date.year}-${_two(date.month)}-${_two(date.day)}';
    return count == 1
        ? 'mobile-maia_$day.pgn'
        : 'mobile-maia_${day}_${index + 1}-of-$count.pgn';
  }

  /// Saves or shares an export split into [files] of at most 5 MiB each,
  /// already named with [exportName] (Share sends the files' own names).
  /// Save asks where to put each file and stops at the first cancel; Share
  /// sends them together.
  static Future<void> exportFiles(
    BuildContext context,
    List<File> files, {
    bool share = false,
    String? failureMessage,
  }) async {
    try {
      if (share) {
        await launchShareDialog(
          context,
          ShareParams(
            files: [
              for (final file in files)
                XFile(file.path, mimeType: 'application/x-chess-pgn'),
            ],
            title: l10n(context).sharePgn,
          ),
        );
        return;
      }
      var saved = 0;
      for (var i = 0; i < files.length; i++) {
        final bytes = await files[i].readAsBytes();
        if (bytes.length > RecentGamesPgn.maxBytes) {
          throw const FormatException('PGN exceeds 5 MB');
        }
        final path = await FilePicker.saveFile(
          fileName: files[i].uri.pathSegments.last,
          bytes: bytes,
          mimeType: 'application/x-chess-pgn',
        );
        if (path == null) break;
        saved++;
      }
      if (context.mounted && saved > 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              files.length == 1
                  ? l10n(context).pgnSaved
                  : l10n(context).pgnFilesSaved(saved),
            ),
          ),
        );
      }
    } catch (error, stack) {
      unawaited(AppDiagnostics.record('pgn-export', error, stack));
      if (context.mounted) _showExportFailure(context, failureMessage);
    }
  }

  static void _showExportFailure(BuildContext context, String? message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message ?? l10n(context).pgnExportFailed)),
    );
  }

  static Future<String> _withoutAnalysis(String pgn) =>
      Isolate.run(() => PgnAnalysisAnnotations.withoutAnalysis(pgn));

  static Future<void> copyToClipboard(
    State<StatefulWidget> owner,
    String text, {
    bool fen = false,
    bool includeAnalysis = true,
  }) async {
    if (!fen && !includeAnalysis) text = await _withoutAnalysis(text);
    await Clipboard.setData(ClipboardData(text: text));
    if (owner.mounted) {
      ScaffoldMessenger.of(owner.context).showSnackBar(
        SnackBar(
          content: Text(
            fen ? l10n(owner.context).copied : l10n(owner.context).pgnCopied,
          ),
        ),
      );
    }
  }

  static Future<AnalysisSession?> importText(
    BuildContext context,
    String text, {
    PgnDestination destination = PgnDestination.automatic,
    Future<void> Function(AnalysisSession session, NativeTree tree)? onAnalyze,
    Future<void> Function(PgnCollection collection)? onChooseGame,
  }) async {
    if (destination == PgnDestination.analysis && onAnalyze == null) {
      throw ArgumentError('Analysis imports require an analysis handoff.');
    }
    if (!context.mounted) return null;
    final progress = ValueNotifier<double>(0);
    final visible = ValueNotifier<bool>(false);
    final parsing = ValueNotifier<bool>(true);
    final worker = _PgnParser();
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = _PgnProgressRoute(
      visible: visible,
      progress: progress,
      parsing: parsing,
      onCancel: worker.cancel,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
    );
    // Install Cancel/Back ownership immediately; reveal feedback after 300 ms.
    unawaited(navigator.push(route));
    final reveal = Timer(const Duration(milliseconds: 300), route.reveal);
    PgnImportResult? result;
    try {
      final parser = destination == PgnDestination.analysis
          ? null
          : _testParser;
      progress.value = 0;
      final collection = parser != null
          ? await parser(
              text,
              onProgress: (p) => progress.value = p.fraction / 2,
            )
          : await worker.run(
              _collectionParser(text, destination != PgnDestination.analysis),
              onProgress: (p) => progress.value = p.fraction / 2,
            );
      if (worker.canceled || !context.mounted) return null;
      progress.value = 0.5;
      if (destination == PgnDestination.recentGames &&
          collection.games.length > 1) {
        if (!context.mounted) return null;
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            scrollable: true,
            title: Text(l10n(dialog).confirmPgnImport(collection.games.length)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: Text(l10n(dialog).cancel),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: Text(l10n(dialog).importAction),
              ),
            ],
          ),
        );
        if (confirmed != true || !context.mounted) return null;
      }
      if (destination == PgnDestination.analysis ||
          (destination == PgnDestination.automatic &&
              collection.games.length == 1)) {
        if (collection.games.length > 1) {
          reveal.cancel();
          if (navigator.mounted && route.isActive) navigator.removeRoute(route);
          if (!context.mounted) return null;
          if (onChooseGame != null) {
            await onChooseGame(collection);
          } else {
            await Navigator.of(context).push<void>(
              MaterialPageRoute(
                builder: (_) =>
                    PgnGamesPage(collection: collection, onAnalyze: onAnalyze!),
              ),
            );
          }
          return null;
        }
        final (session, tree) = await worker.run(
          _sessionParser(collection.games.single),
        );
        progress.value = 1;
        if (onAnalyze != null) {
          reveal.cancel();
          if (navigator.mounted && route.isActive) navigator.removeRoute(route);
          if (context.mounted) await onAnalyze(session, tree);
          return null;
        }
        return session;
      }
      if (!context.mounted) return null;
      // Cancel works until the new games start to be written, in one
      // transaction that can't be canceled.
      result = await ActiveSessionStore.importCollection(
        collection,
        onProgress: (update) => progress.value = 0.5 + update.fraction / 2,
        isCanceled: () => worker.canceled,
        onWriting: () => parsing.value = false,
      );
    } on _PgnParseCanceled {
      return null;
    } on PgnImportCanceled {
      return null;
    } finally {
      worker.cancel();
      reveal.cancel();
      if (navigator.mounted && route.isActive) navigator.removeRoute(route);
      progress.dispose();
      visible.dispose();
      parsing.dispose();
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              [
                result.duplicates == 0
                    ? l10n(context).pgnCollectionImported(result.imported)
                    : l10n(context).pgnCollectionImportSummary(
                        result.imported,
                        result.duplicates,
                      ),
                if (result.skipped > 0)
                  l10n(context).pgnCollectionSkipped(result.skipped),
              ].join('\n'),
            ),
          ),
        );
    }
    return null;
  }

  /// The import progress dialog with Cancel, for another long PGN task. It
  /// shows after 300 ms; Cancel and Back call [onCancel]. Call `close` when
  /// the task ends.
  static ({ValueNotifier<double> progress, VoidCallback close}) showProgress(
    BuildContext context, {
    required String title,
    required VoidCallback onCancel,
  }) {
    final progress = ValueNotifier<double>(0);
    final visible = ValueNotifier<bool>(false);
    final canCancel = ValueNotifier<bool>(true);
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = _PgnProgressRoute(
      visible: visible,
      progress: progress,
      parsing: canCancel,
      onCancel: onCancel,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      title: title,
    );
    unawaited(navigator.push(route));
    final reveal = Timer(const Duration(milliseconds: 300), route.reveal);
    var closed = false;
    return (
      progress: progress,
      close: () {
        if (closed) return;
        closed = true;
        reveal.cancel();
        canCancel.value = false; // Closing is not a cancel.
        if (navigator.mounted && route.isActive) navigator.removeRoute(route);
        // The route may still build during its removal.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          progress.dispose();
          visible.dispose();
          canCancel.dispose();
        });
      },
    );
  }

  static String decodeText(Uint8List bytes) {
    if (bytes.length > 5 * 1024 * 1024) {
      throw const FormatException('PGN exceeds 5 MB');
    }
    String text;
    if (bytes.length >= 2 &&
        ((bytes[0] == 0xff && bytes[1] == 0xfe) ||
            (bytes[0] == 0xfe && bytes[1] == 0xff))) {
      if (bytes.length.isOdd) {
        throw const FormatException('Malformed UTF-16 PGN');
      }
      final data = ByteData.sublistView(bytes),
          endian = bytes[0] == 0xff ? Endian.little : Endian.big;
      final units = [
        for (var i = 2; i < bytes.length; i += 2) data.getUint16(i, endian),
      ];
      for (var i = 0; i < units.length; i++) {
        if (units[i] >= 0xd800 && units[i] <= 0xdbff) {
          if (++i >= units.length || units[i] < 0xdc00 || units[i] > 0xdfff) {
            throw const FormatException('Malformed UTF-16 PGN');
          }
        } else if (units[i] >= 0xdc00 && units[i] <= 0xdfff) {
          throw const FormatException('Malformed UTF-16 PGN');
        }
      }
      text = String.fromCharCodes(units);
    } else if (bytes.length >= 3 &&
        bytes[0] == 0xef &&
        bytes[1] == 0xbb &&
        bytes[2] == 0xbf) {
      text = utf8.decode(bytes.sublist(3));
    } else {
      try {
        text = utf8.decode(bytes);
      } on FormatException {
        const upper = [
          0x20ac,
          0,
          0x201a,
          0x0192,
          0x201e,
          0x2026,
          0x2020,
          0x2021,
          0x02c6,
          0x2030,
          0x0160,
          0x2039,
          0x0152,
          0,
          0x017d,
          0,
          0,
          0x2018,
          0x2019,
          0x201c,
          0x201d,
          0x2022,
          0x2013,
          0x2014,
          0x02dc,
          0x2122,
          0x0161,
          0x203a,
          0x0153,
          0,
          0x017e,
          0x0178,
        ];
        text = String.fromCharCodes(
          bytes.map((b) {
            final c = b >= 0x80 && b <= 0x9f ? upper[b - 0x80] : b;
            if (c == 0 && b != 0) {
              throw const FormatException('Invalid Windows-1252 PGN');
            }
            return c;
          }),
        );
      }
    }
    text = _pgnText(text);
    if (text.codeUnits.any(
      (c) => (c < 32 && c != 9 && c != 10 && c != 13) || (c >= 127 && c <= 159),
    )) {
      throw const FormatException('PGN contains binary data');
    }
    if (utf8.encode(text).length > 5 * 1024 * 1024) {
      throw const FormatException('PGN exceeds 5 MB');
    }
    return text;
  }

  static Future<AnalysisSession?> open(
    BuildContext context, {
    PgnDestination destination = PgnDestination.analysis,
    Future<void> Function(AnalysisSession session, NativeTree tree)? onAnalyze,
    Future<void> Function(PgnCollection collection)? onChooseGame,
  }) async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['pgn'],
    );
    if (file == null) return null;
    if ((file.lengthSync() ?? 0) > 5 * 1024 * 1024) {
      throw const FormatException('PGN exceeds 5 MB');
    }
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in file.readAsByteStream()) {
      bytes.add(chunk);
      if (bytes.length > 5 * 1024 * 1024) {
        throw const FormatException('PGN exceeds 5 MB');
      }
    }
    final text = decodeText(bytes.takeBytes());
    return !context.mounted
        ? null
        : importText(
            context,
            text,
            destination: destination,
            onAnalyze: onAnalyze,
            onChooseGame: onChooseGame,
          );
  }
}

/// Select a game for analysis without adding the collection to saved games.
class PgnGamesPage extends StatefulWidget {
  const PgnGamesPage({
    required this.collection,
    required this.onAnalyze,
    super.key,
  });
  final PgnCollection collection;
  final Future<void> Function(AnalysisSession session, NativeTree tree)
  onAnalyze;

  @override
  State<PgnGamesPage> createState() => _PgnGamesPageState();
}

class _PgnGamesPageState extends State<PgnGamesPage> {
  String _query = '';
  bool _opening = false;

  String _player(Map<String, String> headers, String color) => [
    if (headers['${color}Title'] case final String title
        when title.isNotEmpty && title != '-')
      title,
    headers[color] ?? '?',
    if (int.tryParse(headers['${color}Elo'] ?? '') case final int rating)
      '($rating)',
  ].join(' ');

  String _players(Map<String, String> headers) =>
      '${_player(headers, 'White')} vs ${_player(headers, 'Black')} '
      '${headers['Result'] ?? ''}';

  String _details(Map<String, String> headers) {
    bool known(String? value) =>
        value != null && value.isNotEmpty && value != '?';
    final event = headers['Event'];
    final round = headers['Round'];
    return [
      if (known(event)) known(round) ? '$event ($round)' : event,
      if (known(headers['Site'])) headers['Site'],
      if (known(headers['Date'])) headers['Date'],
    ].join(' • ');
  }

  Future<void> _openGame(int index) async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      // Keep this route (and its search/scroll) underneath each analysis.
      // Only the selected game's moves and variations are validated.
      await PgnFiles.importText(
        context,
        widget.collection.games[index],
        destination: PgnDestination.analysis,
        onAnalyze: widget.onAnalyze,
      );
    } catch (error, stack) {
      unawaited(AppDiagnostics.record('pgn-analysis-selection', error, stack));
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n(context).pgnLoadFailed)));
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final collection = widget.collection;
    final indices = [
      for (var i = 0; i < collection.games.length; i++)
        if (_query.isEmpty ||
            '${_players(collection.headers[i])} ${collection.headers[i].values.join(' ')}'
                .toLowerCase()
                .contains(_query))
          i,
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n(context).pgnGameCount(collection.games.length)),
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (collection.games.length > 5)
              Padding(
                padding: const EdgeInsets.all(12),
                child: TextField(
                  key: const ValueKey('pgn-games-search'),
                  decoration: InputDecoration(
                    labelText: MaterialLocalizations.of(context)
                        .searchFieldLabel,
                    prefixIcon: const Icon(Icons.search),
                  ),
                  onChanged: (value) =>
                      setState(() => _query = value.trim().toLowerCase()),
                ),
              ),
            Expanded(
              child: ListView.separated(
                itemCount: indices.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, row) {
                  final index = indices[row];
                  final headers = collection.headers[index];
                  final details = _details(headers);
                  return ListTile(
                    key: ValueKey('pgn-game-$index'),
                    leading: Text(displayNumber(context, index + 1)),
                    title: Text(_players(headers)),
                    subtitle: details.isEmpty ? null : Text(details),
                    onTap: _opening ? null : () => _openGame(index),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The transparent route preserves the existing busy guard for quick imports.
/// Revealing it changes only the dialog and dimming, not navigation state.
class _PgnProgressRoute extends RawDialogRoute<void> {
  _PgnProgressRoute({
    required ValueNotifier<bool> visible,
    required ValueNotifier<double> progress,
    required ValueNotifier<bool> parsing,
    required VoidCallback onCancel,
    required CapturedThemes themes,
    String? title,
  }) : _visible = visible,
       _cancel = onCancel,
       super(
         barrierDismissible: false,
         transitionDuration: Duration.zero,
         traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
         pageBuilder: (context, _, _) => PopScope(
           canPop: false,
           onPopInvokedWithResult: (didPop, _) {
             if (!didPop && parsing.value) onCancel();
           },
           child: ValueListenableBuilder<bool>(
             valueListenable: visible,
             builder: (context, shown, _) => shown
                 ? themes.wrap(
                     SafeArea(
                       child: AlertDialog(
                         scrollable: true, // Long titles at large text.
                         title: Text(title ?? l10n(context).pgnImportProgress),
                         actions: [
                           ValueListenableBuilder<bool>(
                             valueListenable: parsing,
                             builder: (context, canCancel, _) => canCancel
                                 ? TextButton(
                                     onPressed: onCancel,
                                     child: Text(l10n(context).cancel),
                                   )
                                 : const SizedBox.shrink(),
                           ),
                         ],
                         content: ValueListenableBuilder<double>(
                           valueListenable: progress,
                           builder: (context, value, _) =>
                               LinearProgressIndicator(
                                 key: const ValueKey('pgn-import-progress'),
                                 value: value,
                                 semanticsLabel:
                                     title ?? l10n(context).pgnImportProgress,
                               ),
                         ),
                       ),
                     ),
                   )
                 : const SizedBox.shrink(),
           ),
         ),
       );

  final ValueNotifier<bool> _visible;
  final VoidCallback _cancel;
  @override
  void dispose() {
    _cancel();
    super.dispose();
  }

  @override
  Color? get barrierColor =>
      _visible.value ? Colors.black54 : Colors.transparent;

  void reveal() {
    if (!isActive) return;
    _visible.value = true;
    changedInternalState();
  }
}

class PgnImportResult {
  const PgnImportResult(this.imported, this.duplicates, [this.skipped = 0]);
  final int imported;
  final int duplicates;

  /// Games that couldn't be read or were too large to save.
  final int skipped;
}

/// A trailing DOS end-of-file byte (Ctrl-Z) and form feeds are text-file
/// leftovers, not binary data.
String _pgnText(String text) {
  var end = text.length;
  while (end > 0 && text.codeUnitAt(end - 1) == 0x1a) {
    end--;
  }
  return text.substring(0, end).replaceAll('\f', ' ');
}

/// Cancel was pressed before an import started writing its games.
class PgnImportCanceled implements Exception {
  const PgnImportCanceled();
}

class PgnImportProgress {
  const PgnImportProgress(this.completed, this.total);
  final int completed;
  final int total;
  double get fraction => total == 0 ? 0 : (completed / total).clamp(0, 1);
}

/// A selected game could not be read or converted; [id] names it.
class PgnExportGameFailed implements Exception {
  const PgnExportGameFailed(this.id, [this.cause]);
  final String id;
  final Object? cause;
  @override
  String toString() => 'PgnExportGameFailed($id): $cause';
}

/// Cancel was pressed while the export files were being built.
class PgnExportCanceled implements Exception {
  const PgnExportCanceled();
}

class PgnExportGameTooLarge implements Exception {
  const PgnExportGameTooLarge();
}

/// Bounded PGN framing shared by archive validation and lazy analysis listing.
/// Comments and variations cannot create game boundaries.
class PgnCollection {
  PgnCollection._(this.games, this.headers, [this.skipped = 0]);
  final List<String> games;
  final List<Map<String, String>> headers;

  /// Games left out because they can't be read (another variant, an illegal
  /// move, too deep or too long). Lichess's import screen also lists the
  /// rest and fails only the bad game.
  final int skipped;

  static Future<PgnCollection> parse(
    String source, {
    void Function(PgnImportProgress)? onProgress,
  }) => _parseAsync(source, onProgress, validateMoves: true);

  /// Read headers without replaying any game's moves. Each selected game is
  /// strictly validated before opening; archive import still validates them all.
  static Future<PgnCollection> listForAnalysis(
    String source, {
    void Function(PgnImportProgress)? onProgress,
  }) => _parseAsync(source, onProgress, validateMoves: false);

  static Future<PgnCollection> _parseAsync(
    String source,
    void Function(PgnImportProgress)? onProgress, {
    required bool validateMoves,
  }) {
    onProgress?.call(PgnImportProgress(0, source.length));
    return _PgnParser().run(
      _collectionParser(source, validateMoves),
      onProgress: onProgress,
    );
  }

  static PgnCollection _parse(
    String source,
    SendPort? progress,
    bool validateMoves,
  ) {
    source = _pgnText(source);
    if (source.codeUnits.any(
      (c) => (c < 32 && c != 9 && c != 10 && c != 13) || (c >= 127 && c <= 159),
    )) {
      throw const FormatException('PGN contains binary data.');
    }
    final games = <String>[];
    final headers = <Map<String, String>>[];
    var skipped = 0;
    Object? firstError;
    void skip(Object error) {
      skipped++;
      firstError ??= error;
    }

    final reports = Stopwatch()..start();
    void report(int end, {bool force = false}) {
      if (progress != null && (force || reports.elapsedMilliseconds >= 40)) {
        progress.send(<int>[end, source.length]);
        reports.reset();
      }
    }

    pg.visitPgnGames(
      source,
      parseMoves: validateMoves,
      importing: true,
      onGame: (parsed) {
        // Ignore non-game footers, but retain real headered empty/FEN games.
        if (!parsed.hasContent) return;
        if (validateMoves) {
          try {
            NativeTree._fromParsedPgn(parsed.game);
          } on Exception catch (error) {
            skip(error);
            return;
          } on ArgumentError catch (error) {
            skip(error);
            return;
          }
        }
        games.add(parsed.raw);
        headers.add(Map.unmodifiable(parsed.game.headers));
        report(parsed.endOffset, force: games.length == 1);
      },
      onProgress: report,
      onSkip: skip,
    );
    if (games.isEmpty) {
      // Nothing usable: report why, as before.
      if (firstError case final error?) throw error;
      throw const FormatException('The PGN contains no game.');
    }
    report(source.length, force: true);
    return PgnCollection._(
      List.unmodifiable(games),
      List.unmodifiable(headers),
      skipped,
    );
  }
}

/// Recent Games export, in files of at most 5 MiB (UTF-8, separators
/// included) so each one imports back; imports and single games share the
/// limit. Games are read and converted one at a time, and only the file being
/// built is held.
class RecentGamesPgn {
  static const maxBytes = AnalysisSession.maxPgnBytes;

  static const _gamesPerBatch = 100;
  static const _batchBytes = 1 << 20;

  /// Yields the selection as complete PGN files in [orderedIds] order. A file
  /// ends before the game that would take it past [maxBytes]; a game that is
  /// too large on its own throws [PgnExportGameTooLarge], and one that can't
  /// be read or converted throws [PgnExportGameFailed]. Games are converted
  /// off the main isolate in batches (up to 100 games or about 1 MiB).
  /// [onProgress] gets the games done; [isCanceled] is checked per game and
  /// throws [PgnExportCanceled].
  static Stream<String> exportParts(
    List<String> orderedIds,
    Future<String?> Function(String id) readPgn, {
    bool includeAnalysis = true,
    void Function(int done, int total)? onProgress,
    bool Function()? isCanceled,
  }) async* {
    if (orderedIds.isEmpty || orderedIds.toSet().length != orderedIds.length) {
      throw const FormatException(
        'Expected a nonempty selection of unique games.',
      );
    }
    final output = StringBuffer();
    var bytes = 0, done = 0;
    onProgress?.call(0, orderedIds.length);
    for (var at = 0; at < orderedIds.length;) {
      final ids = <String>[], sources = <String>[];
      var batchBytes = 0;
      while (at < orderedIds.length &&
          ids.length < _gamesPerBatch &&
          (ids.isEmpty || batchBytes < _batchBytes)) {
        if (isCanceled?.call() ?? false) throw const PgnExportCanceled();
        final id = orderedIds[at++];
        final String? source;
        try {
          source = await readPgn(id);
        } on PgnExportGameTooLarge {
          rethrow;
        } on Object catch (error) {
          throw PgnExportGameFailed(id, error);
        }
        if (source == null || source.trim().isEmpty) {
          throw PgnExportGameFailed(id);
        }
        if (source.length > AnalysisSession.maxPgnBytes ||
            utf8.encode(source).length > AnalysisSession.maxPgnBytes) {
          throw const PgnExportGameTooLarge();
        }
        ids.add(id);
        sources.add(source);
        batchBytes += source.length;
      }
      final games = await _convertOffMain(sources, includeAnalysis);
      if (isCanceled?.call() ?? false) throw const PgnExportCanceled();
      for (final (i, game) in games.indexed) {
        if (game == null) throw PgnExportGameFailed(ids[i]);
        final gameBytes = utf8.encode(game).length;
        if (gameBytes > maxBytes) throw const PgnExportGameTooLarge();
        if (bytes + gameBytes > maxBytes) {
          yield output.toString();
          output.clear();
          bytes = 0;
        }
        output.write(game);
        bytes += gameBytes;
      }
      done += ids.length;
      onProgress?.call(done, orderedIds.length);
    }
    yield output.toString();
  }

  static Future<List<String?>> _convertOffMain(
    List<String> sources,
    bool includeAnalysis,
  ) => Isolate.run(() => _convert(sources, includeAnalysis));

  /// Each game as export text, or null when it can't be converted.
  static List<String?> _convert(List<String> sources, bool includeAnalysis) => [
    for (final source in sources)
      () {
        try {
          return _singleGame(source, includeAnalysis: includeAnalysis);
        } on Object {
          return null;
        }
      }(),
  ];

  static String _singleGame(String source, {bool includeAnalysis = true}) {
    final text = source.trim();
    // Existing parser checks tokens, starting position and every variation,
    // preserving supported headers, comments, NAGs, clocks and branch structure.
    final normalized = AnalysisSession.fromPgn(text).pgn;
    return '${includeAnalysis ? normalized : PgnAnalysisAnnotations.withoutAnalysis(normalized)}\n\n';
  }
}
