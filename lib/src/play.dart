part of '../main.dart';

Future<void> _openExternalLink(BuildContext context, String url) async {
  try {
    await maiaEngineChannel.invokeMethod<void>('openUrl', {'url': url});
  } on PlatformException {
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(l10n(context).noAppCanOpenLink),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n(context).close),
          ),
        ],
      ),
    );
  }
}

T _readValidatedPreference<T>(
  SharedPreferences preferences,
  String key, {
  required T fallback,
  T? Function(Object value)? decode,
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

  final T? decoded = decode != null
      ? decode(stored)
      : (stored is T ? stored as T : null);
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
      dc.Position game = dc.Chess.fromSetup(dc.Setup.parseFen(chain[index]));
      final legal = standardLegalMoves(game);
      var connected = false;
      for (final move in legal) {
        final candidate = game.playUnchecked(move);
        if (sameChessPosition(candidate.fen, chain[index + 1])) {
          connected = true;
          break;
        }
      }
      if (!connected) return const [];
    }
    return List.unmodifiable(prefix);
  } on UnsupportedCastlingSetupException {
    rethrow;
  } catch (_) {
    return const [];
  }
}

class GamePage extends StatefulWidget {
  const GamePage({
    this.returnToPrevious = false,
    this.recoverScannerOnStartup = false,
    this.scanner = const BoardScanner(),
    this.onHome,
    this.startingFen,
    this.drill,
    this.onDrillExit,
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
    this.reviewEvaluator,
    this.electronicBoardTransport,
    this.clockFactory,
    this.boardResetElapsed,
    this.humanTimingRandom,
    this.gameFeedbackPlayer,
    this.gameFeedbackService,
    super.key,
  });

  final GameFeedbackService? gameFeedbackService;
  final bool returnToPrevious;
  final bool recoverScannerOnStartup;
  final BoardScanner scanner;
  final FutureOr<bool> Function()? onHome;
  final Stopwatch Function()? clockFactory;
  // Test seam: use the same clock as simulated widget timers. Production uses
  // BoardResetConfirmation's monotonic stopwatch.
  final Duration Function()? boardResetElapsed;
  // Independent of move sampling; injectable for deterministic timing tests.
  final Random? humanTimingRandom;
  final String? startingFen;
  final EndgameDrillController? drill;
  final ValueChanged<bool>? onDrillExit;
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
  final Future<StockfishReview> Function(String fen)? reviewEvaluator;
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

class _GamePageState extends State<GamePage> with WidgetsBindingObserver {
  EndgameDrillController? get _drill => widget.drill;
  late final GameController _controller;
  int _analysisElo = defaultMaiaAnalysisElo;
  bool _secondMaiaEnabled = false;
  int _secondMaiaElo = defaultSecondMaiaElo;
  GameAnalysisQuality _gameAnalysisQuality = GameAnalysisQuality.fast;
  late final cg.ChessboardController _gameBoardController;
  ClockTenths _clockTenths = ClockTenths.lessThan10s;
  bool _reviewUseMoveHistory = false;
  List<String> _reviewHistoryPrefix = const [];
  bool _changingPremove = false;
  bool _premoveUpdateScheduled = false;
  bool get _showPremovePlan =>
      _controller._multiplePremoves &&
      _controller._premovesEnabled &&
      !_controller._premoves.isEmpty &&
      !_controller._chessnutGameActive &&
      !_controller.finished &&
      _controller._claimRequest == null &&
      _isViewingLivePosition &&
      !_controller.isPlayerTurn;

  bool _includePgnAnalysis = true;
  // Only retain the browsing position until this game returns Home.
  PageStorageBucket? _recentGamesPosition;
  final _adaptiveBoardKey = GlobalKey();
  bool _playEloChangedSinceLoad = false;
  bool _screenWakeLockEnabled = false;
  bool _resultDialogShown = false;
  bool _gameSoundsEnabled = false;
  bool _gameHapticsEnabled = true;
  Timer? _gameEndFeedbackTimer;
  int _feedbackEpoch = 0;
  DialogRoute<bool>? _claimRoute;
  int? _viewedPly;
  final ScrollController _liveMovesController = ScrollController();
  final Map<int, GlobalKey> _liveMoveKeys = {};
  VoidCallback? _homeBoardRefresh;
  BuildContext? _boardDialogContext;
  int get _displayPly => _viewedPly ?? max(0, _controller.ply);
  bool get _isViewingLivePosition =>
      _viewedPly == null || _displayPly == _controller.ply;
  dc.Side get _boardOrientation {
    final playerSide = _controller.playerIsWhite
        ? dc.Side.white
        : dc.Side.black;
    if (!_controller._boardFlipped) return playerSide;
    return playerSide == dc.Side.white ? dc.Side.black : dc.Side.white;
  }

  dc.Side get _bottomBoardColor =>
      _boardOrientation == dc.Side.white ? dc.Side.white : dc.Side.black;
  dc.Side get _topBoardColor =>
      _bottomBoardColor == dc.Side.white ? dc.Side.black : dc.Side.white;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = GameController(
      clockFactory: widget.clockFactory,
      boardResetElapsed: widget.boardResetElapsed,
      drill: widget.drill,
      startingFen: widget.startingFen,
      startingUseMoveHistory: widget.startingUseMoveHistory,
      startingPositionHistory: widget.startingPositionHistory,
      humanTimingRandom: widget.humanTimingRandom,
      maiaEvaluator: widget.maiaEvaluator,
      drawEvaluator: widget.drawEvaluator,
      startingBoardLease: widget.startingBoardLease,
      transport: widget.electronicBoardTransport,
      returnToPrevious: widget.returnToPrevious,
    );
    _controller.presentation = (
      viewingLive: () => _isViewingLivePosition,
      takePremove: _takeSinglePremove,
      clearPremove: _clearSinglePremove,
      acceptedMoveFeedback: _emitAcceptedMoveFeedback,
      invalidMoveFeedback: () => _emitGameFeedback(GameFeedbackEvent.invalid),
      cancelFeedback: _cancelGameFeedback,
      updateBoard: () =>
          _gameBoardController.updatePosition(_gameBoardData(), animate: false),
      boardDialogOpen: () => _boardDialogContext != null,
      chooseBoard: _presentChooseBoard,
      chooseMove: _presentChooseMove,
      confirmMotor: _presentConfirmMotor,
      cancelBoardDialog: _cancelBoardDialog,
      confirmDrillExit: () => _confirmUnsavedDrillExit(context, widget.drill!),
      leaveDrill: (home) => widget.onDrillExit?.call(home),
      showMessage: (message) {
        if (mounted) {
          if (message == _PlayMessage.premoveLimit ||
              message == _PlayMessage.gameSaveFailed) {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
          }
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(message.text(context)),
              showCloseIcon:
                  message == _PlayMessage.savedPositionRecoveryLimited ||
                  message == _PlayMessage.gameSaveFailed,
            ),
          );
        }
      },
      cancelClaim: _cancelDrawClaimRoute,
      resetGameView: ({bool home = false}) {
        if (home) _recentGamesPosition = null;
        _resultDialogShown = false;
        _viewedPly = null;
      },
      promptRestoredClaim: () =>
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              unawaited(_controller.promptDrawClaim());
            }
          }),
      syncBoard: _syncGameBoard,
      chooseDrawClaim: _presentDrawClaim,
      conclusion: _scheduleGameConclusion,
      confirmReset: _presentResetDialog,
      acceptResetDialog: _acceptResetDialog,
    );
    _controller.addListener(_onGameChanged);
    _gameBoardController = cg.ChessboardController(game: _gameBoardData());
    _gameBoardController.premoveNotifier.addListener(_onPremoveChanged);
    if (widget.startingSide != null) {
      _controller.sideChoice = widget.startingSide!;
    }
    if (widget.startingElo != null) {
      _controller.elo = normalizeMaiaRating(widget.startingElo!);
    }
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    if (_controller._storageBlocked || !mounted) return;
    setState(() => _controller._storageFailed = false);
    await _loadEnginePreferences();
    if (!mounted) return;
    if (_drill != null) {
      await _controller.restoreDrillGame();
    } else if (widget.startingFen != null) {
      if (widget.startingBoardLease != null) {
        _controller._ensureChessnutListening();
      }
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _controller.startGame(
          waitForBoardSetup: widget.startingBoardLease != null,
        ),
      );
    } else {
      try {
        await ActiveSessionStore.prepareHome();
        if (mounted) await ActiveSessionStore.showUnreadableNotice(context);
      } catch (error, stackTrace) {
        _controller.handleStorageFailure(error, stackTrace);
      }
      if (!mounted ||
          (_controller._storageFailed && !_controller.storageRecovered)) {
        return;
      }
      setState(() => _controller.initialized = true);
      if (widget.recoverScannerOnStartup) {
        final image = await widget.scanner.recover();
        if (image == null) return;
        if (!mounted ||
            ModalRoute.of(context)?.isCurrent != true ||
            _controller._started ||
            _controller._startingGame ||
            _controller._settingsOpen) {
          await widget.scanner.discard(image);
          return;
        }
        await _scanBoardFromHome(recoveredImage: image);
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _controller._traceGrandKingdom('lifecycle-${state.name}');
    if (state != AppLifecycleState.resumed) {
      _controller._cancelBoardInteractions();
    }
    _updateScreenWakeLock(state);
  }

  Future<bool> _restoreGame(Map<String, dynamic> saved) async {
    try {
      await _controller.restoreGameRecord(saved);
      return true;
    } catch (error, stackTrace) {
      unawaited(
        AppDiagnostics.record('game-session-restore', error, stackTrace),
      );
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n(context).recentOpenFailed)));
      }
      return false;
    }
  }

  Future<bool?> _presentDrawClaim({required bool fiftyMove}) async {
    final t = l10n(context);
    final route = DialogRoute<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const ValueKey('draw-claim-dialog'),
        scrollable: true,
        title: Text(
          fiftyMove ? t.fiftyMovesWithoutProgress : t.threefoldRepetition,
        ),
        content: Text(t.claimADraw),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(t.continueAction),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(t.claimADraw),
          ),
        ],
      ),
    );
    _claimRoute = route;
    final answer = await Navigator.of(context).push(route);
    if (identical(_claimRoute, route)) _claimRoute = null;
    return answer;
  }

  void _cancelDrawClaimRoute() {
    final route = _claimRoute;
    _claimRoute = null;
    if (route != null && route.isActive) route.navigator?.removeRoute(route);
  }

  Future<void> _saveReviewContent(NativeTree tree) {
    if (!mounted || !_controller._reviewOpen || !_controller.finished) {
      return Future<void>.value();
    }
    _controller.acceptAnnotations(tree);
    return _drill == null
        ? ActiveSessionStore.save(_controller.snapshot())
        : _controller.persistDrillGame();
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
    setState(() {
      if (widget.startingElo == null && !_playEloChangedSinceLoad) {
        _controller.elo = savedPlayElo;
      }
      if (widget.startingSide == null) {
        _controller.sideChoice = savedSide;
      }
      _controller.preferredTimePreset = savedTimePreset;
      _controller.preferredCustomMinutes = savedCustomMinutes;
      _controller.preferredCustomIncrement = savedCustomIncrement;
      _controller.timePreset = _controller._useChessnutGo
          ? TimePreset.unlimited
          : (widget.startingTimePreset ?? _controller.preferredTimePreset);
      _controller.customMinutes =
          widget.startingCustomMinutes ?? _controller.preferredCustomMinutes;
      _controller.customIncrement =
          widget.startingCustomIncrement ??
          _controller.preferredCustomIncrement;
      _controller.humanTiming = _readValidatedPreference<bool>(
        preferences,
        'humanTiming',
        fallback: defaultHumanMoveTiming,
      );
      _clockTenths = _readValidatedPreference<ClockTenths>(
        preferences,
        'clockTenths',
        fallback: ClockTenths.lessThan10s,
        decode: (value) => value is String
            ? ClockTenths.values.where((mode) => mode.name == value).firstOrNull
            : null,
      );
      _controller.useMoveHistoryPreference = _readValidatedPreference<bool>(
        preferences,
        'maiaUseMoveHistoryV1',
        fallback: false,
      );
      _controller._premovesEnabled = _readValidatedPreference<bool>(
        preferences,
        'premovesEnabled',
        fallback: true,
      );
      _controller._premovePenalty = _readValidatedPreference<bool>(
        preferences,
        'premovePenalty',
        fallback: false,
      );
      _controller._multiplePremoves = _readValidatedPreference<bool>(
        preferences,
        'multiplePremoves',
        fallback: false,
      );
      _controller.temperature = _readValidatedPreference<double>(
        preferences,
        'temperatureV2',
        fallback: defaultMaiaTemperature,
        decode: (value) =>
            value is double && value.isFinite && value >= 0.0 && value <= 1.0
            ? value
            : null,
      );
      _controller.topP = _readValidatedPreference<double>(
        preferences,
        'topPV2',
        fallback: defaultMaiaTopP,
        decode: (value) =>
            value is double && value.isFinite && value >= 0.0 && value <= 1.0
            ? value
            : null,
      );
      _controller.maxOpeningVariety =
          _readValidatedPreference<bool>(
            preferences,
            'maxOpeningVarietyV1',
            fallback: defaultMaxOpeningVariety,
          ) &&
          (_controller.temperature != 1.0 || _controller.topP != 1.0);
      _analysisElo = _readMaiaRatingPreference(
        preferences,
        'analysisElo',
        fallback: defaultMaiaAnalysisElo,
      );
      _secondMaiaEnabled = _readValidatedPreference<bool>(
        preferences,
        secondMaiaEnabledPreferenceKey,
        fallback: false,
      );
      _secondMaiaElo = _readMaiaRatingPreference(
        preferences,
        secondMaiaEloPreferenceKey,
        fallback: defaultSecondMaiaElo,
      );
      _gameAnalysisQuality = _readValidatedPreference<GameAnalysisQuality>(
        preferences,
        gameAnalysisQualityPreferenceKey,
        fallback: GameAnalysisQuality.fast,
        decode: (value) => value is String
            ? GameAnalysisQuality.values
                  .where((quality) => quality.name == value)
                  .firstOrNull
            : null,
      );
      _gameSoundsEnabled = _readValidatedPreference<bool>(
        preferences,
        gameSoundsPreferenceKey,
        fallback: false,
      );
      _gameHapticsEnabled = _readValidatedPreference<bool>(
        preferences,
        gameHapticsPreferenceKey,
        fallback: true,
      );
      _controller._chessnutSoundsEnabled = _readValidatedPreference<bool>(
        preferences,
        'chessnutBoardSounds',
        fallback: true,
      );
    });
  }

  void _changePlayElo(int elo, {required bool persist}) {
    final normalized = normalizeMaiaRating(elo);
    _playEloChangedSinceLoad = true;
    setState(() => _controller.elo = normalized);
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
        _controller.preferredTimePreset.name,
      ),
      preferences.setInt(
        maiaCustomMinutesPreferenceKey,
        _controller.preferredCustomMinutes,
      ),
      preferences.setInt(
        maiaCustomIncrementPreferenceKey,
        _controller.preferredCustomIncrement,
      ),
    ]);
  }

  Future<void> _saveEnginePreferences() async {
    final preferences = await SharedPreferences.getInstance();
    await Future.wait([
      preferences.setBool('humanTiming', _controller.humanTiming),
      preferences.setString('clockTenths', _clockTenths.name),
      preferences.setBool('premovesEnabled', _controller._premovesEnabled),
      preferences.setBool('premovePenalty', _controller._premovePenalty),
      preferences.setBool('multiplePremoves', _controller._multiplePremoves),
      preferences.setBool(
        'maiaUseMoveHistoryV1',
        _controller.useMoveHistoryPreference,
      ),
      preferences.setDouble('temperatureV2', _controller.temperature),
      preferences.setDouble('topPV2', _controller.topP),
      preferences.setBool('maxOpeningVarietyV1', _controller.maxOpeningVariety),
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
      if (!mounted ||
          confirmed != true ||
          !_controller._settingsOpen ||
          _controller._started) {
        return;
      }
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
      _controller.humanTiming = defaultHumanMoveTiming;
      _clockTenths = ClockTenths.lessThan10s;
      _controller.useMoveHistoryPreference = false;
      _controller._premovesEnabled = true;
      _controller._premovePenalty = false;
      _controller._multiplePremoves = false;
      _controller.temperature = defaultMaiaTemperature;
      _controller.topP = defaultMaiaTopP;
      _controller.maxOpeningVariety = defaultMaxOpeningVariety;
      _analysisElo = defaultMaiaAnalysisElo;
      _secondMaiaEnabled = false;
      _secondMaiaElo = defaultSecondMaiaElo;
      _gameAnalysisQuality = GameAnalysisQuality.fast;
      _gameSoundsEnabled = false;
      _gameHapticsEnabled = true;
      _controller._chessnutSoundsEnabled = true;
    });
    try {
      // Reset explicit preferences only: never clear games, captures or sessions.
      await _saveEnginePreferences();
      final preferences = await SharedPreferences.getInstance();
      // Drill setup is independent of its recoverable session/checkpoint.
      if (!await preferences.remove('endgameDrillSettingsV1')) {
        throw StateError('Drill preference reset failed');
      }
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
      _controller._started &&
      _controller._focused &&
      !_controller._reviewOpen &&
      _isViewingLivePosition;

  void _emitGameFeedback(GameFeedbackEvent event) {
    if (!_canEmitGameFeedback) return;
    if (!shouldEmitPhoneGameFeedback(
      chessnutActive: _controller._chessnutGameActive,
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
    final generation = _controller._generation;
    unawaited(
      (widget.gameFeedbackService ?? GameFeedbackService.instance).play(
        event,
        soundsEnabled: _gameSoundsEnabled,
        hapticsEnabled: _gameHapticsEnabled,
        isCurrent: () =>
            epoch == _feedbackEpoch &&
            generation == _controller._generation &&
            _canEmitGameFeedback &&
            !_controller._chessnutGameActive,
      ),
    );
  }

  void _emitAcceptedMoveFeedback() {
    final capture = _controller.sanMoves
        .toList(growable: false)
        .last
        .contains('x');
    final check = _controller.position.isCheck;
    _emitGameFeedback(
      acceptedMoveFeedbackEvent(capture: capture, check: check),
    );
  }

  Future<void> _setChessnutSoundsEnabled(bool enabled) async {
    setState(() => _controller._chessnutSoundsEnabled = enabled);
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
            onPressed: () => _openExternalLink(
              context,
              'https://github.com/Dash1971/mobile-maia-research/blob/'
              'main/studies/move-history-2026-10-09/REPORT.md',
            ),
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
            onPressed: () => _openExternalLink(context, maiaProjectUrl),
            icon: const Icon(Icons.open_in_new),
            label: Text(l10n(context).maiaProjectSource),
          ),
          const SizedBox(height: 8),
          Text(l10n(context).aboutLichessCredits),
          TextButton.icon(
            onPressed: () =>
                _openExternalLink(context, lichessMobileProjectUrl),
            icon: const Icon(Icons.open_in_new),
            label: const Text('Lichess Mobile'),
          ),
          Text(l10n(context).aboutScannerCredits),
          TextButton.icon(
            onPressed: () =>
                _openExternalLink(context, openBoardScannerProjectUrl),
            icon: const Icon(Icons.open_in_new),
            label: const Text('Open Board Scanner'),
          ),
          const SizedBox(height: 8),
          Text(l10n(context).aboutBoardCredits),
          TextButton.icon(
            onPressed: () => _openExternalLink(context, lichessChessgroundUrl),
            icon: const Icon(Icons.open_in_new),
            label: const Text('Lichess Flutter Chessground'),
          ),
          TextButton.icon(
            onPressed: () =>
                _openExternalLink(context, lichessMultistockfishUrl),
            icon: const Icon(Icons.open_in_new),
            label: const Text('Lichess multistockfish'),
          ),
          const SizedBox(height: 8),
          Text(l10n(context).aboutReviewCredits),
          TextButton.icon(
            onPressed: () => _openExternalLink(context, enCroissantProjectUrl),
            icon: const Icon(Icons.open_in_new),
            label: Text(l10n(context).enCroissantProjectSource),
          ),
          TextButton.icon(
            onPressed: () =>
                _openExternalLink(context, openBrillyFinderProjectUrl),
            icon: const Icon(Icons.open_in_new),
            label: const Text('Open Brilly Finder'),
          ),
          const SizedBox(height: 8),
          Text(l10n(context).aboutLicence),
          TextButton.icon(
            onPressed: () => _openExternalLink(context, mobileMaiaSourceUrl),
            icon: const Icon(Icons.code),
            label: Text(l10n(context).mobileMaiaSource),
          ),
          Text(l10n(context).aboutIndependent),
        ],
      ),
    );
  }

  Widget _storageWarning() {
    final media = MediaQuery.of(context);
    final usableHeight =
        media.size.height - media.viewInsets.vertical - media.padding.vertical;
    return Semantics(
      liveRegion: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: max(0, usableHeight) * .25),
        child: SingleChildScrollView(
          primary: false,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _controller.storageRecovered
                      ? l10n(context).savedPositionRecoveryLimited
                      : _controller._storageBlocked &&
                            !_controller.storageConversionFailed
                      ? l10n(context).savedGameVersionUnsupported
                      : l10n(context).gameStorageFailed,
                ),
                if (!_controller._storageBlocked &&
                    (!_controller.initialized || _drill != null) &&
                    !_controller._startingGame)
                  TextButton(
                    onPressed: _drill == null
                        ? _initialize
                        : _controller.retryDrillSave,
                    child: Text(l10n(context).retry),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showRecentGames({PageStorageBucket? position}) async {
    if (_controller._startingGame) return;
    final bucket = position ?? PageStorageBucket();
    final navigator = Navigator.of(context);
    while (mounted) {
      final selected = await navigator.push<Map<String, dynamic>>(
        MaterialPageRoute(
          builder: (_) =>
              PageStorage(bucket: bucket, child: const RecentGamesPage()),
        ),
      );
      if (selected == null || !mounted) return;
      final importedId = selected['importedSessionId'];
      if (importedId is String) {
        final source = readSessionTree(selected, selected['pgn'] as String);
        var returnToRecent = true;
        await Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) => ReviewPage(
              source: source,
              playerIsWhite: true,
              title: l10n(context).gameReview,
              returnToPrevious: true,
              continuePlaying: selected['recentState'] == 'incomplete',
              editableMainline: false,
              maiaElo: _analysisElo,
              secondMaiaElo: _secondMaiaEnabled ? _secondMaiaElo : null,
              useMoveHistory: _controller.useMoveHistoryPreference,
              gameAnalysisQuality: _gameAnalysisQuality,
              electronicBoardTransport: _controller._boardLease.rawTransport,
              evaluator: widget.reviewEvaluator,
              maiaPolicyEvaluator: widget.maiaEvaluator,
              onHome: () async {
                returnToRecent = false;
                return true;
              },
              onContentSaved: (tree) =>
                  ActiveSessionStore.saveImportedAnnotations(importedId, tree),
            ),
          ),
        );
        if (!returnToRecent) return;
        continue;
      }
      _recentGamesPosition = bucket;
      await _restoreGame(selected);
      if (mounted && !_controller._started) _recentGamesPosition = null;
      return;
    }
  }

  Future<bool> _openAnalysisBoard({
    String? initialFen,
    bool initialFlipped = false,
    bool returnToPrevious = false,
    BuildContext? originContext,
  }) async {
    if (_controller._storageBlocked || _controller._startingGame) return false;
    if (!mounted) return false;
    final origin = originContext ?? context;
    if (!origin.mounted || ModalRoute.of(origin)?.isCurrent == false) {
      return false;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => AnalysisBoardPage(
          electronicBoardTransport: _controller._boardLease.rawTransport,
          initialSession: initialFen == null
              ? AnalysisSession.start()
              : AnalysisSession.fromFen(initialFen),
          initialFlipped: initialFlipped,
          returnToPrevious: returnToPrevious,
          useMoveHistory: _controller.useMoveHistoryPreference,
          maiaElo: _analysisElo,
          secondMaiaElo: _secondMaiaEnabled ? _secondMaiaElo : null,
          gameAnalysisQuality: _gameAnalysisQuality,
          maiaPolicyEvaluator: widget.maiaEvaluator,
        ),
      ),
    );
    return true;
  }

  Future<void> _scanBoardFromHome({BoardScanImage? recoveredImage}) async {
    if (!_controller.initialized ||
        _controller._storageBlocked ||
        _controller._startingGame) {
      if (recoveredImage != null) await widget.scanner.discard(recoveredImage);
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (editorContext) => BoardEditorPage(
          initialFen: dc.kInitialFEN,
          scanOnOpen: true,
          scanner: widget.scanner,
          recoveredScan: recoveredImage,
          onAnalyze: (position) async {
            await _openAnalysisBoard(
              initialFen: position.fen,
              initialFlipped: position.flipped,
              returnToPrevious: true,
              originContext: editorContext,
            );
          },
          onContinue: (fen) => _continueFromPosition(
            context,
            fen,
            [fen],
            useMoveHistory: _controller.useMoveHistoryPreference,
            transport: _controller._boardLease.rawTransport,
          ),
        ),
      ),
    );
  }

  bool _openingDrills = false;

  Future<void> _openHomeDrills() async {
    if (_openingDrills) return;
    _openingDrills = true;
    try {
      if (!await _controller.saveGame(userAction: true)) return;
      await ActiveSessionStore.startNew();
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const EndgameDrillsPage()),
      );
    } catch (error, stack) {
      _controller.handleStorageFailure(error, stack);
    } finally {
      _openingDrills = false;
    }
  }

  Future<void> _showHomeBoardSetup() async {
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (context) => StatefulBuilder(
          builder: (sheetContext, refresh) {
            _homeBoardRefresh = () {
              if (sheetContext.mounted) refresh(() {});
            };
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                child: _homeBoardControls(),
              ),
            );
          },
        ),
      );
    } finally {
      _homeBoardRefresh = null;
    }
  }

  Widget _homeBoardControls() {
    final busy =
        _controller._chessnutState == ElectronicBoardConnectionState.scanning ||
        _controller._chessnutState ==
            ElectronicBoardConnectionState.connecting ||
        _controller._chessnutState == ElectronicBoardConnectionState.connected;
    return Column(
      key: const ValueKey('home-board-setup'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n(context).electronicBoard,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            IconButton(
              tooltip: l10n(context).close,
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close),
            ),
          ],
        ),
        if (_controller._useChessnutGo) ...[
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
                  _controller._chessnutReady
                      ? Icons.bluetooth_connected
                      : Icons.bluetooth_searching,
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(_boardText(_controller._chessnutMessage))),
                if (_controller._chessnutBatteryPercent != null)
                  Text(
                    l10n(context).chessnutBattery(
                      displayNumber(
                        context,
                        _controller._chessnutBatteryPercent!,
                      ),
                      _controller._chessnutCharging ? 'yes' : 'no',
                    ),
                  ),
              ],
            ),
          ),
          if (_controller._genericBoards &&
              _controller._boardKind != BoardKind.chessnut &&
              _controller._chessnutReady)
            CheckboxListTile(
              key: const ValueKey('board-confirm-setup'),
              contentPadding: EdgeInsets.zero,
              value: _controller._boardSetupConfirmed,
              title: Text(l10n(context).boardConfirmSetup),
              subtitle: Text(l10n(context).boardConfirmSetupHelp),
              onChanged: (value) =>
                  _controller.confirmBoardSetup(value ?? false),
            ),
          if (_controller._chessnutReady &&
              (!_controller._genericBoards ||
                  _controller._boardKind == BoardKind.chessnut))
            SwitchListTile(
              title: Text(l10n(context).boardSounds),
              subtitle: Text(l10n(context).checkCheckmateIllegalMoves),
              value: _controller._chessnutSoundsEnabled,
              onChanged: (value) async {
                await _setChessnutSoundsEnabled(value);
                _homeBoardRefresh?.call();
                _updateScreenWakeLock();
              },
            ),
          const SizedBox(height: 8),
        ],
        OutlinedButton.icon(
          key: const ValueKey('chessnut-connect-button'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(56),
          ),
          onPressed: busy
              ? null
              : () => _controller.setUseElectronicBoard(
                  !_controller._chessnutReady,
                ),
          icon: Icon(
            _controller._chessnutReady
                ? Icons.bluetooth_disabled
                : Icons.bluetooth,
          ),
          label: Text(
            _controller._chessnutReady
                ? l10n(context).disconnect
                : l10n(context).connectBoard,
          ),
        ),
        if (_offersBoardSettings(_controller._chessnutMessage))
          _boardSettingsButton(context),
        if (_controller._useChessnutGo && !_controller._chessnutReady)
          TextButton.icon(
            key: const ValueKey('home-board-play-in-app'),
            style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: () => _controller.setUseElectronicBoard(false),
            icon: const Icon(Icons.smartphone_outlined),
            label: Text(l10n(context).playInApp),
          ),
        if (_controller._genericBoards && _controller._useChessnutGo)
          TextButton.icon(
            key: const ValueKey('choose-another-board'),
            onPressed: _controller._chooseOtherBoard,
            icon: const Icon(Icons.devices_other),
            label: Text(l10n(context).chooseAnotherBoard),
          ),
        if (_controller._useChessnutGo)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _controller._genericBoards
                  ? l10n(context).boardGameRestriction
                  : l10n(context).chessnutGameRestriction,
              style: const TextStyle(fontSize: 12),
            ),
          ),
      ],
    );
  }

  String get _homeBoardStatus {
    if (!_controller._chessnutReady) {
      return _boardText(_controller._chessnutMessage);
    }
    if (_controller._genericBoards &&
        _controller._boardKind != BoardKind.chessnut &&
        !_controller._boardSetupConfirmed) {
      return l10n(context).boardConfirmPosition;
    }
    return l10n(context).boardStartingPosition;
  }

  Widget _homeActions() => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      IconButton(
        key: const ValueKey('home-settings-button'),
        constraints: const BoxConstraints(minWidth: 56, minHeight: 56),
        iconSize: 30,
        tooltip: l10n(context).settings,
        onPressed: () => setState(() => _controller._settingsOpen = true),
        icon: const Icon(Icons.settings_outlined),
      ),
      IconButton(
        key: const ValueKey('home-board-button'),
        constraints: const BoxConstraints(minWidth: 56, minHeight: 56),
        iconSize: 30,
        tooltip: l10n(context).electronicBoard,
        onPressed:
            _controller.initialized &&
                !_controller._startingGame &&
                !_controller._storageBlocked
            ? _showHomeBoardSetup
            : null,
        icon: Badge(
          isLabelVisible: _controller._chessnutReady,
          backgroundColor: Theme.of(context).colorScheme.primary,
          child: Icon(
            _controller._chessnutReady
                ? Icons.bluetooth_connected
                : Icons.bluetooth,
            color: _controller._chessnutReady
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    ],
  );

  Widget _homeShortcuts() {
    final enabled =
        _controller.initialized &&
        !_controller._storageBlocked &&
        !_controller._startingGame;
    Widget action(
      Key key,
      IconData icon,
      String label,
      VoidCallback? onPressed,
    ) => OutlinedButton.icon(
      key: key,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(56),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      ),
      onPressed: onPressed,
      icon: Icon(icon),
      label: Text(label, textAlign: TextAlign.center),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        action(
          const ValueKey('home-analysis-board'),
          Icons.analytics_outlined,
          l10n(context).analysisBoard,
          enabled ? _openAnalysisBoard : null,
        ),
        const SizedBox(height: 12),
        action(
          const ValueKey('home-recent-games'),
          Icons.history,
          l10n(context).recentGames,
          enabled ? _showRecentGames : null,
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final drills = action(
              const ValueKey('home-endgame-drills'),
              Icons.adjust,
              l10n(context).endgameDrills,
              enabled ? _openHomeDrills : null,
            );
            final scan = action(
              const ValueKey('home-scan-board'),
              Icons.photo_camera_outlined,
              l10n(context).scanBoard,
              enabled ? _scanBoardFromHome : null,
            );
            if (constraints.maxWidth < 300 ||
                MediaQuery.textScalerOf(context).scale(14) > 21) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [drills, const SizedBox(height: 12), scan],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: drills),
                const SizedBox(width: 12),
                Expanded(child: scan),
              ],
            );
          },
        ),
      ],
    );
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
                  _controller._chessnutReady
                      ? Icons.bluetooth_connected
                      : Icons.bluetooth,
                ),
                title: Text(
                  _controller._chessnutDeviceName ??
                      (_controller._genericBoards
                          ? l10n(context).electronicBoard
                          : 'Chessnut'),
                ),
                subtitle: Text(_boardText(_controller._chessnutMessage)),
                trailing: _controller._chessnutBatteryPercent == null
                    ? null
                    : Text(
                        l10n(context).chessnutBattery(
                          displayNumber(
                            context,
                            _controller._chessnutBatteryPercent!,
                          ),
                          _controller._chessnutCharging ? 'yes' : 'no',
                        ),
                      ),
              ),
              if (_offersBoardSettings(_controller._chessnutMessage))
                _boardSettingsButton(context),
              if (!_controller._genericBoards ||
                  _controller._boardKind == BoardKind.chessnut)
                SwitchListTile(
                  secondary: const Icon(Icons.volume_up_outlined),
                  value: _controller._chessnutSoundsEnabled,
                  title: Text(l10n(context).boardSounds),
                  subtitle: Text(l10n(context).checkCheckmateIllegalMoves),
                  onChanged: (enabled) => Navigator.pop(
                    context,
                    enabled ? 'sounds-on' : 'sounds-off',
                  ),
                ),
              if (_controller._chessnutReady)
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
              if (_controller._chessnutGameActive)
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
    if (action == 'app') await _controller.playInApp();
    if (action == 'connect') await _controller._connectChessnut();
    if (action == 'disconnect') await _controller._disconnectChessnut();
    if (action == 'sounds-on') await _setChessnutSoundsEnabled(true);
    if (action == 'sounds-off') await _setChessnutSoundsEnabled(false);
  }

  double get _chessnutStatusHeight =>
      _controller._chessnutResetPending ||
          _controller._pendingMotorPromotion != null
      ? max(60, MediaQuery.textScalerOf(context).scale(12) * 3 + 16)
      : max(32, MediaQuery.textScalerOf(context).scale(12) + 12);

  bool get _stackChessnutActions =>
      MediaQuery.textScalerOf(context).scale(14) > 21;

  double get _chessnutActionsHeight =>
      max(48, MediaQuery.textScalerOf(context).scale(14) + 16) *
      (_stackChessnutActions ? 2 : 1);

  double get _chessnutBannerHeight =>
      _chessnutStatusHeight +
      (_controller._chessnutReady && !_controller._chessnutResetPending
          ? 0
          : _chessnutActionsHeight);

  Widget _chessnutStatusBanner() {
    final connecting =
        _controller._chessnutState == ElectronicBoardConnectionState.scanning ||
        _controller._chessnutState ==
            ElectronicBoardConnectionState.connecting ||
        _controller._chessnutState == ElectronicBoardConnectionState.connected;
    final message =
        _controller._chessnutResetPending && _controller._chessnutReady
        ? l10n(context).continuationSetupHelp
        : _controller._chessnutReady
        ? _boardText(_controller._status)
        : connecting
        ? (_controller._genericBoards
              ? l10n(context).boardConnecting
              : l10n(context).connectingChessnut)
        : _controller._chessnutState == ElectronicBoardConnectionState.error
        ? (_controller._genericBoards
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
                    _controller._chessnutReady
                        ? Icons.bluetooth_connected
                        : Icons.bluetooth_disabled,
                    size: 17,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      message,
                      maxLines:
                          _controller._chessnutResetPending ||
                              _controller._pendingMotorPromotion != null
                          ? 3
                          : 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  if (_controller._genericBoards &&
                      _controller._boardKind == BoardKind.squareOff &&
                      _controller._chessnutReady &&
                      _controller._pendingPhysicalMaiaMove != null)
                    IconButton(
                      key: const ValueKey('board-confirm-motor'),
                      icon: const Icon(Icons.check, size: 18),
                      tooltip: _controller._pendingMotorPromotion != null
                          ? l10n(context).boardPromotionTitle
                          : l10n(context).boardConfirmPosition,
                      onPressed:
                          _controller._motorConfirmationAttempt == null &&
                              _controller._motorMoveDelivered ==
                                  _controller._pendingPhysicalMaiaMove
                          ? _controller._confirmMotorPosition
                          : null,
                    ),
                  if (_controller._chessnutReady &&
                      _controller._chessnutBatteryPercent != null)
                    Text(
                      l10n(context).chessnutBattery(
                        displayNumber(
                          context,
                          _controller._chessnutBatteryPercent!,
                        ),
                        _controller._chessnutCharging ? 'yes' : 'no',
                      ),
                      style: const TextStyle(fontSize: 12),
                    ),
                ],
              ),
            ),
          ),
          if (!_controller._chessnutReady || _controller._chessnutResetPending)
            SizedBox(
              height: _chessnutActionsHeight,
              child: Flex(
                direction: _stackChessnutActions
                    ? Axis.vertical
                    : Axis.horizontal,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!_controller._chessnutReady)
                    Expanded(
                      child: TextButton(
                        key: const ValueKey('chessnut-inline-reconnect'),
                        onPressed: connecting
                            ? null
                            : _controller._connectChessnut,
                        child: Text(
                          l10n(context).reconnect,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  Expanded(
                    child: TextButton(
                      key: const ValueKey('chessnut-play-in-app'),
                      onPressed: _controller.playInApp,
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
    final ply = _displayPly.clamp(0, _controller.ply);
    final position = _controller.positionAt(ply);
    final fen = position.fen;
    final lastMove = ply == 0
        ? null
        : dc.NormalMove.fromUci(_controller.uciMoves.elementAt(ply - 1));
    return cg.GameData(
      fen: _showPremovePlan
          ? _controller._premoves.project(
              fen,
              _controller.playerIsWhite ? dc.Side.white : dc.Side.black,
            )
          : fen,
      playerSide:
          !_controller._started ||
              _controller.finished ||
              _controller.drawOfferEvaluating ||
              (_controller._claimRequest != null) ||
              !_controller._focused ||
              _controller.clock.paused ||
              !_isViewingLivePosition ||
              _controller._chessnutGameActive
          ? cg.PlayerSide.none
          : _controller.playerIsWhite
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
    if (resetPremove) _viewedPly = null;
    _gameBoardController.updatePosition(
      _gameBoardData(),
      animate: animate,
      resetPremove: resetPremove,
    );
    _updateScreenWakeLock();
    _scrollLiveMovesToEnd();
  }

  void _stepGameHistory(int delta) => _showGamePly(_displayPly + delta);

  void _showGamePly(int ply) {
    if (!_controller.started) return;
    final last = _controller.ply;
    final next = ply.clamp(0, last);
    if (next != _displayPly) _cancelGameFeedback();
    _controller.clearPremoves();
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

  void _onGameChanged() {
    if (!mounted) return;
    setState(() {});
    if (_controller._resetDialogOpen) _resetDialogRevision.value++;
    _homeBoardRefresh?.call();
  }

  void _updateScreenWakeLock([AppLifecycleState? lifecycleState]) {
    final foreground =
        (lifecycleState ?? WidgetsBinding.instance.lifecycleState) ==
        AppLifecycleState.resumed;
    final enabled = foreground && _controller._started && !_controller.finished;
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

  dc.NormalMove? _takeSinglePremove() {
    final move = _gameBoardController.premove;
    _clearSinglePremove();
    return move is dc.NormalMove ? move : null;
  }

  void _clearSinglePremove() {
    _changingPremove = true;
    _gameBoardController.premove = null;
    _changingPremove = false;
  }

  void _onPremoveChanged() {
    if (_changingPremove || !_controller._multiplePremoves) return;
    final move = _gameBoardController.premove;
    if (move is! dc.NormalMove) return;
    _controller.addPremove(move);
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
    _controller.clearPremoves();
    setState(() {});
    _gameBoardController.updatePosition(_gameBoardData(), animate: false);
  }

  Future<void> _onGameBoardMove(dc.Move move, {bool? viaDragAndDrop}) =>
      _controller.commitHumanMove(move.uci);

  Future<void> _offerDraw() async {
    if (_controller._startingGame) return;
    if (!_controller.canOfferDraw) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n(context).offerDraw),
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
    if (confirmed != true || !mounted || !_controller.canOfferDraw) return;

    await _controller.offerDraw();
  }

  Future<void> _resign() async {
    if (_controller._startingGame) return;
    if (!_controller._started ||
        _controller.finished ||
        _controller._thinking ||
        _controller.drawOfferEvaluating) {
      return;
    }
    final generation = _controller._generation;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n(context).resign),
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
        generation != _controller._generation ||
        _controller.finished) {
      return;
    }
    _controller.resign();
  }

  Future<bool> _goHomeWithSource() async {
    if (!await _controller.goHome()) return false;
    return await widget.onHome?.call() ?? true;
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
    if (_drill != null) {
      await _controller.requestDrillExit(home: !returnToRecentGames);
      return;
    }
    if (_controller._startingGame || _controller._leavingGame) return;
    _controller._leavingGame = true;
    try {
      if (!_controller.finished && !_controller.canDiscardEmptyGame) {
        final confirmed = await _confirmEraseCurrentGame();
        if (!confirmed || !mounted) return;
      }
      if (!mounted) return;
      final recentPosition = returnToRecentGames ? _recentGamesPosition : null;
      final returnToSource = returnToRecentGames && widget.returnToPrevious;
      final leave = returnToSource
          ? await _controller.goHome()
          : await _goHomeWithSource();
      if (!leave || !mounted) return;
      if (returnToSource) {
        Navigator.of(context).pop();
        return;
      }
      Navigator.of(context).popUntil((route) => route.isFirst);
      if (recentPosition != null) {
        unawaited(_showRecentGames(position: recentPosition));
      }
    } catch (error, stackTrace) {
      _controller.handleStorageFailure(error, stackTrace);
    } finally {
      _controller._leavingGame = false;
    }
  }

  final _resetDialogRevision = ValueNotifier<int>(0);
  BuildContext? _resetDialogContext;

  Future<bool> _presentResetDialog() async {
    try {
      return await showDialog<bool>(
            context: context,
            builder: (dialogContext) {
              _resetDialogContext = dialogContext;
              return ValueListenableBuilder<int>(
                valueListenable: _resetDialogRevision,
                builder: (context, _, _) {
                  final completed = _controller.finished;
                  return AlertDialog(
                    scrollable: true,
                    title: Text(
                      completed ? l10n(context).newGame : l10n(context).reset,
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
                        if (_controller._resetDialogHardware) ...[
                          const SizedBox(height: 12),
                          Text(
                            _controller._boardReset.armed
                                ? l10n(context).boardNewGameConfirmInstruction
                                : l10n(context).boardNewGameConfirmationExpired,
                          ),
                        ],
                      ],
                    ),
                    actions: [
                      TextButton(
                        onPressed: () {
                          _controller.disarmBoardReset();
                          Navigator.pop(dialogContext, false);
                        },
                        child: Text(l10n(context).cancel),
                      ),
                      FilledButton(
                        onPressed: () {
                          if (_controller._resetDialogAccepting) return;
                          _controller._resetDialogAccepting = true;
                          Navigator.pop(dialogContext, true);
                        },
                        child: Text(
                          completed
                              ? l10n(context).newGame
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
    }
  }

  bool _acceptResetDialog() {
    final dialog = _resetDialogContext;
    if (dialog == null || !dialog.mounted) return false;
    Navigator.of(dialog).pop(true);
    return true;
  }

  Future<void> _copyPgn() async => PgnFiles.copyToClipboard(
    this,
    _controller.exportPgn(),
    includeAnalysis: _includePgnAnalysis,
  );

  Future<void> _copyCurrentFen() async =>
      PgnFiles.copyToClipboard(this, _controller.position.fen, fen: true);

  Future<void> _showGameMenu() async {
    if (_controller.drawOfferEvaluating) return;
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
              if (_controller.drawClaimAvailable &&
                  !_controller._physicalMoveInProgress &&
                  _controller._pendingPhysicalMaiaMove == null)
                ListTile(
                  leading: const Icon(Icons.balance),
                  title: Text(l10n(context).claimADraw),
                  onTap: () => Navigator.pop(context, 'claim'),
                ),
              if (_controller.canOfferDraw)
                ListTile(
                  leading: const Icon(Icons.handshake_outlined),
                  title: Text(l10n(context).offerDraw),
                  onTap: () => Navigator.pop(context, 'draw'),
                ),
              ListTile(
                enabled:
                    !_controller.finished &&
                    !_controller._thinking &&
                    !_controller.drawOfferEvaluating,
                leading: const Icon(Icons.flag_outlined),
                title: Text(l10n(context).resign),
                onTap:
                    !_controller.finished &&
                        !_controller._thinking &&
                        !_controller.drawOfferEvaluating
                    ? () => Navigator.pop(context, 'resign')
                    : null,
              ),
              ListTile(
                enabled: _controller.canTakeBack,
                leading: const Icon(CupertinoIcons.arrow_uturn_left),
                title: Text(l10n(context).takeBackMove),
                onTap: _controller.canTakeBack
                    ? () => Navigator.pop(context, 'takeback')
                    : null,
              ),
              if (_drill != null) ...[
                ListTile(
                  leading: const Icon(Icons.replay),
                  title: Text(l10n(context).retry),
                  onTap: () => Navigator.pop(context, 'retry'),
                ),
                ListTile(
                  leading: const Icon(Icons.save_outlined),
                  title: Text(l10n(context).drillSaveGame),
                  onTap: () => Navigator.pop(context, 'save-drill'),
                ),
              ],
              ListTile(
                leading: const Icon(Icons.refresh),
                title: Text(
                  _drill != null
                      ? l10n(context).drillNewPosition
                      : _controller.finished
                      ? l10n(context).newGame
                      : l10n(context).reset,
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
      case 'retry':
        await _controller.newDrillPosition(retry: true);
      case 'save-drill':
        await _controller.saveDrillToRecent();
      case 'flip':
        setState(() => _controller._boardFlipped = !_controller._boardFlipped);
        unawaited(_controller.saveGame());
      case 'analysis':
        await _analyzeGame();
      case 'claim':
        await _controller.promptDrawClaim(force: true);
      case 'draw':
        await _offerDraw();
      case 'resign':
        await _resign();
      case 'takeback':
        await _controller.takeBack();
      case 'new':
        await _controller.requestNewGame();
    }
  }

  void _scheduleGameConclusion({bool playFeedback = true}) {
    if (_controller._pendingMotorPromotion != null) return;
    if (_controller._resetDialogOpen) return;
    if (!mounted ||
        !_controller._started ||
        _controller._clearingGameSession ||
        !_controller.finished ||
        _resultDialogShown) {
      return;
    }
    final generation = _controller._generation;
    _resultDialogShown = true;
    if (playFeedback && !_controller._chessnutGameActive) {
      _gameEndFeedbackTimer?.cancel();
      _gameEndFeedbackTimer = Timer(const Duration(milliseconds: 500), () {
        if (!mounted ||
            generation != _controller._generation ||
            !_controller.finished) {
          return;
        }
        _emitGameFeedback(GameFeedbackEvent.gameEnd);
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          _controller._started &&
          !_controller._clearingGameSession &&
          generation == _controller._generation &&
          _controller.finished) {
        unawaited(_showGameConclusion());
      }
    });
  }

  Future<void> _showGameConclusion() async {
    if (_drill != null) {
      await _showDrillConclusion();
      return;
    }
    final result =
        _controller.result ??
        _controller.tree.headers['Result']?.toString() ??
        '*';
    final action = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        key: const ValueKey('game-conclusion-dialog'),
        title: Text(switch (result) {
          '1-0' => l10n(context).whiteIsVictorious,
          '0-1' => l10n(context).blackIsVictorious,
          '1/2-1/2' => l10n(context).theGameIsADraw,
          _ => l10n(context).gameOver,
        }),
        content:
            result == '1/2-1/2' &&
                _controller.tree.headers['Termination'] != null
            ? Text(_controller._resultText.text(context))
            : null,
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
      if (_controller._chessnutGameActive) {
        await _controller.goHome();
        final position = _controller._chessnutPosition;
        if (position != null) _controller._queueChessnutPosition(position);
      } else {
        await _controller.startGame();
      }
    } else if (action == 'analysis') {
      await _analyzeGame();
    }
  }

  Future<void> _analyzeGame() async {
    try {
      await _controller.saveGame(userAction: true);
      if (!mounted) return;
      final initialTree = _controller.beginReview();
      if (initialTree == null) return;
      final currentFen = initialTree.root
          .nodeAt(initialTree.playedPath)
          .position
          .fen;
      _reviewUseMoveHistory = _controller.useMoveHistory;
      _reviewHistoryPrefix = _controller.historyPrefix;
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) => ReviewPage(
            evaluator: widget.reviewEvaluator,
            electronicBoardTransport: _controller._boardLease.rawTransport,
            source: initialTree,
            useMoveHistory: _reviewUseMoveHistory,
            historyPrefix: _reviewHistoryPrefix,
            playerIsWhite: _controller.playerIsWhite,
            editableMainline: false,
            maiaElo: _analysisElo,
            secondMaiaElo: _secondMaiaEnabled ? _secondMaiaElo : null,
            gameAnalysisQuality: _gameAnalysisQuality,
            initialCurrentFen: currentFen,
            initialPath: initialTree.playedPath,
            title: l10n(context).analysisBoard,
            returnToGame: !_controller.finished,
            onContentSaved: _saveReviewContent,
            onHome: _goHomeWithSource,
          ),
        ),
      );
    } catch (error, stack) {
      _controller.reportSaveFailure(error, stack, userAction: true);
    } finally {
      if (mounted && _controller._reviewOpen) {
        _controller.endReview();
      }
    }
  }

  @override
  Widget build(BuildContext context) => FocusDetector(
    onFocusLost: () => _controller.focusChanged(false),
    onFocusRegained: () => _controller.focusChanged(true),
    onForegroundLost: () => unawaited(_controller.saveGame()),
    child: _buildPage(context),
  );

  Widget _buildPage(BuildContext context) {
    if (_drill != null && !_controller._started) {
      return Scaffold(
        appBar: _controller._storageFailed
            ? AppBar(
                title: Text(l10n(context).endgameDrills),
                leading: BackButton(
                  onPressed: () => _controller.exitDrill(home: false),
                ),
              )
            : null,
        body: Center(
          child: _controller._storageFailed
              ? _storageWarning()
              : const CircularProgressIndicator(),
        ),
      );
    }
    final showingSettings = !_controller._started && _controller._settingsOpen;
    // The sidebar adds 8 dp above and below the board. Android system bars
    // must leave room for that padding as well as the minimum 160 dp grid;
    // otherwise use the full-size scrolling layout below.
    final sidebar =
        _controller._started &&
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
              onPressed: () =>
                  setState(() => _controller._settingsOpen = false),
              icon: const Icon(Icons.arrow_back),
              tooltip: l10n(context).back,
            )
          : _controller._started
          ? IconButton(
              key: const ValueKey('game-home-button'),
              onPressed: _controller._startingGame ? null : _requestHome,
              icon: const Icon(Icons.home_outlined),
              tooltip: l10n(context).home,
            )
          : null,
      title: Text(
        _controller._started
            ? (_drill?.config?.kind.label(l10n(context)) ?? '')
            : showingSettings
            ? l10n(context).settings
            : 'Mobile Maia',
      ),
      actions: [
        if (!_controller._started && !showingSettings)
          IconButton(
            onPressed: _showAbout,
            icon: const Icon(Icons.info_outline),
            tooltip: l10n(context).about,
          ),
        if (_controller._started) ...[
          if (_controller._chessnutGameActive)
            IconButton(
              key: const ValueKey('chessnut-status-button'),
              onPressed: _showChessnutPanel,
              icon: Icon(
                _controller._chessnutReady
                    ? Icons.bluetooth_connected
                    : Icons.bluetooth_disabled,
              ),
              tooltip: l10n(context).chessnutStatus,
            ),
          IconButton(
            key: const ValueKey('new-game-button'),
            onPressed: _controller._storageBlocked || _controller._startingGame
                ? null
                : _controller.requestNewGame,
            icon: const Icon(Icons.refresh),
            tooltip: _drill != null
                ? l10n(context).drillNewPosition
                : _controller.finished
                ? l10n(context).newGame
                : l10n(context).reset,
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
                    _controller.exportPgn(),
                    includeAnalysis: _includePgnAnalysis,
                  );
                }
              }
              if (value == 'share') {
                if (context.mounted) {
                  await PgnFiles.export(
                    context,
                    _controller.exportPgn(),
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
      persistentFooterButtons: _controller._storageFailed
          ? [_storageWarning()]
          : null,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (!_controller._started) {
              if (_controller._settingsOpen) {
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
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 1,
                            child: SingleChildScrollView(
                              child: _setupCard(
                                minimumHeight: constraints.maxHeight < 500
                                    ? max(0.0, constraints.maxHeight - 24)
                                    : 0,
                                compact: constraints.maxHeight < 500,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              children: [
                                Expanded(
                                  child: SingleChildScrollView(
                                    child: _homeShortcuts(),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                _homeActions(),
                              ],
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _setupCard(),
                        const SizedBox(height: 16),
                        _homeShortcuts(),
                      ],
                    ),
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
                  if (_controller._multiplePremoves &&
                      _controller._premovesEnabled &&
                      !_controller._chessnutGameActive)
                    _premoveStrip(),
                  if (_controller._chessnutGameActive) ...[
                    const SizedBox(height: 6),
                    _chessnutStatusBanner(),
                  ],
                  if (_controller._maiaFailed)
                    TextButton(
                      onPressed: _controller.retryMaia,
                      child: Text(l10n(context).maiaErrorRetry),
                    )
                  else if (_controller._thinking && !_controller.isPlayerTurn)
                    Text(l10n(context).maiaIsThinking)
                  else if (_drill != null)
                    _drillPrompt(),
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
                              (_controller._chessnutGameActive
                                  ? _chessnutBannerHeight + 6
                                  : 0) +
                              (!_controller._premoves.isEmpty ? 48 : 0);
                          if (panel.maxHeight <
                              56 + rowHeight * 2 + 56 + minimumMiddle) {
                            final recoveryFirst =
                                _controller._chessnutGameActive &&
                                (!_controller._chessnutReady ||
                                    _controller._chessnutResetPending ||
                                    _controller._pendingMotorPromotion != null);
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
            // Large translated drill hints can wrap. Reserve their extra lines
            // rather than letting them push the fixed board/control column out.
            var wrappedDrillHintHeight = 0.0;
            if (_drill != null && contentWidth > 0) {
              final hint = TextPainter(
                text: TextSpan(
                  text: _drillPromptText,
                  style: DefaultTextStyle.of(context).style,
                ),
                textDirection: Directionality.of(context),
                textScaler: MediaQuery.textScalerOf(context),
                locale: Localizations.maybeLocaleOf(context),
              )..layout(maxWidth: contentWidth);
              final lines = hint.computeLineMetrics();
              if (lines.length > 1) {
                wrappedDrillHintHeight = hint.height - lines.first.height;
              }
              hint.dispose();
            }
            // Keep the live board fixed while moves alone scroll horizontally.
            final availableBoardSize = min(
              contentWidth,
              max(
                0.0,
                contentHeight -
                    (206 +
                        wrappedDrillHintHeight +
                        2 * _playerRowHeight +
                        max(
                              0,
                              MediaQuery.textScalerOf(context).scale(14) - 14,
                            ) *
                            1.5) -
                    (_controller._multiplePremoves &&
                            _controller._premovesEnabled &&
                            !_controller._chessnutGameActive
                        ? 48
                        : 0) -
                    (_controller._chessnutGameActive
                        ? _chessnutBannerHeight + 6
                        : 0),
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
                if (_controller._multiplePremoves &&
                    _controller._premovesEnabled &&
                    !_controller._chessnutGameActive)
                  _premoveStrip(),
                if (_controller._chessnutGameActive) ...[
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
                if (_controller._maiaFailed)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n(context).maiaErrorPleaseRetry,
                          maxLines: 1,
                        ),
                      ),
                      TextButton(
                        onPressed: _controller.retryMaia,
                        child: Text(l10n(context).retry),
                      ),
                    ],
                  )
                else if (_controller._thinking && !_controller.isPlayerTurn)
                  Text(
                    l10n(context).maiaIsThinking,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  )
                else if (_drill != null)
                  _drillPrompt(),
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
      bottomNavigationBar:
          !_controller._started && !_controller._settingsOpen && !wideHome
          ? SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: _homeActions(),
              ),
            )
          : null,
    );
    final starting =
        _drill == null &&
        (_controller._startingGame ||
            (widget.returnToPrevious &&
                widget.startingFen != null &&
                !_controller._started &&
                !_controller._storageFailed));
    return PopScope<void>(
      canPop:
          !showingSettings &&
          !starting &&
          (!_controller._started ||
              (widget.returnToPrevious && _controller._storageFailed)),
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) {
          // The source can restore before this child's pop animation ends.
          if (widget.returnToPrevious) _controller._clearingGameSession = true;
          return;
        }
        if (_gameBoardController.pendingPromotion != null) {
          _gameBoardController.pendingPromotion = null;
          return;
        }
        if (starting) return;
        if (showingSettings) {
          setState(() => _controller._settingsOpen = false);
        } else if (_controller._started) {
          await _requestHome(returnToRecentGames: true);
        }
      },
      child: page,
    );
  }

  Widget _setupCard({bool compact = false, double minimumHeight = 0}) {
    return Card(
      key: const ValueKey('home-play-card'),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: minimumHeight),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 8 : 16,
            vertical: compact ? 4 : 16,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!compact) Text(l10n(context).yourSide),
                  SizedBox(height: compact ? 4 : 8),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final stackSides =
                          constraints.maxWidth /
                              (MediaQuery.textScalerOf(context).scale(14) /
                                  14) <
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
                        selected: {_controller.sideChoice},
                        onSelectionChanged: (value) {
                          final selected = value.first;
                          setState(() => _controller.sideChoice = selected);
                          unawaited(_persistSideChoice(selected));
                        },
                      );
                    },
                  ),
                  SizedBox(height: compact ? 0 : 16),
                  Text(
                    l10n(context).drillRatingValue(
                      displayNumber(
                        context,
                        normalizeMaiaRating(_controller.elo),
                      ),
                    ),
                  ),
                  Slider(
                    min: maiaMinimumRating.toDouble(),
                    max: maiaMaximumRating.toDouble(),
                    divisions: maiaRatingDivisions,
                    value: normalizeMaiaRating(_controller.elo).toDouble(),
                    label: displayNumber(
                      context,
                      normalizeMaiaRating(_controller.elo),
                    ),
                    onChanged: (value) =>
                        _changePlayElo(value.round(), persist: false),
                    onChangeEnd: (value) =>
                        _changePlayElo(value.round(), persist: true),
                  ),
                  SizedBox(height: compact ? 4 : 12),
                  DropdownButtonFormField<TimePreset>(
                    key: ValueKey('time-preset-${_controller.timePreset.name}'),
                    isExpanded: true,
                    initialValue: _controller.timePreset,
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
                    onChanged: _controller._useChessnutGo
                        ? null
                        : (value) {
                            if (value == null) return;
                            setState(() {
                              _controller.timePreset = value;
                              _controller.preferredTimePreset = value;
                            });
                            unawaited(_persistTimeControl());
                          },
                  ),
                  if (_controller.timePreset == TimePreset.custom) ...[
                    SizedBox(height: compact ? 4 : 8),
                    Text(
                      l10n(context).minutesValue(
                        displayNumber(context, _controller.customMinutes),
                      ),
                    ),
                    Slider(
                      min: 1,
                      max: 60,
                      divisions: 59,
                      value: _controller.customMinutes.toDouble(),
                      label: displayNumber(context, _controller.customMinutes),
                      onChanged: (value) => setState(() {
                        _controller.customMinutes = value.round();
                        _controller.preferredCustomMinutes =
                            _controller.customMinutes;
                      }),
                      onChangeEnd: (_) => unawaited(_persistTimeControl()),
                    ),
                    Text(
                      l10n(context).incrementSecondsValue(
                        displayNumber(context, _controller.customIncrement),
                      ),
                    ),
                    Slider(
                      min: 0,
                      max: 30,
                      divisions: 30,
                      value: _controller.customIncrement.toDouble(),
                      label: displayNumber(
                        context,
                        _controller.customIncrement,
                      ),
                      onChanged: (value) => setState(() {
                        _controller.customIncrement = value.round();
                        _controller.preferredCustomIncrement =
                            _controller.customIncrement;
                      }),
                      onChangeEnd: (_) => unawaited(_persistTimeControl()),
                    ),
                  ],
                ],
              ),
              SizedBox(height: compact ? 4 : 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton.icon(
                    key: const ValueKey('home-start-game'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(56),
                      backgroundColor: Theme.of(context).colorScheme.onSurface,
                      foregroundColor: Theme.of(context).colorScheme.surface,
                      shape: const StadiumBorder(),
                    ),
                    onPressed:
                        !_controller._storageBlocked &&
                            !_controller._startingGame &&
                            (_controller.initialized ||
                                widget.startingFen != null) &&
                            (!_controller._useChessnutGo ||
                                _controller._chessnutStartPositionReady)
                        ? _controller.startGame
                        : null,
                    icon: const Icon(Icons.play_arrow),
                    label: Text(l10n(context).play),
                  ),
                  if (_controller._useChessnutGo &&
                      !_controller._chessnutStartPositionReady)
                    Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            key: const ValueKey('home-board-status'),
                            style: TextButton.styleFrom(
                              minimumSize: const Size.fromHeight(48),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                            ),
                            onPressed: _showHomeBoardSetup,
                            child: Row(
                              children: [
                                Expanded(child: Text(_homeBoardStatus)),
                                const SizedBox(width: 8),
                                const Icon(Icons.chevron_right),
                              ],
                            ),
                          ),
                        ),
                        if (!_controller._chessnutReady)
                          IconButton(
                            key: const ValueKey('home-board-dismiss'),
                            tooltip: l10n(context).playInApp,
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                            onPressed: () =>
                                _controller.setUseElectronicBoard(false),
                            icon: const Icon(Icons.close),
                          ),
                      ],
                    ),
                ],
              ),
            ],
          ),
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
    bool excludeTitleSemantics = false,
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
                excludeSemantics: excludeTitleSemantics,
                header: !excludeTitleSemantics,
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
          excludeTitleSemantics: true,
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: DropdownButtonFormField<ClockTenths>(
              key: const ValueKey('clock-tenths-setting'),
              initialValue: _clockTenths,
              isExpanded: true,
              itemHeight: null,
              decoration: InputDecoration(
                labelText: l10n(context).tenthsOfSeconds,
              ),
              items: ClockTenths.values
                  .map(
                    (mode) => DropdownMenuItem(
                      value: mode,
                      child: Text(
                        switch (mode) {
                          ClockTenths.never => l10n(context).never,
                          ClockTenths.lessThan10s => l10n(
                            context,
                          ).whenTimeRemainingLessThanTenSeconds,
                          ClockTenths.always => l10n(context).always,
                        },
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(growable: false),
              onChanged: (mode) {
                if (mode == null) return;
                setState(() => _clockTenths = mode);
                unawaited(_saveEnginePreferences());
              },
            ),
          ),
          SwitchListTile(
            key: const ValueKey('premoves-setting'),
            title: Text(l10n(context).premoves),
            subtitle: Text(l10n(context).queueAMoveWhileMaiaIsThinking),
            value: _controller._premovesEnabled,
            onChanged: (value) {
              setState(() => _controller._premovesEnabled = value);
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
            value: _controller._premovePenalty,
            onChanged: _controller._premovesEnabled
                ? (value) {
                    setState(() => _controller._premovePenalty = value);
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
            value: _controller._multiplePremoves,
            onChanged: _controller._premovesEnabled
                ? (value) {
                    setState(() => _controller._multiplePremoves = value);
                    unawaited(_saveEnginePreferences());
                  }
                : null,
          ),
          SwitchListTile(
            key: const ValueKey('human-timing-setting'),
            value: _controller.humanTiming,
            title: Text(l10n(context).humanMoveTiming),
            subtitle: Text(l10n(context).variableNaturalPausesBeforeMaiaMoves),
            onChanged: (value) {
              setState(() => _controller.humanTiming = value);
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
                displayNumber(
                  context,
                  _controller.temperature,
                  decimalDigits: 2,
                ),
              ),
            ),
            subtitle: Slider(
              min: 0.00,
              max: 1.00,
              divisions: 20,
              value: _controller.temperature,
              label: displayNumber(
                context,
                _controller.temperature,
                decimalDigits: 2,
              ),
              onChanged: (value) => setState(() {
                _controller.temperature = value;
                if (_controller.temperature == 1.0 && _controller.topP == 1.0) {
                  _controller.maxOpeningVariety = false;
                }
              }),
              onChangeEnd: (_) => unawaited(_saveEnginePreferences()),
            ),
          ),
          ListTile(
            key: const ValueKey('top-p-setting'),
            title: Text(
              _controller.temperature == 0
                  ? l10n(context).topPNotUsed
                  : l10n(context).topPValue(
                      displayNumber(
                        context,
                        _controller.topP,
                        decimalDigits: 2,
                      ),
                    ),
            ),
            trailing: _controller.temperature == 0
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
              value: _controller.topP,
              label: displayNumber(context, _controller.topP, decimalDigits: 2),
              onChanged: _controller.temperature == 0
                  ? null
                  : (value) => setState(() {
                      _controller.topP = value;
                      if (_controller.temperature == 1.0 &&
                          _controller.topP == 1.0) {
                        _controller.maxOpeningVariety = false;
                      }
                    }),
              onChangeEnd: (_) => unawaited(_saveEnginePreferences()),
            ),
          ),
          if (samplingSettingsNotices(
            l10n(context),
            temperature: _controller.temperature,
            topP: _controller.topP,
            openingVariety: _controller.maxOpeningVariety,
          ).isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                samplingSettingsNotices(
                  l10n(context),
                  temperature: _controller.temperature,
                  topP: _controller.topP,
                  openingVariety: _controller.maxOpeningVariety,
                ).join('\n\n'),
                key: const ValueKey('sampling-recommendation-warning'),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          SettingsInfoSwitch(
            key: const ValueKey('opening-variety-setting'),
            value: _controller.maxOpeningVariety,
            title: l10n(context).maxOpeningVariety,
            helpKey: const ValueKey('opening-variety-help'),
            onHelp: _showOpeningVarietyHelp,
            onChanged: _controller.temperature == 1.0 && _controller.topP == 1.0
                ? null
                : (value) {
                    setState(() => _controller.maxOpeningVariety = value);
                    unawaited(_saveEnginePreferences());
                  },
          ),
          SettingsInfoSwitch(
            key: const ValueKey('maia-history-setting'),
            value: _controller.useMoveHistoryPreference,
            title: l10n(context).maiaHistorySetting,
            helpKey: const ValueKey('maia-history-help'),
            onHelp: _showMoveHistoryHelp,
            onChanged: (value) {
              setState(() => _controller.useMoveHistoryPreference = value);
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
                ExcludeSemantics(
                  child: Text(l10n(context).gameAnalysisQuality),
                ),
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
            value: _controller._chessnutSoundsEnabled,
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
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(l10n(context).copied)));
              },
              icon: const Icon(Icons.copy),
              label: Text(l10n(context).copyDiagnostics),
            ),
          ],
        ),
      ),
    ],
  );

  String _playerLabel(dc.Side color) => color == _controller._playerColor
      ? l10n(context).you
      : l10n(context)
            .maiaOpponentRating(displayNumber(context, _controller.elo));

  Widget _liveMoveStrip() {
    final moves = _controller.sanMoves.toList(growable: false);
    final children = <Widget>[];
    for (var index = 0; index < moves.length; index++) {
      final selected = index == _displayPly - 1;
      final root = _controller.tree.root.position.fen.split(' ');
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
    onLast: () => _showGamePly(_controller.ply),
    headerActions: [
      IconButton(
        key: const ValueKey('game-actions-menu'),
        onPressed: _controller.drawOfferEvaluating || _controller._startingGame
            ? null
            : _showGameMenu,
        icon: const Icon(Icons.menu),
        tooltip: l10n(context).menu,
      ),
      IconButton(
        key: const ValueKey('quick-resign-button'),
        onPressed:
            !_controller.finished &&
                !_controller._thinking &&
                !_controller.drawOfferEvaluating
            ? _resign
            : null,
        icon: const Icon(CupertinoIcons.flag),
        tooltip: l10n(context).resign,
      ),
    ],
  );

  double get _playerRowHeight => max(
    _controller.clockEnabled ? 44.0 : 24.0,
    MediaQuery.textScalerOf(context).scale(_controller.clockEnabled ? 20 : 14) +
        16,
  );

  Widget _playerInfoRow(dc.Side color, String label) => SizedBox(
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
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: MaterialDifference(
                      fen: _controller.position.fen,
                      side: color,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_controller.clockEnabled)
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

  Widget _clockTile(dc.Side color) {
    return ValueListenableBuilder<ClockSnapshot>(
      valueListenable: _controller.clock,
      builder: (context, clock, _) {
        final historical = _controller.finished && !_isViewingLivePosition;
        final snapshot = historical ? _controller.clockAt(_displayPly) : clock;
        final milliseconds = color == dc.Side.white
            ? snapshot?.whiteMillis
            : snapshot?.blackMillis;
        final baseSeconds = _drill == null
            ? _controller.baseMinutes * 60
            : color == _controller._playerColor
            ? _drill!.config!.seconds
            : _drill!.maiaInitialMillis ~/ 1000;
        return KeyedSubtree(
          key: ValueKey(color == dc.Side.white ? 'white-clock' : 'black-clock'),
          child: milliseconds == null
              ? const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Text(
                    '—',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                  ),
                )
              : Clock(
                  timeLeft: Duration(milliseconds: max(0, milliseconds)),
                  active: !historical && clock.activeClock == color,
                  emergencyThreshold: clockEmergencyThreshold(baseSeconds),
                  clockTenths: _clockTenths,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                ),
        );
      },
    );
  }

  Widget _premoveStrip() => SizedBox(
    height: 48,
    child: _controller._premoves.isEmpty
        ? null
        : Row(
            key: const ValueKey('premove-queue'),
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Text(
                    l10n(context).premovesList(
                      _controller._premoves.moves.indexed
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
                    .copyWith(enablePremoves: _controller._premovesEnabled),
              ),
              if (_showPremovePlan)
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: PremoveHighlights(
                        _controller._premoves.destinations,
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

  Widget _drillPrompt() => Text(_drillPromptText, textAlign: TextAlign.center);

  String get _drillPromptText => !_controller.clocksActivated
      ? l10n(context).drillMoveToStart
      : _drill!.config!.kind.goal(l10n(context));

  Future<void> _showDrillConclusion() async {
    final result = _controller.result;
    final success =
        result == (_controller.playerIsWhite ? '1-0' : '0-1') ||
        (_drill!.config!.kind.defending && result == '1/2-1/2');
    final s = l10n(context);
    final title = result == '1/2-1/2'
        ? (success ? s.drillDrawHeld : s.drillDraw)
        : _controller.position.isCheckmate
        ? (success ? s.drillCheckmate : s.drillCheckmated)
        : (success ? s.youWin : s.maiaWins);
    final moves = (_controller.ply + 1) ~/ 2;
    final action = await showDialog<String>(
      context: context,
      builder: (context) => _DrillResultDialog(
        title: title,
        drillName: _drill!.config!.kind.label(s),
        moves: moves,
        success: success,
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'save':
        await _controller.saveDrillToRecent();
      case 'retry':
        await _controller.newDrillPosition(retry: true);
      case 'new':
        await _controller.newDrillPosition();
      case 'menu':
        await _controller.exitDrill(home: false);
      case 'analysis':
        await _analyzeGame();
    }
  }

  @override
  void dispose() {
    _claimRoute = null;
    _resetDialogRevision.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _cancelGameFeedback();
    _updateScreenWakeLock(AppLifecycleState.detached);
    _controller.removeListener(_onGameChanged);
    _controller.dispose();
    _liveMovesController.dispose();
    _gameBoardController.premoveNotifier.removeListener(_onPremoveChanged);
    _gameBoardController.dispose();
    super.dispose();
  }
}
