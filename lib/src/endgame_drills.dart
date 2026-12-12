part of '../main.dart';

enum DrillProblem { engine, storage, position }

class DrillConfig {
  const DrillConfig({
    required this.kind,
    this.noPawns = false,
    this.elo = 1600,
    this.seconds = 30,
    this.increment = 0,
  });
  final EndgameKind kind;
  final bool noPawns;
  final int elo, seconds, increment;
  int get maiaSeconds => seconds == 0 ? 0 : seconds + 30;
  String get variant => EndgamePositions.variant(kind, noPawns);
  Map<String, Object> toJson() => {
    'kind': kind.name,
    'noPawns': noPawns,
    'elo': elo,
    'seconds': seconds,
    'increment': increment,
  };
  factory DrillConfig.fromJson(Map<String, dynamic> value) {
    final kind = EndgameKind.values.byName(value['kind'] as String);
    final elo = value['elo'],
        seconds = value['seconds'],
        increment = value['increment'];
    if (value['noPawns'] is! bool ||
        elo is! int ||
        elo < 600 ||
        elo > 2600 ||
        seconds is! int ||
        seconds < 0 ||
        seconds > 3600 ||
        increment is! int ||
        increment < 0 ||
        increment > 30) {
      throw const FormatException('Invalid drill settings');
    }
    return DrillConfig(
      kind: kind,
      noPawns: value['noPawns'] as bool,
      elo: elo,
      seconds: seconds,
      increment: seconds == 0 ? 0 : increment,
    );
  }
}

/// Uses the ordinary atomic-file writer in a separate directory, with no
/// database, as Lichess's `offline_computer_game_storage.dart`. The distinct
/// type is never restored as a normal game or automatically put in Recent games.
class EndgameDrillStore {
  /// One store per folder, so two drill screens never write the same file at
  /// once through different queues.
  static final _shared = <String, SessionRepository>{};

  EndgameDrillStore({SessionRepository? repository}) : _override = repository;
  final SessionRepository? _override;
  Future<SessionRepository>? _backing;
  Future<SessionRepository> _openRepository() async {
    if (_override != null) return _override;
    if (ActiveSessionStore._testDrillRepository != null) {
      return ActiveSessionStore._testDrillRepository!;
    }
    // Resolve our own directory so a failed ordinary-session initializer cannot
    // poison every subsequent drill retry through its cached Future.
    final path = await maiaEngineChannel.invokeMethod<String>('dataDirectory');
    if (path == null) {
      throw const FileSystemException('Drill storage unavailable');
    }
    final folder = '$path/endgame-drills';
    return _shared[folder] ??= () {
      final repository = SessionRepository.liveGameOnly(Directory(folder));
      unawaited(repository.removeUnusedDatabase());
      return repository;
    }();
  }

  Future<SessionRepository> get _repository async {
    final pending = _backing ??= _openRepository();
    try {
      return await pending;
    } catch (_) {
      if (identical(_backing, pending)) _backing = null;
      rethrow;
    }
  }

  Future<Map<String, dynamic>?> load() async => (await _repository).load();

  Future<bool> takeUnreadableNotice() async =>
      (await _repository).takeUnreadableNotice();

  Future<void> save(Map<String, Object?> value) async =>
      (await _repository).save({'schema': 1, ...value});

  Future<void> clear() async =>
      (await _repository).discardActive(keepArchive: true);

  Future<void> archive(String id, Map<String, Object?> data) async =>
      (await ActiveSessionStore.repository).saveDrill(id, data);
}

/// Prepares drill positions and persists their separate record. GamePage owns
/// all live chess state, clocks, inference, navigation and feedback.
class EndgameDrillController extends ChangeNotifier {
  EndgameDrillController({
    EndgameDrillStore? store,
    EndgamePositions? positions,
    Stopwatch Function()? clockFactory,
    this.evaluator,
    Random? timingRandom,
    Future<void> Function(Duration)? responseDelay,
  }) : store = store ?? EndgameDrillStore(),
       positions = positions ?? EndgamePositions(),
       clockFactory = clockFactory ?? Stopwatch.new,
       timingRandom = timingRandom ?? Random(),
       responseDelay = responseDelay ?? Future<void>.delayed;
  final EndgameDrillStore store;
  final EndgamePositions positions;
  final Stopwatch Function() clockFactory;
  final Future<Float32List?> Function(List<String>, int)? evaluator;
  final Random timingRandom;
  final Future<void> Function(Duration) responseDelay;
  final MaiaInferenceScope _scope = MaiaInferenceScope();
  bool busy = false, _disposed = false;
  Object? _checkpointError;
  bool get unsupportedCheckpoint =>
      _checkpointError is UnsupportedSessionFormatException;
  bool get recoveredCheckpoint => switch (_checkpointError) {
    SavedTreeConversionException(:final recovered) => recovered,
    UnsupportedCastlingSetupException(:final recovered) => recovered,
    _ => false,
  };
  Object? _preparation;
  bool _preparing = false, _restoreFailed = false;
  bool _checkpointDirty = false, _archiveRequested = false;
  bool get hasUnsavedChanges => _checkpointDirty;
  bool get preparationCancelled => _preparing && _preparation == null;
  DrillProblem? problem;
  DrillConfig? config;
  EndgameStart? start;
  String? attemptId;
  DateTime? startedAt;
  int maiaInitialMillis = 0;
  bool clockActivated = false;
  Map<String, dynamic> _gameRecord = {};
  Future<void>? _writes;
  bool get hasAttempt => config != null;
  bool get playerWhite => start!.playerWhite;
  Map<String, dynamic> get gameRecord => Map.of(_gameRecord);
  String get pgn => _gameRecord['pgn'] as String? ?? '';
  List<String> get moves =>
      (_gameRecord['uciMoves'] as List? ?? const []).cast<String>();
  List<String> get history =>
      (_gameRecord['positions'] as List? ?? const []).cast<String>();
  String get fen =>
      history.isEmpty ? start?.fen ?? dc.kInitialFEN : history.last;
  String? get result {
    final value = _gameRecord['forcedResult'] ?? _gameRecord['result'];
    return value is String && value != '*' ? value : null;
  }

  bool get finished => result != null;
  bool get paused => _gameRecord['clockPaused'] != false;
  bool get waitingForFirstMove => hasAttempt && !clockActivated && !finished;
  bool get timedOut => _gameRecord['termination'] == 'Time forfeit';
  bool get success =>
      result == (playerWhite ? '1-0' : '0-1') ||
      (config?.kind.defending == true && result == '1/2-1/2');
  int get remainingMillis =>
      _gameRecord[playerWhite ? 'whiteMillis' : 'blackMillis'] as int? ?? 0;
  int get maiaRemainingMillis =>
      _gameRecord[playerWhite ? 'blackMillis' : 'whiteMillis'] as int? ?? 0;
  void _changed() {
    if (!_disposed) notifyListeners();
  }

  Future<void> _failure(
    DrillProblem value,
    Object error,
    StackTrace stack,
  ) async {
    problem = value;
    _checkpointError = error;
    _changed();
    unawaited(AppDiagnostics.record('endgame-${value.name}', error, stack));
  }

  Future<void> _failedRestore(Object error, StackTrace stack) {
    _restoreFailed = true;
    return _failure(DrillProblem.storage, error, stack);
  }

  Future<void> restore() async {
    try {
      final saved = await store.load();
      validateSessionSchema(saved);
      if (_disposed) return;
      if (saved == null) {
        problem = null;
        _checkpointError = null;
        _changed();
        return;
      }
      final version = saved['version'];
      if (version != 1 && version != 2 && version != 3) {
        throw UnsupportedSessionFormatException('endgame-drill', version);
      }
      if (saved['type'] != 'endgame-drill') {
        throw const FormatException('Invalid drill record');
      }
      final cfg = DrillConfig.fromJson(
        Map<String, dynamic>.from(saved['config'] as Map),
      );
      final root = saved['root'] as String;
      AnalysisSession.validateFen(root);
      final white = saved['playerWhite'];
      final id = saved['attemptId'];
      if (white is! bool ||
          (root.split(' ')[1] == 'w') != white ||
          id is! String ||
          !RegExp(r'^drill-[0-9]+-[0-9]+$').hasMatch(id)) {
        throw const FormatException('Invalid drill identity');
      }
      final initial = saved['maiaInitialMillis'] ?? cfg.seconds * 1000;
      if (initial is! int ||
          (initial != cfg.seconds * 1000 &&
              initial != cfg.maiaSeconds * 1000)) {
        throw const FormatException('Invalid Maia allowance');
      }
      final record = version == 1
          ? _legacyGame(saved, cfg, root, white)
          : Map<String, dynamic>.from(saved['game'] as Map);
      final pgn = switch (record['tree']) {
        final Map tree => NativeTree.fromJson(tree).exportPlayed(),
        _ => record['pgn'] as String,
      };
      final session = AnalysisSession.fromPgn(pgn);
      if (!sameChessPosition(session.positions.first, root) ||
          session.uciMoves.length > 20000 ||
          record['playerIsWhite'] != white) {
        throw const FormatException('Invalid drill game');
      }
      for (final key in ['whiteMillis', 'blackMillis']) {
        if (record[key] is! int || (record[key] as int) < 0) {
          throw const FormatException('Invalid drill clocks');
        }
      }
      final resultTag = pg.readPgnGame(pgn).game.headers['Result'] ?? '*';
      const results = ['1-0', '0-1', '1/2-1/2'];
      final forced = record['forcedResult'];
      if ((!results.contains(resultTag) && resultTag != '*') ||
          (forced != null &&
              (!results.contains(forced) || forced != resultTag))) {
        throw const FormatException('Invalid drill result');
      }
      record['result'] = resultTag == '*' ? null : resultTag;
      final active =
          saved['clockActivated'] ??
          (version == 1
              ? session.uciMoves.isNotEmpty ||
                    (saved['remainingMillis'] as int) < cfg.seconds * 1000
              : null);
      if (active is! bool ||
          (!active &&
              (session.uciMoves.isNotEmpty ||
                  record[white ? 'whiteMillis' : 'blackMillis'] !=
                      cfg.seconds * 1000 ||
                  record[white ? 'blackMillis' : 'whiteMillis'] != initial))) {
        throw const FormatException('Invalid drill clock activation');
      }
      // Parse the complete envelope before publishing any recovered state.
      final restoredStart = EndgameStart(
        root,
        saved['seedId'] as String,
        white,
      );
      final restoredDate = DateTime.parse(saved['startedAt'] as String);
      final recent = (saved['recent'] as List? ?? const [])
          .whereType<String>()
          .take(16)
          .toList();
      final restoredRecord = <String, dynamic>{
        ...record,
        'pgn': pgn,
        'positions': session.positions,
        'uciMoves': session.uciMoves,
        'clockPaused': true,
      };
      if (version < 3 && record['tree'] is Map) {
        await store.save(
          {
            ...saved,
            'schema': 2,
            'version': 3,
            'game': restoredRecord,
            'clockActivated': active,
          }..remove('variations'),
        );
      }
      config = cfg;
      start = restoredStart;
      attemptId = id;
      startedAt = restoredDate;
      maiaInitialMillis = initial;
      clockActivated = active;
      _gameRecord = restoredRecord;
      problem = null;
      _checkpointError = null;
      _restoreFailed = false;
      _checkpointDirty = false;
      _archiveRequested = false;
      positions.recent
        ..clear()
        ..addAll(recent);
      _changed();
    } catch (error, stack) {
      await _failedRestore(error, stack);
    }
  }

  Map<String, dynamic> _legacyGame(
    Map<String, dynamic> saved,
    DrillConfig cfg,
    String root,
    bool white,
  ) {
    dc.Position game = dc.Chess.fromSetup(dc.Setup.parseFen(root));
    final moves = (saved['moves'] as List).cast<String>();
    final played = <dc.Position>[game];
    // The version-1 writer ended these games automatically. Preserve that
    // recorded behavior only while reading that format; live games use D47.
    // chess 0.8.1 used raw FEN EP identity, even when capture was unavailable.
    String? legacyResult() {
      final intrinsic = naturalGameResult(game);
      if (intrinsic != null) return intrinsic;
      if (game.halfmoves >= 100) return '1/2-1/2';
      final key = game.zobristHash(mode: dc.EnPassantMode.always);
      final occurrences = played
          .where((p) => p.zobristHash(mode: dc.EnPassantMode.always) == key)
          .take(3)
          .length;
      return occurrences >= 3 ? '1/2-1/2' : null;
    }

    final sanMoves = <String>[];
    for (final uci in moves) {
      if (legacyResult() != null) {
        throw const FormatException('Move after terminal position');
      }
      final move = dc.Move.parse(uci);
      if (move == null || !game.isLegal(move)) {
        throw const FormatException('Invalid drill move');
      }
      final next = game.makeSan(move);
      game = next.$1;
      sanMoves.add(next.$2);
      played.add(game);
    }
    final forced = saved['timedOut'] == true
        ? saved['timeoutResult'] as String? ?? timeoutGameResult(game)
        : null;
    final result = legacyResult() ?? forced;
    final roots = played.map((p) => p.fen).toList();
    final date = DateTime.parse(saved['startedAt'] as String);
    final headers = <String, String>{
      'Event': 'Mobile Maia Endgame Drill',
      'Site': 'Mobile Maia',
      'Date': GameHistory.started(date).playedOn!.replaceAll('-', '.'),
      'White': white ? 'Player' : 'Maia ${cfg.elo}',
      'Black': white ? 'Maia ${cfg.elo}' : 'Player',
      'Result': result ?? '*',
      'SetUp': '1',
      'FEN': root,
    };
    final remaining = saved['remainingMillis'];
    final maia =
        saved['maiaRemainingMillis'] ??
        saved['maiaInitialMillis'] ??
        cfg.seconds * 1000;
    var tree = saved['tree'] is Map
        ? NativeTree.fromJson(saved['tree'] as Map)
        : NativeTree.fromPgn(
            dc.PgnGame(
              headers: headers,
              moves: dc.PgnNode<dc.PgnNodeData>(),
              comments: const [],
            ).makePgn(),
          );
    tree.headers
      ..clear()
      ..addAll(headers);
    tree.recordLine(
      sanMoves,
      (saved['annotations'] as List? ?? const [])
          .map((n) => Map<String, dynamic>.from(n as Map))
          .toList(),
    );
    tree.comments = (saved['comments'] as List? ?? const [])
        .cast<String>()
        .map(dc.PgnComment.fromPgn)
        .toList();
    if (saved['variations'] is List) {
      tree = readSessionTree(saved, tree.export());
    }
    final pgn = tree.exportPlayed();
    return {
      'schema': 2,
      'type': 'game',
      'pgn': pgn,
      'positions': roots,
      'uciMoves': moves,
      'playerIsWhite': white,
      'elo': cfg.elo,
      'samplingStartedAt': date.toUtc().toIso8601String(),
      'timePreset': cfg.seconds == 0 ? 'unlimited' : 'custom',
      'customMinutes': cfg.seconds ~/ 60,
      'customIncrement': cfg.increment,
      'whiteMillis': white ? remaining : maia,
      'blackMillis': white ? maia : remaining,
      'clockPaused': true,
      'forcedResult': forced,
      'result': result,
      'maiaUseMoveHistory': saved['useMoveHistory'] == true,
      'maiaSampling': saved['sampling'],
      'tree': tree.toJson(),
    };
  }

  Map<String, Object?> _snapshot({Map<String, dynamic>? game}) => {
    'schema': (game ?? _gameRecord)['tree'] is Map ? 2 : 1,
    'version': (game ?? _gameRecord)['tree'] is Map ? 3 : 2,
    'type': 'endgame-drill',
    'config': config!.toJson(),
    'root': start!.fen,
    'seedId': start!.seedId,
    'playerWhite': playerWhite,
    'attemptId': attemptId,
    'startedAt': startedAt!.toUtc().toIso8601String(),
    'maiaInitialMillis': maiaInitialMillis,
    'clockActivated': clockActivated,
    'recent': List.of(positions.recent),
    'game': game ?? _gameRecord,
  };

  Future<bool> persistGame(Map<String, dynamic> record, String owner) async {
    if (owner != attemptId || _disposed) return false;
    // Keep the latest in-memory position even if the disk fails. Retry must
    // save that position, never restore an earlier checkpoint over it.
    _gameRecord = record;
    _checkpointDirty = true;
    final snapshot = _snapshot(game: record);
    var saved = false;
    final pending = (_writes ?? Future<void>.value()).then((_) async {
      if (owner != attemptId || _disposed) return;
      await store.save(snapshot);
      saved = true;
    });
    _writes = pending.catchError((Object error, StackTrace stack) {});
    try {
      await pending;
      if (saved && owner == attemptId && identical(_gameRecord, record)) {
        _checkpointDirty = false;
        if (!_archiveRequested) problem = null;
        _checkpointError = null;
        _restoreFailed = false;
        _changed();
      }
      return saved;
    } catch (error, stack) {
      await _failure(DrillProblem.storage, error, stack);
      return false;
    }
  }

  Future<bool> newPosition(DrillConfig selection, {bool retry = false}) async {
    if (busy || _disposed || unsupportedCheckpoint || (retry && !hasAttempt)) {
      return false;
    }
    busy = true;
    _preparing = true;
    final token = _preparation = Object();
    _changed();
    Map<String, Object?>? previous;
    var stage = DrillProblem.storage;
    try {
      previous = hasAttempt ? _snapshot() : null;
      await _writes;
      if (_disposed || _preparation != token) return false;
      stage = DrillProblem.position;
      final cfg = retry ? config! : DrillConfig.fromJson(selection.toJson());
      final root = retry
          ? start!
          : positions.choose(cfg.kind, noPawns: cfg.noPawns);
      if (!validEndgameStart(root.fen)) {
        throw const FormatException('Invalid drill seed');
      }
      stage = DrillProblem.engine;
      final values = evaluator != null
          ? await evaluator!([root.fen], cfg.elo)
          : await MaiaInferenceQueue.predict({
              'tokens': MaiaEncoding.historicalTokens([
                root.fen,
              ], useMoveHistory: false),
              'selfElo': cfg.elo,
              'opponentElo': cfg.elo,
            }, replaceableScope: _scope);
      if (_disposed || _preparation != token) return false;
      if (values == null ||
          values.length != 4352 ||
          values.any((v) => !v.isFinite)) {
        throw const FormatException('Invalid Maia policy');
      }
      stage = DrillProblem.storage;
      final now = DateTime.now();
      final id =
          'drill-${now.microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 30)}';
      final headers = <String, String>{
        'Event': 'Mobile Maia Endgame Drill',
        'Site': 'Mobile Maia',
        'Date': GameHistory.started(now).playedOn!.replaceAll('-', '.'),
        'White': root.playerWhite ? 'Player' : 'Maia ${cfg.elo}',
        'Black': root.playerWhite ? 'Maia ${cfg.elo}' : 'Player',
        'Result': '*',
        'SetUp': '1',
        'FEN': root.fen,
      };
      final human = cfg.seconds * 1000, maia = cfg.maiaSeconds * 1000;
      final record = <String, dynamic>{
        'type': 'game',
        'pgn': dc.PgnGame(
          headers: headers,
          moves: dc.PgnNode<dc.PgnNodeData>(),
          comments: const [],
        ).makePgn(),
        'positions': [root.fen],
        'uciMoves': <String>[],
        'playerIsWhite': root.playerWhite,
        'elo': cfg.elo,
        'samplingStartedAt': now.toUtc().toIso8601String(),
        'timePreset': cfg.seconds == 0 ? 'unlimited' : 'custom',
        'customMinutes': cfg.seconds ~/ 60,
        'customIncrement': cfg.increment,
        'whiteMillis': root.playerWhite ? human : maia,
        'blackMillis': root.playerWhite ? maia : human,
        'clockHistory': [
          [root.playerWhite ? human : maia, root.playerWhite ? maia : human],
        ],
        'clockPaused': true,
      };
      final next = <String, Object?>{
        'version': 2,
        'type': 'endgame-drill',
        'config': cfg.toJson(),
        'root': root.fen,
        'seedId': root.seedId,
        'playerWhite': root.playerWhite,
        'attemptId': id,
        'startedAt': now.toUtc().toIso8601String(),
        'maiaInitialMillis': maia,
        'clockActivated': false,
        'recent': List.of(positions.recent),
        'game': record,
      };
      await store.save(next);
      if (_disposed || _preparation != token) {
        if (previous == null) {
          await store.clear();
        } else {
          await store.save(previous);
        }
        return false;
      }
      config = cfg;
      start = root;
      attemptId = id;
      startedAt = now;
      maiaInitialMillis = maia;
      clockActivated = false;
      _gameRecord = record;
      problem = null;
      _checkpointError = null;
      _restoreFailed = false;
      _checkpointDirty = false;
      _archiveRequested = false;
      return true;
    } catch (error, stack) {
      await _failure(stage, error, stack);
      return false;
    } finally {
      busy = false;
      _preparing = false;
      _changed();
    }
  }

  void cancelPreparation() {
    if (_preparation == null) return;
    _preparation = null;
    _scope.invalidate();
    _changed();
  }

  Future<bool> retryStorage() async {
    if (busy || unsupportedCheckpoint) return false;
    if (hasAttempt && !_restoreFailed) {
      return _archiveRequested
          ? saveGame()
          : persistGame(_gameRecord, attemptId!);
    }
    await restore();
    return problem == null;
  }

  /// Only a finished drill is saved to Recent games.
  Future<bool> saveGame({Map<String, dynamic>? game}) async {
    if (!hasAttempt || busy || !finished) return false;
    final owner = attemptId!;
    _archiveRequested = true;
    // The explicit Save request includes both writes. Retry must complete the
    // archive even when the first failure occurred in the checkpoint write.
    if (!await persistGame(game ?? gameRecord, owner)) return false;
    final record = gameRecord;
    try {
      await _writes;
      if (owner != attemptId || _disposed) return false;
      await store.archive(owner, {
        ...record,
        'schema': record['tree'] is Map ? 2 : 1,
        'type': 'game',
        'recentState': 'completed',
        // A saved copy opens as an ordinary untimed game, not a drill.
        'timePreset': 'unlimited', 'clockPaused': true,
      });
      if (owner == attemptId) {
        _archiveRequested = false;
        problem = null;
        _changed();
      }
      return true;
    } catch (error, stack) {
      await _failure(DrillProblem.storage, error, stack);
      return false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _scope.invalidate();
    super.dispose();
  }
}
