part of '../main.dart';

// Shared by the analysis editor and position-continuation entry points.
// Both enter the existing continuation dialog and board-lease workflow.
Future<void> _continueFromPosition(
  BuildContext context,
  String fen,
  List<String> positions, {
  required bool useMoveHistory,
  required ElectronicBoardTransport? transport,
  FutureOr<bool> Function()? onHome,
  Future<StockfishReview> Function(String fen)? reviewEvaluator,
}) async {
  try {
    AnalysisSession.validateFen(fen);
    _validateStoredCastling({'historyPrefix': positions});
  } on FormatException {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l10n(context).invalidPosition)));
    return;
  }
  final preferences = await SharedPreferences.getInstance();
  if (!context.mounted) return;
  final defaults = _ContinuationSettings(
    side: _readValidatedPreference<PlayerSide>(
      preferences,
      maiaPlaySidePreferenceKey,
      fallback: PlayerSide.white,
      decode: (value) => value is String
          ? PlayerSide.values.where((side) => side.name == value).firstOrNull
          : null,
    ),
    elo: _readMaiaRatingPreference(
      preferences,
      maiaPlayEloPreferenceKey,
      fallback: 1500,
    ),
    timePreset: _readValidatedPreference<TimePreset>(
      preferences,
      maiaTimePresetPreferenceKey,
      fallback: TimePreset.unlimited,
      decode: (value) => value is String
          ? TimePreset.values
                .where((preset) => preset.name == value)
                .firstOrNull
          : null,
    ),
    customMinutes: _readValidatedPreference<int>(
      preferences,
      maiaCustomMinutesPreferenceKey,
      fallback: 10,
      decode: (value) =>
          value is int && value >= 1 && value <= 60 ? value : null,
    ),
    customIncrement: _readValidatedPreference<int>(
      preferences,
      maiaCustomIncrementPreferenceKey,
      fallback: 0,
      decode: (value) =>
          value is int && value >= 0 && value <= 30 ? value : null,
    ),
  );
  final selection = await showDialog<_ContinuationSettings>(
    context: context,
    builder: (context) => _ContinueFromHereDialog(
      defaults: defaults,
      transport: transport ?? ChessnutPlatformTransport.instance,
    ),
  );
  if (selection == null) return;
  if (!context.mounted) {
    await selection.boardLease?.release(
      disconnect: true,
      restorePrevious: true,
    );
    return;
  }
  Future<void> Function() restore;
  try {
    restore = await ActiveSessionStore.preserveCheckpoint();
  } catch (_) {
    await selection.boardLease?.release(
      disconnect: true,
      restorePrevious: true,
    );
    rethrow;
  }
  if (!context.mounted) {
    await selection.boardLease?.release(
      disconnect: true,
      restorePrevious: true,
    );
    return;
  }
  var leftForHome = false;
  try {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GamePage(
          returnToPrevious: true,
          onHome: () async {
            // The exit save is queued. Restore archives the child before the
            // source owner's Home action can save under its original identity.
            await restore();
            leftForHome = await onHome?.call() ?? true;
            return leftForHome;
          },
          reviewEvaluator: reviewEvaluator,
          startingFen: fen,
          startingBoardLease: selection.boardLease,
          startingUseMoveHistory: useMoveHistory,
          startingPositionHistory: positions,
          startingSide: selection.side,
          startingElo: selection.elo,
          startingTimePreset: selection.timePreset,
          startingCustomMinutes: selection.customMinutes,
          startingCustomIncrement: selection.customIncrement,
        ),
      ),
    );
  } finally {
    if (context.mounted && !leftForHome) await restore();
  }
}

// Imports and edited positions enter the same configured child analysis route.
Future<void> _pushChildAnalysis(
  BuildContext context,
  AnalysisSession session, {
  bool flipped = false,
  NativeTree? initialTree,
  FutureOr<bool> Function()? onHome,
  required int maiaElo,
  int? secondMaiaElo,
  required bool useMoveHistory,
  required GameAnalysisQuality gameAnalysisQuality,
  Future<StockfishReview> Function(String)? evaluator,
  Future<String?> Function(List<String>, int)? maiaEvaluator,
  Future<List<double>?> Function(List<String>, int)? maiaPolicyEvaluator,
  ElectronicBoardTransport? electronicBoardTransport,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute(
    builder: (_) => AnalysisBoardPage(
      initialSession: session,
      initialTree: initialTree,
      initialFlipped: flipped,
      returnToPrevious: true,
      onHome: onHome,
      maiaElo: maiaElo,
      secondMaiaElo: secondMaiaElo,
      useMoveHistory: useMoveHistory,
      gameAnalysisQuality: gameAnalysisQuality,
      evaluator: evaluator,
      maiaEvaluator: maiaEvaluator,
      maiaPolicyEvaluator: maiaPolicyEvaluator,
      electronicBoardTransport: electronicBoardTransport,
    ),
  ),
);

class _ContinuationSettings {
  const _ContinuationSettings({
    required this.side,
    required this.elo,
    required this.timePreset,
    required this.customMinutes,
    required this.customIncrement,
    this.boardLease,
  });

  final PlayerSide side;
  final int elo;
  final TimePreset timePreset;
  final int customMinutes;
  final int customIncrement;
  final BoardConnectionLease? boardLease;
}

class _ContinueFromHereDialog extends StatefulWidget {
  const _ContinueFromHereDialog({
    required this.defaults,
    required this.transport,
  });

  final _ContinuationSettings defaults;
  final ElectronicBoardTransport transport;

  @override
  State<_ContinueFromHereDialog> createState() =>
      _ContinueFromHereDialogState();
}

class _ContinueFromHereDialogState extends State<_ContinueFromHereDialog>
    with WidgetsBindingObserver {
  late PlayerSide _side = widget.defaults.side;
  late int _elo = widget.defaults.elo;
  late TimePreset _timePreset = widget.defaults.timePreset;
  late int _customMinutes = widget.defaults.customMinutes;
  late int _customIncrement = widget.defaults.customIncrement;

  bool _useBoard = false, _transferred = false, _borrowed = false;
  bool _busy = false, _choosing = false;
  int _epoch = 0;
  BoardConnectionLease? _lease;
  StreamSubscription<ElectronicBoardEvent>? _subscription;
  ElectronicBoardConnectionState _state =
      ElectronicBoardConnectionState.disconnected;
  String? _error;
  String? _errorCode;
  BuildContext? _chooserContext;
  List<BoardCandidate>? _pendingCandidates;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  void _cancelChooser() {
    final dialog = _chooserContext;
    _chooserContext = null;
    if (dialog != null && dialog.mounted) {
      final route = ModalRoute.of(dialog);
      if (route != null) Navigator.of(dialog).removeRoute(route);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _choosing) {
      _cancelChooser();
    } else if (state == AppLifecycleState.resumed &&
        _pendingCandidates != null &&
        _useBoard) {
      final pending = _pendingCandidates!;
      _pendingCandidates = null;
      unawaited(_chooseBoard(pending));
    }
  }

  Future<void> _toggleBoard(bool enabled) async {
    if (_busy) return;
    final epoch = ++_epoch;
    _pendingCandidates = null;
    _cancelChooser();
    setState(() {
      _useBoard = enabled;
      _busy = true;
      _error = null;
      _errorCode = null;
    });
    if (!enabled) {
      await _releaseBoard();
    } else {
      final lease = BoardConnectionSession.forTransport(widget.transport)
          .lease();
      _lease = lease;
      _borrowed = switch (lease.status?.connectionState) {
        ElectronicBoardConnectionState.scanning ||
        ElectronicBoardConnectionState.choosing ||
        ElectronicBoardConnectionState.connecting ||
        ElectronicBoardConnectionState.connected ||
        ElectronicBoardConnectionState.ready => true,
        _ => false,
      };
      _subscription = lease.events.listen(
        _boardEvent,
        onError: (Object error, StackTrace stack) {
          if (mounted && identical(_lease, lease)) {
            setState(() {
              _state = ElectronicBoardConnectionState.error;
              _connectionError(error is PlatformException ? error.code : null);
            });
            unawaited(
              AppDiagnostics.record('continuation-board', error, stack),
            );
          }
        },
      );
      lease.activate();
      if (lease.ready) {
        final supported =
            (lease.status?.boardKind ?? BoardKind.chessnut) ==
            BoardKind.chessnut;
        _state = supported
            ? ElectronicBoardConnectionState.ready
            : ElectronicBoardConnectionState.error;
        if (!supported) _error = l10n(context).continuationBoardUnsupported;
      } else if (_borrowed) {
        _state = lease.status!.connectionState!;
      } else {
        // Bluetooth may take time; allow switching back to phone play meanwhile.
        setState(() => _busy = false);
        await _connect();
      }
    }
    if (mounted && epoch == _epoch) setState(() => _busy = false);
  }

  void _connectionError(String? code) {
    _errorCode = code;
    _error = code == null
        ? l10n(context).boardConnectionError
        : _PlayMessage.fromPlatformError(code).text(context);
  }

  Future<void> _connect() async {
    final lease = _lease;
    if (lease == null) return;
    final epoch = _epoch;
    setState(() {
      _state = ElectronicBoardConnectionState.scanning;
      _error = null;
      _errorCode = null;
    });
    try {
      await lease.connect();
    } catch (error, stack) {
      if (!mounted || epoch != _epoch) return;
      setState(() {
        _state = ElectronicBoardConnectionState.error;
        _connectionError(error is PlatformException ? error.code : null);
      });
      unawaited(
        AppDiagnostics.record('continuation-board-connect', error, stack),
      );
    }
  }

  void _boardEvent(ElectronicBoardEvent event) {
    if (!mounted || !_useBoard) return;
    if (event.type == 'candidates') {
      unawaited(_chooseBoard(event.candidates ?? const []));
    } else if (event.connectionState != null) {
      final supported =
          (event.boardKind ??
              _lease?.status?.boardKind ??
              BoardKind.chessnut) ==
          BoardKind.chessnut;
      setState(() {
        _state = supported
            ? event.connectionState!
            : ElectronicBoardConnectionState.error;
        if (!supported) {
          _errorCode = null;
          _error = l10n(context).continuationBoardUnsupported;
        } else if (_state == ElectronicBoardConnectionState.error) {
          // The native error event may follow the failed method call. An
          // unclassified trailing event must retain the specific explanation.
          if (event.errorCode != null) {
            _connectionError(event.errorCode);
          }
        } else {
          _errorCode = null;
          _error = null;
        }
      });
      if (!supported &&
          !_borrowed &&
          (event.connectionState == ElectronicBoardConnectionState.ready ||
              event.connectionState ==
                  ElectronicBoardConnectionState.connected)) {
        unawaited(
          _lease?.disconnect().catchError((Object error, StackTrace stack) {
            unawaited(
              AppDiagnostics.record(
                'continuation-unsupported-board',
                error,
                stack,
              ),
            );
          }),
        );
      }
    }
  }

  Future<void> _chooseBoard(List<BoardCandidate> candidates) async {
    if (WidgetsBinding.instance.lifecycleState != null &&
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      _pendingCandidates = candidates;
      return;
    }
    final lease = _lease;
    if (_choosing || lease is! DiscoverableBoardTransport) return;
    final supported = candidates
        .where(
          (c) =>
              c.kind == BoardKind.chessnut &&
              BoardChannelPolicy.supports(maiaBuildChannel, c.kind),
        )
        .toList();
    if (supported.isEmpty) {
      setState(() {
        _state = ElectronicBoardConnectionState.error;
        _connectionError('no_results');
      });
      return;
    }
    _choosing = true;
    final epoch = _epoch;
    final id = await showDialog<String>(
      context: context,
      builder: (dialog) {
        _chooserContext = dialog;
        return AlertDialog(
          scrollable: true,
          title: Text(l10n(dialog).chooseBoard),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final candidate in supported)
                ListTile(
                  key: ValueKey('board-candidate-${candidate.id}'),
                  leading: const Icon(Icons.bluetooth),
                  title: Text(candidate.name),
                  onTap: () => Navigator.pop(dialog, candidate.id),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: Text(l10n(dialog).cancel),
            ),
          ],
        );
      },
    );
    _chooserContext = null;
    _choosing = false;
    if (!mounted || epoch != _epoch || !_useBoard) return;
    if (id == null) {
      await _toggleBoard(false);
      return;
    }
    try {
      await (lease as DiscoverableBoardTransport).selectBoard(id);
    } catch (error, stack) {
      if (!mounted || epoch != _epoch) return;
      setState(() {
        _state = ElectronicBoardConnectionState.error;
        _connectionError(error is PlatformException ? error.code : null);
      });
      unawaited(
        AppDiagnostics.record('continuation-board-select', error, stack),
      );
    }
  }

  Future<void> _releaseBoard() async {
    final lease = _lease;
    _lease = null;
    unawaited(_subscription?.cancel());
    _subscription = null;
    await lease?.release(disconnect: !_borrowed, restorePrevious: true);
  }

  Future<void> _finish() async {
    if (_busy ||
        (_useBoard &&
            (_state != ElectronicBoardConnectionState.ready ||
                _lease?.isOwner != true ||
                (_lease?.status?.boardKind ?? BoardKind.chessnut) !=
                    BoardKind.chessnut))) {
      return;
    }
    setState(() => _busy = true);
    unawaited(_subscription?.cancel());
    _subscription = null;
    if (!mounted) return;
    _transferred = _useBoard;
    Navigator.pop(
      context,
      _ContinuationSettings(
        side: _side,
        elo: _elo,
        timePreset: _useBoard ? TimePreset.unlimited : _timePreset,
        customMinutes: _customMinutes,
        customIncrement: _customIncrement,
        boardLease: _useBoard ? _lease : null,
      ),
    );
  }

  @override
  void dispose() {
    _epoch++;
    WidgetsBinding.instance.removeObserver(this);
    if (!_transferred) unawaited(_releaseBoard());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(l10n(context).continueFromHere),
    content: SizedBox(
      width: 400,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<PlayerSide>(
            key: const ValueKey('continuation-side'),
            isExpanded: true,
            itemHeight: null,
            initialValue: _side,
            decoration: InputDecoration(labelText: l10n(context).yourSide),
            items: [
              DropdownMenuItem(
                value: PlayerSide.white,
                child: Text(l10n(context).white),
              ),
              DropdownMenuItem(
                value: PlayerSide.black,
                child: Text(l10n(context).black),
              ),
              DropdownMenuItem(
                value: PlayerSide.random,
                child: Text(l10n(context).random),
              ),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _side = value);
            },
          ),
          const SizedBox(height: 12),
          Text(l10n(context).playRatingValue(displayNumber(context, _elo))),
          Slider(
            key: const ValueKey('continuation-rating'),
            min: maiaMinimumRating.toDouble(),
            max: maiaMaximumRating.toDouble(),
            divisions: maiaRatingDivisions,
            value: _elo.toDouble(),
            label: displayNumber(context, _elo),
            onChanged: (value) => setState(() => _elo = value.round()),
          ),
          DropdownButtonFormField<TimePreset>(
            key: ValueKey(
              'continuation-time-control${_useBoard ? '-board' : ''}',
            ),
            initialValue: _useBoard ? TimePreset.unlimited : _timePreset,
            isExpanded: true,
            decoration: InputDecoration(labelText: l10n(context).timeControl),
            items: TimePreset.values
                .map(
                  (preset) => DropdownMenuItem(
                    value: preset,
                    child: Text(localizedTimePreset(context, preset)),
                  ),
                )
                .toList(),
            onChanged: _useBoard
                ? null
                : (value) {
                    if (value != null) setState(() => _timePreset = value);
                  },
          ),
          if (!_useBoard && _timePreset == TimePreset.custom) ...[
            const SizedBox(height: 12),
            Text(
              l10n(context)
                  .minutesValue(displayNumber(context, _customMinutes)),
            ),
            Slider(
              key: const ValueKey('continuation-custom-minutes'),
              min: 1,
              max: 60,
              divisions: 59,
              value: _customMinutes.toDouble(),
              label: displayNumber(context, _customMinutes),
              onChanged: (value) =>
                  setState(() => _customMinutes = value.round()),
            ),
            Text(
              l10n(
                context,
              ).incrementSecondsValue(displayNumber(context, _customIncrement)),
            ),
            Slider(
              key: const ValueKey('continuation-custom-increment'),
              min: 0,
              max: 30,
              divisions: 30,
              value: _customIncrement.toDouble(),
              label: displayNumber(context, _customIncrement),
              onChanged: (value) =>
                  setState(() => _customIncrement = value.round()),
            ),
          ],
          const SizedBox(height: 16),
          SwitchListTile(
            key: const ValueKey('continuation-use-board'),
            contentPadding: EdgeInsets.zero,
            title: Text(l10n(context).continuationUseBoard),
            value: _useBoard,
            onChanged: _busy ? null : _toggleBoard,
          ),
          Text(
            _useBoard
                ? (_error ??
                      switch (_state) {
                        ElectronicBoardConnectionState.ready =>
                          l10n(context).namedBoardConnected(
                            electronicBoardDisplayName(
                              l10n(context),
                              _lease?.status?.boardKind ?? BoardKind.chessnut,
                              _lease?.status?.deviceName,
                            ),
                          ),
                        ElectronicBoardConnectionState.scanning => l10n(
                          context,
                        ).boardSearching,
                        ElectronicBoardConnectionState.choosing => l10n(
                          context,
                        ).boardWaitingForSelection,
                        ElectronicBoardConnectionState.connecting ||
                        ElectronicBoardConnectionState.connected => l10n(
                          context,
                        ).boardConnecting,
                        _ => l10n(context).boardConnectionError,
                      })
                : l10n(context).continuationConnectHelp,
            key: const ValueKey('continuation-board-status'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (_useBoard) ...[
            const SizedBox(height: 8),
            Text(
              l10n(context).continuationBoardUntimed,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (_offersBoardSettings(
              _PlayMessage.fromPlatformError(_errorCode ?? ''),
            ))
              _boardSettingsButton(context),
            if (_state == ElectronicBoardConnectionState.error ||
                _state == ElectronicBoardConnectionState.disconnected)
              TextButton(
                key: const ValueKey('continuation-board-retry'),
                onPressed: _busy ? null : _connect,
                child: Text(l10n(context).retry),
              ),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(l10n(context).cancel),
      ),
      FilledButton(
        key: const ValueKey('continuation-start-game'),
        onPressed:
            _busy ||
                (_useBoard && _state != ElectronicBoardConnectionState.ready)
            ? null
            : _finish,
        child: Text(
          _useBoard ? l10n(context).continuationSetUpBoard : l10n(context).play,
        ),
      ),
    ],
  );
}

class _TextInputDialog extends StatefulWidget {
  const _TextInputDialog({required this.title, required this.hint});

  final String title;
  final String hint;

  @override
  State<_TextInputDialog> createState() => _TextInputDialogState();
}

class _TextInputDialogState extends State<_TextInputDialog> {
  final _controller = TextEditingController();

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _controller,
      autofocus: true,
      minLines: 3,
      maxLines: 10,
      decoration: InputDecoration(
        hintText: widget.hint,
        border: const OutlineInputBorder(),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(l10n(context).cancel),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _controller.text),
        child: Text(l10n(context).load),
      ),
    ],
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}

class AnalysisBoardPage extends StatefulWidget {
  const AnalysisBoardPage({
    required this.initialSession,
    required this.maiaElo,
    this.secondMaiaElo,
    this.useMoveHistory = false,
    this.historyPrefix = const [],
    this.initialTree,

    this.initialCurrentFen,
    this.initialPath,
    this.initialFlipped = false,
    this.returnToPrevious = false,
    this.onHome,
    this.gameAnalysisQuality = GameAnalysisQuality.fast,
    this.evaluator,
    this.maiaEvaluator,
    this.maiaPolicyEvaluator,
    this.electronicBoardTransport,
    super.key,
  });

  final ElectronicBoardTransport? electronicBoardTransport;
  final AnalysisSession initialSession;
  final int maiaElo;
  final int? secondMaiaElo;
  final bool useMoveHistory;
  final List<String> historyPrefix;
  final NativeTree? initialTree;

  final String? initialCurrentFen;
  final UciPath? initialPath;
  final bool initialFlipped;
  final bool returnToPrevious;
  final FutureOr<bool> Function()? onHome;
  final GameAnalysisQuality gameAnalysisQuality;
  final Future<StockfishReview> Function(String fen)? evaluator;
  final Future<String?> Function(List<String> positions, int elo)?
  maiaEvaluator;
  final Future<List<double>?> Function(List<String> positions, int elo)?
  maiaPolicyEvaluator;

  @override
  State<AnalysisBoardPage> createState() => _AnalysisBoardPageState();
}

class _AnalysisBoardPageState extends State<AnalysisBoardPage> {
  late AnalysisSession _session = widget.initialSession;
  late NativeTree _initialTree;
  UciPath? _initialPath;
  late String? _initialCurrentFen = widget.initialCurrentFen;
  late bool _initialFlipped = widget.initialFlipped;
  int _revision = 0;
  var _reviewKey = GlobalKey<_ReviewPageState>();

  @override
  void initState() {
    super.initState();
    _initialTree = (widget.initialTree ?? NativeTree.fromPgn(_session.pgn))
        .copy();
    // Analysis adopts its editable mainline; game Review keeps the played path.
    _initialTree.playedPath = _initialTree.root.mainlinePath;
    _initialPath = widget.initialPath;
  }

  void _replace(AnalysisSession session) {
    final flipped = _reviewKey.currentState?._flipped ?? _initialFlipped;
    setState(() {
      _session = session;
      _initialTree = NativeTree.fromPgn(session.pgn);
      _initialCurrentFen = session.positions.first;
      _initialPath = null;
      _initialFlipped = flipped;
      _revision++;
      _reviewKey = GlobalKey<_ReviewPageState>();
    });
  }

  Future<String?> _textDialog(String title, String hint) async {
    return showDialog<String>(
      context: context,
      builder: (context) => _TextInputDialog(title: title, hint: hint),
    );
  }

  void _showError(Object error, {bool fen = false}) {
    unawaited(
      AppDiagnostics.record(
        fen ? 'load-fen' : 'load-pgn',
        error,
        StackTrace.current,
      ),
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          fen ? l10n(context).invalidPosition : l10n(context).pgnLoadFailed,
        ),
      ),
    );
  }

  Future<void> _loadFen() async {
    final value = await _textDialog(
      l10n(context).loadFen,
      l10n(context).pasteFen,
    );
    if (value == null || value.trim().isEmpty) return;
    try {
      // Read it as the Board Editor's Load FEN does (Lichess
      // board_editor_controller.dart loadFen, #505), so a 4-field EPD,
      // castling in any order or a placement alone loads here too. Like the
      // editor, start from the position shown: a placement alone keeps its
      // side to move, castling and counters.
      final shown =
          _reviewKey.currentState?._currentFen ??
          _initialCurrentFen ??
          _session.positions.first;
      final session = AnalysisSession.fromFen(
        (BoardEditorDraft(shown)..load(value)).validatedFen(),
      );
      if (await _confirmReplace(loadFen: true)) _replace(session);
    } catch (error) {
      _showError(error, fen: true);
    }
  }

  Future<void> _loadPgnFile() => _importPgn();

  Future<void> _loadPgn() async {
    final value = await _textDialog(
      l10n(context).importPgn,
      l10n(context).pastePgn,
    );
    if (!mounted || value == null || value.trim().isEmpty) return;
    await _importPgn(text: value);
  }

  Future<void> _importPgn({String? text}) async {
    try {
      if (text == null) {
        await PgnFiles.open(
          context,
          onAnalyze: _openChildAnalysis,
          onChooseGame: _openPgnCollection,
        );
      } else {
        await PgnFiles.importText(
          context,
          text,
          destination: PgnDestination.analysis,
          onAnalyze: _openChildAnalysis,
          onChooseGame: _openPgnCollection,
        );
      }
    } catch (error) {
      if (mounted) _showError(error);
    }
  }

  Future<void> _openChildAnalysis(
    AnalysisSession session,
    NativeTree tree, {
    bool flipped = false,
  }) async {
    if (!mounted || ModalRoute.of(context)?.isActive != true) return;
    await _reviewKey.currentState?._openChildAnalysis(
      session,
      initialTree: tree,
      flipped: flipped,
    );
  }

  Future<void> _clearMoves() async {
    if (await _confirmReplace()) {
      _replace(AnalysisSession.fromFen(_session.positions.first));
    }
  }

  Future<void> _openPgnCollection(PgnCollection collection) async {
    await _reviewKey.currentState?._openPgnCollection(collection);
  }

  Future<bool> _confirmReplace({bool loadFen = false}) async {
    final tree = _reviewKey.currentState?._tree ?? _initialTree;
    final hasMoves = tree.root.children.isNotEmpty;
    if (!hasMoves) return true;
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(
              loadFen ? l10n(context).loadFen : l10n(context).clearMoves,
            ),
            content: Text(l10n(context).clearAnalysisConfirmation),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(l10n(context).cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(
                  loadFen ? l10n(context).load : l10n(context).clearMoves,
                ),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<bool> _goHome() async => await widget.onHome?.call() ?? true;

  @override
  Widget build(BuildContext context) => ReviewPage(
    key: _reviewKey,
    source: _initialTree,
    playerIsWhite: true,

    initialCurrentFen: _initialCurrentFen,
    initialPath: _initialPath,
    initialFlipped: _initialFlipped,
    returnToPrevious: widget.returnToPrevious,
    electronicBoardTransport: widget.electronicBoardTransport,
    gameAnalysisQuality: widget.gameAnalysisQuality,
    maiaElo: widget.maiaElo,
    secondMaiaElo: widget.secondMaiaElo,
    useMoveHistory: widget.useMoveHistory,
    historyPrefix: _revision == 0 ? widget.historyPrefix : const [],
    evaluator: widget.evaluator,
    maiaEvaluator: widget.maiaEvaluator,
    maiaPolicyEvaluator: widget.maiaPolicyEvaluator,
    title: l10n(context).analysisBoard,
    onHome: _goHome,
    onLoadFen: _loadFen,
    onLoadPgn: _loadPgn,
    onLoadPgnFile: _loadPgnFile,
    onClearMoves: _clearMoves,
  );
}

typedef MoveClassificationRunner = Future<List<ClassifiedMove>> Function({
  required List<StockfishReview> scores,
  required List<String> positions,
  required List<String> uciMoves,
});
