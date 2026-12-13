// Local Maia game owner; behavior comparison: ../../docs/ARCHITECTURE.md#game-ownership-and-lifecycle.
// dart format width=100
part of '../main.dart';

/// One native tree, clock and command lifetime for normal games and drills.
///
/// Local start/load/move/ending/takeback command ownership. Maia's
/// model, physical delivery and repository boundaries belong to this same
/// lifetime; the page renders it and presents choices.
class GameController extends ChangeNotifier {
  GameController({
    Stopwatch Function()? clockFactory,
    Duration Function()? boardResetElapsed,
    this.drill,
    this.startingFen,
    this.startingUseMoveHistory,
    this.startingPositionHistory,
    Random? humanTimingRandom,
    this.maiaEvaluator,
    this.drawEvaluator,
    BoardConnectionLease? startingBoardLease,
    ElectronicBoardTransport? transport,
    this.returnToPrevious = false,
  }) : _clockFactory = clockFactory ?? Stopwatch.new,
       _timingRandom = humanTimingRandom ?? Random(),
       _hasStartingBoardLease = startingBoardLease != null {
    _boardLease =
        startingBoardLease ??
        BoardConnectionSession.forTransport(transport ?? ChessnutPlatformTransport.instance)
            .lease();
    _chessnut = _boardLease;
    _chessnutLeds = ChessnutLedController(_chessnut);
    _boardLease.onSuspended = _suspendBoardOwnership;
    _useChessnutGo = startingBoardLease != null;
    _boardReset = BoardResetConfirmation(elapsed: boardResetElapsed);
    clock = LocalGameClock(clockFactory: clockFactory, onFlag: _onFlag);
  }

  late final ElectronicBoardTransport _chessnut;
  late final ChessnutLedController _chessnutLeds;
  StreamSubscription<ElectronicBoardEvent>? _chessnutSubscription;
  ElectronicBoardConnectionState _chessnutState = ElectronicBoardConnectionState.disconnected;
  _PlayMessage _chessnutMessage = _PlayMessage.chessnutIsDisconnected;
  BoardKind _boardKind = BoardKind.chessnut;
  String? _selectedBoardId;
  String? _boardConnectionSession;
  final Set<String> _retiredBoardSessions = {};
  final SquareOffDecoder _squareOffDecoder = SquareOffDecoder();
  String? _deferredSquareOffMove;
  int _boardInteractionEpoch = 0;
  bool _boardSetupConfirmed = false;
  BoardProblem? _boardProblem;
  String? _chessnutDeviceName;
  BoardKind? _boardNameKind;
  int? _chessnutBatteryPercent;
  bool _chessnutCharging = false;
  Map<String, String>? _chessnutPosition;
  late final BoardConnectionLease _boardLease;
  bool _useChessnutGo = false;
  bool _chessnutSoundsEnabled = true;
  bool _chessnutGameActive = false;
  int _chessnutConnectionGeneration = 0;
  bool _chessnutTakebackRestoreActive = false;
  bool _chessnutResetPending = false;
  bool _physicalMoveInProgress = false;
  String? _pendingPhysicalMaiaMove;
  // Runtime evidence of a completed write, not proof of physical completion.
  // Never restored: reconnect/restart must not re-enable or replay a command.
  String? _motorMoveDelivered;
  Object? _motorConfirmationAttempt;
  String? _lastChessnutIllegalPosition;
  bool _processingChessnutPosition = false;
  Map<String, String>? _queuedChessnutPosition;
  Timer? _chessnutLedRefreshTimer;
  int _chessnutLedRefreshGeneration = 0;
  int? _chessnutLedRefreshInFlightGeneration;

  final bool _hasStartingBoardLease;
  final bool returnToPrevious;
  GamePresentation? presentation;
  bool _focused = true;
  bool get _boardDialogOpen => presentation?.boardDialogOpen() ?? false;
  void _updateBoardUi(VoidCallback action) {
    action();
    _changed();
  }

  late final BoardResetConfirmation _boardReset;
  bool _resetDialogOpen = false, _resetDialogAccepting = false, _resetDialogHardware = false;
  Timer? _resetExpiryTimer;
  bool initialized = false;
  bool? _drillExitAfterPreparation;
  bool _startingGame = false;
  bool _storageBlocked = false;
  bool _storageFailed = false;
  bool _saveFailureNotified = false;
  bool _reviewOpen = false;
  bool _settingsOpen = false;
  Object? _claimRequest;
  bool _claimPromptSuppressed = false;
  bool _clearingGameSession = false;
  bool _leavingGame = false;
  bool _boardFlipped = false;
  bool _premovesEnabled = true;
  bool _premovePenalty = false;
  bool _autoClaimThreefold = false;
  bool _multiplePremoves = false;
  final PremoveSequence _premoves = PremoveSequence();

  final Random _timingRandom;
  final Future<Float32List> Function(List<String>, int)? maiaEvaluator;
  final String? startingFen;
  final bool? startingUseMoveHistory;
  final List<String>? startingPositionHistory;
  PlayerSide sideChoice = PlayerSide.white;
  bool useMoveHistoryPreference = false;
  bool maxOpeningVariety = defaultMaxOpeningVariety;
  TimePreset preferredTimePreset = TimePreset.unlimited;
  int preferredCustomMinutes = 10, preferredCustomIncrement = 0;

  final Future<StockfishReview> Function(String)? drawEvaluator;
  final EndgameDrillController? drill;
  double temperature = defaultMaiaTemperature, topP = defaultMaiaTopP;
  int elo = defaultMaiaPlayElo;
  bool humanTiming = defaultHumanMoveTiming;
  TimePreset timePreset = TimePreset.unlimited;
  int customMinutes = 10, customIncrement = 0;
  bool drawOfferEvaluating = false;
  Object? drawOfferRequest;
  String? lastDrawOfferFen;
  bool savedAsIncomplete = false, importedPgn = false;
  String? _importFingerprint;
  // A saved drill keeps its drill label when reopened from Recent games.
  String? _savedDrillId;
  bool storageConversionFailed = false;
  bool storageRecovered = false;
  String? drillAttemptId;
  bool get clockEnabled =>
      drill == null ? timePreset != TimePreset.unlimited : drill!.config!.seconds != 0;
  int get baseMinutes => timePreset == TimePreset.custom ? customMinutes : timePreset.minutes;
  int get incrementSeconds =>
      drill?.config?.increment ??
      (timePreset == TimePreset.custom ? customIncrement : timePreset.increment);
  bool get clocksActivated => clock.activated;
  int? get maiaTimingSeconds => !clockEnabled
      ? null
      : drill == null
      ? baseMinutes * 60
      : drill!.maiaInitialMillis ~/ 1000;
  bool get playerIsWhite => _playerColor == dc.Side.white;

  final Stopwatch Function() _clockFactory;
  late final LocalGameClock clock;
  bool useMoveHistory = false;
  List<String> historyPrefix = const [];
  MaiaPlaySettings sampling = const MaiaPlaySettings();
  String samplingGameId = SamplingCapture.newId();
  DateTime? samplingStartedAt;
  final MaiaInferenceScope inferenceScope = MaiaInferenceScope();
  NativeTree _tree = NativeTree(
    nt.Root(position: dc.Chess.initial),
    {'Result': '*'},
    [],
    UciPath.empty,
  );
  int _generation = 0;
  bool _disposed = false;
  bool _started = false;
  bool _thinking = false;
  bool _maiaFailed = false;
  bool _naturalEnding = false;
  dc.Side _playerColor = dc.Side.white;
  _PlayMessage _status = _PlayMessage.chooseSettings;

  NativeTree get tree => _tree;
  int get generation => _generation;
  bool get started => _started;
  dc.Side get playerColor => _playerColor;
  bool get thinking => _thinking;
  bool get maiaFailed => _maiaFailed;
  String get statusCode => _status.name;
  bool get finished => result != null;
  String? get result {
    final value = _tree.headers['Result'];
    return value == '*' ? null : value;
  }

  String? get forcedResult => _naturalEnding ? null : result;
  bool get naturalGameOver => _naturalEnding;
  int get ply => _tree.playedPath.size;
  dc.Position get position => _tree.root.nodeAt(_tree.playedPath).position;
  bool get isPlayerTurn => position.turn == _playerColor;
  bool get drawClaimAvailable => _started && !finished && canClaimDraw(position, positions);

  Iterable<nt.Branch> get playedMoves => _tree.playedMoves;
  Iterable<String> get sanMoves => playedMoves.map((node) => node.sanMove.san);
  Iterable<dc.Position> get positions => _tree.playedNodes.map((node) => node.position);
  Iterable<String> get positionFens => positions.map((p) => p.fen);
  Iterable<String> get uciMoves sync* {
    yield* _tree.uciMoves;
  }

  dc.Position positionAt(int ply) => _tree.root.nodeAt(_tree.playedPath.truncate(ply)).position;

  ClockSnapshot? clockAt(int ply) {
    final reading = _tree.root.nodeAt(_tree.playedPath.truncate(ply)).localClockCheckpoint?.reading;
    return reading == null ? null : ClockSnapshot(reading.whiteMillis, reading.blackMillis);
  }

  /// The existing wire format is derived only at the repository boundary.
  List<Object?> get savedClockHistory => [
    for (final node in _tree.root.nodesOn(_tree.playedPath))
      if (node.localClockCheckpoint?.reading case final reading?)
        [reading.whiteMillis, reading.blackMillis]
      else
        null,
  ];

  void _restoreClockCheckpoints(Object? saved) {
    final entries = saved is List ? saved : const [];
    var ply = 0;
    for (final node in _tree.root.nodesOn(_tree.playedPath)) {
      final entry = ply < entries.length ? entries[ply] : null;
      node.localClockCheckpoint = (
        reading:
            entry is List &&
                entry.length == 2 &&
                entry[0] is int &&
                entry[1] is int &&
                entry[0] >= 0 &&
                entry[1] >= 0
            ? (whiteMillis: entry[0] as int, blackMillis: entry[1] as int)
            : null,
      );
      ply++;
    }
  }

  void _recordClock() {
    final reading = clock.committedSnapshot;
    _tree.root.nodeAt(_tree.playedPath).localClockCheckpoint = (
      reading: (whiteMillis: reading.whiteMillis, blackMillis: reading.blackMillis),
    );
  }

  void startNewGame({
    required dc.Position initialPosition,
    required Map<String, String> headers,
    required dc.Side playerSide,
    required int whiteMillis,
    required int blackMillis,
    required int incrementMillis,
    required bool timed,
  }) {
    loadGame(
      tree: NativeTree(nt.Root(position: initialPosition), Map.of(headers), [], UciPath.empty),
      clockHistory: [
        [max(0, whiteMillis), max(0, blackMillis)],
      ],
      playerSide: playerSide,
      whiteMillis: whiteMillis,
      blackMillis: blackMillis,
      incrementMillis: incrementMillis,
      timed: timed,
      paused: true,
      activated: false,
      savedStatus: _PlayMessage.gameInProgress.name,
    );
  }

  void loadGame({
    required NativeTree tree,
    required Object? clockHistory,
    required dc.Side playerSide,
    required int whiteMillis,
    required int blackMillis,
    required int incrementMillis,
    required bool timed,
    required bool paused,
    required bool activated,
    required Object? savedStatus,
    String? recordedResult,
    Object? forcedResult,
    bool maiaFailed = false,
  }) {
    final incoming = tree.root.nodeAt(tree.playedPath).position;
    final natural = recordedResult == null
        ? naturalGameResult(
            incoming,
            positions: tree.root.nodesOn(tree.playedPath).map((node) => node.position),
          )
        : null;
    final ending = recordedResult ?? natural ?? (forcedResult as String?);
    clearPremoves();
    _invalidate();
    _tree = tree;
    _restoreClockCheckpoints(clockHistory);
    _playerColor = playerSide;
    _started = true;
    _maiaFailed = maiaFailed;
    _naturalEnding = false;
    _tree.headers['Result'] = '*';
    clock.setupClock(
      whiteMillis: whiteMillis,
      blackMillis: blackMillis,
      incrementMillis: incrementMillis,
      enabled: timed,
      turn: position.turn,
      paused: paused || maiaFailed || ending != null,
      activated: activated,
    );
    if (ending != null) _setEnding(ending, natural: natural != null);
    // Saves from 2.2 and earlier have no status code: show the result, or a neutral status.
    _status = natural != null
        ? _resultText
        : _PlayMessage.restore(savedStatus) ??
              (ending != null ? _resultText : _PlayMessage.gameRestored);
    _changed();
  }

  /// Truncate only the played endpoint. Native children retain editable notes.
  void takeback(int plies) {
    if (!_started || finished || plies <= 0 || plies > ply) return;
    final target = max(0, ply - plies);
    final targetPath = _tree.playedPath.truncate(target);
    if (clock.activeClock != null &&
        !clock.switchSide(
          newSideToMove: _tree.root.nodeAt(targetPath).position.turn,
          addIncrement: false,
        )) {
      return;
    }
    clearPremoves();
    _invalidate();
    final branches = playedMoves.toList();
    for (final branch in branches.skip(target)) {
      branch.localClockCheckpoint = null;
      branch.comments = PgnClockExporter.withoutClockTags(branch.comments);
      branch.startingComments = PgnClockExporter.withoutClockTags(branch.startingComments);
    }
    _tree.playedPath = targetPath;
    _naturalEnding = false;
    _maiaFailed = false;
    _tree.headers['Result'] = '*';
    _tree.headers.remove('Termination');
    _status = _PlayMessage.moveTakenBack;
    _changed();
  }

  Future<String?> _playEngineMove() async {
    final evaluator = maiaEvaluator;

    if (_disposed || !_started || finished || isPlayerTurn || clock.paused || _thinking) {
      return null;
    }
    final generation = _generation;
    CapturedDecision? capture;
    var treeLimit = false;
    final thinkingTimer = _clockFactory()..start();
    _thinking = true;
    _maiaFailed = false;
    _changed();
    try {
      final modelPositions = List<String>.unmodifiable([...historyPrefix, ...positionFens]);
      final tokens = MaiaEncoding.historicalTokens(modelPositions, useMoveHistory: useMoveHistory);
      capture = SamplingCapture.instance.begin(
        gameId: samplingGameId,
        game: SamplingCapture.instance.enabled ? samplingGameSummary() : null,
        generation: generation,
        ply: ply,
        fen: position.fen,
        positions: modelPositions,
        prefix: historyPrefix,
        history: useMoveHistory,
        elo: elo,
        tokens: tokens,
        backend: evaluator == null ? 'onnx-android' : 'injected-evaluator',
      );
      final response = evaluator != null
          ? await evaluator(modelPositions, elo)
          : await MaiaInferenceQueue.predict(
              {'tokens': tokens, 'selfElo': elo, 'opponentElo': elo},
              replaceableScope: inferenceScope,
              capture: capture,
            );
      if (evaluator != null) capture?.output(response);
      if (_disposed || generation != _generation || finished) return null;
      if (response == null || response.length != 4352 || response.any((v) => !v.isFinite)) {
        capture?.finish('invalid-output');
        throw StateError('Maia returned an invalid policy vector.');
      }
      final logits = response.toList(growable: false);
      final legalMoves = standardLegalMoves(position);
      final effectiveSampling = sampling.forFen(position.fen);
      final move = MaiaEncoding.sampleLegalMove(
        position,
        legalMoves,
        logits,
        temperature: effectiveSampling.temperature,
        topP: effectiveSampling.topP,
        onSample: capture == null
            ? null
            : (trace) => capture!.sampling({
                ...trace,
                'configuredTemperature': sampling.temperature,
                'configuredTopP': sampling.topP,
                'maxOpeningVariety': sampling.maxOpeningVariety,
                'openingVarietyApplied': effectiveSampling.opening,
                'fullMoveNumber': effectiveSampling.moveNumber,
              }),
      );
      if (humanTiming) {
        final target = sampleHumanMoveTime(
          _timingRandom,
          baseSeconds: maiaTimingSeconds,
          incrementSeconds: clock.incrementMillis ~/ 1000,
        );
        final remaining = target - thinkingTimer.elapsed;
        if (remaining > Duration.zero) {
          await (drill?.responseDelay ?? Future<void>.delayed)(remaining);
        }
      }
      if (_disposed || generation != _generation || finished) return null;
      final maiaUci = standardUci(position, move);
      if (!_tree.canAddMoveAt(_tree.playedPath, move, toMainline: true)) {
        treeLimit = true;
        throw const FormatException('Game tree node limit reached.');
      }
      if (!_applyMove(move)) {
        capture?.finish('clock-expired');
        return null;
      }

      capture?.finish('committed', committedFen: position.fen, move: maiaUci);
      return maiaUci;
    } catch (error, stackTrace) {
      capture?.finish(
        treeLimit
            ? 'tree-limit'
            : error is TimeoutException
            ? 'timeout'
            : 'error',
        error: treeLimit ? 'tree-limit' : error.runtimeType.toString(),
      );
      if (_disposed || generation != _generation) return null;
      unawaited(
        AppDiagnostics.record(treeLimit ? 'maia-game-tree-limit' : 'maia-game', error, stackTrace),
      );
      pause();
      if (finished) return null;
      _maiaFailed = true;
      _status = _PlayMessage.maiaErrorPleaseRetry;
      _changed();
      if (presentation != null) unawaited(saveGame());
      return null;
    } finally {
      capture?.finish('cancelled-or-stale');
    }
  }

  Future<void> restoreGameRecord(Map<String, dynamic> saved, {bool paused = false}) async {
    final parsedTree = readSessionTree(saved, saved['pgn'] as String?);
    final restored = parsedTree.root.nodeAt(parsedTree.playedPath).position;
    final headers = parsedTree.headers;
    final storedResult = headers['Result'];
    const finalResults = ['1-0', '0-1', '1/2-1/2'];
    final explicitlyUnfinished = const ['active', 'incomplete'].contains(saved['recentState']);
    final recordedResult = !explicitlyUnfinished && finalResults.contains(storedResult)
        ? storedResult
        : null;
    final whiteMillis = saved['whiteMillis'] as int? ?? 0;
    final blackMillis = saved['blackMillis'] as int? ?? 0;
    final storedPreset = TimePreset.values.byName(
      saved['timePreset'] as String? ?? TimePreset.unlimited.name,
    );
    // Chessnut games never run a clock. Repair older or interrupted records
    // so stale timed metadata cannot
    // turn a physical-board game into a timeout loss.
    final savedBoard = saved['electronicBoard'];
    final isBoardSave =
        savedBoard == 'chessnut-go' ||
        (savedBoard == 'squareOff' &&
            BoardChannelPolicy.supports(maiaBuildChannel, BoardKind.squareOff));
    final preset = isBoardSave ? TimePreset.unlimited : storedPreset;
    final wasUsingChessnut = _useChessnutGo;
    cancelDrawClaim();
    presentation?.resetGameView();
    _generation++;
    inferenceScope.invalidate();
    clock.stop();
    _stopChessnutLedRefresh();
    _updateBoardUi(() {
      final captureId = saved['samplingGameId'];
      samplingGameId = captureId is String && RegExp(r'^\d+-\d+$').hasMatch(captureId)
          ? captureId
          : SamplingCapture.newId();
      final startedAt = saved['samplingStartedAt'];
      samplingStartedAt = startedAt is String ? DateTime.tryParse(startedAt)?.toUtc() : null;
      useMoveHistory = saved['maiaUseMoveHistory'] == true;
      sampling = MaiaPlaySettings.restore(
        saved['maiaSampling'],
        fallbackTemperature: temperature,
        fallbackTopP: topP,
      );
      historyPrefix = restoreMaiaHistoryPrefix(
        saved['historyPrefix'],
        parsedTree.root.position.fen,
      );
      _playerColor = saved['playerIsWhite'] as bool? ?? true ? dc.Side.white : dc.Side.black;
      elo = saved['elo'] as int? ?? 1500;
      timePreset = preset;
      customMinutes = saved['customMinutes'] as int? ?? 10;
      customIncrement = saved['customIncrement'] as int? ?? 0;
      lastDrawOfferFen = saved['lastDrawOfferFen'] as String?;
      drawOfferEvaluating = false;
      loadGame(
        tree: parsedTree,
        clockHistory: saved['clockHistory'],
        playerSide: _playerColor,
        whiteMillis: whiteMillis,
        blackMillis: blackMillis,
        incrementMillis: incrementSeconds * 1000,
        timed: clockEnabled,
        paused:
            paused ||
            !_focused ||
            saved['maiaFailed'] == true ||
            saved['chessnutResetPending'] == true,
        activated: drill?.clockActivated ?? false,
        savedStatus: saved['statusCode'],
        recordedResult: recordedResult,
        forcedResult: saved['forcedResult'],
        maiaFailed: saved['maiaFailed'] == true,
      );
      _boardFlipped = saved['flipped'] as bool? ?? false;
      importedPgn = saved['importedPgn'] == true;
      _savedDrillId = saved['drillAttemptId'] as String?;
      _importFingerprint = importedPgn
          ? saved['importFingerprint'] as String? ??
                SessionRepository._pgnFingerprint(
                  saved['pgn'] as String? ?? parsedTree.exportPlayed(),
                )
          : null;
      savedAsIncomplete =
          !finished &&
          (saved['recentState'] == 'incomplete' ||
              (saved['recentState'] == null &&
                  saved['forcedResult'] == null &&
                  !restored.isGameOver));
      // Unfinished games need board input. A terminal motor promotion also
      // retains its physical checkpoint until explicit phone continuation.
      final unfinishedMotorPromotion =
          savedBoard == 'squareOff' &&
          saved['pendingPhysicalMaiaMove'] is String &&
          RegExp(r'^[a-h][27][a-h][18][qrbn]$')
              .hasMatch(saved['pendingPhysicalMaiaMove'] as String);
      _chessnutGameActive = isBoardSave && (!finished || unfinishedMotorPromotion);
      _boardKind = savedBoard == 'squareOff' ? BoardKind.squareOff : BoardKind.chessnut;
      _selectedBoardId = saved['electronicBoardId'] is String
          ? saved['electronicBoardId'] as String
          : null;
      _resetBoardProtocol();
      _useChessnutGo = _chessnutGameActive;
      if (_chessnutGameActive) {
        timePreset = TimePreset.unlimited;
      }
      _pendingPhysicalMaiaMove = _chessnutGameActive
          ? saved['pendingPhysicalMaiaMove'] as String?
          : null;
      _chessnutTakebackRestoreActive =
          _chessnutGameActive && saved['chessnutTakebackRestore'] == true;
      _chessnutResetPending = _chessnutGameActive && saved['chessnutResetPending'] == true;
      if (_chessnutResetPending) clock.pause();
      _queuedChessnutPosition = null;
      _physicalMoveInProgress = false;
      _lastChessnutIllegalPosition = null;
      if (_chessnutGameActive) {
        _status = _PlayMessage.reconnectChessnut;
      }
      _started = true;
    });
    if (_chessnutGameActive) {
      _ensureChessnutListening();
      if (_genericBoards) {
        _chessnutState = ElectronicBoardConnectionState.disconnected;
        _chessnutPosition = null;
        unawaited(_disconnectChessnut());
      }
    }
    if (wasUsingChessnut && !_useChessnutGo) {
      unawaited(_disconnectChessnut());
    }
    presentation?.syncBoard(animate: false, resetPremove: true);
    if (drawClaimAvailable && !_chessnutGameActive) {
      presentation?.promptRestoredClaim();
    }
    if (!clock.paused && !finished && !isPlayerTurn && !_chessnutGameActive) {
      unawaited(playMaiaMove());
    }
    if (finished && (!_chessnutGameActive || _pendingPhysicalMaiaMove == null)) {
      final restoredGeneration = _generation;
      if (storedResult != (naturalGameOver ? result : null) && !_reviewOpen) {
        await saveGame();
      }
      if (_disposed || !_started || _clearingGameSession || restoredGeneration != _generation) {
        return;
      }
      presentation?.conclusion(playFeedback: false);
    }
  }

  Map<String, Object?> snapshot({String? recentState}) => {
    'schema': 2,
    'type': 'game',
    'recentState':
        recentState ??
        (finished
            ? 'completed'
            : savedAsIncomplete
            ? 'incomplete'
            : 'active'),
    'drillAttemptId': ?_savedDrillId,
    if (importedPgn) ...{
      'importedPgn': true,
      'importFingerprint': _importFingerprint,
      'importedWhite': tree.headers['White'],
      'importedBlack': tree.headers['Black'],
    },
    // The tree is the one saved copy; export builds the PGN from it (#461).
    'tree': _exportTree().toJson(),
    'playerIsWhite': playerIsWhite,
    'elo': elo,
    'samplingGameId': samplingGameId,
    'samplingStartedAt': samplingStartedAt?.toUtc().toIso8601String(),
    'maiaUseMoveHistory': useMoveHistory,
    'maiaSampling': sampling.toJson(),
    'historyPrefix': historyPrefix,
    'timePreset': timePreset.name,
    'customMinutes': customMinutes,
    'customIncrement': customIncrement,
    'whiteMillis': clock.liveMillis(dc.Side.white),
    'blackMillis': clock.liveMillis(dc.Side.black),
    'clockHistory': savedClockHistory,
    // Snapshot time is independent of the original played date and clock pair.
    'savedAt': DateTime.now().toUtc().toIso8601String(),
    'forcedResult': forcedResult,
    if (lastDrawOfferFen != null) 'lastDrawOfferFen': lastDrawOfferFen,
    'statusCode': _status.name,
    'clockPaused': clock.paused,
    'maiaFailed': _maiaFailed,
    'flipped': _boardFlipped,
    if (_chessnutGameActive)
      'electronicBoard': _boardKind == BoardKind.chessnut ? 'chessnut-go' : _boardKind.name,
    if (_chessnutGameActive && _selectedBoardId != null) 'electronicBoardId': _selectedBoardId,
    if (_pendingPhysicalMaiaMove != null) 'pendingPhysicalMaiaMove': _pendingPhysicalMaiaMove,
    if (_chessnutTakebackRestoreActive) 'chessnutTakebackRestore': true,
    if (_chessnutResetPending) 'chessnutResetPending': true,
  };

  Future<bool> saveGame({
    bool allowDuringStart = false,
    bool throwOnFailure = false,
    bool userAction = false,
  }) async {
    if (!_started || _reviewOpen || _clearingGameSession || (_startingGame && !allowDuringStart)) {
      return true;
    }
    final generation = _generation;
    final recoveringStorage = _storageFailed;
    try {
      updateSamplingGame();
      if (drill != null) {
        await persistDrillGame();
        return !_storageFailed;
      }
      await ActiveSessionStore.save(snapshot());
      _saveFailureNotified = false;
      if (recoveringStorage && !_disposed && generation == _generation && !_storageBlocked) {
        _storageFailed = false;
        _changed();
      }
      return true;
    } catch (error, stack) {
      reportSaveFailure(error, stack, userAction: userAction);
      if (throwOnFailure) rethrow;
      return false;
    }
  }

  void reportSaveFailure(Object error, StackTrace stack, {bool userAction = false}) {
    unawaited(AppDiagnostics.record('game-save', error, stack));
    if (_disposed || (_saveFailureNotified && !userAction)) return;
    _saveFailureNotified = true;
    presentation?.showMessage(_PlayMessage.gameSaveFailed);
  }

  Map<String, dynamic> drillGameRecord() => {
    ...snapshot(),
    'pgn': tree.exportPlayed(),
    'positions': positionFens.toList(),
    'uciMoves': uciMoves.toList(),
    'result': result,
    'termination': tree.headers['Termination'],
  };

  Future<void> persistDrillGame() async {
    final owner = drillAttemptId;
    if (!_started || owner == null || owner != drill!.attemptId) return;
    drill!.clockActivated = clock.activated;
    final saved = await drill!.persistGame(drillGameRecord(), owner);
    if (_disposed || owner != drill!.attemptId) return;
    if (saved) {
      if (_storageFailed && drill!.problem == null) {
        _storageFailed = false;
        _changed();
      }
    } else {
      handleStorageFailure(
        const FileSystemException('Drill checkpoint unavailable'),
        StackTrace.current,
      );
    }
  }

  void handleStorageFailure(Object error, StackTrace stackTrace) {
    unawaited(AppDiagnostics.record('game-storage', error, stackTrace));
    if (_disposed) return;
    _storageBlocked =
        _storageBlocked ||
        error is UnsupportedSessionFormatException ||
        (error is SavedTreeConversionException && !error.recovered);
    _storageFailed = true;
    storageConversionFailed = error is SavedTreeConversionException;
    storageRecovered =
        (error is SavedTreeConversionException && error.recovered) ||
        (error is UnsupportedCastlingSetupException && error.recovered);
    if (storageRecovered) {
      _storageFailed = false;
      presentation?.showMessage(_PlayMessage.savedPositionRecoveryLimited);
    } else if (error is UnsupportedCastlingSetupException) {
      presentation?.showMessage(_PlayMessage.invalidPosition);
    }
    _changed();
  }

  void updateSamplingGame() {
    final capture = SamplingCapture.instance;
    if (capture.enabled || capture.hasStorage) {
      capture.updateGame(samplingGameId, samplingGameSummary());
    }
  }

  Map<String, Object?> samplingGameSummary() {
    final seconds = drill?.config?.seconds ?? baseMinutes * 60;
    final minutes = seconds % 60 == 0 ? seconds ~/ 60 : seconds / 60;
    return {
      'playerIsWhite': playerIsWhite,
      'elo': elo,
      'result': result ?? '*',
      'opening': OpeningNames.identifyPositions(positionFens.toList()),
      'timeControl': clockEnabled ? '$minutes+$incrementSeconds' : '-',
      if (drill != null) 'maiaInitialSeconds': drill!.maiaInitialMillis ~/ 1000,
      'startedAt': samplingStartedAt?.toUtc().toIso8601String(),
    };
  }

  NativeTree annotatedTree() {
    PgnClockExporter.annotate(
      _tree,
      baseSeconds: !clockEnabled ? null : drill?.config?.seconds ?? baseMinutes * 60,
      incrementSeconds: incrementSeconds,
    );
    return _tree;
  }

  NativeTree _exportTree() {
    if (drill != null) {
      _setDrillPgnHeaders();
    } else if (!importedPgn) {
      _setOpeningPgnHeaders();
    }
    return annotatedTree();
  }

  /// ECO and Opening tags, as in Lichess's PGN export, for games from the
  /// standard start. Recent shows the Opening tag under the game's title.
  void _setOpeningPgnHeaders() {
    final opening = _tree.root.position.fen == dc.kInitialFEN
        ? OpeningNames.identifyOpening(positionFens.take(OpeningNames.maxPlies + 1))
        : null;
    if (opening == null) {
      _tree.headers
        ..remove('ECO')
        ..remove('Opening');
      return;
    }
    _tree.headers
      ..['ECO'] = opening.eco
      ..['Opening'] = opening.name;
  }

  String exportPgn() => _exportTree().exportPlayed();

  void _setDrillPgnHeaders() {
    final cfg = drill!.config!;
    final maia = drill!.maiaInitialMillis ~/ 1000;
    final white = playerIsWhite ? cfg.seconds : maia;
    final black = playerIsWhite ? maia : cfg.seconds;
    tree.headers.addAll({
      'TimeControl': !clockEnabled
          ? '-'
          : white == black
          ? '$white+${cfg.increment}'
          : '?',
      'WhiteTimeControl': !clockEnabled ? '-' : '$white+${cfg.increment}',
      'BlackTimeControl': !clockEnabled ? '-' : '$black+${cfg.increment}',
      'XMobileMaiaDrill': cfg.kind.name,
      'XMobileMaiaDrillVariant': cfg.variant,
      'XMobileMaiaDrillMaiaTimeSeconds': '$maia',
    });
  }

  void _showSetup() {
    _started = false;
    _thinking = false;
    drawOfferEvaluating = false;
    lastDrawOfferFen = null;
    _chessnutGameActive = false;
    _pendingPhysicalMaiaMove = null;
    _chessnutTakebackRestoreActive = false;
    _chessnutResetPending = false;
    _lastChessnutIllegalPosition = null;
    timePreset = _useChessnutGo ? TimePreset.unlimited : preferredTimePreset;
    customMinutes = preferredCustomMinutes;
    customIncrement = preferredCustomIncrement;
    _status = _PlayMessage.chooseSettings;
  }

  void clearGame() {
    clearPremoves();
    _invalidate();
    clock.stop();
    _tree = NativeTree(nt.Root(position: dc.Chess.initial), {'Result': '*'}, [], UciPath.empty);
    _started = false;
    _naturalEnding = false;
    _status = _PlayMessage.chooseSettings;
    _changed();
  }

  /// Game Review keeps the played path; only annotations and alternatives edit.
  void acceptAnnotations(NativeTree edited) {
    final source = _tree;
    _tree = edited.copy();
    _tree.root.promoteAt(_tree.playedPath, toMainline: true);
    _tree.headers
      ..clear()
      ..addAll(source.headers);
    final before = source.root.nodesOn(source.playedPath).iterator;
    for (final node in _tree.root.nodesOn(_tree.playedPath)) {
      if (!before.moveNext()) break;
      node.localClockCheckpoint = before.current.localClockCheckpoint;
    }
  }

  void _invalidate() {
    _generation++;
    inferenceScope.invalidate();
    _thinking = false;
  }

  void _changed() {
    if (!drawClaimAvailable) _claimPromptSuppressed = false;
    if (!_disposed) notifyListeners();
  }

  void _setEnding(String result, {bool natural = false, String? termination}) {
    cancelDrawClaim();
    // Every ending closes a pending draw offer, so the game menu never stays
    // disabled (for example a flag in the instant Maia accepts a draw).
    drawOfferEvaluating = false;
    clearPremoves();
    _chessnutTakebackRestoreActive = false;
    _naturalEnding = natural;
    _tree.headers['Result'] = result;
    termination ??= natural && result == '1/2-1/2'
        ? position.isStalemate
              ? 'Stalemate'
              : position.isInsufficientMaterial
              ? 'Insufficient material'
              : position.halfmoves >= 150
              ? '75-move rule'
              : 'Fivefold repetition'
        : null;
    if (termination != null) _tree.headers['Termination'] = termination;
    clock.stop();
    _thinking = false;
  }

  _PlayMessage get _resultText {
    if (_naturalEnding) {
      if (position.isCheckmate) {
        return isPlayerTurn ? _PlayMessage.checkmateMaiaWins : _PlayMessage.checkmateYouWin;
      }
      return _naturalDrawText;
    }
    if (result == '1/2-1/2') {
      return _tree.headers['Termination'] == 'Time forfeit'
          ? _PlayMessage.timeoutInsufficientMaterial
          : _tree.headers['Termination'] == 'Draw by agreement'
          ? _PlayMessage.drawByAgreement
          : _naturalDrawText;
    }
    if (result != null) {
      final playerWon = (result == '1-0') == (_playerColor == dc.Side.white);
      return playerWon ? _PlayMessage.youWin : _PlayMessage.maiaWins;
    }
    return _PlayMessage.gameEnded;
  }

  _PlayMessage get _naturalDrawText => switch (_tree.headers['Termination']) {
    'Stalemate' => _PlayMessage.stalemate,
    'Insufficient material' => _PlayMessage.insufficientMaterial,
    '50-move rule' => _PlayMessage.fiftyMoveRule,
    'Threefold repetition' => _PlayMessage.threefoldRepetition,
    '75-move rule' => _PlayMessage.seventyFiveMoveRule,
    'Fivefold repetition' => _PlayMessage.fivefoldRepetition,
    _ => _PlayMessage.drawResult,
  };

  _PlayMessage? _finishNaturalGame() {
    final result = naturalGameResult(position, positions: positions);
    if (result == null) return null;
    _setEnding(result, natural: true);
    return _resultText;
  }

  bool makeMove(dc.Move move, {bool penalizedPremove = false}) {
    if (!_started || _thinking || finished || clock.paused) return false;
    return _applyMove(move, penalizedPremove: penalizedPremove);
  }

  /// Clock handoff must succeed before the native tree gains a played move.
  bool _applyMove(dc.Move move, {bool penalizedPremove = false}) {
    if (finished ||
        !position.isLegal(move) ||
        !_tree.canAddMoveAt(_tree.playedPath, move, toMainline: true)) {
      return false;
    }
    if (!clock.switchSide(
      newSideToMove: position.turn.opposite,
      addIncrement: clock.activated,
      premoveChargeMillis: penalizedPremove ? 100 : null,
    )) {
      return false;
    }
    final (path, _) = _tree.addMoveAt(_tree.playedPath, move, toMainline: true);
    _tree.playedPath = path!;
    _tree.root.promoteAt(path, toMainline: true);
    _recordClock();
    _status = _finishNaturalGame() ?? _PlayMessage.gameInProgress;
    _changed();
    return true;
  }

  // D59: only the existing physical-move confirmation paths call this.
  Future<bool> _finishConfirmedBoardRepetition() async =>
      _chessnutGameActive &&
      repetitionCount(position, positions) >= 3 &&
      await claimDraw(repetition: true);

  Future<bool> claimDraw({bool repetition = false}) async {
    if (!drawClaimAvailable || _physicalMoveInProgress || _pendingPhysicalMaiaMove != null) {
      return false;
    }
    clock.checkFlag();
    if (finished) return false;
    clearPremoves();
    clock.pause();
    _invalidate();
    _setEnding(
      '1/2-1/2',
      termination: !repetition && position.halfmoves >= 100
          ? '50-move rule'
          : 'Threefold repetition',
    );
    _status = _naturalDrawText;
    _changed();
    presentation?.syncBoard();
    if (presentation != null) await saveGame();
    if (!_disposed) presentation?.conclusion();
    return true;
  }

  bool resign() {
    if (!_started || finished) return false;
    clock.checkFlag();
    if (finished) return false;
    clock.pause();
    _invalidate();
    _setEnding(_playerColor == dc.Side.white ? '0-1' : '1-0', termination: 'Player resigned');
    _status = _PlayMessage.youResigned;
    _chessnutResetPending = false;
    _changed();
    _notifyGameEnding();
    return true;
  }

  bool agreeDraw() {
    if (!_started || finished) return false;
    clock.checkFlag();
    if (finished) return false;
    clock.pause();
    _invalidate();
    _setEnding('1/2-1/2', termination: 'Draw by agreement');
    _status = _PlayMessage.drawByAgreement;
    drawOfferEvaluating = false;
    _changed();
    _notifyGameEnding();
    return true;
  }

  void _onFlag(dc.Side side) {
    if (!_started || finished) return;
    _invalidate();
    final result = timeoutGameResult(position);
    _setEnding(result, termination: 'Time forfeit');
    _status = result == '1/2-1/2'
        ? _PlayMessage.timeoutInsufficientMaterial
        : side == dc.Side.white
        ? _PlayMessage.whiteOutOfTime
        : _PlayMessage.blackOutOfTime;
    _changed();
    _notifyGameEnding();
  }

  void _notifyGameEnding() {
    _stopChessnutLedRefresh();
    if (_chessnutGameActive) unawaited(_setChessnutLeds(const []));
    presentation?.syncBoard(animate: false, resetPremove: true);
    if (presentation != null) {
      unawaited(saveGame());
      presentation!.conclusion();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _started = false;
    _claimRequest = null;
    _resetExpiryTimer?.cancel();
    _boardReset.disarm();
    _stopChessnutLedRefresh();
    unawaited(_chessnutSubscription?.cancel());
    _boardLease.onSuspended = null;
    unawaited(
      _boardLease.release(disconnect: _hasStartingBoardLease, restorePrevious: returnToPrevious),
    );
    presentation = null;
    _invalidate();
    clock.dispose();
    super.dispose();
  }
}
