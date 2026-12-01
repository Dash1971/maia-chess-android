part of '../main.dart';

T _readValidatedPreference<T>(
  SharedPreferences preferences,
  String key, {
  required T fallback,
  required T? Function(Object value) decode,
}) {
  Object? stored;
  try {
    stored = preferences.get(key);
  } catch (error, stackTrace) {
    unawaited(
      _removeInvalidPreference(
        preferences,
        key,
        readError: error,
        readStackTrace: stackTrace,
      ),
    );
    return fallback;
  }
  if (stored == null) return fallback;

  final decoded = decode(stored);
  if (decoded != null) return decoded;
  unawaited(_removeInvalidPreference(preferences, key));
  return fallback;
}

Future<void> _removeInvalidPreference(
  SharedPreferences preferences,
  String key, {
  Object? readError,
  StackTrace? readStackTrace,
}) async {
  if (readError != null) {
    await AppDiagnostics.record(
      'preference-read:$key',
      readError,
      readStackTrace ?? StackTrace.current,
    );
  }
  try {
    await preferences.remove(key);
  } catch (error, stackTrace) {
    await AppDiagnostics.record('preference-remove:$key', error, stackTrace);
  }
  await AppDiagnostics.recordEvent('invalid-preference-reset:$key');
}

/// A continuation may retain at most seven real positions before its start.
/// Invalid optional context is dropped without making an otherwise valid save
/// unreadable. Validate legal adjacency so unrelated/future boards cannot leak
/// into inference through malformed session metadata.
List<String> restoreMaiaHistoryPrefix(Object? value, String initialFen) {
  if (value is! List ||
      value.isEmpty ||
      value.length > 7 ||
      value.any((fen) => fen is! String)) {
    return const [];
  }
  try {
    final prefix = value.cast<String>();
    final chain = [...prefix, initialFen];
    for (final fen in chain) {
      AnalysisSession.validateFen(fen);
    }
    for (var index = 0; index < chain.length - 1; index++) {
      final game = chess.Chess.fromFEN(chain[index]);
      final legal = game.moves({'asObjects': true}).cast<chess.Move>();
      var connected = false;
      for (final move in legal) {
        final candidate = chess.Chess.fromFEN(chain[index]);
        candidate.move(move);
        if (PgnVariationExporter._samePosition(
          candidate.fen,
          chain[index + 1],
        )) {
          connected = true;
          break;
        }
      }
      if (!connected) return const [];
    }
    return List.unmodifiable(prefix);
  } catch (_) {
    return const [];
  }
}

class GamePage extends StatefulWidget {
  const GamePage({
    this.startingFen,
    this.startingBoardLease,
    this.startingUseMoveHistory,
    this.startingPositionHistory,
    this.startingSide,
    this.startingElo,
    this.startingTimePreset,
    this.startingCustomMinutes,
    this.startingCustomIncrement,
    this.maiaEvaluator,
    this.drawEvaluator,
    this.electronicBoardTransport,
    this.clockFactory,
    this.boardResetElapsed,
    this.humanTimingRandom,
    this.gameFeedbackPlayer,
    this.gameFeedbackService,
    super.key,
  });

  final GameFeedbackService? gameFeedbackService;
  final Stopwatch Function()? clockFactory;
  // Test seam: use the same clock as simulated widget timers. Production uses
  // BoardResetConfirmation's monotonic stopwatch.
  final Duration Function()? boardResetElapsed;
  // Independent of move sampling; injectable for deterministic timing tests.
  final Random? humanTimingRandom;
  final String? startingFen;
  final BoardConnectionLease? startingBoardLease;
  final bool? startingUseMoveHistory;
  final List<String>? startingPositionHistory;
  final PlayerSide? startingSide;
  final int? startingElo;
  final TimePreset? startingTimePreset;
  final int? startingCustomMinutes;
  final int? startingCustomIncrement;
  final Future<Float32List> Function(List<String> positions, int elo)?
  maiaEvaluator;
  final Future<StockfishReview> Function(String fen)? drawEvaluator;
  final ElectronicBoardTransport? electronicBoardTransport;
  final Future<void> Function(
    GameFeedbackEvent event,
    bool soundsEnabled,
    bool hapticsEnabled,
  )?
  gameFeedbackPlayer;

  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage>
    with WidgetsBindingObserver, RouteAware {
  chess.Chess _game = chess.Chess();
  final List<String> _positionHistory = [];
  final List<String> _uciMoves = [];
  List<String> _liveSanMoves = const [];
  final List<RecordedVariation> _takebackVariations = [];
  PlayerSide _sideChoice = PlayerSide.white;
  chess.Color _playerColor = chess.Color.WHITE;
  int _elo = defaultMaiaPlayElo;
  int _analysisElo = defaultMaiaAnalysisElo;
  bool _secondMaiaEnabled = false;
  int _secondMaiaElo = defaultSecondMaiaElo;
  GameAnalysisQuality _gameAnalysisQuality = GameAnalysisQuality.fast;
  late final cg.ChessboardController _gameBoardController;
  _PlayMessage _status = _PlayMessage.chooseSettings;
  bool _started = false;
  bool _engineThinking = false;
  String? _forcedResult;
  bool _humanTiming = defaultHumanMoveTiming;
  bool _useMoveHistory = false;
  bool _gameUseMoveHistory = false;
  List<String> _gameHistoryPrefix = const [];
  bool _reviewUseMoveHistory = false;
  List<String> _reviewHistoryPrefix = const [];
  bool _premovesEnabled = true;
  bool _premovePenalty = false;
  bool _multiplePremoves = false;
  final PremoveSequence _premoves = PremoveSequence();
  bool _changingPremove = false;
  bool _premoveUpdateScheduled = false;
  bool get _showPremovePlan =>
      _multiplePremoves &&
      _premovesEnabled &&
      !_premoves.isEmpty &&
      !_chessnutGameActive &&
      !_gameFinished &&
      _isViewingLivePosition &&
      !_isPlayerTurn;

  bool _maxOpeningVariety = defaultMaxOpeningVariety;
  MaiaPlaySettings _gameSampling = const MaiaPlaySettings();
  double _temperature = defaultMaiaTemperature;
  double _topP = defaultMaiaTopP;
  TimePreset _timePreset = TimePreset.unlimited;
  TimePreset _preferredTimePreset = TimePreset.unlimited;
  int _customMinutes = 10;
  int _customIncrement = 0;
  int _preferredCustomMinutes = 10;
  int _preferredCustomIncrement = 0;
  int _whiteMillis = 0;
  int _blackMillis = 0;
  Stopwatch? _turnStartedAt;
  bool _clockPaused = false;
  bool _naturalGameOver = false;
  bool _maiaFailed = false;
  final MaiaInferenceScope _gameInferenceScope = MaiaInferenceScope();
  Timer? _clockTimer;
  late final ValueNotifier<ClockSnapshot> _clockDisplay;
  final List<ClockSnapshot?> _clockHistory = [];
  final List<Map<String, dynamic>> _mainlineAnnotations = [];
  List<String>? _pgnComments;
  bool _includePgnAnalysis = true;
  int _gameGeneration = 0;
  bool _reviewOpen = false;
  List<RecordedVariation>? _reviewVariationSnapshot;
  bool _settingsOpen = false;
  // Only retain the browsing position until this game returns Home.
  PageStorageBucket? _recentGamesPosition;
  bool _leavingGame = false;
  bool _clearingGameSession = false;
  final _adaptiveBoardKey = GlobalKey();
  bool _playEloChangedSinceLoad = false;
  bool _screenWakeLockEnabled = false;
  bool _boardFlipped = false;
  bool _resultDialogShown = false;
  bool _gameSoundsEnabled = false;
  bool _gameHapticsEnabled = true;
  Timer? _gameEndFeedbackTimer;
  int _feedbackEpoch = 0;
  bool _feedbackForeground = true;
  bool _feedbackRouteVisible = true;
  bool _drawOfferEvaluating = false;
  Object? _drawOfferRequest;
  String? _lastDrawOfferFen;
  bool _savedAsIncomplete = false;
  bool _importedPgn = false;
  int? _viewedPly;
  final ScrollController _liveMovesController = ScrollController();
  final Map<int, GlobalKey> _liveMoveKeys = {};
  late final Random _timingRandom = widget.humanTimingRandom ?? Random();
  late final ElectronicBoardTransport _chessnut;
  late final ChessnutLedController _chessnutLeds;
  StreamSubscription<ElectronicBoardEvent>? _chessnutSubscription;
  ElectronicBoardConnectionState _chessnutState =
      ElectronicBoardConnectionState.disconnected;
  _PlayMessage _chessnutMessage = _PlayMessage.chessnutIsDisconnected;
  void _updateBoardUi(VoidCallback action) => setState(action);
  BoardKind _boardKind = BoardKind.chessnut;
  String? _selectedBoardId;
  String? _boardConnectionSession;
  final Set<String> _retiredBoardSessions = {};
  final SquareOffDecoder _squareOffDecoder = SquareOffDecoder();
  String? _deferredSquareOffMove;
  BuildContext? _boardDialogContext;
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

  bool get _playerIsWhite => _playerColor == chess.Color.WHITE;
  bool get _isPlayerTurn => _game.turn == _playerColor;
  bool get _gameFinished => _naturalGameOver || _forcedResult != null;
  int get _displayPly => _viewedPly ?? max(0, _positionHistory.length - 1);
  bool get _isViewingLivePosition =>
      _viewedPly == null || _displayPly == _positionHistory.length - 1;
  bool get _clockEnabled => _timePreset != TimePreset.unlimited;
  bool get _chessnutReady =>
      _chessnutState == ElectronicBoardConnectionState.ready;
  bool get _chessnutStartPositionReady {
    final observed = _chessnutPosition;
    if (!_chessnutReady || observed == null) return false;
    if (_genericBoards &&
        _boardKind != BoardKind.chessnut &&
        !_boardSetupConfirmed) {
      return false;
    }
    return ChessnutProtocol.positionsMatch(
      observed,
      ChessnutProtocol.pieceMapFromFen(chess.Chess.DEFAULT_POSITION),
    );
  }

  dc.Side get _boardOrientation {
    final playerSide = _playerIsWhite ? dc.Side.white : dc.Side.black;
    if (!_boardFlipped) return playerSide;
    return playerSide == dc.Side.white ? dc.Side.black : dc.Side.white;
  }

  chess.Color get _bottomBoardColor => _boardOrientation == dc.Side.white
      ? chess.Color.WHITE
      : chess.Color.BLACK;
  chess.Color get _topBoardColor => _bottomBoardColor == chess.Color.WHITE
      ? chess.Color.BLACK
      : chess.Color.WHITE;
  bool get _canTakeBack {
    if (_gameFinished || _drawOfferEvaluating || _uciMoves.isEmpty) {
      return false;
    }
    if (_chessnutGameActive) {
      return _chessnutReady &&
          !_physicalMoveInProgress &&
          !_chessnutTakebackRestoreActive;
    }
    return !_isPlayerTurn || _uciMoves.length >= 2;
  }

  bool get _canOfferDraw =>
      _started &&
      !_gameFinished &&
      !_engineThinking &&
      !_drawOfferEvaluating &&
      _isPlayerTurn &&
      _isViewingLivePosition &&
      (!_chessnutGameActive ||
          (_chessnutReady &&
              !_physicalMoveInProgress &&
              !_chessnutTakebackRestoreActive &&
              _pendingPhysicalMaiaMove == null)) &&
      isMaiaDrawOfferEndgame(_game.fen) &&
      _lastDrawOfferFen != _game.fen;

  int get _baseMinutes =>
      _timePreset == TimePreset.custom ? _customMinutes : _timePreset.minutes;
  int get _incrementSeconds => _timePreset == TimePreset.custom
      ? _customIncrement
      : _timePreset.increment;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _clockDisplay = ValueNotifier(const ClockSnapshot(0, 0));
    _boardLease =
        widget.startingBoardLease ??
        BoardConnectionSession.forTransport(
          widget.electronicBoardTransport ?? ChessnutPlatformTransport.instance,
        ).lease();
    _chessnut = _boardLease;
    _boardLease.onSuspended = _suspendBoardOwnership;
    _useChessnutGo = widget.startingBoardLease != null;
    _chessnutLeds = ChessnutLedController(_chessnut);
    _gameBoardController = cg.ChessboardController(game: _gameBoardData());
    _gameBoardController.premoveNotifier.addListener(_onPremoveChanged);
    if (widget.startingSide != null) _sideChoice = widget.startingSide!;
    if (widget.startingElo != null) {
      _elo = normalizeMaiaRating(widget.startingElo!);
    }
    if (widget.startingFen == null) {
      maiaEngineChannel.setMethodCallHandler((call) async {
        if (call.method == 'pgnReceived') {
          _incomingPgnCheckRequested = true;
          await _checkIncomingPgn();
        }
      });
    }
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    if (_storageBlocked || !mounted) return;
    setState(() => _storageFailed = false);
    await _loadEnginePreferences();
    if (!mounted) return;
    if (widget.startingFen != null) {
      if (widget.startingBoardLease != null) _ensureChessnutListening();
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _startGame(waitForBoardSetup: widget.startingBoardLease != null),
      );
    } else {
      await _restoreActiveSession();
      if (!mounted || _storageFailed) return;
      setState(() => _initialized = true);
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => unawaited(_checkIncomingPgn()),
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute<dynamic>) maiaRouteObserver.subscribe(this, route);
  }

  @override
  void didPushNext() {
    _cancelBoardInteractions();
    _feedbackRouteVisible = false;
    _cancelGameFeedback();
  }

  @override
  void didPopNext() {
    _feedbackRouteVisible = true;
    if (_resumeStartedGameWhenVisible && _gameCanRun) _resumeGame();
    _resumeBoardInput();
    if (_chessnutResetPending && _chessnutPosition != null) {
      _queueChessnutPosition(_chessnutPosition!);
    }
  }

  bool get _gameCanRun =>
      (WidgetsBinding.instance.lifecycleState == null ||
          WidgetsBinding.instance.lifecycleState ==
              AppLifecycleState.resumed) &&
      ModalRoute.of(context)?.isCurrent != false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    DevDiagnostics.record('app.lifecycle', {'state': state.name});
    _traceGrandKingdom('lifecycle-${state.name}');
    _feedbackForeground = state == AppLifecycleState.resumed;
    if (state == AppLifecycleState.paused) {
      unawaited(
        ActiveSessionStore.finishAutomaticRestore().catchError(
          (Object error, StackTrace stack) =>
              AppDiagnostics.record('session-restore-background', error, stack),
        ),
      );
    }
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      _cancelBoardInteractions();
      _gameEndFeedbackTimer?.cancel();
      _pauseGame();
      if (!_reviewOpen) unawaited(_saveGameState());
    }
    if (state == AppLifecycleState.resumed) {
      _resumeGame();
      _resumeBoardInput();
      final position = _chessnutPosition;
      if (_chessnutGameActive && position != null) {
        _queueChessnutPosition(position);
      }
    }
    _updateScreenWakeLock(state);
  }

  void _showSessionRecovery() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n(context).sessionRecovery)));
    });
  }

  Future<void> _restoreActiveSession([Map<String, dynamic>? selected]) async {
    if (_startingGame) return;
    Map<String, dynamic>? loaded;
    try {
      loaded = selected ?? await ActiveSessionStore.load();
    } catch (error, stackTrace) {
      _handleStorageFailure(error, stackTrace);
      return;
    }
    final saved = loaded;
    if (!mounted || saved == null) return;
    if (selected == null) {
      try {
        if (!await ActiveSessionStore.beginAutomaticRestore()) {
          _showSessionRecovery();
          return;
        }
      } catch (error, stack) {
        _handleStorageFailure(error, stack);
        return;
      }
      if (!mounted) return;
    }
    if (saved['type'] == 'analysis') {
      try {
        if (saved['currentFen'] != null) {
          AnalysisSession.validateFen(saved['currentFen'] as String);
        }
        final session = AnalysisSession.fromJson(
          Map<String, dynamic>.from(saved['session'] as Map),
        );
        final variations = (saved['variations'] as List? ?? const [])
            .map(
              (item) => RecordedVariation.fromJson(
                Map<String, dynamic>.from(item as Map),
              ),
            )
            .toList(growable: false);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => AnalysisBoardPage(
                electronicBoardTransport: _boardLease.rawTransport,
                initialSession: session,
                useMoveHistory: saved['maiaUseMoveHistory'] == true,
                historyPrefix: restoreMaiaHistoryPrefix(
                  saved['historyPrefix'],
                  session.positions.first,
                ),
                maiaElo: _decodeMaiaRating(saved['maiaElo']) ?? _analysisElo,
                secondMaiaElo: saved.containsKey('secondMaiaElo')
                    ? (saved['secondMaiaElo'] == null
                          ? null
                          : _decodeMaiaRating(saved['secondMaiaElo']) ??
                                _secondMaiaElo)
                    : (_secondMaiaEnabled ? _secondMaiaElo : null),
                gameAnalysisQuality: _gameAnalysisQuality,
                initialVariations: variations,
                initialTreeIsAuthoritative:
                    saved['treeIsAuthoritative'] == true,
                initialCurrentFen: saved['currentFen'] as String?,
                initialFlipped: saved['flipped'] as bool? ?? false,
              ),
            ),
          );
        });
      } catch (error, stackTrace) {
        await AppDiagnostics.record(
          'analysis-session-restore',
          error,
          stackTrace,
        );
        await ActiveSessionStore.blockAutomaticRestore();
        _showSessionRecovery();
      }
      return;
    }
    if (saved['type'] == 'review') {
      try {
        if (saved['currentFen'] != null) {
          AnalysisSession.validateFen(saved['currentFen'] as String);
        }
        _reviewUseMoveHistory = saved['maiaUseMoveHistory'] == true;
        final session = AnalysisSession.fromJson(
          Map<String, dynamic>.from(saved['session'] as Map),
        );
        _reviewHistoryPrefix = restoreMaiaHistoryPrefix(
          saved['historyPrefix'],
          session.positions.first,
        );
        final variations = (saved['variations'] as List? ?? const [])
            .map(
              (item) => RecordedVariation.fromJson(
                Map<String, dynamic>.from(item as Map),
              ),
            )
            .toList(growable: false);
        if (saved['activeGame'] case final Map game) {
          _reviewOpen = true;
          if (!await _restoreGame(
            Map<String, dynamic>.from(game),
            paused: true,
          )) {
            _reviewOpen = false;
            return;
          }
        }
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _reviewOpen = true;
          Navigator.of(context)
              .push(
                MaterialPageRoute<void>(
                  builder: (_) => ReviewPage(
                    positions: session.positions,
                    useMoveHistory: _reviewUseMoveHistory,
                    historyPrefix: _reviewHistoryPrefix,
                    uciMoves: session.uciMoves,
                    sanMoves: session.sanMoves,
                    playerIsWhite: saved['playerIsWhite'] as bool? ?? true,
                    pgn: session.pgn,
                    initialVariations: variations,
                    initialTreeIsAuthoritative:
                        saved['treeIsAuthoritative'] == true,
                    maiaElo:
                        _decodeMaiaRating(saved['maiaElo']) ?? _analysisElo,
                    secondMaiaElo: saved.containsKey('secondMaiaElo')
                        ? (saved['secondMaiaElo'] == null
                              ? null
                              : _decodeMaiaRating(saved['secondMaiaElo']) ??
                                    _secondMaiaElo)
                        : (_secondMaiaEnabled ? _secondMaiaElo : null),
                    gameAnalysisQuality: _gameAnalysisQuality,
                    initialCurrentFen: saved['currentFen'] as String?,
                    initialFlipped: saved['flipped'] as bool? ?? false,
                    onSessionChanged: (fen, flipped, updated, pgn) =>
                        _handleReviewSessionChanged(
                          session,
                          saved['playerIsWhite'] as bool? ?? true,
                          fen,
                          flipped,
                          updated,
                          pgn,
                        ),
                    onHome: _started ? _goHome : ActiveSessionStore.clear,
                    returnToGame: _started && !_gameFinished,
                  ),
                ),
              )
              .whenComplete(() {
                _reviewOpen = false;
                _resumeGame();
                unawaited(_saveGameState());
              });
        });
      } catch (error, stackTrace) {
        await AppDiagnostics.record(
          'review-session-restore',
          error,
          stackTrace,
        );
        await ActiveSessionStore.blockAutomaticRestore();
        _showSessionRecovery();
      }
      return;
    }
    if (saved['type'] == 'game') await _restoreGame(saved);
  }

  Future<bool> _restoreGame(
    Map<String, dynamic> saved, {
    bool paused = false,
  }) async {
    try {
      final savedPgn = saved['pgn'] as String;
      final restoredSession = AnalysisSession.fromPgn(savedPgn);
      final restored = chess.Chess.fromFEN(restoredSession.positions.first);
      for (final san in restoredSession.sanMoves) {
        restored.move(san);
      }
      final parsedPgn = dc.PgnGame.parsePgn(
        savedPgn,
        initHeaders: dc.PgnGame.emptyHeaders,
      );
      final headers = parsedPgn.headers;
      final parsedTree = saved['variations'] is List
          ? const <RecordedVariation>[]
          : PgnVariationExporter.parseTree(savedPgn);
      restored.set_header([
        for (final entry in headers.entries) ...[entry.key, entry.value],
      ]);
      final storedResult = restored.header['Result']?.toString();
      final repairedNaturalResult = naturalGameResult(restored);
      if (repairedNaturalResult != null) {
        restored.set_header(['Result', repairedNaturalResult]);
      }
      final restoredForcedResult = repairedNaturalResult == null
          ? saved['forcedResult'] as String? ??
                (const ['1-0', '0-1', '1/2-1/2'].contains(storedResult)
                    ? storedResult
                    : null)
          : null;
      final savedAt = DateTime.tryParse(saved['savedAt'] as String? ?? '');
      var whiteMillis = saved['whiteMillis'] as int? ?? 0;
      var blackMillis = saved['blackMillis'] as int? ?? 0;
      final storedPreset = TimePreset.values.byName(
        saved['timePreset'] as String? ?? TimePreset.unlimited.name,
      );
      // Chessnut games never run a clock. Repair older or interrupted records
      // before applying wall-clock correction so stale timed metadata cannot
      // turn a physical-board game into a timeout loss.
      final savedBoard = saved['electronicBoard'];
      final isBoardSave =
          savedBoard == 'chessnut-go' ||
          (savedBoard == 'squareOff' &&
              BoardChannelPolicy.supports(appFlavor, BoardKind.squareOff));
      // Removed Dev adapters still restore their saved game on the phone,
      // without reviving a physical connection or a stale board clock.
      final wasPhysicalBoardSave = isBoardSave || savedBoard == 'pegasus';
      final preset = wasPhysicalBoardSave ? TimePreset.unlimited : storedPreset;
      if (savedAt != null &&
          preset != TimePreset.unlimited &&
          saved['clockPaused'] != true &&
          restoredForcedResult == null &&
          !restored.game_over) {
        // Wall-clock corrections must never add time to a saved clock.
        final elapsed = max(
          0,
          DateTime.now().difference(savedAt).inMilliseconds,
        );
        if (restored.turn == chess.Color.WHITE) {
          whiteMillis = max(0, whiteMillis - elapsed);
        } else {
          blackMillis = max(0, blackMillis - elapsed);
        }
      }
      final wasUsingChessnut = _useChessnutGo;
      _gameGeneration++;
      _gameInferenceScope.invalidate();
      _clockTimer?.cancel();
      _stopChessnutLedRefresh();
      setState(() {
        _game = restored;
        final captureId = saved['samplingGameId'];
        _samplingGameId =
            captureId is String && RegExp(r'^\d+-\d+$').hasMatch(captureId)
            ? captureId
            : SamplingCapture.newId();
        final startedAt = saved['samplingStartedAt'];
        _samplingStartedAt = startedAt is String
            ? DateTime.tryParse(startedAt)?.toUtc()
            : null;
        _gameUseMoveHistory = saved['maiaUseMoveHistory'] == true;
        _gameSampling = MaiaPlaySettings.restore(
          saved['maiaSampling'],
          fallbackTemperature: _temperature,
          fallbackTopP: _topP,
        );
        _gameHistoryPrefix = restoreMaiaHistoryPrefix(
          saved['historyPrefix'],
          restoredSession.positions.first,
        );
        _engineThinking = false;
        _resultDialogShown = false;
        _naturalGameOver = restored.game_over;
        _clockPaused = paused;
        _maiaFailed = saved['maiaFailed'] == true;
        if (_maiaFailed) _clockPaused = true;
        _positionHistory
          ..clear()
          ..addAll(restoredSession.positions);
        _uciMoves
          ..clear()
          ..addAll(restoredSession.uciMoves);
        _mainlineAnnotations
          ..clear()
          ..addAll(
            parsedPgn.moves.mainline().map(
              (move) => {
                if (move.comments != null) 'comments': move.comments,
                if (move.startingComments != null)
                  'startingComments': move.startingComments,
                if (move.nags != null) 'nags': move.nags,
              },
            ),
          );
        _pgnComments = parsedPgn.comments;
        _takebackVariations
          ..clear()
          ..addAll(
            (saved['variations'] as List? ??
                    PgnVariationExporter.annotationsForMainline(
                      restoredSession.sanMoves,
                      parsedTree,
                    ).map((line) => line.toJson()).toList())
                .map(
                  (item) => RecordedVariation.fromJson(
                    Map<String, dynamic>.from(item as Map),
                  ),
                ),
          );
        _playerColor = saved['playerIsWhite'] as bool? ?? true
            ? chess.Color.WHITE
            : chess.Color.BLACK;
        _elo = saved['elo'] as int? ?? 1500;
        _timePreset = preset;
        _customMinutes = saved['customMinutes'] as int? ?? 10;
        _customIncrement = saved['customIncrement'] as int? ?? 0;
        _whiteMillis = whiteMillis;
        _blackMillis = blackMillis;
        _turnStartedAt =
            _clockEnabled &&
                !_naturalGameOver &&
                restoredForcedResult == null &&
                !_clockPaused
            ? ((widget.clockFactory?.call() ?? Stopwatch())..start())
            : null;
        _clockHistory
          ..clear()
          ..addAll(
            restoreClockHistory(saved['clockHistory'], _positionHistory.length),
          );
        // A terminal board is authoritative. Forced results end play before a
        // later move, so a saved forced result alongside checkmate/stalemate is
        // stale or corrupt and must not override the position.
        _forcedResult = restoredForcedResult;
        _lastDrawOfferFen = saved['lastDrawOfferFen'] as String?;
        _drawOfferEvaluating = false;
        _status = repairedNaturalResult != null
            ? _resultText()
            : _PlayMessage.restore(saved['statusCode'] ?? saved['status']);
        _boardFlipped = saved['flipped'] as bool? ?? false;
        _importedPgn = saved['importedPgn'] == true;
        _savedAsIncomplete =
            !_gameFinished &&
            (saved['recentState'] == 'incomplete' ||
                (saved['recentState'] == null &&
                    saved['forcedResult'] == null &&
                    !restored.game_over));
        _viewedPly = null;
        // Unfinished games need board input. A terminal motor promotion also
        // retains its physical checkpoint until explicit phone continuation.
        final unfinishedMotorPromotion =
            savedBoard == 'squareOff' &&
            saved['pendingPhysicalMaiaMove'] is String &&
            RegExp(r'^[a-h][27][a-h][18][qrbn]$')
                .hasMatch(saved['pendingPhysicalMaiaMove'] as String);
        _chessnutGameActive =
            isBoardSave && (!_gameFinished || unfinishedMotorPromotion);
        _boardKind = savedBoard == 'squareOff'
            ? BoardKind.squareOff
            : BoardKind.chessnut;
        _selectedBoardId = saved['electronicBoardId'] is String
            ? saved['electronicBoardId'] as String
            : null;
        _resetBoardProtocol();
        _useChessnutGo = _chessnutGameActive;
        if (_chessnutGameActive) _timePreset = TimePreset.unlimited;
        _pendingPhysicalMaiaMove = _chessnutGameActive
            ? saved['pendingPhysicalMaiaMove'] as String?
            : null;
        _chessnutTakebackRestoreActive =
            _chessnutGameActive && saved['chessnutTakebackRestore'] == true;
        _chessnutResetPending =
            _chessnutGameActive && saved['chessnutResetPending'] == true;
        if (_chessnutResetPending) _clockPaused = true;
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
      if (wasUsingChessnut && !_useChessnutGo) unawaited(_disconnectChessnut());
      _syncGameBoard(animate: false, resetPremove: true);
      if (_clockEnabled && !_gameFinished) {
        _clockTimer = Timer.periodic(
          const Duration(milliseconds: 200),
          (_) => _tickClock(),
        );
      }
      if (!_clockPaused &&
          !_gameFinished &&
          !_isPlayerTurn &&
          !_chessnutGameActive) {
        unawaited(_playMaiaMove());
      }
      if (_gameFinished &&
          (!_chessnutGameActive || _pendingPhysicalMaiaMove == null)) {
        if (storedResult != repairedNaturalResult && !_reviewOpen) {
          await _saveGameState();
        }
        _scheduleGameConclusion(playFeedback: false);
      }
      return true;
    } catch (error, stackTrace) {
      await AppDiagnostics.record('game-session-restore', error, stackTrace);
      await ActiveSessionStore.blockAutomaticRestore();
      _showSessionRecovery();
      return false;
    }
  }

  void _pauseGame() {
    _cancelGameFeedback();
    if (!_started || _clockPaused || _gameFinished) return;
    _whiteMillis = _liveMillis(chess.Color.WHITE);
    _blackMillis = _liveMillis(chess.Color.BLACK);
    _turnStartedAt?.stop();
    _clockPaused = true;
    _gameGeneration++;
    _gameInferenceScope.invalidate();
    _engineThinking = false;
    _clearPremoves();
    _gameBoardController.updatePosition(_gameBoardData(), animate: false);
    _publishClock();
  }

  void _resumeGame() {
    if (!mounted ||
        !_started ||
        _startingGame ||
        _chessnutResetPending ||
        _storageBlocked ||
        (WidgetsBinding.instance.lifecycleState != null &&
            WidgetsBinding.instance.lifecycleState !=
                AppLifecycleState.resumed) ||
        (_resumeStartedGameWhenVisible &&
            ModalRoute.of(context)?.isCurrent == false) ||
        _reviewOpen ||
        _gameFinished ||
        _maiaFailed ||
        !_clockPaused) {
      return;
    }
    final resumedNewGame = _resumeStartedGameWhenVisible;
    _resumeStartedGameWhenVisible = false;
    _clockPaused = false;
    _turnStartedAt = _clockEnabled
        ? ((widget.clockFactory?.call() ?? Stopwatch())..start())
        : null;
    _tickClock();
    if (resumedNewGame) {
      unawaited(
        _saveGameState().catchError((Object error, StackTrace stackTrace) {
          _handleStorageFailure(error, stackTrace);
        }),
      );
    }
    if (!_isPlayerTurn && !_gameFinished) unawaited(_playMaiaMove());
    if (_chessnutGameActive &&
        (_pendingPhysicalMaiaMove != null || _chessnutTakebackRestoreActive)) {
      _startChessnutLedRefresh(immediate: true);
    }
    setState(() {});
  }

  Future<void> _saveGameState({bool allowDuringStart = false}) async {
    if (!_started ||
        _reviewOpen ||
        _clearingGameSession ||
        (_startingGame && !allowDuringStart)) {
      return;
    }
    _updateSamplingGame();
    await ActiveSessionStore.save(_gameSnapshot());
  }

  Map<String, Object?> _gameSnapshot({String? recentState}) => {
    'type': 'game',
    'recentState':
        recentState ??
        (_gameFinished
            ? 'completed'
            : _savedAsIncomplete
            ? 'incomplete'
            : 'active'),
    'pgn': _exportPgn(),
    if (_importedPgn) ...{
      'importedPgn': true,
      'importedWhite': _game.header['White'],
      'importedBlack': _game.header['Black'],
    },
    'positions': List<String>.of(_positionHistory),
    'uciMoves': List<String>.of(_uciMoves),
    'variations': _takebackVariations.map((item) => item.toJson()).toList(),
    'playerIsWhite': _playerIsWhite,
    'elo': _elo,
    'samplingGameId': _samplingGameId,
    'samplingStartedAt': _samplingStartedAt?.toUtc().toIso8601String(),
    'maiaUseMoveHistory': _gameUseMoveHistory,
    'maiaSampling': _gameSampling.toJson(),
    'historyPrefix': _gameHistoryPrefix,
    'timePreset': _timePreset.name,
    'customMinutes': _customMinutes,
    'customIncrement': _customIncrement,
    'whiteMillis': _liveMillis(chess.Color.WHITE),
    'blackMillis': _liveMillis(chess.Color.BLACK),
    'clockHistory': _clockHistory
        .map(
          (item) => item == null ? null : [item.whiteMillis, item.blackMillis],
        )
        .toList(),
    // UTC keeps elapsed-clock recovery stable if Android's timezone changes
    // while the process is stopped. Legacy local timestamps still parse.
    'savedAt': DateTime.now().toUtc().toIso8601String(),
    'forcedResult': _forcedResult,
    if (_lastDrawOfferFen != null) 'lastDrawOfferFen': _lastDrawOfferFen,
    'status': _status.legacy,
    'statusCode': _status.name,
    'clockPaused': _clockPaused,
    'maiaFailed': _maiaFailed,
    'flipped': _boardFlipped,
    if (_chessnutGameActive)
      'electronicBoard': _boardKind == BoardKind.chessnut
          ? 'chessnut-go'
          : _boardKind.name,
    if (_chessnutGameActive && _selectedBoardId != null)
      'electronicBoardId': _selectedBoardId,
    if (_pendingPhysicalMaiaMove != null)
      'pendingPhysicalMaiaMove': _pendingPhysicalMaiaMove,
    if (_chessnutTakebackRestoreActive) 'chessnutTakebackRestore': true,
    if (_chessnutResetPending) 'chessnutResetPending': true,
  };

  Future<void> _saveReviewState(
    AnalysisSession session,
    bool playerIsWhite,
    String currentFen,
    bool flipped,
    List<RecordedVariation> variations, [
    String? pgn,
  ]) => ActiveSessionStore.save({
    'type': 'review',
    'treeIsAuthoritative': true,
    if (_started) 'activeGame': _gameSnapshot(),
    'session': {...session.toJson(), 'pgn': pgn ?? session.pgn},
    'variations': variations.map((item) => item.toJson()).toList(),
    'currentFen': currentFen,
    'flipped': flipped,
    'playerIsWhite': playerIsWhite,
    'maiaElo': _analysisElo,
    'maiaUseMoveHistory': _reviewUseMoveHistory,
    'historyPrefix': _reviewHistoryPrefix,
    if (_secondMaiaEnabled) 'secondMaiaElo': _secondMaiaElo,
  });

  Future<void> _handleReviewSessionChanged(
    AnalysisSession session,
    bool playerIsWhite,
    String currentFen,
    bool flipped,
    List<RecordedVariation> variations, [
    String? pgn,
  ]) {
    if (pgn != null) {
      _pgnComments = dc.PgnGame.parsePgn(
        pgn,
        initHeaders: dc.PgnGame.emptyHeaders,
      ).comments;
    }
    final previous = _reviewVariationSnapshot;
    var variationsChanged =
        previous == null || previous.length != variations.length;
    if (!variationsChanged) {
      for (var index = 0; index < variations.length; index++) {
        if (!identical(previous[index], variations[index])) {
          variationsChanged = true;
          break;
        }
      }
    }
    if (variationsChanged) {
      final annotations = PgnVariationExporter.annotationsForMainline(
        session.sanMoves,
        variations,
      );
      final mainline = variations
          .where(
            (line) =>
                line.basePly == 0 &&
                listEquals(line.sanMoves, session.sanMoves),
          )
          .firstOrNull;
      if (mainline != null) {
        _mainlineAnnotations
          ..clear()
          ..addAll(mainline.annotations);
      }
      _takebackVariations
        ..clear()
        ..addAll(annotations);
      _reviewVariationSnapshot = List.unmodifiable(variations);
    }
    return _saveReviewState(
      session,
      playerIsWhite,
      currentFen,
      flipped,
      variations,
      pgn,
    );
  }

  Future<void> _loadEnginePreferences() async {
    final preferences = await SharedPreferences.getInstance();
    await SamplingCapture.instance.initialize();
    if (!mounted) return;
    final savedPlayElo = _readMaiaRatingPreference(
      preferences,
      maiaPlayEloPreferenceKey,
      fallback: defaultMaiaPlayElo,
    );
    final savedSide = _readValidatedPreference<PlayerSide>(
      preferences,
      maiaPlaySidePreferenceKey,
      fallback: PlayerSide.white,
      decode: (value) => value is String
          ? PlayerSide.values.where((side) => side.name == value).firstOrNull
          : null,
    );
    final savedTimePreset = _readValidatedPreference<TimePreset>(
      preferences,
      maiaTimePresetPreferenceKey,
      fallback: TimePreset.unlimited,
      decode: (value) => value is String
          ? TimePreset.values
                .where((preset) => preset.name == value)
                .firstOrNull
          : null,
    );
    final savedCustomMinutes = _readValidatedPreference<int>(
      preferences,
      maiaCustomMinutesPreferenceKey,
      fallback: 10,
      decode: (value) =>
          value is int && value >= 1 && value <= 60 ? value : null,
    );
    final savedCustomIncrement = _readValidatedPreference<int>(
      preferences,
      maiaCustomIncrementPreferenceKey,
      fallback: 0,
      decode: (value) =>
          value is int && value >= 0 && value <= 30 ? value : null,
    );
    final useMoveHistory = _readValidatedPreference<bool>(
      preferences,
      'maiaUseMoveHistoryV1',
      fallback: false,
      decode: (value) => value is bool ? value : null,
    );
    final maxOpeningVariety = _readValidatedPreference<bool>(
      preferences,
      'maxOpeningVarietyV1',
      fallback: defaultMaxOpeningVariety,
      decode: (value) => value is bool ? value : null,
    );
    final humanTiming = _readValidatedPreference<bool>(
      preferences,
      'humanTiming',
      fallback: defaultHumanMoveTiming,
      decode: (value) => value is bool ? value : null,
    );
    final premovesEnabled = _readValidatedPreference<bool>(
      preferences,
      'premovesEnabled',
      fallback: true,
      decode: (value) => value is bool ? value : null,
    );
    final premovePenalty = _readValidatedPreference<bool>(
      preferences,
      'premovePenalty',
      fallback: false,
      decode: (value) => value is bool ? value : null,
    );
    final multiplePremoves = _readValidatedPreference<bool>(
      preferences,
      'multiplePremoves',
      fallback: false,
      decode: (value) => value is bool ? value : null,
    );
    final temperature = _readValidatedPreference<double>(
      preferences,
      'temperatureV2',
      fallback: defaultMaiaTemperature,
      decode: (value) =>
          value is double && value.isFinite && value >= 0.0 && value <= 1.0
          ? value
          : null,
    );
    final topP = _readValidatedPreference<double>(
      preferences,
      'topPV2',
      fallback: defaultMaiaTopP,
      decode: (value) =>
          value is double && value.isFinite && value >= 0.0 && value <= 1.0
          ? value
          : null,
    );
    final analysisElo = _readMaiaRatingPreference(
      preferences,
      'analysisElo',
      fallback: defaultMaiaAnalysisElo,
    );
    final secondMaiaEnabled = _readValidatedPreference<bool>(
      preferences,
      secondMaiaEnabledPreferenceKey,
      fallback: false,
      decode: (value) => value is bool ? value : null,
    );
    final secondMaiaElo = _readMaiaRatingPreference(
      preferences,
      secondMaiaEloPreferenceKey,
      fallback: defaultSecondMaiaElo,
    );
    final gameAnalysisQuality = _readValidatedPreference<GameAnalysisQuality>(
      preferences,
      gameAnalysisQualityPreferenceKey,
      fallback: GameAnalysisQuality.fast,
      decode: (value) => value is String
          ? GameAnalysisQuality.values
                .where((quality) => quality.name == value)
                .firstOrNull
          : null,
    );
    final gameSoundsEnabled = _readValidatedPreference<bool>(
      preferences,
      gameSoundsPreferenceKey,
      fallback: false,
      decode: (value) => value is bool ? value : null,
    );
    final gameHapticsEnabled = _readValidatedPreference<bool>(
      preferences,
      gameHapticsPreferenceKey,
      fallback: true,
      decode: (value) => value is bool ? value : null,
    );
    final chessnutSoundsEnabled = _readValidatedPreference<bool>(
      preferences,
      'chessnutBoardSounds',
      fallback: true,
      decode: (value) => value is bool ? value : null,
    );
    if (!mounted) return;
    setState(() {
      if (widget.startingElo == null && !_playEloChangedSinceLoad) {
        _elo = savedPlayElo;
      }
      if (widget.startingSide == null) {
        _sideChoice = savedSide;
      }
      _preferredTimePreset = savedTimePreset;
      _preferredCustomMinutes = savedCustomMinutes;
      _preferredCustomIncrement = savedCustomIncrement;
      _timePreset = _useChessnutGo
          ? TimePreset.unlimited
          : (widget.startingTimePreset ?? _preferredTimePreset);
      _customMinutes = widget.startingCustomMinutes ?? _preferredCustomMinutes;
      _customIncrement =
          widget.startingCustomIncrement ?? _preferredCustomIncrement;
      _humanTiming = humanTiming;
      _useMoveHistory = useMoveHistory;
      _premovesEnabled = premovesEnabled;
      _premovePenalty = premovePenalty;
      _multiplePremoves = multiplePremoves;
      _temperature = temperature;
      _topP = topP;
      _maxOpeningVariety =
          maxOpeningVariety && (temperature != 1.0 || topP != 1.0);
      _analysisElo = analysisElo;
      _secondMaiaEnabled = secondMaiaEnabled;
      _secondMaiaElo = secondMaiaElo;
      _gameAnalysisQuality = gameAnalysisQuality;
      _gameSoundsEnabled = gameSoundsEnabled;
      _gameHapticsEnabled = gameHapticsEnabled;
      _chessnutSoundsEnabled = chessnutSoundsEnabled;
    });
  }

  void _changePlayElo(int elo, {required bool persist}) {
    final normalized = normalizeMaiaRating(elo);
    _playEloChangedSinceLoad = true;
    setState(() => _elo = normalized);
    if (persist) {
      unawaited(_persistPlayElo(normalized));
    }
  }

  Future<void> _persistPlayElo(int elo) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setInt(maiaPlayEloPreferenceKey, elo);
  }

  Future<void> _persistSideChoice(PlayerSide side) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(maiaPlaySidePreferenceKey, side.name);
  }

  Future<void> _persistTimeControl() async {
    final preferences = await SharedPreferences.getInstance();
    await Future.wait([
      preferences.setString(
        maiaTimePresetPreferenceKey,
        _preferredTimePreset.name,
      ),
      preferences.setInt(
        maiaCustomMinutesPreferenceKey,
        _preferredCustomMinutes,
      ),
      preferences.setInt(
        maiaCustomIncrementPreferenceKey,
        _preferredCustomIncrement,
      ),
    ]);
  }

  Future<void> _saveEnginePreferences() async {
    final preferences = await SharedPreferences.getInstance();
    await Future.wait([
      preferences.setBool('humanTiming', _humanTiming),
      preferences.setBool('premovesEnabled', _premovesEnabled),
      preferences.setBool('premovePenalty', _premovePenalty),
      preferences.setBool('multiplePremoves', _multiplePremoves),
      preferences.setBool('maiaUseMoveHistoryV1', _useMoveHistory),
      preferences.setDouble('temperatureV2', _temperature),
      preferences.setDouble('topPV2', _topP),
      preferences.setBool('maxOpeningVarietyV1', _maxOpeningVariety),
      preferences.setInt('analysisElo', _analysisElo),
      preferences.setBool(secondMaiaEnabledPreferenceKey, _secondMaiaEnabled),
      preferences.setInt(secondMaiaEloPreferenceKey, _secondMaiaElo),
      preferences.setString(
        gameAnalysisQualityPreferenceKey,
        _gameAnalysisQuality.name,
      ),
      preferences.setBool(gameSoundsPreferenceKey, _gameSoundsEnabled),
      preferences.setBool(gameHapticsPreferenceKey, _gameHapticsEnabled),
    ]);
  }

  bool _confirmingSettingsReset = false;

  Future<void> _confirmResetSettings() async {
    if (_confirmingSettingsReset ||
        _resettingSettings ||
        SamplingCapture.instance.busy) {
      return;
    }
    _confirmingSettingsReset = true;
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          var answered = false;
          void answer(bool value) {
            if (answered || ModalRoute.of(dialogContext)?.isCurrent != true) {
              return;
            }
            answered = true;
            Navigator.pop(dialogContext, value);
          }

          return ListenableBuilder(
            listenable: SamplingCapture.instance,
            builder: (context, _) => AlertDialog(
              title: Text(l10n(context).resetSettingsConfirmation),
              scrollable: true,
              content: Text(l10n(context).resetSettingsKeepData),
              actions: [
                TextButton(
                  onPressed: () => answer(false),
                  child: Text(l10n(context).cancel),
                ),
                TextButton(
                  key: const ValueKey('confirm-reset-settings'),
                  onPressed: SamplingCapture.instance.busy
                      ? null
                      : () => answer(true),
                  child: Text(l10n(context).resetSettingsAction),
                ),
              ],
            ),
          );
        },
      );
      if (!mounted || confirmed != true || !_settingsOpen || _started) return;
      await _resetSettingsDefaults();
    } finally {
      _confirmingSettingsReset = false;
    }
  }

  bool _resettingSettings = false;

  Future<void> _resetSettingsDefaults() async {
    if (_resettingSettings || SamplingCapture.instance.busy) return;
    final language = AppLanguageSettings.maybeOf(context);
    final appearance = AppAppearanceSettings.maybeOf(context);
    final board = BoardPreferencesScope.maybeOf(context);
    final maiaScore = MaiaScoreScope.maybeOf(context);
    _cancelGameFeedback();
    setState(() {
      _resettingSettings = true;
      _humanTiming = defaultHumanMoveTiming;
      _useMoveHistory = false;
      _premovesEnabled = true;
      _premovePenalty = false;
      _multiplePremoves = false;
      _temperature = defaultMaiaTemperature;
      _topP = defaultMaiaTopP;
      _maxOpeningVariety = defaultMaxOpeningVariety;
      _analysisElo = defaultMaiaAnalysisElo;
      _secondMaiaEnabled = false;
      _secondMaiaElo = defaultSecondMaiaElo;
      _gameAnalysisQuality = GameAnalysisQuality.fast;
      _gameSoundsEnabled = false;
      _gameHapticsEnabled = true;
      _chessnutSoundsEnabled = true;
    });
    try {
      // Reset explicit preferences only: never clear games, captures or sessions.
      await _saveEnginePreferences();
      final preferences = await SharedPreferences.getInstance();
      if (!await preferences.setBool('chessnutBoardSounds', true)) {
        throw StateError('Board sound preference write failed');
      }
      await SamplingCapture.instance.setEnabled(false);
      if (appearance != null) {
        await appearance.select(const AppAppearance());
        if (appearance.persistenceFailed) {
          throw StateError('Appearance preference reset failed');
        }
      } else {
        await AppAppearanceController._writePreference(
          const AppAppearance().encode(),
        );
      }
      if (board != null) {
        await board.select(const BoardPreferences());
        if (board.persistenceFailed) throw StateError("Board reset failed");
      } else {
        await BoardPreferencesController.writePreference(
          const BoardPreferences().encode(),
        );
      }
      if (maiaScore != null) {
        await maiaScore.select(false);
        if (maiaScore.persistenceFailed) {
          throw StateError('Maia score reset failed');
        }
      } else {
        await MaiaScoreController.writePreference(false);
      }
      if (!mounted) return;
      if (language != null) {
        // The language controller serializes writes and reports failures itself.
        language.onChanged(null);
      } else if (!await preferences.remove(appLanguagePreferenceKey)) {
        throw StateError('Language preference reset failed');
      }
    } catch (error, stack) {
      unawaited(AppDiagnostics.record('settings-reset', error, stack));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n(context).settingsResetError)),
        );
      }
    } finally {
      if (mounted) setState(() => _resettingSettings = false);
    }
  }

  Future<void> _setGameSoundsEnabled(bool enabled) async {
    _cancelGameFeedback();
    setState(() => _gameSoundsEnabled = enabled);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(gameSoundsPreferenceKey, enabled);
  }

  Future<void> _setGameHapticsEnabled(bool enabled) async {
    _cancelGameFeedback();
    setState(() => _gameHapticsEnabled = enabled);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(gameHapticsPreferenceKey, enabled);
  }

  void _cancelGameFeedback() {
    _feedbackEpoch++;
    _gameEndFeedbackTimer?.cancel();
    _gameEndFeedbackTimer = null;
  }

  bool get _canEmitGameFeedback =>
      mounted &&
      _started &&
      _feedbackForeground &&
      _feedbackRouteVisible &&
      !_reviewOpen &&
      _isViewingLivePosition;

  void _emitGameFeedback(GameFeedbackEvent event) {
    if (!_canEmitGameFeedback) return;
    if (!shouldEmitPhoneGameFeedback(
      chessnutActive: _chessnutGameActive,
      soundsEnabled: _gameSoundsEnabled,
      hapticsEnabled: _gameHapticsEnabled,
    )) {
      return;
    }
    final callback = widget.gameFeedbackPlayer;
    if (callback != null) {
      unawaited(callback(event, _gameSoundsEnabled, _gameHapticsEnabled));
      return;
    }
    final epoch = _feedbackEpoch;
    final generation = _gameGeneration;
    unawaited(
      (widget.gameFeedbackService ?? GameFeedbackService.instance).play(
        event,
        soundsEnabled: _gameSoundsEnabled,
        hapticsEnabled: _gameHapticsEnabled,
        isCurrent: () =>
            epoch == _feedbackEpoch &&
            generation == _gameGeneration &&
            _canEmitGameFeedback &&
            !_chessnutGameActive,
      ),
    );
  }

  void _emitAcceptedMoveFeedback(chess.Move move) {
    final capture = move.captured != null;
    final check = _game.in_check;
    _emitGameFeedback(
      acceptedMoveFeedbackEvent(capture: capture, check: check),
    );
  }

  Future<void> _setChessnutSoundsEnabled(bool enabled) async {
    setState(() => _chessnutSoundsEnabled = enabled);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool('chessnutBoardSounds', enabled);
  }

  Future<void> _showSamplingHelp() => showDialog<void>(
    context: context,
    builder: (context) => const SamplingHelpDialog(),
  );

  Future<void> _showOpeningVarietyHelp() => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: Text(l10n(context).maxOpeningVariety),
      content: Text(l10n(context).maxOpeningVarietyHelp),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n(context).close),
        ),
      ],
    ),
  );

  Future<void> _showMoveHistoryHelp() => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: Text(l10n(context).maiaHistorySetting),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n(context).maiaHistoryHelp),
          TextButton.icon(
            key: const ValueKey('history-research-link'),
            onPressed: () => maiaEngineChannel.invokeMethod<void>('openUrl', {
              'url':
                  'https://github.com/Dash1971/mobile-maia-research/blob/'
                  'main/studies/move-history-2026-10-09/REPORT.md',
            }),
            icon: const Icon(Icons.open_in_new),
            label: Text(l10n(context).maiaHistoryResearch),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n(context).close),
        ),
      ],
    ),
  );

  Future<void> _showAbout() async {
    String? version;
    try {
      version = (await PackageInfo.fromPlatform()).version;
    } catch (_) {
      version = null;
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AboutDialog(
        applicationName: 'Mobile Maia',
        applicationVersion: version ?? l10n(context).unknownVersion,
        children: [
          Text(l10n(context).aboutPoweredBy),
          const SizedBox(height: 8),
          Text(l10n(context).aboutOffline),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => maiaEngineChannel.invokeMethod<void>('openUrl', {
              'url': maiaProjectUrl,
            }),
            icon: const Icon(Icons.open_in_new),
            label: Text(l10n(context).maiaProjectSource),
          ),
          const SizedBox(height: 8),
          Text(l10n(context).aboutBoardCredits),
          TextButton.icon(
            onPressed: () => maiaEngineChannel.invokeMethod<void>('openUrl', {
              'url': lichessChessgroundUrl,
            }),
            icon: const Icon(Icons.open_in_new),
            label: const Text('Lichess Flutter Chessground'),
          ),
          TextButton.icon(
            onPressed: () => maiaEngineChannel.invokeMethod<void>('openUrl', {
              'url': lichessMultistockfishUrl,
            }),
            icon: const Icon(Icons.open_in_new),
            label: const Text('Lichess multistockfish'),
          ),
          const SizedBox(height: 8),
          Text(l10n(context).aboutReviewCredits),
          TextButton.icon(
            onPressed: () => maiaEngineChannel.invokeMethod<void>('openUrl', {
              'url': enCroissantProjectUrl,
            }),
            icon: const Icon(Icons.open_in_new),
            label: Text(l10n(context).enCroissantProjectSource),
          ),
          const SizedBox(height: 8),
          Text(l10n(context).aboutLicence),
          TextButton.icon(
            onPressed: () => showLicensePage(
              context: context,
              applicationName: 'Mobile Maia',
            ),
            icon: const Icon(Icons.description_outlined),
            label: Text(l10n(context).licence),
          ),
          TextButton.icon(
            onPressed: () => maiaEngineChannel.invokeMethod<void>('openUrl', {
              'url': mobileMaiaSourceUrl,
            }),
            icon: const Icon(Icons.code),
            label: Text(l10n(context).mobileMaiaSource),
          ),
          Text(l10n(context).aboutIndependent),
        ],
      ),
    );
  }

  bool _importing = false;
  bool _initialized = false;
  bool _startingGame = false;
  bool _resumeStartedGameWhenVisible = false;
  bool _storageBlocked = false;
  bool _storageFailed = false;

  void _handleStorageFailure(Object error, StackTrace stackTrace) {
    unawaited(AppDiagnostics.record('game-storage', error, stackTrace));
    if (!mounted) return;
    setState(() {
      _storageBlocked =
          _storageBlocked || error is UnsupportedSessionFormatException;
      _storageFailed = true;
    });
  }

  Widget _storageWarning() => Semantics(
    liveRegion: true,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _storageBlocked
                ? l10n(context).savedGameVersionUnsupported
                : l10n(context).gameStorageFailed,
          ),
          if (!_storageBlocked && !_initialized && !_startingGame)
            TextButton(
              onPressed: _initialize,
              child: Text(l10n(context).retry),
            ),
        ],
      ),
    ),
  );
  bool _incomingPgnCheckRequested = false;
  Future<void> _checkIncomingPgn() async {
    if (!_initialized || !mounted || _storageBlocked || _startingGame) return;
    if (_importing) {
      _incomingPgnCheckRequested = true;
      return;
    }
    _importing = true;
    _incomingPgnCheckRequested = false;
    var consumed = false;
    try {
      final text = await maiaEngineChannel.invokeMethod<String>(
        'getPendingPgn',
      );
      if (text != null && mounted) {
        consumed = true;
        final session = await PgnFiles.importText(context, text);
        if (mounted && session != null) await _openImportedSession(session);
      }
    } on MissingPluginException {
      /* No Android document bridge in host tests. */
    } on PlatformException catch (error, stackTrace) {
      unawaited(AppDiagnostics.record('pgn-import', error, stackTrace));
      consumed = error.code == 'pgn_read_failed';
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n(context).couldNotOpenPgn)));
      }
    } catch (error, stackTrace) {
      unawaited(AppDiagnostics.record('pgn-import', error, stackTrace));
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n(context).couldNotOpenPgn)));
      }
    } finally {
      _importing = false;
      if (mounted && (consumed || _incomingPgnCheckRequested)) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => unawaited(_checkIncomingPgn()),
        );
      }
    }
  }

  Future<void> _openImportedSession(AnalysisSession session) async {
    if (_storageBlocked || _startingGame) return;
    final wasRunning = _started && !_clockPaused && !_gameFinished;
    _pauseGame();
    try {
      await _saveGameState();
      await ActiveSessionStore.startNew();
    } catch (error, stackTrace) {
      _handleStorageFailure(error, stackTrace);
      if (wasRunning) _resumeGame();
      return;
    }
    if (!mounted) return;
    _reviewOpen = false;
    _clockTimer?.cancel();
    _recentGamesPosition = null;
    setState(() {
      _started = false;
      _settingsOpen = false;
      _engineThinking = false;
    });
    Navigator.of(context).popUntil((route) => route.isFirst);
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => AnalysisBoardPage(
            electronicBoardTransport: _boardLease.rawTransport,
            initialSession: session,
            useMoveHistory: _useMoveHistory,
            maiaElo: _analysisElo,
            secondMaiaElo: _secondMaiaEnabled ? _secondMaiaElo : null,
            gameAnalysisQuality: _gameAnalysisQuality,
            maiaPolicyEvaluator: widget.maiaEvaluator,
          ),
        ),
      ),
    );
  }

  Future<void> _showRecentGames({PageStorageBucket? position}) async {
    if (_startingGame) return;
    final bucket = position ?? PageStorageBucket();
    final selected = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) =>
            PageStorage(bucket: bucket, child: const RecentGamesPage()),
      ),
    );
    if (selected != null && mounted) {
      await _restoreActiveSession(selected);
      if (mounted && _started) _recentGamesPosition = bucket;
    }
  }

  Future<void> _openDrills() async {
    if (_startingGame) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const DrillsPage()),
    );
  }

  Future<void> _openAnalysisBoard({String? initialFen}) async {
    if (_storageBlocked || _startingGame) return;
    try {
      await ActiveSessionStore.startNew();
    } catch (error, stackTrace) {
      _handleStorageFailure(error, stackTrace);
      return;
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => AnalysisBoardPage(
          electronicBoardTransport: _boardLease.rawTransport,
          initialSession: initialFen == null
              ? AnalysisSession.start()
              : AnalysisSession.fromFen(initialFen),
          useMoveHistory: _useMoveHistory,
          maiaElo: _analysisElo,
          secondMaiaElo: _secondMaiaEnabled ? _secondMaiaElo : null,
          gameAnalysisQuality: _gameAnalysisQuality,
          maiaPolicyEvaluator: widget.maiaEvaluator,
        ),
      ),
    );
  }

  void _suspendBoardOwnership() {
    _cancelBoardInteractions();
    _stopChessnutLedRefresh();
    _chessnutLeds.invalidate();
    _queuedChessnutPosition = null;
    _gameGeneration++;
    _gameInferenceScope.invalidate();
    _pauseGame();
    if (!mounted) return;
    setState(() {
      _chessnutState = ElectronicBoardConnectionState.disconnected;
      _chessnutPosition = null;
      _chessnutMessage = _PlayMessage.chessnutIsDisconnected;
      if (_chessnutGameActive) _status = _PlayMessage.reconnectChessnut;
    });
  }

  void _ensureChessnutListening() {
    _boardLease.activate();
    _chessnutSubscription ??= _chessnut.events.listen(
      _handleChessnutEvent,
      onError: (Object error, StackTrace stackTrace) {
        unawaited(AppDiagnostics.record('chessnut-events', error, stackTrace));
        _chessnutLeds.invalidate();
        if (!mounted || !_useChessnutGo) return;
        setState(() {
          _chessnutState = ElectronicBoardConnectionState.error;
          if (_chessnutResetPending) {
            _chessnutPosition = null;
            _queuedChessnutPosition = null;
          }
          _chessnutMessage = _PlayMessage.chessnutConnectionError;
          if (_chessnutGameActive) _status = _chessnutMessage;
        });
      },
    );
  }

  Future<void> _setUseChessnutGo(bool enabled) async {
    if (_started) return;
    setState(() {
      _useChessnutGo = enabled;
      _timePreset = enabled ? TimePreset.unlimited : _preferredTimePreset;
      if (!enabled) {
        _customMinutes = _preferredCustomMinutes;
        _customIncrement = _preferredCustomIncrement;
      }
    });
    if (enabled) {
      await _connectChessnut();
    } else {
      await _disconnectChessnut();
    }
  }

  Future<void> _connectChessnut() async {
    if (!mounted || !_useChessnutGo) return;
    _resetBoardProtocol();
    if (_genericBoards &&
        _chessnutGameActive &&
        _boardKind == BoardKind.squareOff) {
      _boardFailure(
        StateError(
          "Square Off cannot safely restore an in-progress motor session",
        ),
        StackTrace.current,
      );
      return;
    }
    final generation = ++_chessnutConnectionGeneration;
    _ensureChessnutListening();
    unawaited(
      AppDiagnostics.recordEvent(
        _chessnutGameActive
            ? 'chessnut-reconnect-requested'
            : 'chessnut-connect-requested',
      ),
    );
    if (mounted) {
      setState(() {
        _chessnutPosition = null;
        _chessnutDeviceName = null;
        _boardNameKind = null;
        _chessnutState = ElectronicBoardConnectionState.scanning;
        _chessnutMessage = _PlayMessage.searchingChessnut;
      });
    }
    try {
      if (_discovery != null && _chessnutGameActive) {
        await _discovery!.reconnectBoard(_selectedBoardId);
      } else {
        await _chessnut.connect();
      }
    } on PlatformException catch (error, stackTrace) {
      unawaited(AppDiagnostics.record('chessnut-connect', error, stackTrace));
      if (!mounted ||
          generation != _chessnutConnectionGeneration ||
          !_useChessnutGo) {
        return;
      }
      setState(() {
        _chessnutState = ElectronicBoardConnectionState.error;
        _chessnutMessage = _PlayMessage.fromPlatformError(error.code);
        if (_chessnutGameActive) _status = _chessnutMessage;
      });
    } on MissingPluginException catch (error, stackTrace) {
      unawaited(
        AppDiagnostics.record('chessnut-unavailable', error, stackTrace),
      );
      if (!mounted ||
          generation != _chessnutConnectionGeneration ||
          !_useChessnutGo) {
        return;
      }
      setState(() {
        _chessnutState = ElectronicBoardConnectionState.error;
        _chessnutMessage = _PlayMessage.chessnutAndroidOnly;
      });
    }
  }

  Future<void> _disconnectChessnut() async {
    _resetBoardProtocol();
    if (_boardConnectionSession != null) {
      _retiredBoardSessions.add(_boardConnectionSession!);
    }
    _boardConnectionSession = null;
    final generation = ++_chessnutConnectionGeneration;
    _stopChessnutLedRefresh();
    _chessnutLeds.invalidate();
    try {
      try {
        if (_chessnutReady) {
          await _chessnut.setLeds(const []).timeout(const Duration(seconds: 1));
        }
      } finally {
        // Disconnect remains available even when clearing a stalled board fails.
        if (generation == _chessnutConnectionGeneration) {
          await _chessnut.disconnect().timeout(const Duration(seconds: 2));
        }
      }
    } on PlatformException catch (error, stackTrace) {
      unawaited(
        AppDiagnostics.record('chessnut-disconnect', error, stackTrace),
      );
    } on TimeoutException catch (error, stackTrace) {
      unawaited(
        AppDiagnostics.record('chessnut-disconnect', error, stackTrace),
      );
    } on MissingPluginException {
      // Unit tests and non-Android builds have no Chessnut platform bridge.
    }
    if (!mounted || generation != _chessnutConnectionGeneration) return;
    setState(() {
      _chessnutState = ElectronicBoardConnectionState.disconnected;
      _chessnutMessage = _PlayMessage.chessnutIsDisconnected;
      _chessnutPosition = null;
      if (_chessnutGameActive) _status = _PlayMessage.reconnectChessnut;
    });
  }

  Future<void> _playInApp() async {
    _cancelBoardInteractions();
    if (!mounted || !_started || !_chessnutGameActive || _startingGame) return;
    final wasResetPending = _chessnutResetPending;
    // The app position already includes Maia's pending physical move. Switching
    // input must neither replay it nor wait for the board to acknowledge it.
    _gameGeneration++;
    _gameInferenceScope.invalidate();
    _stopChessnutLedRefresh();
    setState(() {
      _useChessnutGo = false;
      _chessnutGameActive = false;
      _pendingPhysicalMaiaMove = null;
      _chessnutTakebackRestoreActive = false;
      _chessnutResetPending = false;
      _physicalMoveInProgress = false;
      _queuedChessnutPosition = null;
      _lastChessnutIllegalPosition = null;
      _viewedPly = null;
      _engineThinking = false;
      if (_drawOfferEvaluating) _lastDrawOfferFen = null;
      _drawOfferEvaluating = false;
      _drawOfferRequest = null;
      _status = _gameFinished
          ? _resultText()
          : _maiaFailed
          ? _PlayMessage.maiaErrorPleaseRetry
          : _isPlayerTurn
          ? _PlayMessage.yourMove
          : _PlayMessage.maiaIsThinking;
    });
    _syncGameBoard(animate: false, resetPremove: true);
    // Board shutdown is best effort; a missing Bluetooth callback must not
    // block on-screen play or saving the user's input-mode choice.
    unawaited(_disconnectChessnut());
    if (wasResetPending) {
      _resumeStartedGameWhenVisible = true;
      _resumeGame();
    }
    unawaited(_saveGameState());
    if (_gameFinished) {
      _scheduleGameConclusion(playFeedback: false);
    } else if (!_clockPaused && !_maiaFailed && !_isPlayerTurn) {
      unawaited(_playMaiaMove());
    }
  }

  void _handleChessnutEvent(ElectronicBoardEvent event) {
    if (!mounted || !_useChessnutGo) return;
    if (!BoardChannelPolicy.supports(
      appFlavor,
      event.boardKind ?? BoardKind.chessnut,
    )) {
      return;
    }
    if (event.connectionSession != null &&
        _retiredBoardSessions.contains(event.connectionSession)) {
      return;
    }
    if (_chessnutGameActive &&
        _selectedBoardId != null &&
        event.boardId != null &&
        event.boardId != _selectedBoardId) {
      return;
    }
    if (event.type != 'status' &&
        event.type != 'candidates' &&
        event.connectionSession != null &&
        event.connectionSession != _boardConnectionSession) {
      return;
    }
    if (event.type == 'candidates') {
      if (_genericBoards) {
        unawaited(_showBoardCandidates(event.candidates ?? const []));
      }
      return;
    }
    if (event.type == 'boardData') {
      _receiveBoardData(event);
      return;
    }
    if (event.type == 'newGame') {
      if (event.connectionSession != null &&
          event.connectionSession == _boardConnectionSession &&
          _chessnutReady &&
          _feedbackForeground &&
          _feedbackRouteVisible) {
        _onBoardNewGame(connectionSession: event.connectionSession!);
      }
      return;
    }
    if (event.type == 'battery') {
      setState(() {
        _chessnutBatteryPercent = event.batteryPercent;
        _chessnutCharging = event.charging ?? false;
      });
      return;
    }
    if (event.type == 'position') {
      if (event.diagnostic != null) {
        unawaited(
          AppDiagnostics.recordEvent('chessnut-position ${event.diagnostic}'),
        );
      }
      if (event.connectionState == ElectronicBoardConnectionState.ready &&
          _chessnutState == ElectronicBoardConnectionState.error) {
        // Discard the pre-error board snapshot before restoring readiness.
        // The fresh position below is the only one that may drive game input.
        _chessnutPosition = null;
        _handleChessnutEvent(
          const ElectronicBoardEvent(
            type: 'status',
            connectionState: ElectronicBoardConnectionState.ready,
          ),
        );
      }
      // A late notification from a lost connection cannot satisfy reset setup.
      if (_chessnutResetPending && !_chessnutReady) return;
      final position = event.position;
      if (position == null) return;
      setState(() => _chessnutPosition = position);
      _queueChessnutPosition(position);
      return;
    }
    final nextState = event.connectionState;
    if (nextState == null) return;
    // Names belong to one connection, not the previously selected board.
    if ((event.connectionSession != null &&
            event.connectionSession != _boardConnectionSession) ||
        (event.boardId != null && event.boardId != _selectedBoardId) ||
        (event.boardKind != null && event.boardKind != _boardKind)) {
      _chessnutDeviceName = null;
      _boardNameKind = null;
    }
    _boardNameKind = event.boardKind ?? _boardNameKind;
    if (event.connectionSession != null &&
        event.connectionSession != _boardConnectionSession) {
      if (_boardConnectionSession != null) {
        _retiredBoardSessions.add(_boardConnectionSession!);
        if (_retiredBoardSessions.length > 16) {
          _retiredBoardSessions.remove(_retiredBoardSessions.first);
        }
      }
      _resetBoardProtocol();
      _boardConnectionSession = event.connectionSession;
      _chessnutPosition = null;
      _queuedChessnutPosition = null;
      _chessnutBatteryPercent = null;
    }
    if (event.boardKind != null) _boardKind = event.boardKind!;
    if (event.boardId != null) _selectedBoardId = event.boardId;
    if (nextState == ElectronicBoardConnectionState.disconnected ||
        nextState == ElectronicBoardConnectionState.error) {
      _cancelBoardInteractions();
      if (_chessnutResetPending) {
        _chessnutPosition = null;
        _queuedChessnutPosition = null;
      }
    }
    if (nextState != _chessnutState) {
      _chessnutLeds.invalidate();
    }
    if (nextState != _chessnutState || event.diagnostic != null) {
      final detail = event.diagnostic;
      unawaited(
        AppDiagnostics.recordEvent(
          'chessnut-state=${nextState.name}'
          '${detail == null ? '' : ' $detail'}',
        ),
      );
    }
    setState(() {
      _chessnutState = nextState;
      _chessnutMessage = _PlayMessage.fromConnection(nextState);
      _chessnutDeviceName = event.deviceName ?? _chessnutDeviceName;
      if (_chessnutGameActive &&
          (nextState == ElectronicBoardConnectionState.disconnected ||
              nextState == ElectronicBoardConnectionState.error)) {
        _status = nextState == ElectronicBoardConnectionState.disconnected
            ? _PlayMessage.reconnectChessnut
            : _chessnutMessage;
      }
    });
    if (nextState == ElectronicBoardConnectionState.ready) {
      if (_pendingPhysicalMaiaMove != null) {
        _startChessnutLedRefresh(immediate: true);
      } else if (_chessnutTakebackRestoreActive || _chessnutResetPending) {
        _startChessnutLedRefresh(immediate: true);
      }
      final position = _chessnutPosition;
      if (position != null) _queueChessnutPosition(position);
    } else if (nextState == ElectronicBoardConnectionState.disconnected ||
        nextState == ElectronicBoardConnectionState.error) {
      _stopChessnutLedRefresh();
    }
  }

  void _queueChessnutPosition(Map<String, String> position) {
    _queuedChessnutPosition = position;
    if (_processingChessnutPosition) return;
    _processingChessnutPosition = true;
    unawaited(_drainChessnutPositions());
  }

  Future<void> _drainChessnutPositions() async {
    try {
      while (mounted && _queuedChessnutPosition != null) {
        final position = _queuedChessnutPosition!;
        _queuedChessnutPosition = null;
        await _handleChessnutPosition(position);
      }
    } catch (error, stackTrace) {
      await AppDiagnostics.record('chessnut-position', error, stackTrace);
    } finally {
      _processingChessnutPosition = false;
      if (mounted && _queuedChessnutPosition != null) {
        _queueChessnutPosition(_queuedChessnutPosition!);
      }
    }
  }

  Future<void> _handleChessnutPosition(Map<String, String> observed) async {
    if (!_useChessnutGo || !_chessnutReady) return;
    // Grand Kingdom cannot sense the promoted piece's identity. A synthetic or
    // late position event cannot substitute for the explicit replacement flow.
    if (_pendingMotorPromotion != null) return;
    final generation = _gameGeneration;
    final epoch = _boardInteractionEpoch;
    final sourceFen = _game.fen;
    bool isCurrent() =>
        mounted &&
        _useChessnutGo &&
        _chessnutReady &&
        generation == _gameGeneration &&
        epoch == _boardInteractionEpoch &&
        sourceFen == _game.fen;
    if (!_started) {
      if (widget.startingBoardLease != null) return;
      final expected = ChessnutProtocol.pieceMapFromFen(
        chess.Chess.DEFAULT_POSITION,
      );
      final matches = ChessnutProtocol.positionsMatch(observed, expected);
      await _setChessnutLeds(
        matches
            ? const []
            : ChessnutProtocol.mismatchSquares(observed, expected),
      );
      if (!isCurrent()) return;
      setState(() {
        _chessnutMessage = matches
            ? _PlayMessage.chessnutReady
            : _PlayMessage.chessnutStartingPosition;
      });
      return;
    }
    if (!_chessnutGameActive) return;

    final expected = ChessnutProtocol.pieceMapFromFen(_game.fen);
    if (_chessnutResetPending) {
      // Physical rearrangement is setup, never a sequence of chess moves.
      // Keep the new session paused through disconnects and route/lifecycle changes.
      if (_startingGame || _gameFinished || _storageFailed || _storageBlocked) {
        return;
      }
      final matches = ChessnutProtocol.positionsMatch(observed, expected);
      await _setChessnutLeds(
        matches
            ? const []
            : ChessnutProtocol.mismatchSquares(observed, expected),
      );
      if (!isCurrent()) return;
      setState(() => _status = _PlayMessage.restoreLitSquares);
      if (!matches ||
          !_gameCanRun ||
          !ChessnutProtocol.positionsMatch(
            _chessnutPosition ?? const {},
            expected,
          )) {
        return;
      }
      _stopChessnutLedRefresh();
      setState(() {
        _chessnutResetPending = false;
        _status = _isPlayerTurn
            ? _PlayMessage.yourMoveChessnut
            : _PlayMessage.maiaIsThinking;
      });
      _resumeStartedGameWhenVisible = true;
      _resumeGame();
      return;
    }
    if (_chessnutTakebackRestoreActive) {
      final matches = ChessnutProtocol.positionsMatch(observed, expected);
      final mismatch = matches
          ? const <String>[]
          : ChessnutProtocol.mismatchSquares(observed, expected);
      await _setChessnutLeds(mismatch);
      if (!isCurrent()) return;
      _lastChessnutIllegalPosition = null;
      if (matches) {
        _stopChessnutLedRefresh();
        setState(() {
          _chessnutTakebackRestoreActive = false;
          _status = _isPlayerTurn
              ? _PlayMessage.takebackCompleteYourMove
              : _PlayMessage.takebackCompleteThinking;
        });
        unawaited(_saveGameState());
        if (!_isPlayerTurn && !_engineThinking) unawaited(_playMaiaMove());
      } else {
        setState(() => _status = _PlayMessage.restoreLitSquares);
      }
      return;
    }
    if (ChessnutProtocol.positionsMatch(observed, expected)) {
      final generation = _gameGeneration;
      final matchedFen = _game.fen;
      final matchedPendingMove = _pendingPhysicalMaiaMove;
      _stopChessnutLedRefresh();
      await _setChessnutLeds(const []);
      // A Bluetooth completion can arrive after Maia advances the game.
      // Only acknowledge the position and pending move that we matched.
      if (!isCurrent() ||
          generation != _gameGeneration ||
          matchedFen != _game.fen ||
          matchedPendingMove != _pendingPhysicalMaiaMove) {
        return;
      }
      _lastChessnutIllegalPosition = null;
      final confirmedMaiaMove = _pendingPhysicalMaiaMove != null;
      setState(() {
        _pendingPhysicalMaiaMove = null;
        if (_gameFinished) {
          _status = _game.game_over
              ? _finishNaturalGame() ?? _resultText()
              : _resultText();
        } else if (_isPlayerTurn) {
          _status = _PlayMessage.yourMoveChessnut;
        } else if (!_engineThinking) {
          _status = _PlayMessage.maiaIsThinking;
        }
      });
      if (confirmedMaiaMove) {
        unawaited(_saveGameState());
        if (_gameFinished) _scheduleGameConclusion();
      }
      if (!_gameFinished && !_isPlayerTurn && !_engineThinking) {
        unawaited(_playMaiaMove());
      }
      return;
    }

    if (_pendingPhysicalMaiaMove != null) {
      _lastChessnutIllegalPosition = null;
      await _setChessnutLeds(
        ChessnutProtocol.mismatchSquares(observed, expected),
      );
      if (isCurrent()) {
        setState(() => _status = _PlayMessage.completeMaiaLitMove);
      }
      return;
    }
    if (!_isPlayerTurn ||
        _engineThinking ||
        _drawOfferEvaluating ||
        _physicalMoveInProgress) {
      return;
    }

    final uci = ChessnutProtocol.inferLegalMove(_game, observed);
    if (uci != null) {
      _lastChessnutIllegalPosition = null;
      _physicalMoveInProgress = true;
      try {
        await _setChessnutLeds(const []);
        if (!isCurrent()) return;
        await _commitHumanMove(uci, fromChessnut: true);
      } finally {
        if (generation == _gameGeneration) _physicalMoveInProgress = false;
      }
      return;
    }

    final completeAttempt = ChessnutProtocol.looksLikeCompleteMoveAttempt(
      _game,
      observed,
    );
    if (completeAttempt) {
      final signature = _chessnutPositionSignature(observed);
      if (_lastChessnutIllegalPosition != signature) {
        _lastChessnutIllegalPosition = signature;
        await _beepChessnut();
        if (!isCurrent()) return;
      }
    } else {
      _lastChessnutIllegalPosition = null;
    }
    await _setChessnutLeds(
      completeAttempt
          ? ChessnutProtocol.mismatchSquares(observed, expected)
          : const [],
    );
    if (!isCurrent()) return;
    setState(() {
      _status = completeAttempt
          ? _PlayMessage.illegalChessnutPosition
          : _PlayMessage.completeYourChessnutMove;
    });
  }

  Future<void> _setChessnutLeds(
    Iterable<String> squares, {
    bool refresh = false,
  }) async {
    if (!_chessnutReady ||
        (_genericBoards && _boardKind == BoardKind.squareOff)) {
      return;
    }
    try {
      await _chessnutLeds.setLeds(squares, refresh: refresh);
    } on PlatformException catch (error, stackTrace) {
      unawaited(AppDiagnostics.record('chessnut-leds', error, stackTrace));
    }
  }

  Future<void> _beepChessnut({int count = 1}) async {
    if ((_genericBoards && _boardKind != BoardKind.chessnut) ||
        !_chessnutGameActive ||
        !_chessnutReady ||
        !_chessnutSoundsEnabled) {
      return;
    }
    final generation = _gameGeneration;
    try {
      for (var index = 0; index < count; index++) {
        if (!mounted || !_chessnutGameActive || generation != _gameGeneration) {
          return;
        }
        await _chessnut.beep();
        if (index + 1 < count) {
          // Leave a short silence after the 200 ms tone so checkmate is heard
          // as two distinct alerts rather than one extended buzz.
          await Future<void>.delayed(const Duration(milliseconds: 300));
        }
      }
      // Match the CLI's alert pacing before another board command is sent.
      await Future<void>.delayed(const Duration(milliseconds: 200));
    } catch (error, stackTrace) {
      unawaited(AppDiagnostics.record('chessnut-beep', error, stackTrace));
    }
  }

  Future<void> _soundChessnutCheckAlert() async {
    if (!_game.in_check) return;
    await _beepChessnut(count: _game.in_checkmate ? 2 : 1);
  }

  String _chessnutPositionSignature(Map<String, String> position) {
    final entries = position.entries.toList(growable: false)
      ..sort((left, right) => left.key.compareTo(right.key));
    return entries.map((entry) => '${entry.key}${entry.value}').join();
  }

  void _startChessnutLedRefresh({bool immediate = false}) {
    _chessnutLedRefreshTimer?.cancel();
    if (_pendingPhysicalMaiaMove == null &&
        !_chessnutTakebackRestoreActive &&
        !_chessnutResetPending) {
      _chessnutLedRefreshGeneration++;
      return;
    }
    final generation = ++_chessnutLedRefreshGeneration;
    if (immediate) unawaited(_refreshPendingChessnutLeds(generation));
    _chessnutLedRefreshTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => unawaited(_refreshPendingChessnutLeds(generation)),
    );
  }

  void _stopChessnutLedRefresh() {
    _chessnutLedRefreshTimer?.cancel();
    _chessnutLedRefreshTimer = null;
    _chessnutLedRefreshGeneration++;
  }

  Future<void> _refreshPendingChessnutLeds(int generation) async {
    if (generation != _chessnutLedRefreshGeneration) return;
    if (_chessnutLedRefreshInFlightGeneration == generation) return;
    _chessnutLedRefreshInFlightGeneration = generation;
    try {
      final pending = _pendingPhysicalMaiaMove;
      if (!mounted ||
          !_chessnutGameActive ||
          (pending == null &&
              !_chessnutTakebackRestoreActive &&
              !_chessnutResetPending)) {
        if (generation == _chessnutLedRefreshGeneration) {
          _stopChessnutLedRefresh();
        }
        return;
      }
      if (!_chessnutReady) return;
      final observed = _chessnutPosition;
      final squares = observed == null
          ? pending == null
                ? const <String>[]
                : [pending.substring(0, 2), pending.substring(2, 4)]
          : ChessnutProtocol.mismatchSquares(
              observed,
              ChessnutProtocol.pieceMapFromFen(_game.fen),
            );
      if (squares.isNotEmpty && generation == _chessnutLedRefreshGeneration) {
        await _setChessnutLeds(squares, refresh: true);
      }
      // Popup routes do not notify the PageRoute observer on dismissal. Retry a
      // matched pending setup using the existing LED timer, without requiring
      // another physical move/notification after closing a menu or dialog.
      if (_chessnutResetPending &&
          observed != null &&
          squares.isEmpty &&
          _gameCanRun &&
          generation == _chessnutLedRefreshGeneration) {
        _queueChessnutPosition(observed);
      }
    } finally {
      if (_chessnutLedRefreshInFlightGeneration == generation) {
        _chessnutLedRefreshInFlightGeneration = null;
      }
    }
  }

  Future<void> _showChessnutPanel() async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(
                  _chessnutReady ? Icons.bluetooth_connected : Icons.bluetooth,
                ),
                title: Text(
                  _chessnutDeviceName ??
                      (_genericBoards
                          ? l10n(context).electronicBoard
                          : 'Chessnut'),
                ),
                subtitle: Text(_boardText(_chessnutMessage)),
                trailing: _chessnutBatteryPercent == null
                    ? null
                    : Text(
                        l10n(context).chessnutBattery(
                          displayNumber(context, _chessnutBatteryPercent!),
                          _chessnutCharging ? 'yes' : 'no',
                        ),
                      ),
              ),
              if (!_genericBoards || _boardKind == BoardKind.chessnut)
                SwitchListTile(
                  secondary: const Icon(Icons.volume_up_outlined),
                  value: _chessnutSoundsEnabled,
                  title: Text(l10n(context).boardSounds),
                  subtitle: Text(l10n(context).checkCheckmateIllegalMoves),
                  onChanged: (enabled) => Navigator.pop(
                    context,
                    enabled ? 'sounds-on' : 'sounds-off',
                  ),
                ),
              if (_chessnutReady)
                ListTile(
                  leading: const Icon(Icons.bluetooth_disabled),
                  title: Text(l10n(context).disconnect),
                  onTap: () => Navigator.pop(context, 'disconnect'),
                )
              else
                ListTile(
                  leading: const Icon(Icons.refresh),
                  title: Text(l10n(context).reconnect),
                  onTap: () => Navigator.pop(context, 'connect'),
                ),
              if (_chessnutGameActive)
                ListTile(
                  leading: const Icon(Icons.smartphone_outlined),
                  title: Text(l10n(context).playInApp),
                  subtitle: Text(l10n(context).continueGameOnScreen),
                  onTap: () => Navigator.pop(context, 'app'),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    if (action == 'app') await _playInApp();
    if (action == 'connect') await _connectChessnut();
    if (action == 'disconnect') await _disconnectChessnut();
    if (action == 'sounds-on') await _setChessnutSoundsEnabled(true);
    if (action == 'sounds-off') await _setChessnutSoundsEnabled(false);
  }

  double get _chessnutStatusHeight =>
      _chessnutResetPending || _pendingMotorPromotion != null
      ? max(60, MediaQuery.textScalerOf(context).scale(12) * 3 + 16)
      : max(32, MediaQuery.textScalerOf(context).scale(12) + 12);

  bool get _stackChessnutActions =>
      MediaQuery.textScalerOf(context).scale(14) > 21;

  double get _chessnutActionsHeight =>
      max(48, MediaQuery.textScalerOf(context).scale(14) + 16) *
      (_stackChessnutActions ? 2 : 1);

  double get _chessnutBannerHeight =>
      _chessnutStatusHeight +
      (_chessnutReady && !_chessnutResetPending ? 0 : _chessnutActionsHeight);

  Widget _chessnutStatusBanner() {
    final connecting =
        _chessnutState == ElectronicBoardConnectionState.scanning ||
        _chessnutState == ElectronicBoardConnectionState.connecting ||
        _chessnutState == ElectronicBoardConnectionState.connected;
    final message = _chessnutResetPending && _chessnutReady
        ? l10n(context).continuationSetupHelp
        : _chessnutReady
        ? _boardText(_status)
        : connecting
        ? (_genericBoards
              ? l10n(context).boardConnecting
              : l10n(context).connectingChessnut)
        : _chessnutState == ElectronicBoardConnectionState.error
        ? (_genericBoards
              ? l10n(context).boardUnavailable
              : l10n(context).chessnutUnavailable)
        : l10n(context).namedBoardDisconnected(_boardDisplayName);
    return Container(
      key: const ValueKey('chessnut-status-banner'),
      height: _chessnutBannerHeight,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          SizedBox(
            height: _chessnutStatusHeight,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  Icon(
                    _chessnutReady
                        ? Icons.bluetooth_connected
                        : Icons.bluetooth_disabled,
                    size: 17,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      message,
                      maxLines:
                          _chessnutResetPending ||
                              _pendingMotorPromotion != null
                          ? 3
                          : 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  if (_genericBoards &&
                      _boardKind == BoardKind.squareOff &&
                      _chessnutReady &&
                      _pendingPhysicalMaiaMove != null)
                    IconButton(
                      key: const ValueKey('board-confirm-motor'),
                      icon: const Icon(Icons.check, size: 18),
                      tooltip: _pendingMotorPromotion != null
                          ? l10n(context).boardPromotionTitle
                          : l10n(context).boardConfirmPosition,
                      onPressed:
                          _motorConfirmationAttempt == null &&
                              _motorMoveDelivered == _pendingPhysicalMaiaMove
                          ? _confirmMotorPosition
                          : null,
                    ),
                  if (_chessnutReady && _chessnutBatteryPercent != null)
                    Text(
                      l10n(context).chessnutBattery(
                        displayNumber(context, _chessnutBatteryPercent!),
                        _chessnutCharging ? 'yes' : 'no',
                      ),
                      style: const TextStyle(fontSize: 12),
                    ),
                ],
              ),
            ),
          ),
          if (!_chessnutReady || _chessnutResetPending)
            SizedBox(
              height: _chessnutActionsHeight,
              child: Flex(
                direction: _stackChessnutActions
                    ? Axis.vertical
                    : Axis.horizontal,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!_chessnutReady)
                    Expanded(
                      child: TextButton(
                        key: const ValueKey('chessnut-inline-reconnect'),
                        onPressed: connecting ? null : _connectChessnut,
                        child: Text(
                          l10n(context).reconnect,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  Expanded(
                    child: TextButton(
                      key: const ValueKey('chessnut-play-in-app'),
                      onPressed: _playInApp,
                      child: Text(
                        l10n(context).playInApp,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  cg.GameData _gameBoardData() {
    final ply = _displayPly
        .clamp(0, max(0, _positionHistory.length - 1))
        .toInt();
    final fen = _positionHistory.isEmpty ? _game.fen : _positionHistory[ply];
    final position = dc.Chess.fromSetup(dc.Setup.parseFen(fen));
    final lastMove = ply == 0 || _uciMoves.isEmpty
        ? null
        : dc.NormalMove.fromUci(_uciMoves[ply - 1]);
    return cg.GameData(
      fen: _showPremovePlan
          ? _premoves.project(
              fen,
              _playerIsWhite ? dc.Side.white : dc.Side.black,
            )
          : fen,
      playerSide:
          !_started ||
              _gameFinished ||
              _drawOfferEvaluating ||
              !_isViewingLivePosition ||
              _chessnutGameActive
          ? cg.PlayerSide.none
          : _playerIsWhite
          ? cg.PlayerSide.white
          : cg.PlayerSide.black,
      sideToMove: position.turn,
      validMoves: dc.makeLegalMoves(position),
      kingSquareInCheck: position.isCheck
          ? position.board.kingOf(position.turn)
          : null,
      lastMove: lastMove,
    );
  }

  void _syncGameBoard({bool animate = true, bool resetPremove = false}) {
    _naturalGameOver = _game.game_over;
    if (resetPremove || _gameFinished) _clearPremoves();
    _liveSanMoves = _game
        .getHistory({'verbose': true})
        .cast<Map<String, dynamic>>()
        .map((move) => move['san'] as String)
        .toList(growable: false);
    _gameBoardController.updatePosition(
      _gameBoardData(),
      animate: animate,
      resetPremove: resetPremove,
    );
    _publishClock();
    _updateScreenWakeLock();
    _scrollLiveMovesToEnd();
  }

  void _stepGameHistory(int delta) => _showGamePly(_displayPly + delta);

  void _showGamePly(int ply) {
    if (_positionHistory.isEmpty) return;
    final last = _positionHistory.length - 1;
    final next = ply.clamp(0, last);
    if (next != _displayPly) _cancelGameFeedback();
    _clearPremoves();
    setState(() => _viewedPly = next == last ? null : next);
    _gameBoardController.updatePosition(
      _gameBoardData(),
      animate: true,
      resetPremove: true,
    );
    _scrollDisplayedMoveIntoView(next);
  }

  void _scrollDisplayedMoveIntoView(int ply) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_liveMovesController.hasClients) return;
      if (ply == 0) {
        _liveMovesController.animateTo(
          _liveMovesController.position.minScrollExtent,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
        return;
      }
      final moveContext = _liveMoveKeys[ply - 1]?.currentContext;
      if (moveContext == null) return;
      final scrollable = Scrollable.maybeOf(moveContext);
      final renderObject = moveContext.findRenderObject();
      if (scrollable == null || renderObject == null) return;
      scrollable.position.ensureVisible(
        renderObject,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        alignment: 0.5,
      );
    });
  }

  void _scrollLiveMovesToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_liveMovesController.hasClients) return;
      _liveMovesController.animateTo(
        _liveMovesController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    });
  }

  void _publishClock() {
    _clockDisplay.value = ClockSnapshot(
      _liveMillis(chess.Color.WHITE),
      _liveMillis(chess.Color.BLACK),
    );
  }

  void _updateScreenWakeLock([AppLifecycleState? lifecycleState]) {
    final foreground =
        (lifecycleState ?? WidgetsBinding.instance.lifecycleState) ==
        AppLifecycleState.resumed;
    final enabled = foreground && _started && !_gameFinished;
    if (_screenWakeLockEnabled == enabled) return;
    _screenWakeLockEnabled = enabled;
    unawaited(
      maiaEngineChannel
          .invokeMethod<void>('setKeepScreenOn', {'enabled': enabled})
          .catchError(
            (Object error, StackTrace stackTrace) =>
                AppDiagnostics.record('screen-wake-lock', error, stackTrace),
          ),
    );
  }

  Future<void> _startGame({
    bool archiveCurrent = true,
    bool resetChessnutBoard = false,
    bool waitForBoardSetup = false,
  }) async {
    if (_storageBlocked || _startingGame || !mounted) return;
    if (_useChessnutGo &&
        !resetChessnutBoard &&
        !waitForBoardSetup &&
        !_chessnutStartPositionReady) {
      final message = !_chessnutReady
          ? _PlayMessage.connectChessnutFirst
          : _PlayMessage.chessnutStartingPosition;
      setState(() => _chessnutMessage = message);
      final observed = _chessnutPosition;
      if (_chessnutReady && observed != null) {
        unawaited(
          _setChessnutLeds(
            ChessnutProtocol.mismatchSquares(
              observed,
              ChessnutProtocol.pieceMapFromFen(chess.Chess.DEFAULT_POSITION),
            ),
          ),
        );
      }
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message.text(context))));
      return;
    }
    // Defense in depth: the toggle normally sets Unlimited and disables the
    // selector, but preference loading or a future navigation path must never
    // allow a Chessnut game to inherit a timed preset.
    if (_useChessnutGo && _timePreset != TimePreset.unlimited) {
      setState(() => _timePreset = TimePreset.unlimited);
    }
    setState(() => _startingGame = true);
    final gameStartedAt = DateTime.now();
    final wasRunning = _started && !_clockPaused && !_gameFinished;
    _pauseGame();
    final generation = _gameGeneration;
    try {
      // A reset has already discarded its checkpoint. Saving it again here
      // would resurrect the discarded game before the new one starts.
      if (archiveCurrent) await _saveGameState(allowDuringStart: true);
      if (!mounted || generation != _gameGeneration) return;
      await ActiveSessionStore.startNew(gameStartedAt: gameStartedAt);
      // Storage has committed the new identity. Finish this transition even
      // if a dialog or a lifecycle event changed the current route meanwhile.
      if (!mounted) return;
      setState(() => _storageFailed = false);
      // Preserve the archived opponent rating; only the new game uses current bounds.
      _samplingGameId = SamplingCapture.newId();
      _samplingStartedAt = gameStartedAt.toUtc();
      _elo = normalizeMaiaRating(_elo);
      _gameGeneration++;
      _gameInferenceScope.invalidate();
      _clockTimer?.cancel();
      _gameEndFeedbackTimer?.cancel();
      _stopChessnutLedRefresh();
      if (!resetChessnutBoard) {
        final randomWhite = Random().nextBool();
        _playerColor = switch (_sideChoice) {
          PlayerSide.white => chess.Color.WHITE,
          PlayerSide.black => chess.Color.BLACK,
          PlayerSide.random =>
            randomWhite ? chess.Color.WHITE : chess.Color.BLACK,
        };
      }
      setState(() {
        _game = resetChessnutBoard || widget.startingFen == null
            ? chess.Chess()
            : chess.Chess.fromFEN(widget.startingFen!);
        if (!resetChessnutBoard) {
          _gameSampling = MaiaPlaySettings(
            temperature: _temperature,
            topP: _topP,
            maxOpeningVariety: _maxOpeningVariety,
          );
          _gameUseMoveHistory =
              widget.startingUseMoveHistory ?? _useMoveHistory;
        }
        final startingHistory = widget.startingPositionHistory;
        _gameHistoryPrefix =
            !resetChessnutBoard &&
                startingHistory != null &&
                startingHistory.isNotEmpty &&
                PgnVariationExporter._samePosition(
                  startingHistory.last,
                  _game.fen,
                )
            ? restoreMaiaHistoryPrefix(
                startingHistory.sublist(
                  max(0, startingHistory.length - 8),
                  startingHistory.length - 1,
                ),
                _game.fen,
              )
            : const [];
        _positionHistory
          ..clear()
          ..add(_game.fen);
        _uciMoves.clear();
        _takebackVariations.clear();
        _mainlineAnnotations.clear();
        _pgnComments = null;
        _reviewVariationSnapshot = null;
        _forcedResult = null;
        _naturalGameOver = false;
        _engineThinking = false;
        _maiaFailed = false;
        _clockPaused = true;
        if (!resetChessnutBoard) _boardFlipped = false;
        _resultDialogShown = false;
        _drawOfferEvaluating = false;
        _lastDrawOfferFen = null;
        _savedAsIncomplete = false;
        _importedPgn = false;
        _viewedPly = null;
        _chessnutGameActive = _useChessnutGo;
        _pendingPhysicalMaiaMove = null;
        _chessnutTakebackRestoreActive = false;
        _chessnutResetPending = resetChessnutBoard || waitForBoardSetup;
        _lastChessnutIllegalPosition = null;
        _started = true;
        final startingMillis = _baseMinutes * 60 * 1000;
        _whiteMillis = startingMillis;
        _blackMillis = startingMillis;
        _turnStartedAt = _clockEnabled && !_clockPaused
            ? ((widget.clockFactory?.call() ?? Stopwatch())..start())
            : null;
        _clockHistory
          ..clear()
          ..add(ClockSnapshot(_whiteMillis, _blackMillis));
        _status = _chessnutResetPending
            ? _PlayMessage.restoreLitSquares
            : _chessnutGameActive
            ? (_isPlayerTurn
                  ? _PlayMessage.yourMoveChessnut
                  : _PlayMessage.maiaIsThinking)
            : (_isPlayerTurn
                  ? _PlayMessage.yourMove
                  : _PlayMessage.gameInProgress);
        final date = gameStartedAt;
        final dateTag =
            '${date.year.toString().padLeft(4, '0')}.'
            '${date.month.toString().padLeft(2, '0')}.'
            '${date.day.toString().padLeft(2, '0')}';
        _game.set_header([
          'Event',
          'Mobile Maia Game',
          'Site',
          'Mobile Maia',
          'Date',
          dateTag,
          'Round',
          '-',
          'White',
          _playerIsWhite ? 'Player' : 'Maia-3 79M ($_elo)',
          'Black',
          _playerIsWhite ? 'Maia-3 79M ($_elo)' : 'Player',
          'Result',
          '*',
        ]);
        if (!resetChessnutBoard &&
            widget.startingFen != null &&
            widget.startingFen != chess.Chess.DEFAULT_POSITION) {
          _game.set_header(['SetUp', '1', 'FEN', widget.startingFen!]);
        }
      });
      _syncGameBoard(animate: false, resetPremove: true);
      if (_clockEnabled) {
        _clockTimer = Timer.periodic(
          const Duration(milliseconds: 200),
          (_) => _tickClock(),
        );
      }
      await _saveGameState(allowDuringStart: true);
      if (!await _startSquareOffGame()) return;
    } catch (error, stackTrace) {
      _handleStorageFailure(error, stackTrace);
      if (wasRunning &&
          mounted &&
          generation == _gameGeneration &&
          _gameCanRun) {
        setState(() => _startingGame = false);
        _resumeGame();
      }
      return;
    } finally {
      if (mounted) setState(() => _startingGame = false);
    }
    if (mounted && !_storageFailed) {
      if (_chessnutResetPending) {
        _startChessnutLedRefresh(immediate: true);
        final observed = _chessnutPosition;
        if (observed != null) _queueChessnutPosition(observed);
      }
      _resumeStartedGameWhenVisible = true;
      if (_gameCanRun) _resumeGame();
    }
  }

  int _liveMillis(chess.Color color) {
    final base = color == chess.Color.WHITE ? _whiteMillis : _blackMillis;
    if (!_clockEnabled ||
        _clockPaused ||
        _gameFinished ||
        _game.turn != color) {
      return base;
    }
    final started = _turnStartedAt;
    if (started == null) return base;
    return max(0, base - started.elapsedMilliseconds);
  }

  bool _commitClock(chess.Color mover, {bool premove = false}) {
    if (_clockPaused) return false;
    if (!_clockEnabled) return true;
    final base = mover == chess.Color.WHITE ? _whiteMillis : _blackMillis;
    final remaining = premove && _premovePenalty
        ? base - 100
        : _liveMillis(mover);
    if (remaining <= 0) {
      _finishTimeout();
      return false;
    }
    if (mover == chess.Color.WHITE) {
      _whiteMillis = remaining + _incrementSeconds * 1000;
    } else {
      _blackMillis = remaining + _incrementSeconds * 1000;
    }
    _turnStartedAt = (widget.clockFactory?.call() ?? Stopwatch())..start();
    return true;
  }

  void _recordClockSnapshot() {
    _clockHistory.add(ClockSnapshot(_whiteMillis, _blackMillis));
    _mainlineAnnotations.add({});
  }

  void _tickClock() {
    if (!mounted ||
        !_started ||
        !_clockEnabled ||
        _clockPaused ||
        _gameFinished) {
      return;
    }
    final remaining = _liveMillis(_game.turn);
    if (remaining <= 0) {
      _finishTimeout();
      return;
    }
    _publishClock();
  }

  void _finishTimeout() {
    final whiteFlagged = _game.turn == chess.Color.WHITE;
    final result = timeoutGameResult(_game);
    _gameGeneration++;
    _gameInferenceScope.invalidate();
    _clockTimer?.cancel();
    setState(() {
      if (whiteFlagged) {
        _whiteMillis = 0;
      } else {
        _blackMillis = 0;
      }
      _forcedResult = result;
      _engineThinking = false;
      _game.set_header(['Result', result, 'Termination', 'Time forfeit']);
      _status = result == '1/2-1/2'
          ? _PlayMessage.timeoutInsufficientMaterial
          : whiteFlagged
          ? _PlayMessage.whiteOutOfTime
          : _PlayMessage.blackOutOfTime;
    });
    _syncGameBoard(animate: false, resetPremove: true);
    unawaited(_saveGameState());
    _scheduleGameConclusion();
  }

  void _clearPremoves() {
    _premoves.clear();
    _changingPremove = true;
    _gameBoardController.premove = null;
    _changingPremove = false;
  }

  void _onPremoveChanged() {
    if (_changingPremove || !_multiplePremoves) return;
    final move = _gameBoardController.premove;
    if (move is! dc.NormalMove) return;
    if (_premovesEnabled &&
        !_chessnutGameActive &&
        !_gameFinished &&
        !_isPlayerTurn &&
        _isViewingLivePosition) {
      if (_premoves.length == PremoveSequence.maximumLength) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n(context).premoveLimit)));
      }
      _premoves.add(
        _game.fen,
        _playerIsWhite ? dc.Side.white : dc.Side.black,
        move,
      );
    }
    _changingPremove = true;
    _gameBoardController.premove = null;
    _changingPremove = false;
    // Let Chessground finish its gesture before replacing the visual position.
    if (_premoveUpdateScheduled) return;
    _premoveUpdateScheduled = true;
    scheduleMicrotask(() {
      _premoveUpdateScheduled = false;
      if (!mounted) return;
      setState(() {});
      _gameBoardController.updatePosition(_gameBoardData(), animate: false);
    });
  }

  void _cancelPremoves() {
    _clearPremoves();
    setState(() {});
    _gameBoardController.updatePosition(_gameBoardData(), animate: false);
  }

  Future<void> _onGameBoardMove(dc.Move move, {bool? viaDragAndDrop}) async {
    if (!_started ||
        _gameFinished ||
        _engineThinking ||
        _drawOfferEvaluating ||
        !_isPlayerTurn ||
        !_isViewingLivePosition ||
        _chessnutGameActive) {
      return;
    }
    await _commitHumanMove(move.uci);
  }

  Future<void> _commitHumanMove(String uci, {bool fromChessnut = false}) async {
    if (!_started ||
        _gameFinished ||
        _engineThinking ||
        _drawOfferEvaluating ||
        !_isPlayerTurn ||
        !_isViewingLivePosition ||
        (fromChessnut && (!_chessnutGameActive || !_chessnutReady))) {
      return;
    }
    final chosen = _game
        .moves({'asObjects': true})
        .cast<chess.Move>()
        .where((candidate) => MaiaEncoding.uci(candidate) == uci)
        .firstOrNull;
    if (chosen == null) {
      _emitGameFeedback(GameFeedbackEvent.invalid);
      return;
    }

    final generation = _gameGeneration;
    if (!_commitClock(_playerColor)) return;
    _uciMoves.add(uci);
    _game.move(chosen);
    final naturalResult = _finishNaturalGame();
    _emitAcceptedMoveFeedback(chosen);
    _positionHistory.add(_game.fen);
    _recordClockSnapshot();
    await _soundChessnutCheckAlert();
    if (!mounted || generation != _gameGeneration) return;
    setState(() {
      _status =
          naturalResult ??
          (_chessnutGameActive
              ? _PlayMessage.maiaIsThinking
              : _PlayMessage.gameInProgress);
    });
    _syncGameBoard();
    unawaited(_saveGameState());
    if (_game.game_over) {
      if (_chessnutGameActive) unawaited(_setChessnutLeds(const []));
      _scheduleGameConclusion();
    } else {
      unawaited(_playMaiaMove());
    }
  }

  Future<bool> _playQueuedPremove() async {
    if (_chessnutGameActive || !_premovesEnabled) {
      _clearPremoves();
      return false;
    }
    final move = _multiplePremoves
        ? _premoves.takeNext()
        : _gameBoardController.premove;
    _changingPremove = true;
    _gameBoardController.premove = null;
    _changingPremove = false;
    if (move is! dc.NormalMove || !_isPlayerTurn || _gameFinished) {
      _clearPremoves();
      return false;
    }
    final piece = dc.Setup.parseFen(_game.fen).board.pieceAt(move.from);
    final normalized = piece == null
        ? move
        : PremoveSequence.normalize(piece, move);
    final chosen = _game
        .moves({'asObjects': true})
        .cast<chess.Move>()
        .where((candidate) => MaiaEncoding.uci(candidate) == normalized.uci)
        .firstOrNull;
    if (chosen == null) {
      _clearPremoves();
      _emitGameFeedback(GameFeedbackEvent.invalid);
      return false;
    }
    if (!_commitClock(_playerColor, premove: true)) return false;
    _uciMoves.add(normalized.uci);
    _game.move(chosen);
    _finishNaturalGame();
    _emitAcceptedMoveFeedback(chosen);
    _positionHistory.add(_game.fen);
    _recordClockSnapshot();
    _syncGameBoard();
    return true;
  }

  String _samplingGameId = SamplingCapture.newId();
  DateTime? _samplingStartedAt;

  Map<String, Object?> _samplingGameSummary() => {
    'playerIsWhite': _playerIsWhite,
    'elo': _elo,
    'result': naturalGameResult(_game) ?? _forcedResult ?? '*',
    'opening': OpeningNames.identifyPositions(_positionHistory),
    'timeControl': _clockEnabled ? '$_baseMinutes+$_incrementSeconds' : '-',
    'startedAt': _samplingStartedAt?.toUtc().toIso8601String(),
  };

  void _updateSamplingGame() {
    final capture = SamplingCapture.instance;
    if (capture.enabled || capture.hasStorage) {
      capture.updateGame(_samplingGameId, _samplingGameSummary());
    }
  }

  Future<void> _playMaiaMove() async {
    if (_gameFinished ||
        _chessnutResetPending ||
        _isPlayerTurn ||
        _clockPaused ||
        _reviewOpen ||
        _engineThinking) {
      return;
    }
    if (_chessnutGameActive && !_chessnutReady) {
      if (mounted) {
        setState(() => _status = _PlayMessage.reconnectChessnut);
      }
      return;
    }
    final generation = _gameGeneration;
    CapturedDecision? capture;
    final thinkingTimer = (widget.clockFactory?.call() ?? Stopwatch())..start();
    setState(() {
      _engineThinking = true;
      _maiaFailed = false;
    });
    try {
      final positions = List<String>.unmodifiable([
        ..._gameHistoryPrefix,
        ..._positionHistory,
      ]);
      final tokens = MaiaEncoding.historicalTokens(
        positions,
        useMoveHistory: _gameUseMoveHistory,
      );
      capture = SamplingCapture.instance.begin(
        gameId: _samplingGameId,
        game: SamplingCapture.instance.enabled ? _samplingGameSummary() : null,
        generation: generation,
        ply: _uciMoves.length,
        fen: _game.fen,
        positions: positions,
        prefix: _gameHistoryPrefix,
        history: _gameUseMoveHistory,
        elo: _elo,
        tokens: tokens,
        backend: widget.maiaEvaluator == null
            ? 'onnx-android'
            : 'injected-evaluator',
      );
      final response = widget.maiaEvaluator != null
          ? await widget.maiaEvaluator!(positions, _elo)
          : await MaiaInferenceQueue.predict(
              {'tokens': tokens, 'selfElo': _elo, 'opponentElo': _elo},
              replaceableScope: _gameInferenceScope,
              capture: capture,
            );
      if (widget.maiaEvaluator != null) capture?.output(response);
      if (!mounted || generation != _gameGeneration || _gameFinished) return;
      if (response == null ||
          response.length != 4352 ||
          response.any((v) => !v.isFinite)) {
        capture?.finish('invalid-output');
        throw StateError('Maia returned an invalid policy vector.');
      }
      final logits = response.toList(growable: false);
      final legalMoves = _game.moves({'asObjects': true}).cast<chess.Move>();
      final sampling = _gameSampling.forFen(_game.fen);
      final move = MaiaEncoding.sampleLegalMove(
        _game,
        legalMoves,
        logits,
        temperature: sampling.temperature,
        topP: sampling.topP,
        onSample: capture == null
            ? null
            : (trace) => capture!.sampling({
                ...trace,
                'configuredTemperature': _gameSampling.temperature,
                'configuredTopP': _gameSampling.topP,
                'maxOpeningVariety': _gameSampling.maxOpeningVariety,
                'openingVarietyApplied': sampling.opening,
                'fullMoveNumber': sampling.moveNumber,
              }),
      );
      if (_humanTiming) {
        final target = sampleHumanMoveTime(
          _timingRandom,
          baseSeconds: _clockEnabled ? _baseMinutes * 60 : null,
          incrementSeconds: _incrementSeconds,
        );
        final remaining = target - thinkingTimer.elapsed;
        if (remaining > Duration.zero) await Future<void>.delayed(remaining);
      }
      if (!mounted || generation != _gameGeneration || _gameFinished) return;
      if (!_commitClock(_game.turn)) {
        capture?.finish('clock-expired');
        return;
      }
      final maiaUci = MaiaEncoding.uci(move);
      _uciMoves.add(maiaUci);
      _game.move(move);
      capture?.finish('committed', committedFen: _game.fen, move: maiaUci);
      final naturalResult = _finishNaturalGame();
      _emitAcceptedMoveFeedback(move);
      _positionHistory.add(_game.fen);
      _recordClockSnapshot();
      // A multi-premove board already shows the queued destination. Resolve
      // the next premove before publishing a position, or Chessground animates
      // those pieces back to the real position and out to the plan again.
      final deferBoardUpdate =
          _multiplePremoves && !_chessnutGameActive && !_game.game_over;
      if (!deferBoardUpdate) _syncGameBoard();
      if (_chessnutGameActive) {
        // Persist guidance with the committed move even if the app pauses
        // while the check alert is waiting for Bluetooth completion.
        _pendingPhysicalMaiaMove = maiaUci;
        await _soundChessnutCheckAlert();
        if (!mounted || generation != _gameGeneration) return;
        setState(() {
          _engineThinking = false;
          _status = _PlayMessage.makeMaiaLitMove;
        });
        if (_boardKind == BoardKind.squareOff && _genericBoards) {
          await _sendMotorMove(maiaUci);
          return;
        }
        await _setChessnutLeds([
          maiaUci.substring(0, 2),
          maiaUci.substring(2, 4),
        ]);
        if (!mounted || generation != _gameGeneration) return;
        _startChessnutLedRefresh();
        if (!mounted || generation != _gameGeneration) return;
        unawaited(_saveGameState());
        final observed = _chessnutPosition;
        if (observed != null) _queueChessnutPosition(observed);
        return;
      }
      final premovePlayed = await _playQueuedPremove();
      if (!mounted || generation != _gameGeneration) return;
      // Successful premoves publish their resulting position themselves.
      // Empty/invalid queues must instead reveal the real board immediately.
      if (deferBoardUpdate && !premovePlayed) _syncGameBoard();
      setState(() {
        _engineThinking = false;
        _status =
            (_game.game_over ? _resultText() : naturalResult) ??
            (premovePlayed
                ? _PlayMessage.gameInProgress
                : _PlayMessage.yourMove);
      });
      unawaited(_saveGameState());
      if (_game.game_over) _scheduleGameConclusion();
      if (shouldRequestMaiaReply(
        premovePlayed: premovePlayed,
        gameOver: _game.game_over,
      )) {
        unawaited(_playMaiaMove());
      }
    } catch (error, stackTrace) {
      capture?.finish(
        error is TimeoutException ? 'timeout' : 'error',
        error: error.runtimeType.toString(),
      );
      if (!mounted || generation != _gameGeneration) return;
      unawaited(AppDiagnostics.record('maia-game', error, stackTrace));
      setState(() {
        _engineThinking = false;
        _maiaFailed = true;
        _status = _PlayMessage.maiaErrorPleaseRetry;
      });
      _pauseGame();
      unawaited(_saveGameState());
    } finally {
      capture?.finish('cancelled-or-stale');
    }
  }

  _PlayMessage _resultText() {
    final naturalResult = naturalGameResult(_game);
    if (naturalResult != null) {
      if (_game.in_checkmate) {
        return _game.turn == _playerColor
            ? _PlayMessage.checkmateMaiaWins
            : _PlayMessage.checkmateYouWin;
      }
      return _PlayMessage.drawResult;
    }
    if (_forcedResult != null) {
      if (_forcedResult == '1/2-1/2') {
        return _game.header['Termination'] == 'Time forfeit'
            ? _PlayMessage.timeoutInsufficientMaterial
            : _PlayMessage.drawByAgreement;
      }
      return _forcedResult == '1-0'
          ? (_playerIsWhite ? _PlayMessage.youWin : _PlayMessage.maiaWins)
          : (_playerIsWhite ? _PlayMessage.maiaWins : _PlayMessage.youWin);
    }
    return _PlayMessage.gameEnded;
  }

  _PlayMessage? _finishNaturalGame() {
    final result = naturalGameResult(_game);
    if (result == null) return null;
    _clockTimer?.cancel();
    _forcedResult = null;
    _game.set_header(['Result', result]);
    if (_resetDialogOpen) _resetDialogRevision.value++;
    return _resultText();
  }

  Future<void> _offerDraw() async {
    if (_startingGame) return;
    if (!_canOfferDraw) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n(context).offerDrawQuestion),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n(context).cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n(context).offerDraw),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || !_canOfferDraw) return;

    final fen = _game.fen;
    final generation = _gameGeneration;
    final request = _drawOfferRequest = Object();
    setState(() {
      _drawOfferEvaluating = true;
      _lastDrawOfferFen = fen;
      _status = _PlayMessage.consideringDraw;
    });
    unawaited(_saveGameState());

    try {
      final review = widget.drawEvaluator != null
          ? await widget.drawEvaluator!(fen)
          : await StockfishAnalyzer.instance.evaluate(
              fen,
              scope: _gameInferenceScope,
              background: true,
            );
      if (!mounted || !identical(request, _drawOfferRequest)) return;
      if (generation != _gameGeneration || fen != _game.fen || _gameFinished) {
        setState(() {
          _drawOfferEvaluating = false;
          if (fen == _game.fen && !_gameFinished) _lastDrawOfferFen = null;
        });
        unawaited(_saveGameState());
        return;
      }
      final accepted = shouldMaiaAcceptDraw(
        fen: fen,
        maiaIsWhite: !_playerIsWhite,
        whiteEvaluation: review.evaluation,
        whiteMate: review.mate,
      );
      if (!accepted) {
        setState(() {
          _drawOfferEvaluating = false;
          _status = _PlayMessage.maiaDeclinedDraw;
        });
        unawaited(_saveGameState());
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n(context).maiaDeclinedDraw)));
        return;
      }

      _tickClock();
      if (_gameFinished) return;
      _pauseGame();
      _gameGeneration++;
      _gameInferenceScope.invalidate();
      _clockTimer?.cancel();
      _stopChessnutLedRefresh();
      setState(() {
        _drawOfferEvaluating = false;
        _forcedResult = '1/2-1/2';
        _game.set_header([
          'Result',
          '1/2-1/2',
          'Termination',
          'Draw by agreement',
        ]);
        _status = _PlayMessage.drawByAgreement;
      });
      _syncGameBoard(animate: false, resetPremove: true);
      if (_chessnutGameActive) unawaited(_setChessnutLeds(const []));
      unawaited(_saveGameState());
      _scheduleGameConclusion();
    } catch (error, stackTrace) {
      if (!mounted || !identical(request, _drawOfferRequest)) return;
      if (generation != _gameGeneration || fen != _game.fen || _gameFinished) {
        setState(() {
          _drawOfferEvaluating = false;
          if (fen == _game.fen && !_gameFinished) _lastDrawOfferFen = null;
        });
        unawaited(_saveGameState());
        return;
      }
      unawaited(
        AppDiagnostics.record('draw-offer-evaluation', error, stackTrace),
      );
      setState(() {
        _drawOfferEvaluating = false;
        _lastDrawOfferFen = null;
        _status = _PlayMessage.couldNotEvaluateDraw;
      });
      unawaited(_saveGameState());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n(context).couldNotEvaluateDraw)),
      );
    }
  }

  Future<void> _resign() async {
    if (_startingGame) return;
    if (!_started || _gameFinished || _engineThinking || _drawOfferEvaluating) {
      return;
    }
    final generation = _gameGeneration;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n(context).resignGameQuestion),
        content: Text(l10n(context).resignEndsImmediately),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n(context).cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n(context).resign),
          ),
        ],
      ),
    );
    if (confirmed != true ||
        !mounted ||
        generation != _gameGeneration ||
        _gameFinished) {
      return;
    }
    _tickClock();
    if (_gameFinished) return;
    _pauseGame();
    final result = _playerIsWhite ? '0-1' : '1-0';
    _gameGeneration++;
    _gameInferenceScope.invalidate();
    _clockTimer?.cancel();
    _stopChessnutLedRefresh();
    setState(() {
      _forcedResult = result;
      _chessnutResetPending = false;
      _game.set_header(['Result', result, 'Termination', 'Player resigned']);
      _status = _PlayMessage.youResigned;
    });
    _syncGameBoard(animate: false, resetPremove: true);
    if (_chessnutGameActive) unawaited(_setChessnutLeds(const []));
    unawaited(_saveGameState());
    _scheduleGameConclusion();
  }

  Future<void> _goHome() async {
    if (_startingGame || _clearingGameSession) return;
    // A lifecycle autosave after clear() would create a new ID for this same
    // game. Keep autosaves suspended until Home has stopped owning the game.
    _clearingGameSession = true;
    try {
      _cancelBoardInteractions();
      _boardSetupConfirmed = false;
      _pauseGame();
      _savedAsIncomplete = !_gameFinished;
      _updateSamplingGame();
      final snapshot = _gameSnapshot();
      await ActiveSessionStore.save(snapshot);
      await ActiveSessionStore.clear();
      if (!mounted) return;
      _gameGeneration++;
      _gameInferenceScope.invalidate();
      _clockTimer?.cancel();
      _stopChessnutLedRefresh();
      if (_chessnutGameActive) await _setChessnutLeds(const []);
      setState(() {
        _started = false;
        _settingsOpen = false;
        _engineThinking = false;
        _drawOfferEvaluating = false;
        _lastDrawOfferFen = null;
        _chessnutGameActive = false;
        _pendingPhysicalMaiaMove = null;
        _chessnutTakebackRestoreActive = false;
        _chessnutResetPending = false;
        _lastChessnutIllegalPosition = null;
        _timePreset = _useChessnutGo
            ? TimePreset.unlimited
            : _preferredTimePreset;
        _customMinutes = _preferredCustomMinutes;
        _customIncrement = _preferredCustomIncrement;
        _status = _PlayMessage.chooseSettings;
      });
      _recentGamesPosition = null;
      _syncGameBoard(animate: false, resetPremove: true);
    } finally {
      _clearingGameSession = false;
    }
  }

  Future<bool> _confirmEraseCurrentGame() async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l10n(context).leaveCurrentGame),
          content: Text(l10n(context).yourGameWillBeKeptInRecentGames),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n(context).cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n(context).continueAction),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _requestHome({bool returnToRecentGames = false}) async {
    if (_startingGame || _leavingGame) return;
    _leavingGame = true;
    try {
      if (!_gameFinished) {
        final confirmed = await _confirmEraseCurrentGame();
        if (!confirmed || !mounted) return;
      }
      if (!mounted) return;
      final recentPosition = returnToRecentGames ? _recentGamesPosition : null;
      await _goHome();
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
      if (recentPosition != null) {
        unawaited(_showRecentGames(position: recentPosition));
      }
    } catch (error, stackTrace) {
      _handleStorageFailure(error, stackTrace);
    } finally {
      _leavingGame = false;
    }
  }

  late final _boardReset = BoardResetConfirmation(
    elapsed: widget.boardResetElapsed,
  );
  final _resetDialogRevision = ValueNotifier<int>(0);
  BuildContext? _resetDialogContext;
  bool _resetDialogOpen = false;
  bool _resetDialogAccepting = false;
  bool _resetDialogHardware = false;
  Timer? _resetExpiryTimer;

  void _disarmBoardReset() {
    _boardReset.disarm();
    _resetExpiryTimer?.cancel();
    if (mounted) _resetDialogRevision.value++;
  }

  void _onBoardNewGame({required String connectionSession}) {
    if (!mounted ||
        !_started ||
        !_useChessnutGo ||
        !_chessnutReady ||
        _storageBlocked ||
        _startingGame ||
        _resetDialogAccepting ||
        _chessnutResetPending) {
      return;
    }
    final press = _boardReset.press(
      generation: _gameGeneration,
      connection: connectionSession,
    );
    if (press == BoardResetPress.ignored) return;
    if (press == BoardResetPress.confirmed) {
      final dialog = _resetDialogContext;
      if (_resetDialogOpen && dialog != null) {
        _resetDialogAccepting = true;
        Navigator.of(dialog).pop(true);
      }
      return;
    }
    _resetDialogHardware = true;
    _resetExpiryTimer?.cancel();
    _resetExpiryTimer = Timer(
      BoardResetConfirmation.window + const Duration(milliseconds: 1),
      () {
        if (mounted) _resetDialogRevision.value++;
      },
    );
    _resetDialogRevision.value++;
    if (!_resetDialogOpen) unawaited(_requestNewGame(fromBoard: true));
  }

  Future<void> _requestNewGame({bool fromBoard = false}) async {
    if (_storageBlocked || _startingGame || _resetDialogOpen) return;
    final generation = _gameGeneration;
    _resetDialogOpen = true;
    _resetDialogAccepting = false;
    if (!fromBoard) _resetDialogHardware = false;
    bool confirmed;
    try {
      confirmed =
          await showDialog<bool>(
            context: context,
            builder: (dialogContext) {
              _resetDialogContext = dialogContext;
              return ValueListenableBuilder<int>(
                valueListenable: _resetDialogRevision,
                builder: (context, _, _) {
                  final completed = _gameFinished;
                  return AlertDialog(
                    scrollable: true,
                    title: Text(
                      completed
                          ? l10n(context).startANewGame
                          : l10n(context).resetGameQuestion,
                    ),
                    content: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          completed
                              ? l10n(context)
                                    .yourCompletedGameWillRemainInRecentGames
                              : l10n(context).thisGameWillBePermanentlyErased,
                        ),
                        if (_resetDialogHardware) ...[
                          const SizedBox(height: 12),
                          Text(
                            _boardReset.armed
                                ? l10n(context).boardNewGameConfirmInstruction
                                : l10n(context).boardNewGameConfirmationExpired,
                          ),
                        ],
                      ],
                    ),
                    actions: [
                      TextButton(
                        onPressed: () {
                          _disarmBoardReset();
                          Navigator.pop(dialogContext, false);
                        },
                        child: Text(l10n(context).cancel),
                      ),
                      FilledButton(
                        onPressed: () {
                          if (_resetDialogAccepting) return;
                          _resetDialogAccepting = true;
                          Navigator.pop(dialogContext, true);
                        },
                        child: Text(
                          completed
                              ? l10n(context).startNewGame
                              : l10n(context).reset,
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          ) ??
          false;
    } finally {
      _resetDialogContext = null;
      _resetDialogOpen = false;
      _resetDialogAccepting = false;
      _disarmBoardReset();
    }
    if (!confirmed || !mounted || generation != _gameGeneration) {
      if (mounted && _gameFinished) {
        _scheduleGameConclusion(playFeedback: false);
      }
      return;
    }
    final wasRunning = !_clockPaused && !_gameFinished;
    _pauseGame();
    // Supersede old inference before storage yields; a completion must never
    // race the discard and mutate the snapshot being reset.
    _gameGeneration++;
    _gameInferenceScope.invalidate();
    _clearPremoves();
    _drawOfferRequest = null;
    _stopChessnutLedRefresh();
    setState(() {
      _startingGame = true;
      _engineThinking = false;
      _drawOfferEvaluating = false;
    });
    try {
      // A game can finish while the confirmation is open. Never erase a result.
      if (_gameFinished) {
        await _saveGameState(allowDuringStart: true);
        // The in-place Chessnut start below archives this completed checkpoint
        // while creating the new identity. Avoid archiving/clearing it twice.
        if (!_chessnutGameActive || _boardKind != BoardKind.chessnut) {
          await ActiveSessionStore.startNew();
        }
      } else {
        await ActiveSessionStore.discardActive();
      }
    } catch (error, stackTrace) {
      _handleStorageFailure(error, stackTrace);
      if (wasRunning && mounted && _gameCanRun) {
        setState(() => _startingGame = false);
        _resumeGame();
      }
      return;
    } finally {
      if (mounted) setState(() => _startingGame = false);
    }
    if (!mounted) return;
    if (_chessnutGameActive && _boardKind == BoardKind.chessnut) {
      _cancelBoardInteractions();
      _physicalMoveInProgress = false;
      _queuedChessnutPosition = null;
      await _startGame(archiveCurrent: false, resetChessnutBoard: true);
      return;
    }
    if (_chessnutGameActive) {
      _boardSetupConfirmed = false;
      _cancelBoardInteractions();
      _physicalMoveInProgress = false;
      _queuedChessnutPosition = null;
      _stopChessnutLedRefresh();
      setState(() {
        _game = chess.Chess();
        _positionHistory
          ..clear()
          ..add(_game.fen);
        _uciMoves.clear();
        _takebackVariations.clear();
        _mainlineAnnotations.clear();
        _pgnComments = null;
        _reviewVariationSnapshot = null;
        _forcedResult = null;
        _naturalGameOver = false;
        _savedAsIncomplete = false;
        _importedPgn = false;
        _resultDialogShown = false;
        _viewedPly = null;
        _started = false;
        _recentGamesPosition = null;
        _engineThinking = false;
        _drawOfferEvaluating = false;
        _lastDrawOfferFen = null;
        _chessnutGameActive = false;
        _pendingPhysicalMaiaMove = null;
        _chessnutTakebackRestoreActive = false;
        _chessnutResetPending = false;
        _lastChessnutIllegalPosition = null;
        _timePreset = _useChessnutGo
            ? TimePreset.unlimited
            : _preferredTimePreset;
        _customMinutes = _preferredCustomMinutes;
        _customIncrement = _preferredCustomIncrement;
        _status = _PlayMessage.chooseSettings;
      });
      _syncGameBoard(animate: false, resetPremove: true);
      await _setChessnutLeds(const []);
      if (!mounted) return;
      final position = _chessnutPosition;
      if (position != null) _queueChessnutPosition(position);
      return;
    }
    await _startGame(archiveCurrent: false);
  }

  Future<void> _takeBack() async {
    if (_startingGame) return;
    if (_genericBoards &&
        _chessnutGameActive &&
        _boardKind == BoardKind.squareOff) {
      _boardFailure(
        StateError('Square Off motor history cannot safely take back'),
        StackTrace.current,
      );
      return;
    }
    _cancelBoardInteractions();
    if (!_started || !_canTakeBack) return;
    final chessnutTakeback = _chessnutGameActive;
    // Legacy records may lack the target snapshot. Retain current clock values
    // from before undo changes the side to move; do not charge the other side.
    final fallbackClock = ClockSnapshot(
      _liveMillis(chess.Color.WHITE),
      _liveMillis(chess.Color.BLACK),
    );
    final observed = _chessnutPosition;
    _gameGeneration++;
    _gameInferenceScope.invalidate();
    final generation = _gameGeneration;
    if (chessnutTakeback) _stopChessnutLedRefresh();
    final plies = chessnutTakeback
        ? (_engineThinking ? 1 : min(2, _uciMoves.length))
        : !_isPlayerTurn
        ? 1
        : min(2, _uciMoves.length);
    final history = _game
        .getHistory({'verbose': true})
        .cast<Map<String, dynamic>>()
        .map((move) => move['san'] as String)
        .toList(growable: false);
    final basePly = max(0, history.length - plies);
    final removedSan = history.skip(basePly).toList(growable: false);
    if (removedSan.isNotEmpty) {
      final nested = _takebackVariations
          .where(
            (variation) =>
                variation.basePly > basePly &&
                variation.basePly < _positionHistory.length &&
                PgnVariationExporter._samePosition(
                  variation.baseFen,
                  _positionHistory[variation.basePly],
                ),
          )
          .toList(growable: false);
      _takebackVariations.removeWhere(nested.contains);
      _takebackVariations.add(
        RecordedVariation(
          basePly: basePly,
          baseFen: _positionHistory[basePly],
          sanMoves: removedSan,
          annotations: _mainlineAnnotations
              .skip(basePly)
              .map(PgnClockExporter.withoutClockTags)
              .toList(),
          children: nested,
        ),
      );
    }
    for (var i = 0; i < plies; i++) {
      _game.undo();
      _uciMoves.removeLast();
      _positionHistory.removeLast();
      if (_clockHistory.length > 1) _clockHistory.removeLast();
      if (_mainlineAnnotations.isNotEmpty) _mainlineAnnotations.removeLast();
    }
    final clock = _clockHistory.lastOrNull ?? fallbackClock;
    setState(() {
      _whiteMillis = clock.whiteMillis;
      _blackMillis = clock.blackMillis;
      _turnStartedAt = _clockEnabled
          ? ((widget.clockFactory?.call() ?? Stopwatch())..start())
          : null;
      _engineThinking = false;
      _forcedResult = null;
      _viewedPly = null;
      _game.set_header(['Result', '*']);
      _clockPaused = false;
      _maiaFailed = false;
      _pendingPhysicalMaiaMove = null;
      _chessnutTakebackRestoreActive = chessnutTakeback;
      _lastChessnutIllegalPosition = null;
      _status = chessnutTakeback
          ? _PlayMessage.restoreLitSquares
          : _PlayMessage.moveTakenBack;
    });
    _syncGameBoard(animate: false, resetPremove: true);
    if (_clockEnabled) {
      _clockTimer?.cancel();
      _clockTimer = Timer.periodic(
        const Duration(milliseconds: 200),
        (_) => _tickClock(),
      );
    }
    if (chessnutTakeback) {
      final target = ChessnutProtocol.pieceMapFromFen(_game.fen);
      final mismatch = observed == null
          ? target.keys.toList(growable: false)
          : ChessnutProtocol.mismatchSquares(observed, target);
      await _setChessnutLeds(mismatch);
      if (!mounted || generation != _gameGeneration || !_chessnutGameActive) {
        return;
      }
      if (mismatch.isEmpty) {
        setState(() {
          _chessnutTakebackRestoreActive = false;
          _status = _isPlayerTurn
              ? _PlayMessage.takebackCompleteYourMove
              : _PlayMessage.takebackCompleteThinking;
        });
        if (!_isPlayerTurn && !_engineThinking) unawaited(_playMaiaMove());
      } else {
        _startChessnutLedRefresh();
      }
    }
    unawaited(_saveGameState());
  }

  Future<void> _copyPgn() async {
    await Clipboard.setData(
      ClipboardData(
        text: _includePgnAnalysis
            ? _exportPgn()
            : await PgnFiles._withoutAnalysis(_exportPgn()),
      ),
    );
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n(context).pgnCopied)));
    }
  }

  Future<void> _copyCurrentFen() async {
    await Clipboard.setData(ClipboardData(text: _game.fen));
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n(context).fenCopied)));
    }
  }

  Future<void> _showGameMenu() async {
    if (_drawOfferEvaluating) return;
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(CupertinoIcons.arrow_2_squarepath),
                title: Text(l10n(context).flipBoard),
                onTap: () => Navigator.pop(context, 'flip'),
              ),
              ListTile(
                leading: const Icon(Icons.analytics_outlined),
                title: Text(l10n(context).analysisBoard),
                onTap: () => Navigator.pop(context, 'analysis'),
              ),
              if (_canOfferDraw)
                ListTile(
                  leading: const Icon(Icons.handshake_outlined),
                  title: Text(l10n(context).offerDraw),
                  onTap: () => Navigator.pop(context, 'draw'),
                ),
              ListTile(
                enabled:
                    !_gameFinished && !_engineThinking && !_drawOfferEvaluating,
                leading: const Icon(Icons.flag_outlined),
                title: Text(l10n(context).resign),
                onTap:
                    !_gameFinished && !_engineThinking && !_drawOfferEvaluating
                    ? () => Navigator.pop(context, 'resign')
                    : null,
              ),
              ListTile(
                enabled: _canTakeBack,
                leading: const Icon(CupertinoIcons.arrow_uturn_left),
                title: Text(l10n(context).takeBackMove),
                onTap: _canTakeBack
                    ? () => Navigator.pop(context, 'takeback')
                    : null,
              ),
              ListTile(
                leading: const Icon(Icons.refresh),
                title: Text(
                  _gameFinished
                      ? l10n(context).newGame
                      : l10n(context).resetGame,
                ),
                onTap: () => Navigator.pop(context, 'new'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'flip':
        setState(() => _boardFlipped = !_boardFlipped);
        unawaited(_saveGameState());
      case 'analysis':
        await _analyzeGame();
      case 'draw':
        await _offerDraw();
      case 'resign':
        await _resign();
      case 'takeback':
        await _takeBack();
      case 'new':
        await _requestNewGame();
    }
  }

  void _scheduleGameConclusion({bool playFeedback = true}) {
    if (_pendingMotorPromotion != null) return;
    if (_resetDialogOpen) {
      _resetDialogRevision.value++;
      return;
    }
    if (!_gameFinished || _resultDialogShown) return;
    _resultDialogShown = true;
    if (playFeedback && !_chessnutGameActive) {
      final generation = _gameGeneration;
      _gameEndFeedbackTimer?.cancel();
      _gameEndFeedbackTimer = Timer(const Duration(milliseconds: 500), () {
        if (!mounted || generation != _gameGeneration || !_gameFinished) return;
        _emitGameFeedback(GameFeedbackEvent.gameEnd);
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _gameFinished) unawaited(_showGameConclusion());
    });
  }

  Future<void> _showGameConclusion() async {
    final result =
        naturalGameResult(_game) ??
        _forcedResult ??
        _game.header['Result']?.toString() ??
        '*';
    final action = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        key: const ValueKey('game-conclusion-dialog'),
        title: Text(switch (result) {
          '1-0' => l10n(context).whiteIsVictorious,
          '0-1' => l10n(context).blackIsVictorious,
          '1/2-1/2' => l10n(context).theGameIsADraw,
          _ => l10n(context).theGameHasEnded,
        }),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, 'analysis'),
            child: Text(l10n(context).analysisBoard),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, 'rematch'),
            child: Text(l10n(context).rematch),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (action == 'rematch') {
      if (_chessnutGameActive) {
        await _goHome();
        final position = _chessnutPosition;
        if (position != null) _queueChessnutPosition(position);
      } else {
        await _startGame();
      }
    } else if (action == 'analysis') {
      await _analyzeGame();
    }
  }

  Future<void> _analyzeGame() async {
    if (_startingGame || _storageBlocked) return;
    _pauseGame();
    _updateSamplingGame();
    _reviewOpen = true;
    final moves = _game
        .getHistory({'verbose': true})
        .cast<Map<String, dynamic>>()
        .map((move) => move['san'] as String)
        .toList(growable: false);
    final plyCount = min(_uciMoves.length, moves.length);
    final session = AnalysisSession(
      positions: List.unmodifiable(_positionHistory.take(plyCount + 1)),
      uciMoves: List.unmodifiable(_uciMoves.take(plyCount)),
      sanMoves: List.unmodifiable(moves.take(plyCount)),
      pgn: _exportPgn(),
    );
    final initialVariations = List<RecordedVariation>.unmodifiable(
      _takebackVariations,
    );
    _reviewUseMoveHistory = _gameUseMoveHistory;
    _reviewHistoryPrefix = _gameHistoryPrefix;
    await _saveReviewState(
      session,
      _playerIsWhite,
      session.positions.last,
      false,
      PgnVariationExporter.parseTree(session.pgn),
    );
    if (!mounted) return;
    _reviewOpen = true;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => ReviewPage(
          positions: session.positions,
          useMoveHistory: _reviewUseMoveHistory,
          historyPrefix: _reviewHistoryPrefix,
          uciMoves: session.uciMoves,
          sanMoves: session.sanMoves,
          playerIsWhite: _playerIsWhite,
          pgn: session.pgn,
          initialVariations: initialVariations,
          maiaElo: _analysisElo,
          secondMaiaElo: _secondMaiaEnabled ? _secondMaiaElo : null,
          gameAnalysisQuality: _gameAnalysisQuality,
          initialCurrentFen: session.positions.last,
          title: l10n(context).analysisBoard,
          returnToGame: !_gameFinished,
          onSessionChanged: (fen, flipped, variations, pgn) =>
              _handleReviewSessionChanged(
                session,
                _playerIsWhite,
                fen,
                flipped,
                variations,
                pgn,
              ),
          onHome: _goHome,
        ),
      ),
    );
    _reviewOpen = false;
    _resumeGame();
    unawaited(_saveGameState());
  }

  String _exportPgn() {
    final moves = _game
        .getHistory({'verbose': true})
        .cast<Map<String, dynamic>>()
        .map((move) => move['san'] as String)
        .toList(growable: false);
    final pgn = PgnVariationExporter.export(
      _game.pgn(),
      moves,
      _takebackVariations,
      mainPositions: _positionHistory,
      mainAnnotations: _mainlineAnnotations,
      startingComments: _pgnComments,
      preserveEmptyMainline: true,
    );
    return PgnClockExporter.export(
      pgn,
      history: _clockHistory,
      baseSeconds: _clockEnabled ? _baseMinutes * 60 : null,
      incrementSeconds: _incrementSeconds,
    );
  }

  @override
  Widget build(BuildContext context) {
    final showingSettings = !_started && _settingsOpen;
    // The sidebar adds 8 dp above and below the board. Android system bars
    // must leave room for that padding as well as the minimum 160 dp grid;
    // otherwise use the full-size scrolling layout below.
    final sidebar =
        _started &&
        _useBoardSidebar(context) &&
        MediaQuery.sizeOf(context).height -
                MediaQuery.paddingOf(context).vertical -
                16 >=
            160;
    final wideHome = _useAdaptiveColumns(MediaQuery.sizeOf(context));
    final gameAppBar = AppBar(
      automaticallyImplyLeading: false,
      leading: showingSettings
          ? IconButton(
              key: const ValueKey('settings-back-button'),
              onPressed: () => setState(() => _settingsOpen = false),
              icon: const Icon(Icons.arrow_back),
              tooltip: l10n(context).back,
            )
          : _started
          ? IconButton(
              key: const ValueKey('game-home-button'),
              onPressed: _startingGame ? null : _requestHome,
              icon: const Icon(Icons.home_outlined),
              tooltip: l10n(context).home,
            )
          : null,
      title: Text(
        _started
            ? ''
            : showingSettings
            ? l10n(context).settings
            : 'Mobile Maia',
      ),
      actions: [
        if (!_started && !showingSettings)
          IconButton(
            onPressed: _showAbout,
            icon: const Icon(Icons.info_outline),
            tooltip: l10n(context).about,
          ),
        if (_started) ...[
          if (_chessnutGameActive)
            IconButton(
              key: const ValueKey('chessnut-status-button'),
              onPressed: _showChessnutPanel,
              icon: Icon(
                _chessnutReady
                    ? Icons.bluetooth_connected
                    : Icons.bluetooth_disabled,
              ),
              tooltip: l10n(context).chessnutStatus,
            ),
          IconButton(
            key: const ValueKey('new-game-button'),
            onPressed: _storageBlocked || _startingGame
                ? null
                : _requestNewGame,
            icon: const Icon(Icons.refresh),
            tooltip: _gameFinished
                ? l10n(context).newGame
                : l10n(context).resetGame,
          ),
          PopupMenuButton<String>(
            key: const ValueKey('game-share-menu'),
            tooltip: l10n(context).shareAndExport,
            icon: const Icon(Icons.more_vert),
            onSelected: (value) async {
              if (value == 'pgn') await _copyPgn();
              if (value == 'fen') await _copyCurrentFen();
              if (value == 'save') {
                if (context.mounted) {
                  await PgnFiles.export(
                    context,
                    _exportPgn(),
                    includeAnalysis: _includePgnAnalysis,
                  );
                }
              }
              if (value == 'share') {
                if (context.mounted) {
                  await PgnFiles.export(
                    context,
                    _exportPgn(),
                    share: true,
                    includeAnalysis: _includePgnAnalysis,
                  );
                }
              }
            },
            itemBuilder: (_) => [
              PgnAnalysisExportOption<String>(
                initialValue: _includePgnAnalysis,
                onChanged: (value) => _includePgnAnalysis = value,
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'save',
                child: ListTile(
                  leading: Icon(Icons.save_alt),
                  title: Text(l10n(context).savePgnFile),
                ),
              ),
              PopupMenuItem(
                value: 'share',
                child: ListTile(
                  leading: Icon(Icons.share_outlined),
                  title: Text(l10n(context).sharePgn),
                ),
              ),
              PopupMenuItem(
                value: 'pgn',
                child: ListTile(
                  leading: Icon(Icons.description_outlined),
                  title: Text(l10n(context).copyPgn),
                ),
              ),
              PopupMenuItem(
                value: 'fen',
                child: ListTile(
                  leading: Icon(Icons.content_copy),
                  title: Text(l10n(context).copyFen),
                ),
              ),
            ],
          ),
        ],
      ],
    );
    final page = Scaffold(
      appBar: sidebar ? null : gameAppBar,
      persistentFooterButtons: _storageFailed ? [_storageWarning()] : null,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (!_started) {
              if (_settingsOpen) {
                return AbsorbPointer(
                  absorbing: _resettingSettings,
                  child: _settingsView(),
                );
              }
              if (wideHome) {
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1100),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Row(
                        key: const ValueKey('adaptive-home'),
                        children: [
                          Expanded(
                            flex: 3,
                            child: SingleChildScrollView(
                              child: _setupCard(
                                includeShortcuts: false,
                                compact: constraints.maxHeight < 500,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            flex: 2,
                            child: SingleChildScrollView(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size.fromHeight(52),
                                    ),
                                    key: const ValueKey('home-analysis-board'),
                                    onPressed:
                                        _initialized &&
                                            !_storageBlocked &&
                                            !_startingGame
                                        ? _openAnalysisBoard
                                        : null,
                                    icon: const Icon(Icons.analytics_outlined),
                                    label: Text(l10n(context).analysisBoard),
                                  ),
                                  const SizedBox(height: 12),
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size.fromHeight(52),
                                    ),
                                    onPressed: _showRecentGames,
                                    icon: const Icon(Icons.history),
                                    label: Text(l10n(context).recentGames),
                                  ),
                                  const SizedBox(height: 12),
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size.fromHeight(52),
                                    ),
                                    key: const ValueKey('home-drills'),
                                    onPressed: _openDrills,
                                    icon: const Icon(Icons.fitness_center),
                                    label: Text(l10n(context).drills),
                                  ),
                                  const SizedBox(height: 20),
                                  Align(
                                    alignment: AlignmentDirectional.centerStart,
                                    child: OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        minimumSize: const Size(0, 48),
                                      ),
                                      key: const ValueKey(
                                        'home-settings-button',
                                      ),
                                      onPressed: () =>
                                          setState(() => _settingsOpen = true),
                                      icon: const Icon(Icons.settings_outlined),
                                      label: Text(l10n(context).settings),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: _setupCard(),
                  ),
                ),
              );
            }

            if (sidebar) {
              final rowHeight = max(
                44.0,
                MediaQuery.textScalerOf(context).scale(20) + 20,
              );
              final size = min(
                constraints.maxHeight - 16,
                constraints.maxWidth - _sidebarMinimum(context) - 28,
              ).clamp(80.0, double.infinity);
              Widget middle() => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _liveMoveStrip(),
                  if (_multiplePremoves &&
                      _premovesEnabled &&
                      !_chessnutGameActive)
                    _premoveStrip(),
                  if (_chessnutGameActive) ...[
                    const SizedBox(height: 6),
                    _chessnutStatusBanner(),
                  ],
                  if (_maiaFailed)
                    TextButton(
                      onPressed: () {
                        _maiaFailed = false;
                        _resumeGame();
                      },
                      child: Text(l10n(context).maiaErrorRetry),
                    )
                  else if (_engineThinking)
                    Text(l10n(context).maiaIsThinking),
                ],
              );
              return Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  key: const ValueKey('adaptive-game'),
                  children: [
                    SizedBox(width: size, height: size, child: _board()),
                    const SizedBox(width: 12),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, panel) {
                          final header = SizedBox(
                            height: 56,
                            child: gameAppBar,
                          );
                          final top = SizedBox(
                            height: rowHeight,
                            child: _playerInfoRow(
                              _topBoardColor,
                              _playerLabel(_topBoardColor),
                            ),
                          );
                          final bottom = SizedBox(
                            height: rowHeight,
                            child: _playerInfoRow(
                              _bottomBoardColor,
                              _playerLabel(_bottomBoardColor),
                            ),
                          );
                          final minimumMiddle =
                              40 +
                              (_chessnutGameActive
                                  ? _chessnutBannerHeight + 6
                                  : 0) +
                              (!_premoves.isEmpty ? 48 : 0);
                          if (panel.maxHeight <
                              56 + rowHeight * 2 + 56 + minimumMiddle) {
                            final recoveryFirst =
                                _chessnutGameActive &&
                                (!_chessnutReady ||
                                    _chessnutResetPending ||
                                    _pendingMotorPromotion != null);
                            return SingleChildScrollView(
                              child: Column(
                                children: [
                                  header,
                                  if (recoveryFirst) middle(),
                                  top,
                                  if (!recoveryFirst) middle(),
                                  bottom,
                                  _liveGameControls(),
                                ],
                              ),
                            );
                          }
                          return Column(
                            children: [
                              header,
                              top,
                              Expanded(
                                child: SingleChildScrollView(child: middle()),
                              ),
                              bottom,
                              _liveGameControls(),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
              );
            }
            final contentWidth = min(
              max(0.0, constraints.maxWidth - 24),
              560.0,
            );
            final contentHeight = max(0.0, constraints.maxHeight - 16);
            // Keep the live board fixed while moves alone scroll horizontally.
            final availableBoardSize = min(
              contentWidth,
              max(
                0.0,
                contentHeight -
                    (206 +
                        2 * _playerRowHeight +
                        max(
                              0,
                              MediaQuery.textScalerOf(context).scale(14) - 14,
                            ) *
                            1.5) -
                    (_multiplePremoves &&
                            _premovesEnabled &&
                            !_chessnutGameActive
                        ? 48
                        : 0) -
                    (_chessnutGameActive ? _chessnutBannerHeight + 6 : 0),
              ),
            );
            final constrainedLandscape =
                constraints.maxWidth > constraints.maxHeight;
            final useScrollableLayout =
                availableBoardSize <= 80 ||
                (constrainedLandscape && availableBoardSize < 160);
            final boardSize = useScrollableLayout
                ? (constrainedLandscape
                      ? contentWidth
                      : min(contentWidth, 81.0))
                : availableBoardSize;
            Widget portraitContent() => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: useScrollableLayout
                  ? MainAxisSize.min
                  : MainAxisSize.max,
              children: [
                _liveMoveStrip(),
                if (_multiplePremoves &&
                    _premovesEnabled &&
                    !_chessnutGameActive)
                  _premoveStrip(),
                if (_chessnutGameActive) ...[
                  const SizedBox(height: 6),
                  _chessnutStatusBanner(),
                ],
                const SizedBox(height: 6),
                _playerInfoRow(_topBoardColor, _playerLabel(_topBoardColor)),
                const SizedBox(height: 4),
                Center(
                  child: SizedBox(
                    width: boardSize,
                    height: boardSize,
                    child: _board(),
                  ),
                ),
                const SizedBox(height: 4),
                _playerInfoRow(
                  _bottomBoardColor,
                  _playerLabel(_bottomBoardColor),
                ),
                if (useScrollableLayout)
                  const SizedBox(height: 8)
                else
                  const Spacer(),
                if (_maiaFailed)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n(context).maiaErrorPleaseRetry,
                          maxLines: 1,
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          _maiaFailed = false;
                          _resumeGame();
                        },
                        child: Text(l10n(context).retry),
                      ),
                    ],
                  )
                else if (_engineThinking)
                  Text(
                    l10n(context).maiaIsThinking,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
                _liveGameControls(),
              ],
            );
            return Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Center(
                child: useScrollableLayout
                    ? SingleChildScrollView(
                        child: SizedBox(
                          width: contentWidth,
                          child: portraitContent(),
                        ),
                      )
                    : SizedBox(
                        width: contentWidth,
                        height: contentHeight,
                        child: portraitContent(),
                      ),
              ),
            );
          },
        ),
      ),
      bottomNavigationBar: !_started && !_settingsOpen && !wideHome
          ? SafeArea(
              top: false,
              child: SizedBox(
                height: 56,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: OutlinedButton.icon(
                      key: const ValueKey('home-settings-button'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        textStyle: const TextStyle(fontSize: 16),
                      ),
                      onPressed: () => setState(() => _settingsOpen = true),
                      icon: const Icon(Icons.settings_outlined),
                      label: Text(l10n(context).settings),
                    ),
                  ),
                ),
              ),
            )
          : null,
    );
    return PopScope<void>(
      canPop: !showingSettings && !_started,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (showingSettings) {
          setState(() => _settingsOpen = false);
        } else if (_started) {
          await _requestHome(returnToRecentGames: true);
        }
      },
      child: page,
    );
  }

  Widget _setupCard({bool includeShortcuts = true, bool compact = false}) {
    return Card(
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 8 : 16,
          vertical: compact ? 4 : 16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!compact)
              Text(
                l10n(context).playMaia,
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              ),
            SizedBox(height: compact ? 0 : 16),
            Text(l10n(context).yourSide),
            SizedBox(height: compact ? 4 : 8),
            LayoutBuilder(
              builder: (context, constraints) {
                final stackSides =
                    constraints.maxWidth /
                        (MediaQuery.textScalerOf(context).scale(14) / 14) <
                    280;
                return SegmentedButton<PlayerSide>(
                  // Three narrow segments can clip translated labels inside their
                  // rounded outline even when no RenderFlex overflow is reported.
                  direction: stackSides ? Axis.vertical : Axis.horizontal,
                  style: stackSides
                      ? ButtonStyle(
                          shape: WidgetStatePropertyAll(
                            RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        )
                      : null,
                  segments: [
                    ButtonSegment(
                      value: PlayerSide.white,
                      label: Text(l10n(context).white),
                    ),
                    ButtonSegment(
                      value: PlayerSide.black,
                      label: Text(l10n(context).black),
                    ),
                    ButtonSegment(
                      value: PlayerSide.random,
                      label: Text(l10n(context).random),
                    ),
                  ],
                  selected: {_sideChoice},
                  onSelectionChanged: (value) {
                    final selected = value.first;
                    setState(() => _sideChoice = selected);
                    unawaited(_persistSideChoice(selected));
                  },
                );
              },
            ),
            SizedBox(height: compact ? 0 : 16),
            Text(
              l10n(context).playRatingValue(
                displayNumber(context, normalizeMaiaRating(_elo)),
              ),
            ),
            Slider(
              min: maiaMinimumRating.toDouble(),
              max: maiaMaximumRating.toDouble(),
              divisions: maiaRatingDivisions,
              value: normalizeMaiaRating(_elo).toDouble(),
              label: displayNumber(context, normalizeMaiaRating(_elo)),
              onChanged: (value) =>
                  _changePlayElo(value.round(), persist: false),
              onChangeEnd: (value) =>
                  _changePlayElo(value.round(), persist: true),
            ),
            SizedBox(height: compact ? 4 : 12),
            DropdownButtonFormField<TimePreset>(
              key: ValueKey('time-preset-${_timePreset.name}'),
              isExpanded: true,
              initialValue: _timePreset,
              decoration: InputDecoration(
                labelText: l10n(context).timeControl,
                border: const OutlineInputBorder(),
              ),
              items: TimePreset.values
                  .map(
                    (preset) => DropdownMenuItem(
                      value: preset,
                      child: Text(
                        localizedTimePreset(context, preset),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: _useChessnutGo
                  ? null
                  : (value) {
                      if (value == null) return;
                      setState(() {
                        _timePreset = value;
                        _preferredTimePreset = value;
                      });
                      unawaited(_persistTimeControl());
                    },
            ),
            if (_timePreset == TimePreset.custom) ...[
              SizedBox(height: compact ? 4 : 8),
              Text(
                l10n(context)
                    .minutesValue(displayNumber(context, _customMinutes)),
              ),
              Slider(
                min: 1,
                max: 60,
                divisions: 59,
                value: _customMinutes.toDouble(),
                label: displayNumber(context, _customMinutes),
                onChanged: (value) => setState(() {
                  _customMinutes = value.round();
                  _preferredCustomMinutes = _customMinutes;
                }),
                onChangeEnd: (_) => unawaited(_persistTimeControl()),
              ),
              Text(
                l10n(context).incrementSecondsValue(
                  displayNumber(context, _customIncrement),
                ),
              ),
              Slider(
                min: 0,
                max: 30,
                divisions: 30,
                value: _customIncrement.toDouble(),
                label: displayNumber(context, _customIncrement),
                onChanged: (value) => setState(() {
                  _customIncrement = value.round();
                  _preferredCustomIncrement = _customIncrement;
                }),
                onChangeEnd: (_) => unawaited(_persistTimeControl()),
              ),
            ],
            SizedBox(height: compact ? 0 : 6),
            SwitchListTile(
              key: const ValueKey('home-chessnut-toggle'),
              contentPadding: EdgeInsets.zero,
              dense: true,
              visualDensity: VisualDensity.compact,
              secondary: const Icon(Icons.bluetooth_outlined, size: 22),
              value: _useChessnutGo,
              title: Text(
                _genericBoards
                    ? l10n(context).electronicBoard
                    : l10n(context).chessnutBoard,
              ),
              onChanged: (value) => unawaited(_setUseChessnutGo(value)),
            ),
            if (_useChessnutGo) ...[
              Container(
                key: const ValueKey('chessnut-setup-status'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      _chessnutReady
                          ? Icons.bluetooth_connected
                          : Icons.bluetooth_searching,
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(_boardText(_chessnutMessage))),
                    if (_chessnutBatteryPercent != null)
                      Text(
                        l10n(context).chessnutBattery(
                          displayNumber(context, _chessnutBatteryPercent!),
                          _chessnutCharging ? 'yes' : 'no',
                        ),
                      ),
                  ],
                ),
              ),
              SizedBox(height: compact ? 4 : 8),
              OutlinedButton.icon(
                key: const ValueKey('chessnut-connect-button'),
                onPressed:
                    (_chessnutState ==
                            ElectronicBoardConnectionState.scanning ||
                        _chessnutState ==
                            ElectronicBoardConnectionState.connecting ||
                        _chessnutState ==
                            ElectronicBoardConnectionState.connected)
                    ? null
                    : _chessnutReady
                    ? _disconnectChessnut
                    : _connectChessnut,
                icon: Icon(
                  _chessnutReady ? Icons.bluetooth_disabled : Icons.bluetooth,
                ),
                label: Text(
                  _chessnutReady
                      ? l10n(context).disconnect
                      : _genericBoards
                      ? l10n(context).connectBoard
                      : l10n(context).connectChessnut,
                ),
              ),
              if (_genericBoards) ...[
                TextButton.icon(
                  key: const ValueKey('choose-another-board'),
                  onPressed: _chooseOtherBoard,
                  icon: const Icon(Icons.devices_other),
                  label: Text(l10n(context).chooseAnotherBoard),
                ),
                if (_boardKind != BoardKind.chessnut && _chessnutReady)
                  CheckboxListTile(
                    key: const ValueKey('board-confirm-setup'),
                    contentPadding: EdgeInsets.zero,
                    value: _boardSetupConfirmed,
                    title: Text(l10n(context).boardConfirmSetup),
                    subtitle: Text(l10n(context).boardConfirmSetupHelp),
                    onChanged: (value) => setState(() {
                      _boardSetupConfirmed = value ?? false;
                      if (_boardKind == BoardKind.squareOff &&
                          _boardSetupConfirmed) {
                        _chessnutPosition = ChessnutProtocol.pieceMapFromFen(
                          chess.Chess.DEFAULT_POSITION,
                        );
                      }
                    }),
                  ),
              ],
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _genericBoards
                      ? l10n(context).boardGameRestriction
                      : l10n(context).chessnutGameRestriction,
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ],
            SizedBox(height: compact ? 4 : 10),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed:
                  !_storageBlocked &&
                      !_startingGame &&
                      (_initialized || widget.startingFen != null) &&
                      (!_useChessnutGo || _chessnutStartPositionReady)
                  ? _startGame
                  : null,
              icon: const Icon(Icons.play_arrow),
              label: Text(l10n(context).startGame),
            ),
            if (includeShortcuts) ...[
              SizedBox(height: compact ? 4 : 12),
              OutlinedButton.icon(
                key: const ValueKey('home-analysis-board'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: _initialized && !_storageBlocked && !_startingGame
                    ? _openAnalysisBoard
                    : null,
                icon: const Icon(Icons.analytics_outlined),
                label: Text(l10n(context).analysisBoard),
              ),
              SizedBox(height: compact ? 4 : 12),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: _showRecentGames,
                icon: const Icon(Icons.history),
                label: Text(l10n(context).recentGames),
              ),
              SizedBox(height: compact ? 4 : 12),
              OutlinedButton.icon(
                key: const ValueKey('home-drills'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: _openDrills,
                icon: const Icon(Icons.fitness_center),
                label: Text(l10n(context).drills),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _settingsSection({
    Key? key,
    required String title,
    required IconData icon,
    required List<Widget> children,
    Widget? trailing,
  }) {
    return AdaptiveSettingsSection(
      title: title,
      icon: icon,
      child: Card(
        key: key,
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            ListTile(
              leading: Icon(icon),
              title: Semantics(
                header: true,
                child: Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              trailing: trailing,
            ),
            const Divider(height: 1),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _settingsView() => AdaptiveSettingsView(
    children: [
      if (AppLanguageSettings.maybeOf(context) case final language?) ...[
        _settingsSection(
          title: l10n(context).language,
          icon: Icons.language,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: DropdownButtonFormField<String>(
                key: ValueKey(
                  'app-language-${language.selectedCode ?? 'system'}',
                ),
                isExpanded: true,
                // Native language names may wrap at large text sizes.
                itemHeight: null,
                isDense: false,
                initialValue: language.selectedCode ?? 'system',
                decoration: InputDecoration(
                  labelText: l10n(context).language,
                  border: const OutlineInputBorder(),
                ),
                items: [
                  DropdownMenuItem(
                    value: 'system',
                    child: Text(l10n(context).systemDefault),
                  ),
                  for (final choice in sortedAppLanguageChoices())
                    DropdownMenuItem(
                      value: choice.key,
                      child: Text(choice.value),
                    ),
                ],
                onChanged: (value) =>
                    language.onChanged(value == 'system' ? null : value),
              ),
            ),
            if (language.persistenceFailed)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Semantics(
                  liveRegion: true,
                  child: Text(l10n(context).languagePreferenceError),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
      ],
      if (AppAppearanceSettings.maybeOf(context) != null) ...[
        AdaptiveSettingsSection(
          title: l10n(context).appearance,
          icon: Icons.palette_outlined,
          child: const AppearanceSettingsSection(),
        ),
        const SizedBox(height: 8),
      ],
      AdaptiveSettingsSection(
        title: l10n(context).boardSettings,
        icon: Icons.grid_on_outlined,
        child: const BoardSettingsSection(),
      ),
      const SizedBox(height: 8),
      _settingsSection(
        key: const ValueKey('game-settings-section'),
        title: l10n(context).gameSettings,
        icon: Icons.sports_esports_outlined,
        children: [
          SwitchListTile(
            key: const ValueKey('game-sounds-setting'),
            title: Text(l10n(context).gameSounds),
            subtitle: Text(l10n(context).movesCapturesErrorsAndGameEnd),
            value: _gameSoundsEnabled,
            onChanged: (value) => unawaited(_setGameSoundsEnabled(value)),
          ),
          SwitchListTile(
            key: const ValueKey('game-haptics-setting'),
            title: Text(l10n(context).hapticFeedback),
            subtitle: Text(
              l10n(context).touchFeedbackForMovesChecksErrorsAndGameEnd,
            ),
            value: _gameHapticsEnabled,
            onChanged: (value) => unawaited(_setGameHapticsEnabled(value)),
          ),
          SwitchListTile(
            key: const ValueKey('premoves-setting'),
            title: Text(l10n(context).premoves),
            subtitle: Text(l10n(context).queueAMoveWhileMaiaIsThinking),
            value: _premovesEnabled,
            onChanged: (value) {
              setState(() => _premovesEnabled = value);
              unawaited(_saveEnginePreferences());
            },
          ),
          SwitchListTile(
            key: const ValueKey('premove-penalty-setting'),
            contentPadding: const EdgeInsetsDirectional.only(
              start: 32,
              end: 24,
            ),
            title: Text(
              l10n(context).oneHundredMsPremovePenalty,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            subtitle: Text(l10n(context).use01SecondsPerPremoveInTimedGames),
            value: _premovePenalty,
            onChanged: _premovesEnabled
                ? (value) {
                    setState(() => _premovePenalty = value);
                    unawaited(_saveEnginePreferences());
                  }
                : null,
          ),
          SwitchListTile(
            key: const ValueKey('multiple-premoves-setting'),
            contentPadding: const EdgeInsetsDirectional.only(
              start: 32,
              end: 24,
            ),
            title: Text(
              l10n(context).allowMultiplePremoves,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            subtitle: Text(
              l10n(context).queueASequenceAnIllegalMoveCancelsTheRest,
            ),
            value: _multiplePremoves,
            onChanged: _premovesEnabled
                ? (value) {
                    setState(() => _multiplePremoves = value);
                    unawaited(_saveEnginePreferences());
                  }
                : null,
          ),
          SwitchListTile(
            key: const ValueKey('human-timing-setting'),
            value: _humanTiming,
            title: Text(l10n(context).humanMoveTiming),
            subtitle: Text(l10n(context).variableNaturalPausesBeforeMaiaMoves),
            onChanged: (value) {
              setState(() => _humanTiming = value);
              unawaited(_saveEnginePreferences());
            },
          ),
        ],
      ),
      const SizedBox(height: 8),
      _settingsSection(
        key: const ValueKey('engine-settings-section'),
        title: l10n(context).engineSettings,
        icon: Icons.memory_outlined,
        trailing: IconButton(
          key: const ValueKey('sampling-help'),
          tooltip: l10n(context).aboutTemperatureAndTopP,
          onPressed: _showSamplingHelp,
          icon: const Icon(Icons.info_outline),
        ),
        children: [
          ListTile(
            key: const ValueKey('temperature-setting'),
            title: Text(
              l10n(context).temperatureValue(
                displayNumber(context, _temperature, decimalDigits: 2),
              ),
            ),
            subtitle: Slider(
              min: 0.00,
              max: 1.00,
              divisions: 20,
              value: _temperature,
              label: displayNumber(context, _temperature, decimalDigits: 2),
              onChanged: (value) => setState(() {
                _temperature = value;
                if (_temperature == 1.0 && _topP == 1.0) {
                  _maxOpeningVariety = false;
                }
              }),
              onChangeEnd: (_) => unawaited(_saveEnginePreferences()),
            ),
          ),
          ListTile(
            key: const ValueKey('top-p-setting'),
            title: Text(
              _temperature == 0
                  ? l10n(context).topPNotUsed
                  : l10n(context).topPValue(
                      displayNumber(context, _topP, decimalDigits: 2),
                    ),
            ),
            trailing: _temperature == 0
                ? IconButton(
                    key: const ValueKey('top-p-unused-help'),
                    tooltip: l10n(context).topPNotUsedTitle,
                    icon: const Icon(Icons.info_outline),
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (context) => AlertDialog(
                        scrollable: true,
                        title: Text(l10n(context).topPNotUsedTitle),
                        content: Text(l10n(context).topPNotUsedHelp),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: Text(l10n(context).close),
                          ),
                        ],
                      ),
                    ),
                  )
                : null,
            subtitle: Slider(
              min: 0.00,
              max: 1.00,
              divisions: 20,
              value: _topP,
              label: displayNumber(context, _topP, decimalDigits: 2),
              onChanged: _temperature == 0
                  ? null
                  : (value) => setState(() {
                      _topP = value;
                      if (_temperature == 1.0 && _topP == 1.0) {
                        _maxOpeningVariety = false;
                      }
                    }),
              onChangeEnd: (_) => unawaited(_saveEnginePreferences()),
            ),
          ),
          if (samplingSettingsNotices(
            l10n(context),
            temperature: _temperature,
            topP: _topP,
            openingVariety: _maxOpeningVariety,
          ).isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                samplingSettingsNotices(
                  l10n(context),
                  temperature: _temperature,
                  topP: _topP,
                  openingVariety: _maxOpeningVariety,
                ).join('\n\n'),
                key: const ValueKey('sampling-recommendation-warning'),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          SettingsInfoSwitch(
            key: const ValueKey('opening-variety-setting'),
            value: _maxOpeningVariety,
            title: l10n(context).maxOpeningVariety,
            helpKey: const ValueKey('opening-variety-help'),
            onHelp: _showOpeningVarietyHelp,
            onChanged: _temperature == 1.0 && _topP == 1.0
                ? null
                : (value) {
                    setState(() => _maxOpeningVariety = value);
                    unawaited(_saveEnginePreferences());
                  },
          ),
          SettingsInfoSwitch(
            key: const ValueKey('maia-history-setting'),
            value: _useMoveHistory,
            title: l10n(context).maiaHistorySetting,
            helpKey: const ValueKey('maia-history-help'),
            onHelp: _showMoveHistoryHelp,
            onChanged: (value) {
              setState(() => _useMoveHistory = value);
              unawaited(_saveEnginePreferences());
            },
          ),
          const SamplingCaptureSettings(),
        ],
      ),
      const SizedBox(height: 8),
      _settingsSection(
        key: const ValueKey('analysis-settings-section'),
        title: l10n(context).analysisSettings,
        icon: Icons.analytics_outlined,
        children: [
          ListTile(
            key: const ValueKey('analysis-rating-setting'),
            title: Text(
              l10n(context)
                  .analysisRatingValue(displayNumber(context, _analysisElo)),
            ),
            subtitle: Slider(
              min: maiaMinimumRating.toDouble(),
              max: maiaMaximumRating.toDouble(),
              divisions: maiaRatingDivisions,
              value: _analysisElo.toDouble(),
              label: displayNumber(context, _analysisElo),
              onChanged: (value) =>
                  setState(() => _analysisElo = value.round()),
              onChangeEnd: (_) => unawaited(_saveEnginePreferences()),
            ),
          ),
          SwitchListTile(
            key: const ValueKey('second-maia-engine-setting'),
            title: Text(l10n(context).addSecondMaiaEngine),
            subtitle: Text(
              l10n(context).compareAnotherMaiaRatingInAnalysisAndReview,
            ),
            value: _secondMaiaEnabled,
            onChanged: (value) {
              setState(() => _secondMaiaEnabled = value);
              unawaited(_saveEnginePreferences());
            },
          ),
          if (_secondMaiaEnabled)
            ListTile(
              key: const ValueKey('second-maia-rating-setting'),
              title: Text(
                l10n(context).secondAnalysisRatingValue(
                  displayNumber(context, _secondMaiaElo),
                ),
              ),
              subtitle: Slider(
                min: maiaMinimumRating.toDouble(),
                max: maiaMaximumRating.toDouble(),
                divisions: maiaRatingDivisions,
                value: _secondMaiaElo.toDouble(),
                label: displayNumber(context, _secondMaiaElo),
                onChanged: (value) =>
                    setState(() => _secondMaiaElo = value.round()),
                onChangeEnd: (_) => unawaited(_saveEnginePreferences()),
              ),
            ),
          const MaiaScoreSetting(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n(context).gameAnalysisQuality),
                const SizedBox(height: 8),
                Semantics(
                  label: l10n(context).gameAnalysisQuality,
                  child: DropdownButtonFormField<GameAnalysisQuality>(
                    key: ValueKey(
                      'game-analysis-quality-${_gameAnalysisQuality.name}',
                    ),
                    isExpanded: true,
                    itemHeight: null,
                    isDense: false,
                    initialValue: _gameAnalysisQuality,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                    ),
                    items: GameAnalysisQuality.values
                        .map(
                          (quality) => DropdownMenuItem(
                            value: quality,
                            child: Text(
                              localizedAnalysisQuality(context, quality),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() => _gameAnalysisQuality = value);
                      unawaited(_saveEnginePreferences());
                    },
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  localizedAnalysisQualityDescription(
                    context,
                    _gameAnalysisQuality,
                  ),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      _settingsSection(
        title: 'Chessnut',
        icon: Icons.bluetooth_outlined,
        children: [
          SwitchListTile(
            key: const ValueKey('chessnut-sounds-toggle'),
            value: _chessnutSoundsEnabled,
            title: Text(l10n(context).boardSounds),
            subtitle: Text(
              l10n(context).beepForCheckCheckmateAndCompletedIllegalMoves,
            ),
            onChanged: (value) => unawaited(_setChessnutSoundsEnabled(value)),
          ),
        ],
      ),
      const SizedBox(height: 16),
      AdaptiveSettingsSection(
        title: l10n(context).settingsDiagnostics,
        icon: Icons.bug_report_outlined,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListenableBuilder(
              listenable: SamplingCapture.instance,
              builder: (context, _) => Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  key: const ValueKey('reset-settings-defaults'),
                  onPressed: _resettingSettings || SamplingCapture.instance.busy
                      ? null
                      : _confirmResetSettings,
                  child: Text(l10n(context).resetSettingsDefaults),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Text(
                l10n(context).resetSettingsDefaultsScope,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            if (appFlavor == 'dev') ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(l10n(context).devDiagnosticsHelp),
              ),
              OutlinedButton.icon(
                key: const ValueKey('save-dev-diagnostics'),
                onPressed: () => DevDiagnostics.save(context),
                icon: const Icon(Icons.save_alt),
                label: Text(l10n(context).saveDevDiagnostics),
              ),
              const SizedBox(height: 8),
            ],
            OutlinedButton.icon(
              key: const ValueKey('copy-diagnostics'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: () async {
                await AppDiagnostics.copyToClipboard();
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(l10n(context).diagnosticsCopied)),
                );
              },
              icon: const Icon(Icons.copy),
              label: Text(l10n(context).copyDiagnostics),
            ),
          ],
        ),
      ),
    ],
  );

  String _playerLabel(chess.Color color) => color == _playerColor
      ? l10n(context).you
      : l10n(context).maiaOpponentRating(displayNumber(context, _elo));

  Widget _liveMoveStrip() {
    final moves = _liveSanMoves;
    final children = <Widget>[];
    for (var index = 0; index < moves.length; index++) {
      final selected = index == _displayPly - 1;
      final root = _positionHistory.first.split(' ');
      final absolute =
          ((int.tryParse(root[5]) ?? 1) - 1) * 2 +
          (root[1] == 'b' ? 1 : 0) +
          index;
      if (index == 0 || absolute.isEven) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(left: 10, right: 4),
            child: Text(
              '${absolute ~/ 2 + 1}${absolute.isOdd ? '...' : '.'}',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        );
      }
      children.add(
        AnimatedContainer(
          key: _liveMoveKeys.putIfAbsent(
            index,
            () => GlobalKey(debugLabel: 'live-move-$index'),
          ),
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOut,
          margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          decoration: BoxDecoration(
            color: selected
                ? Theme.of(context).colorScheme.primaryContainer
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            moves[index],
            style: TextStyle(
              color: selected
                  ? Theme.of(context).colorScheme.onPrimaryContainer
                  : null,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }
    return Container(
      key: const ValueKey('live-move-strip'),
      height: 40,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(4),
      ),
      alignment: Alignment.centerLeft,
      child: moves.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                l10n(context).gameReady,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            )
          : Row(
              children: [
                if (!_isViewingLivePosition)
                  Container(
                    key: const ValueKey('game-history-indicator'),
                    height: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 9),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerHigh,
                      borderRadius: const BorderRadius.horizontal(
                        left: Radius.circular(4),
                      ),
                    ),
                    child: Text(
                      _displayPly == 0
                          ? l10n(context).start
                          : l10n(context).history,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                Expanded(
                  child: SingleChildScrollView(
                    key: const ValueKey('live-move-scroll'),
                    controller: _liveMovesController,
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.only(right: 12),
                    child: Row(children: children),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _liveGameControls() => MoveHistoryNavigator(
    key: const ValueKey('live-game-controls'),
    previousKey: const ValueKey('game-previous-move-button'),
    nextKey: const ValueKey('game-next-move-button'),
    canGoBack: _displayPly > 0,
    canGoForward: !_isViewingLivePosition,
    onFirst: () => _showGamePly(0),
    onPrevious: () => _stepGameHistory(-1),
    onNext: () => _stepGameHistory(1),
    onLast: () => _showGamePly(_positionHistory.length - 1),
    headerActions: [
      IconButton(
        key: const ValueKey('game-actions-menu'),
        onPressed: _drawOfferEvaluating ? null : _showGameMenu,
        icon: const Icon(Icons.menu),
        tooltip: l10n(context).gameMenu,
      ),
      IconButton(
        key: const ValueKey('quick-resign-button'),
        onPressed: !_gameFinished && !_engineThinking && !_drawOfferEvaluating
            ? _resign
            : null,
        icon: const Icon(CupertinoIcons.flag),
        tooltip: l10n(context).resign,
      ),
    ],
  );

  double get _playerRowHeight => max(
    _clockEnabled ? 44.0 : 24.0,
    MediaQuery.textScalerOf(context).scale(_clockEnabled ? 20 : 14) + 16,
  );

  Widget _playerInfoRow(chess.Color color, String label) => SizedBox(
    height: _playerRowHeight,
    child: LayoutBuilder(
      builder: (context, constraints) => Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: MaterialDifference(fen: _game.fen, side: color),
                ),
              ],
            ),
          ),
          if (_clockEnabled)
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: max(48, constraints.maxWidth - 88),
              ),
              child: _clockTile(color),
            ),
        ],
      ),
    ),
  );

  Widget _clockTile(chess.Color color) {
    return ValueListenableBuilder<ClockSnapshot>(
      valueListenable: _clockDisplay,
      builder: (context, clock, _) {
        final historical = _gameFinished && !_isViewingLivePosition;
        final snapshot = historical
            ? (_displayPly < _clockHistory.length
                  ? _clockHistory[_displayPly]
                  : null)
            : clock;
        final milliseconds = color == chess.Color.WHITE
            ? snapshot?.whiteMillis
            : snapshot?.blackMillis;
        final urgent = milliseconds != null && milliseconds < 10000;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: _game.turn == color && !_gameFinished
                ? const Color(0xfff0f0f0)
                : const Color(0xff343735),
            borderRadius: BorderRadius.circular(6),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              milliseconds == null ? '—' : _formatClock(milliseconds),
              key: ValueKey(
                color == chess.Color.WHITE ? 'white-clock' : 'black-clock',
              ),
              style: TextStyle(
                color: urgent
                    ? Colors.redAccent
                    : _game.turn == color && !_gameFinished
                    ? Colors.black
                    : Colors.white70,
                fontSize: 20,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        );
      },
    );
  }

  String _formatClock(int milliseconds) {
    final safe = max(0, milliseconds);
    final minutes = safe ~/ 60000;
    final seconds = (safe % 60000) ~/ 1000;
    if (safe < 10000) {
      final tenths = (safe % 1000) ~/ 100;
      final decimalSeparator = NumberFormat.decimalPattern(
        l10n(context).localeName,
      ).symbols.DECIMAL_SEP;
      return '$minutes:${seconds.toString().padLeft(2, '0')}$decimalSeparator$tenths';
    }
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  Widget _premoveStrip() => SizedBox(
    height: 48,
    child: _premoves.isEmpty
        ? null
        : Row(
            key: const ValueKey('premove-queue'),
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Text(
                    l10n(context).premovesList(
                      _premoves.moves.indexed
                          .map(
                            (entry) =>
                                '${entry.$1 + 1}. ${entry.$2.from.name}–${entry.$2.to.name}${entry.$2.promotion?.uppercaseLetter ?? ''}',
                          )
                          .join('  '),
                    ),
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey('cancel-premoves'),
                tooltip: l10n(context).cancelPremoves,
                onPressed: _cancelPremoves,
                icon: const Icon(Icons.close),
              ),
            ],
          ),
  );

  Widget _board() {
    return KeyedSubtree(
      key: _adaptiveBoardKey,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest.shortestSide;
          return Stack(
            children: [
              cg.Chessboard(
                key: const ValueKey('game-board'),
                size: size,
                orientation: _boardOrientation,
                controller: _gameBoardController,
                onMove: _onGameBoardMove,
                settings: boardPreferencesOf(context).interactiveSettings
                    .copyWith(enablePremoves: _premovesEnabled),
              ),
              if (_showPremovePlan)
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: PremoveHighlights(
                        _premoves.destinations,
                        _boardOrientation,
                        boardPreferencesOf(context)
                            .interactiveSettings
                            .colorScheme
                            .validPremoves,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _resetExpiryTimer?.cancel();
    _resetDialogRevision.dispose();
    WidgetsBinding.instance.removeObserver(this);
    maiaRouteObserver.unsubscribe(this);
    _cancelGameFeedback();
    _clockTimer?.cancel();
    _gameEndFeedbackTimer?.cancel();
    _stopChessnutLedRefresh();
    _gameInferenceScope.invalidate();
    _started = false;
    _updateScreenWakeLock(AppLifecycleState.detached);
    _clockDisplay.dispose();
    _liveMovesController.dispose();
    unawaited(_chessnutSubscription?.cancel());
    _boardLease.onSuspended = null;
    unawaited(
      _boardLease.release(disconnect: widget.startingBoardLease != null),
    );
    _gameBoardController.premoveNotifier.removeListener(_onPremoveChanged);
    _gameBoardController.dispose();
    super.dispose();
  }
}
