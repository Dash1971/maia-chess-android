part of '../main.dart';

enum _ReviewAnalysisStatus { failed, stopped }

const primaryMaiaAnalysisColor = Color(0xffe89b3c);
const secondaryMaiaAnalysisColor = Color(0xffe85d68);

/// Keeps the opening compact; only truncated names need a details action.
class ReviewOpeningName extends StatelessWidget {
  const ReviewOpeningName({required this.name, super.key});

  final String? name;

  @override
  Widget build(BuildContext context) {
    final name = this.name;
    if (name == null) return const SizedBox(height: 28);
    const labelStyle = TextStyle(fontSize: 13);
    var measuredStyle = DefaultTextStyle.of(context).style.merge(labelStyle);
    if (MediaQuery.boldTextOf(context)) {
      measuredStyle = measuredStyle.copyWith(fontWeight: FontWeight.bold);
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Measure against the full text width BEFORE reserving icon space.
          // Otherwise the icon can cause its own unnecessary truncation.
          final painter = TextPainter(
            text: TextSpan(text: name, style: measuredStyle),
            maxLines: 1,
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
            locale: Localizations.maybeLocaleOf(context),
          )..layout(maxWidth: constraints.maxWidth);
          final truncated = painter.didExceedMaxLines;
          final labelHeight = painter.height;
          painter.dispose();
          // Truncation must not move the engine panel or move list. Keep the
          // whole compact row tappable, with the same text-scaled height.
          final rowHeight = max(28.0, labelHeight + 8);
          final label = Text(
            name,
            key: const ValueKey('review-opening-name'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: labelStyle,
          );
          if (!truncated) {
            return SizedBox(
              width: double.infinity,
              height: rowHeight,
              child: Center(child: label),
            );
          }
          return Semantics(
            button: true,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                key: const ValueKey('review-opening-details'),
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (context) => AlertDialog(
                    scrollable: true,
                    title: Text(l10n(context).phaseOpening),
                    content: Text(
                      name,
                      key: const ValueKey('review-opening-full-name'),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(l10n(context).close),
                      ),
                    ],
                  ),
                ),
                child: SizedBox(
                  height: rowHeight,
                  child: Row(
                    children: [
                      Expanded(child: label),
                      const SizedBox(width: 8),
                      const ExcludeSemantics(
                        child: Icon(Icons.info_outline, size: 16),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class ReviewPage extends StatefulWidget {
  const ReviewPage({
    required this.source,
    required this.playerIsWhite,
    this.editableMainline = true,

    this.maiaElo = defaultMaiaAnalysisElo,
    this.secondMaiaElo,
    this.useMoveHistory = false,
    this.historyPrefix = const [],
    this.electronicBoardTransport,
    required this.onHome,
    this.returnToGame = false,
    this.returnToPrevious = false,
    this.evaluator,
    this.stockfishAnalyzer,
    this.maiaEvaluator,
    this.maiaPolicyEvaluator,
    this.maiaInferenceEvaluator,
    this.classifier,
    this.title,
    this.onLoadFen,
    this.onLoadPgn,
    this.onLoadPgnFile,
    this.onClearMoves,
    this.initialCurrentFen,
    this.initialPath,
    this.initialFlipped = false,
    this.gameAnalysisQuality = GameAnalysisQuality.fast,
    this.onContentSaved,
    super.key,
  });

  /// A detached snapshot, reused across ordinary inherited/layout rebuilds.
  final NativeTree source;
  final bool playerIsWhite;
  final bool editableMainline;

  final int maiaElo;
  final int? secondMaiaElo;
  final bool useMoveHistory;
  final List<String> historyPrefix;
  final ElectronicBoardTransport? electronicBoardTransport;
  // False means the owner canceled leaving; preserve this route.
  final FutureOr<bool> Function() onHome;
  final bool returnToGame;
  final bool returnToPrevious;
  final Future<StockfishReview> Function(String fen)? evaluator;

  /// Injectable engine boundary; preserves the complete production pipeline.
  final StockfishAnalyzer? stockfishAnalyzer;
  final Future<String?> Function(List<String> positions, int elo)?
  maiaEvaluator;
  final Future<List<double>?> Function(List<String> positions, int elo)?
  maiaPolicyEvaluator;
  final Future<MaiaInferenceResult?> Function(List<String> positions, int elo)?
  maiaInferenceEvaluator;
  final MoveClassificationRunner? classifier;
  final String? title;
  final Future<void> Function()? onLoadFen;
  final Future<void> Function()? onLoadPgn;
  final Future<void> Function()? onLoadPgnFile;
  final Future<void> Function()? onClearMoves;
  final String? initialCurrentFen;
  final UciPath? initialPath;
  final bool initialFlipped;
  final GameAnalysisQuality gameAnalysisQuality;
  final Future<void> Function(NativeTree tree)? onContentSaved;

  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage>
    with WidgetsBindingObserver, RouteAware {
  StockfishAnalyzer get _stockfish =>
      widget.stockfishAnalyzer ?? StockfishAnalyzer.instance;

  bool _showGraph = false;
  bool _includePgnAnalysis = true;
  bool _engineEnabled = true;
  _ReviewAnalysisStatus? _analysisError;
  bool _flipped = false;
  final _adaptiveReviewBoardKey = GlobalKey();
  List<StockfishReview>? _pendingFullScores;
  GameAnalysisQuality? _fullAnalysisQuality;
  bool get _fullAnalysisRunning => _pendingFullScores != null;
  bool _fullAnalysisClassifying = false;
  int get _fullAnalysisCompleted => _pendingFullScores?.length ?? 0;
  int _fullAnalysisGeneration = 0;
  MoveClassificationJob? _classificationJob;
  List<StockfishReview>? _graphScores;
  bool _pgnNeedsInitialScore = false;
  ComputerAnalysisLine? _graphLine;
  List<ClassifiedMove> _graphClassifications = const [];
  BookReview _bookReview = BookReview.none;
  BookReview get _displayBook => _engineEnabled ? _bookReview : BookReview.none;
  List<ClassifiedMove> get _visibleClassifications => [
    for (final move in _graphClassifications)
      if (!_displayBook.contains(move.ply)) move,
  ];
  void _refreshBookReview() {
    _bookReview =
        _graphScores != null && !_pgnNeedsInitialScore && _graphLine != null
        ? BookReview.fromPositions(_graphLine!.positions)
        : BookReview.none;
  }

  Future<void> _loadReviewOpenings() async {
    try {
      await OpeningNames.load();
      if (mounted) {
        setState(() {
          _opening = null; // Looked up before the table had loaded.
          _refreshBookReview();
        });
      }
    } catch (_) {
      // Optional metadata must never prevent saved/fresh ordinary review.
    }
  }

  int _maiaContextGeneration = 0;
  late final cg.ChessboardController _boardController;
  int _boardNavigationRevision = 0;
  dc.Position get _boardPosition => _tree.root.nodeAt(_selectedPath).position;
  late NativeTree _tree;
  List<ReviewLine> get _variations => _tree.lines;
  late ReviewLine _openedVariation;
  int _variationIndex = 0;
  StockfishReview? _variationReview;
  MaiaPositionAnalysis? _variationMaiaAnalysis;
  MaiaPositionAnalysis? _secondVariationMaiaAnalysis;
  bool _variationLoading = false;
  bool _variationMaiaLoading = false;
  bool _secondVariationMaiaLoading = false;
  _ReviewAnalysisStatus? _variationError;
  final Map<String, StockfishReview> _variationReviewCache = {};
  final Map<String, Future<StockfishReview>> _pendingVariationReviews = {};
  final Map<String, MaiaPositionAnalysis> _variationMaiaCache = {};
  final Map<String, Future<MaiaPositionAnalysis?>> _pendingVariationMaia = {};
  final Map<String, MaiaPositionAnalysis> _secondVariationMaiaCache = {};
  final Map<String, Future<MaiaPositionAnalysis?>> _pendingSecondVariationMaia =
      {};
  final Set<String> _collapsedVariationKeys = {};
  final ScrollController _moveListScrollController = ScrollController();
  final ScrollController _landscapeMovesController = ScrollController();
  final ScrollController _landscapeGraphController = ScrollController();
  final GlobalKey _landscapeMovesViewportKey = GlobalKey(
    debugLabel: 'analysis-landscape-move-viewport',
  );
  bool? _notationLandscape;
  final GlobalKey _moveListViewportKey = GlobalKey(
    debugLabel: 'analysis-move-viewport',
  );
  final GlobalKey _selectedMoveContextKey = GlobalKey(
    debugLabel: 'analysis-selected-move',
  );
  final GlobalKey _firstMoveContextKey = GlobalKey(
    debugLabel: 'analysis-first-move',
  );
  bool _endpointRevealRequested = false;
  String? _lastRevealedMoveToken;
  bool _moveRevealScheduled = false;
  final MaiaInferenceScope _maiaInferenceScope = MaiaInferenceScope();
  final MaiaInferenceScope _secondMaiaInferenceScope = MaiaInferenceScope();
  final MaiaInferenceScope _stockfishScope = MaiaInferenceScope();
  final MaiaInferenceScope _batchScope = MaiaInferenceScope();
  bool _foreground = true;
  bool _routeVisible = true;
  bool _appForeground = true;
  Timer? _refinementTimer;

  void _cancelSelectedWork() {
    _refinementTimer?.cancel();
    _stockfish.cancel(_stockfishScope);
    _maiaInferenceScope.invalidate();
    _secondMaiaInferenceScope.invalidate();
    // A revisit must enqueue fresh work instead of reusing a canceled future.
    if (widget.evaluator == null) {
      _pendingVariationReviews.clear();
    }
    if (widget.maiaEvaluator == null && widget.maiaPolicyEvaluator == null) {
      _pendingVariationMaia.clear();
      _pendingSecondVariationMaia.clear();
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
    _routeVisible = false;
    _updateAnalysisActivity();
  }

  @override
  void didPopNext() {
    _routeVisible = true;
    _updateAnalysisActivity();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appForeground = state == AppLifecycleState.resumed;
    _updateAnalysisActivity();
  }

  void _updateAnalysisActivity() {
    final visible = _appForeground && _routeVisible;
    if (_foreground == visible) return;
    _foreground = visible;
    if (!_foreground) {
      _cancelSelectedWork();
      _stockfish.cancel(_batchScope);
      _cancelClassificationJob();
      // Discard the in-flight result but retain finished positions until the
      // same review becomes visible again.
      _fullAnalysisGeneration++;
    } else if (_engineEnabled) {
      final generation = _fullAnalysisGeneration;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_foreground || !_engineEnabled) return;
        if (_fullAnalysisRunning && generation == _fullAnalysisGeneration) {
          unawaited(_continueFullAnalysis());
        }
        if (_pgnNeedsInitialScore && !_fullAnalysisRunning) {
          _restorePgnAnalysis();
        }
        unawaited(_analyzeVariation());
        setState(() {});
      });
    }
  }

  StockfishHistory get _selectedStockfishHistory =>
      StockfishHistory(_tree, _selectedPath);

  Future<StockfishReview> _evaluateSelected(StockfishHistory history) {
    final fen = history.fen;
    if (!_foreground || !_engineEnabled) throw const AnalysisCancelled();
    return widget.evaluator?.call(fen) ??
        _stockfish.evaluate(fen, scope: _stockfishScope, history: history);
  }

  void _refineSelected(StockfishHistory history) {
    final fen = history.fen;
    if (widget.evaluator != null) return;
    final source = _stockfishContext;
    _refinementTimer?.cancel();
    _refinementTimer = Timer(const Duration(milliseconds: 500), () async {
      if (!mounted ||
          !_foreground ||
          !_engineEnabled ||
          _selectedStockfishHistory.positionCommand !=
              history.positionCommand ||
          source != _stockfishContext) {
        return;
      }
      try {
        final score = await _stockfish.evaluate(
          fen,
          scope: _stockfishScope,
          background: true,
          history: history,
        );
        if (!mounted ||
            !_foreground ||
            !_engineEnabled ||
            _selectedStockfishHistory.positionCommand !=
                history.positionCommand ||
            source != _stockfishContext) {
          return;
        }
        setState(() {
          _variationReview = score;
          _variationReviewCache[history.positionCommand] = score;
        });
      } on AnalysisCancelled {
        /* Navigation takes priority. */
      } catch (error, stack) {
        unawaited(AppDiagnostics.record('stockfish-refine', error, stack));
      }
    });
  }

  String get _currentFen => _boardPosition.fen;

  // A result belongs to this source and evaluator, not merely a ply number.
  ({NativeTree tree, Object? evaluator, Object? analyzer})
  get _stockfishContext => (
    tree: _tree,
    evaluator: widget.evaluator,
    analyzer: widget.stockfishAnalyzer,
  );

  UciPath get _selectedPath => _openedVariation.pathAt(_variationIndex);
  ReviewLine get _rootMainline => _tree.mainline;

  ComputerAnalysisLine get _computerAnalysisLine => ComputerAnalysisLine(
    positions: _tree.playedNodes.map((node) => node.position.fen),
    uciMoves: _tree.uciMoves,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _stockfish.retain();
    _flipped = widget.initialFlipped;
    final source = widget.source;
    final initialPath = widget.initialPath == null
        ? null
        : source.readPath(widget.initialPath!);
    _tree = source.copy();
    _openedVariation = _rootMainline;
    _boardController = cg.ChessboardController(game: _boardGameData());
    final initialFen = widget.initialCurrentFen;
    if (initialPath != null || initialFen != null) {
      final tree = _tree;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !identical(tree, _tree)) return;
        if (initialPath != null) {
          _openNativePath(initialPath);
        } else {
          _restoreCurrentFen(initialFen!);
        }
      });
    }
    _restorePgnAnalysis();
    unawaited(_loadReviewOpenings());
    unawaited(_analyzeVariation());
  }

  @override
  void didUpdateWidget(covariant ReviewPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final sourceChanged =
        oldWidget.source != widget.source ||
        oldWidget.initialPath != widget.initialPath;
    final evaluatorChanged =
        oldWidget.evaluator != widget.evaluator ||
        oldWidget.stockfishAnalyzer != widget.stockfishAnalyzer;
    if (sourceChanged ||
        evaluatorChanged ||
        oldWidget.gameAnalysisQuality != widget.gameAnalysisQuality) {
      _invalidateGraphAnalysisState();
    }
    if (sourceChanged ||
        oldWidget.maiaInferenceEvaluator != widget.maiaInferenceEvaluator ||
        oldWidget.useMoveHistory != widget.useMoveHistory ||
        oldWidget.maiaElo != widget.maiaElo ||
        oldWidget.secondMaiaElo != widget.secondMaiaElo ||
        !listEquals(oldWidget.historyPrefix, widget.historyPrefix)) {
      _maiaContextGeneration++;
      _maiaInferenceScope.invalidate();
      _secondMaiaInferenceScope.invalidate();
      _variationMaiaCache.clear();
      _secondVariationMaiaCache.clear();
      _pendingVariationMaia.clear();
      _pendingSecondVariationMaia.clear();
      _variationMaiaAnalysis = null;
      _secondVariationMaiaAnalysis = null;
      if (!sourceChanged) {
        unawaited(_analyzeVariation());
      }
    }
    if (sourceChanged || evaluatorChanged) {
      if (oldWidget.stockfishAnalyzer != widget.stockfishAnalyzer) {
        final previous =
            oldWidget.stockfishAnalyzer ?? StockfishAnalyzer.instance;
        previous.cancel(_stockfishScope);
        previous.cancel(_batchScope);
        previous.release();
        _stockfish.retain();
      }
      _cancelSelectedWork();
      _variationReviewCache.clear();
      _pendingVariationReviews.clear();
      _variationReview = null;
      _analysisError = null;
      if (sourceChanged) {
        _contentChanged = false;
        _tree = widget.source.copy();
        _opening = null; // A path in the old game names nothing here.
        _collapsedVariationKeys.clear();
        _positionActionOpen = false;
        _reviewExitAdmitted = false;
        _flipped = widget.initialFlipped;
        _showMainPly(0);
        final initialPath = widget.initialPath == null
            ? null
            : _tree.readPath(widget.initialPath!);
        if (initialPath != null) {
          _openNativePath(initialPath);
        } else if (widget.initialCurrentFen case final fen?) {
          _restoreCurrentFen(fen);
        }
        _restorePgnAnalysis();
      } else {
        unawaited(_analyzeVariation());
      }
    }
  }

  bool _contentChanged = false;
  Future<void> _contentSave = Future<void>.value();

  // Editing only marks the live tree. Serialize once when leaving/backgrounding.
  void _markContentChanged() => _contentChanged = true;

  Future<void> _saveChangedContent() =>
      _contentSave = _contentSave.then((_) async {
        if (!_contentChanged || widget.onContentSaved == null) return;
        _contentChanged = false;
        try {
          await widget.onContentSaved!(_tree);
        } catch (error, stack) {
          _contentChanged = true;
          unawaited(AppDiagnostics.record('review-content-save', error, stack));
          if (mounted) _showAnalysisSaveFailed();
        }
      });

  @override
  void dispose() {
    maiaRouteObserver.unsubscribe(this);
    WidgetsBinding.instance.removeObserver(this);
    _refinementTimer?.cancel();
    _stockfish.cancel(_stockfishScope);
    _stockfish.cancel(_batchScope);
    _stockfish.release();
    _cancelClassificationJob();
    _maiaInferenceScope.invalidate();
    _secondMaiaInferenceScope.invalidate();
    _boardController.dispose();
    _moveListScrollController.dispose();
    _landscapeMovesController.dispose();
    _landscapeGraphController.dispose();
    super.dispose();
  }

  cg.GameData _boardGameData({bool interactive = true}) {
    final position = _boardPosition;
    return cg.GameData(
      fen: position.fen,
      playerSide: !interactive || position.isGameOver
          ? cg.PlayerSide.none
          : cg.PlayerSide.both,
      sideToMove: position.turn,
      validMoves: dc.makeLegalMoves(position),
      kingSquareInCheck: position.isCheck
          ? position.board.kingOf(position.turn)
          : null,
      lastMove: _selectedLastMove,
    );
  }

  dc.Move? get _selectedLastMove {
    if (_variationIndex == 0) return null;
    final move = _tree.root.branchAt(_selectedPath)!.sanMove.move;
    return move is dc.NormalMove
        ? standardCastlingMove(
            _tree.root
                .parentAt(_selectedPath)
                .position
                .board
                .pieceAt(move.from),
            move,
          )
        : move;
  }

  static String? _canonicalFen(String value) {
    try {
      return dc.Chess.fromSetup(dc.Setup.parseFen(value)).fen;
    } catch (_) {
      return null;
    }
  }

  void _showMainPly(int ply) => _openVariation(_rootMainline, ply);

  void _syncBoardAfterNavigation() {
    // Cancel selection, promotion and active gestures synchronously. Chessground
    // also retains private tap-release flags when interaction is disabled, so
    // recreate only the board widget's interaction state on the next frame.
    // Keep the controller and leave ordinary moves/engine updates untouched.
    _boardNavigationRevision++;
    _boardController.updatePosition(
      _boardGameData(interactive: false),
      animate: false,
      resetPremove: true,
    );
    _boardController.updatePosition(_boardGameData(), animate: false);
  }

  void _onAnalysisMove(dc.Move move, {bool? viaDragAndDrop}) {
    if (_positionActionOpen || !_boardPosition.isLegal(move)) return;
    final path = _selectedPath;
    if (!_tree.canAddMoveAt(
      path,
      move,
      toMainline: widget.editableMainline && path == _tree.playedPath,
    )) {
      _showAnalysisSaveFailed();
      return;
    }
    _cancelSelectedWork();
    final analysisMovesBefore = List<String>.of(_computerAnalysisLine.uciMoves);
    final (newPath, added) = _tree.addMoveAt(
      path,
      move,
      toMainline: widget.editableMainline && path == _tree.playedPath,
    );
    if (widget.editableMainline && path == _tree.playedPath) {
      _tree.playedPath = newPath!;
      _tree.root.promoteAt(newPath, toMainline: true);
    }
    _openNativePath(newPath!, resetGesture: false);
    setState(() => _invalidateGraphAnalysisIfLineChanged(analysisMovesBefore));
    if (added ||
        !listEquals(analysisMovesBefore, _computerAnalysisLine.uciMoves)) {
      _markContentChanged();
    }
    return;
  }

  MaiaPositionAnalysis? _maiaAnalysisFromPolicy(
    String fen,
    List<double> response, {
    MaiaOutcome? outcome,
  }) {
    if (response.length != 4352) return null;
    dc.Position game = dc.Chess.fromSetup(dc.Setup.parseFen(fen));
    if (game.isGameOver) return null;
    final moves = MaiaEncoding.legalMoveProbabilities(game, response);
    return moves.isEmpty ? null : MaiaPositionAnalysis(moves, outcome: outcome);
  }

  Future<StockfishReview> _stockfishForVariation(StockfishHistory history) {
    final key = history.positionCommand;
    final cached = _variationReviewCache[key];
    if (cached != null) return Future.value(cached);
    final pending = _pendingVariationReviews[key];
    if (pending != null) return pending;
    final evaluate = _evaluateSelected;
    final source = _stockfishContext;
    late Future<StockfishReview> operation;
    operation = evaluate(history)
        .then((review) {
          if (mounted && source == _stockfishContext) {
            _variationReviewCache[key] = review;
          }
          return review;
        })
        .whenComplete(() {
          if (identical(_pendingVariationReviews[key], operation)) {
            _pendingVariationReviews.remove(key);
          }
        });
    _pendingVariationReviews[key] = operation;
    return operation;
  }

  List<String> _variationHistory() => [
    ...widget.historyPrefix,
    ..._tree.root
        .nodesOn(_openedVariation.pathAt(_variationIndex))
        .map((node) => node.position.fen),
  ];

  String _variationHistoryKey(List<String> positions) =>
      MaiaEncoding.historyKey(positions, useMoveHistory: widget.useMoveHistory);

  Future<MaiaPositionAnalysis?> _maiaForVariation(
    List<String> positions,
    String fen,
    int elo, {
    required bool secondary,
  }) {
    final key = '$elo\n${_variationHistoryKey(positions)}';
    final cache = secondary ? _secondVariationMaiaCache : _variationMaiaCache;
    final pendingOperations = secondary
        ? _pendingSecondVariationMaia
        : _pendingVariationMaia;
    final cached = cache[key];
    if (cached != null) return Future.value(cached);
    final pending = pendingOperations[key];
    if (pending != null) return pending;
    final generation = _maiaContextGeneration;
    late Future<MaiaPositionAnalysis?> operation;
    operation = _queryMaia(positions, fen, elo, secondary: secondary)
        .then((analysis) {
          if (analysis != null && generation == _maiaContextGeneration) {
            cache[key] = analysis;
          }
          return analysis;
        })
        .whenComplete(() {
          if (identical(pendingOperations[key], operation)) {
            pendingOperations.remove(key);
          }
        });
    pendingOperations[key] = operation;
    return operation;
  }

  Future<MaiaPositionAnalysis?> _queryMaia(
    List<String> positions,
    String fen,
    int elo, {
    required bool secondary,
  }) async {
    if (dc.Chess.fromSetup(dc.Setup.parseFen(fen)).isGameOver) return null;
    final inferenceEvaluator = widget.maiaInferenceEvaluator;
    if (inferenceEvaluator != null) {
      final response = await inferenceEvaluator(positions, elo);
      return response == null
          ? null
          : _maiaAnalysisFromPolicy(
              fen,
              response.moveLogits,
              outcome: response.outcome,
            );
    }
    final policyEvaluator = widget.maiaPolicyEvaluator;
    if (policyEvaluator != null) {
      final response = await policyEvaluator(positions, elo);
      return response == null ? null : _maiaAnalysisFromPolicy(fen, response);
    }
    final moveEvaluator = widget.maiaEvaluator;
    if (moveEvaluator != null) {
      final move = await moveEvaluator(positions, elo);
      return move == null ? null : MaiaPositionAnalysis.single(move);
    }
    if (widget.evaluator != null) return null;
    final response = await MaiaInferenceQueue.analyze(
      {
        'tokens': MaiaEncoding.historicalTokens(
          positions,
          useMoveHistory: widget.useMoveHistory,
        ),
        'selfElo': elo,
        'opponentElo': elo,
      },
      replaceableScope: secondary
          ? _secondMaiaInferenceScope
          : _maiaInferenceScope,
    );
    return response == null
        ? null
        : _maiaAnalysisFromPolicy(
            fen,
            response.moveLogits,
            outcome: response.outcome,
          );
  }

  Future<void> _analyzeVariationMaia(
    List<String> history,
    String fen,
    int elo, {
    required bool secondary,
  }) async {
    final generation = _maiaContextGeneration;
    final historyKey = _variationHistoryKey(history);
    bool current() =>
        mounted &&
        fen == _currentFen &&
        generation == _maiaContextGeneration &&
        historyKey == _variationHistoryKey(_variationHistory());
    if (!current()) return;
    setState(() {
      if (secondary) {
        _secondVariationMaiaLoading = true;
      } else {
        _variationMaiaLoading = true;
      }
    });
    try {
      final analysis = await _maiaForVariation(
        history,
        fen,
        elo,
        secondary: secondary,
      );
      if (analysis != null && current()) {
        setState(() {
          if (secondary) {
            _secondVariationMaiaAnalysis = analysis;
          } else {
            _variationMaiaAnalysis = analysis;
          }
        });
      }
    } catch (error, stackTrace) {
      unawaited(
        AppDiagnostics.record(
          secondary ? 'second-maia-variation' : 'maia-variation',
          error,
          stackTrace,
        ),
      );
    } finally {
      if (current()) {
        setState(() {
          if (secondary) {
            _secondVariationMaiaLoading = false;
          } else {
            _variationMaiaLoading = false;
          }
        });
      }
    }
  }

  Future<void> _analyzeVariation() async {
    if (!_engineEnabled || !_foreground) return;
    final source = _stockfishContext;
    final fen = _currentFen;
    final stockfishHistory = _selectedStockfishHistory;
    final history = _variationHistory();
    final historyKey = _variationHistoryKey(history);
    final primaryKey = '${widget.maiaElo}\n$historyKey';
    final secondElo = widget.secondMaiaElo;
    final secondKey = secondElo == null ? null : '$secondElo\n$historyKey';
    final cachedReview =
        _variationReviewCache[stockfishHistory.positionCommand];
    final cachedMaia = _variationMaiaCache[primaryKey];
    final cachedSecondMaia = secondKey == null
        ? null
        : _secondVariationMaiaCache[secondKey];
    setState(() {
      _variationReview = cachedReview;
      _variationMaiaAnalysis = cachedMaia;
      _secondVariationMaiaAnalysis = cachedSecondMaia;
      _variationLoading = cachedReview == null;
      _variationMaiaLoading = false;
      _secondVariationMaiaLoading = false;
      _variationError = null;
    });
    // Independent engines must not wait for one another's completion/error.
    unawaited(
      Future.wait([
        if (cachedMaia == null)
          _analyzeVariationMaia(history, fen, widget.maiaElo, secondary: false),
        if (secondElo != null && cachedSecondMaia == null)
          _analyzeVariationMaia(history, fen, secondElo, secondary: true),
      ]),
    );
    try {
      final review =
          cachedReview ?? await _stockfishForVariation(stockfishHistory);
      if (!mounted ||
          source != _stockfishContext ||
          stockfishHistory.positionCommand !=
              _selectedStockfishHistory.positionCommand) {
        return;
      }
      setState(() => _variationReview = review);
      _refineSelected(stockfishHistory);
    } on AnalysisCancelled {
      return;
    } catch (error, stackTrace) {
      if (mounted &&
          source == _stockfishContext &&
          stockfishHistory.positionCommand ==
              _selectedStockfishHistory.positionCommand) {
        setState(() => _variationError = _ReviewAnalysisStatus.failed);
      }
      unawaited(
        AppDiagnostics.record('stockfish-variation', error, stackTrace),
      );
    } finally {
      if (mounted &&
          source == _stockfishContext &&
          stockfishHistory.positionCommand ==
              _selectedStockfishHistory.positionCommand) {
        setState(() => _variationLoading = false);
      }
    }
  }

  String _variationKey(ReviewLine line) =>
      line.pathAt(min(1, line.sanMoves.length)).value;

  void _openNativePath(UciPath path, {bool resetGesture = true}) {
    ReviewLine? find(Iterable<ReviewLine> lines) {
      for (final line in lines) {
        final nested = find(line.children);
        if (nested != null) return nested;
        if (line.end.contains(path) &&
            (path.size > line.base.size || line == _rootMainline)) {
          return line;
        }
      }
      return null;
    }

    final line = find(_variations);
    if (line != null) {
      _openVariation(line, path.size - line.base.size, resetGesture);
    } else {
      setState(() => _showMainPly(path.size));
    }
  }

  Future<void> _showMoveActions(
    ReviewLine line,
    int moveIndex, {
    required bool variation,
  }) async {
    final selectedPath = line.pathAt(moveIndex);
    final previousPath = line.pathAt(moveIndex - 1);
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                line.sanMoves[moveIndex - 1],
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            const Divider(height: 1),
            if (variation) ...[
              ListTile(
                leading: const Icon(Icons.subtitles_off),
                title: Text(
                  _collapsedVariationKeys.contains(_variationKey(line))
                      ? l10n(context).expandVariations
                      : l10n(context).collapseVariations,
                ),
                onTap: () => Navigator.pop(context, 'collapse'),
              ),
              if (widget.editableMainline ||
                  _tree.promoteKeepsPlayedLine(selectedPath, toMainline: false))
                ListTile(
                  leading: const Icon(Icons.expand_less),
                  title: Text(l10n(context).promoteVariation),
                  onTap: () => Navigator.pop(context, 'promote'),
                ),
              if (widget.editableMainline ||
                  _tree.promoteKeepsPlayedLine(selectedPath, toMainline: true))
                ListTile(
                  leading: const Icon(Icons.check),
                  title: Text(l10n(context).makeMainLine),
                  onTap: () => Navigator.pop(context, 'mainline'),
                ),
            ],
            if (widget.editableMainline ||
                !_tree.playedPath.contains(selectedPath))
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: Text(l10n(context).deleteFromHere),
                onTap: () => Navigator.pop(context, 'delete'),
              ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    if ((action == 'promote' || action == 'mainline') &&
        !_tree.canPromote(
          selectedPath,
          toMainline: action == 'mainline',
          editable: widget.editableMainline,
        )) {
      _showAnalysisSaveFailed();
      return;
    }
    final analysisMovesBefore = List<String>.of(_computerAnalysisLine.uciMoves);
    setState(() {
      switch (action) {
        case 'collapse':
          final key = _variationKey(line);
          if (!_collapsedVariationKeys.remove(key)) {
            _collapsedVariationKeys.add(key);
          }
          break;
        case 'delete':
          final deleted = line.pathAt(moveIndex);
          _tree.root.deleteAt(deleted);
          if (_tree.playedPath.contains(deleted)) {
            _tree.playedPath = widget.editableMainline
                ? _tree.root.mainlinePath
                : deleted.penultimate;
          }
          break;
        case 'promote':
          _tree.promote(
            line.pathAt(moveIndex),
            toMainline: false,
            editable: widget.editableMainline,
          );
          break;
        case 'mainline':
          _tree.promote(
            line.pathAt(moveIndex),
            toMainline: true,
            editable: widget.editableMainline,
          );
          break;
      }
      if (action != 'collapse') {
        _invalidateGraphAnalysisIfLineChanged(analysisMovesBefore);
      }
    });
    if (action == 'delete') {
      _openNativePath(previousPath);
    } else if (action == 'promote' || action == 'mainline') {
      _openNativePath(selectedPath);
    }
    if (action != 'collapse') _markContentChanged();
  }

  void _openVariation(
    ReviewLine variation, [
    int? selectedIndex,
    bool resetGesture = true,
  ]) {
    _cancelSelectedWork();
    setState(() {
      _openedVariation = variation;
      _variationIndex = (selectedIndex ?? variation.sanMoves.length).clamp(
        0,
        variation.sanMoves.length,
      );
      _variationReview = null;
      _variationMaiaAnalysis = null;
      _secondVariationMaiaAnalysis = null;
      if (resetGesture) {
        _syncBoardAfterNavigation();
      } else {
        _boardController.updatePosition(_boardGameData());
      }
    });
    unawaited(_analyzeVariation());
  }

  void _restoreCurrentFen(String fen) {
    // Compare legal-position notation for imported raw EP targets as well as
    // canonical replayed positions, preserving rights and move counters.
    final canonical = _canonicalFen(fen);
    bool matches(String value) =>
        value == fen ||
        (canonical != null && _canonicalFen(value) == canonical);
    bool visit(ReviewLine variation) {
      var index = 0;
      for (final node
          in _tree.root.nodesOn(variation.end).skip(variation.basePly)) {
        if (matches(node.position.fen)) {
          _openVariation(variation, index);
          return true;
        }
        index++;
      }
      return variation.children.any(visit);
    }

    if (_variations.any(visit)) return;
    final root = _rootMainline;
    _openVariation(root, 0);
  }

  void _invalidateGraphAnalysisState() {
    _cancelClassificationJob();
    _fullAnalysisGeneration++;
    _pendingFullScores = null;
    _fullAnalysisQuality = null;
    _fullAnalysisClassifying = false;
    _graphScores = null;
    _pgnNeedsInitialScore = false;
    _graphLine = null;
    _graphClassifications = const [];
    _bookReview = BookReview.none;
  }

  void _invalidateGraphAnalysisIfLineChanged(List<String> previousMoves) {
    final currentMoves = _computerAnalysisLine.uciMoves;
    if (previousMoves.length == currentMoves.length) {
      var unchanged = true;
      for (var index = 0; index < previousMoves.length; index++) {
        if (previousMoves[index] != currentMoves[index]) {
          unchanged = false;
          break;
        }
      }
      if (unchanged) return;
    }
    _invalidateGraphAnalysisState();
    _restorePgnAnalysis();
  }

  void _showAnalysisSaveFailed() {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n(context).analysisSaveFailed)));
  }

  void _restorePgnAnalysis() {
    try {
      final line = _computerAnalysisLine;
      final saved = PgnAnalysisAnnotations.read(_tree, uciMoves: line.uciMoves);
      _graphScores = saved.scores;
      _graphClassifications = saved.classifications;
      _graphLine = line;
      _pgnNeedsInitialScore = saved.moveScores != null;
      _refreshBookReview();
      if (_pgnNeedsInitialScore && _engineEnabled && _foreground) {
        unawaited(
          _restorePgnInitialScore(
            saved.moveScores!,
            line,
            _fullAnalysisGeneration,
          ),
        );
      }
    } on FormatException {
      // A malformed annotation must never prevent opening the underlying game.
    } on ArgumentError {
      // Legacy/imported note data is optional.
    }
  }

  Future<void> _restorePgnInitialScore(
    List<StockfishReview> moveScores,
    ComputerAnalysisLine line,
    int generation,
  ) async {
    bool current() =>
        mounted &&
        _foreground &&
        _engineEnabled &&
        _pgnNeedsInitialScore &&
        !_fullAnalysisRunning &&
        generation == _fullAnalysisGeneration;
    try {
      // Let init/resume start its normal selected-position request first.
      await Future<void>.value();
      if (!current()) return;
      final rootHistory = StockfishHistory(_tree, UciPath.empty);
      StockfishReview? cached;
      if (widget.evaluator != null) {
        try {
          await _pendingVariationReviews[rootHistory.positionCommand];
        } catch (_) {
          // Batch evaluation below owns its independent retry/error handling.
        }
        cached = _variationReviewCache[rootHistory.positionCommand];
      }
      if (!current()) return;
      final initial =
          cached ??
          await (widget.evaluator?.call(line.positions.first) ??
              _stockfish.evaluate(
                line.positions.first,
                history: rootHistory,
                scope: _batchScope,
                background: true,
                gameAnalysisQuality: widget.gameAnalysisQuality,
              ));
      if (!current()) return;
      _setGraphState(() {
        _graphScores = [initial, ...moveScores];
        _pgnNeedsInitialScore = false;
        _refreshBookReview();
        _analysisError = null;
      });
    } on AnalysisCancelled {
      // Lifecycle/engine changes retry on resume; line edits or explicit
      // reanalysis invalidate this result using the existing generation.
    } catch (error, stack) {
      if (!current()) return;
      unawaited(AppDiagnostics.record('pgn-initial-evaluation', error, stack));
      _setGraphState(() => _analysisError = _ReviewAnalysisStatus.failed);
    }
  }

  void _savePgnAnalysis(
    List<StockfishReview> scores,
    List<ClassifiedMove>? marks,
  ) {
    try {
      final line = _computerAnalysisLine;
      _setGraphState(
        () => PgnAnalysisAnnotations.write(
          _tree,
          scores: scores,
          positions: line.positions,
          uciMoves: line.uciMoves,
          classifications: marks,
        ),
      );
      _markContentChanged();
    } catch (_) {
      unawaited(AppDiagnostics.recordEvent('analysis-pgn-save-failed'));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n(context).analysisSaveFailed)),
        );
      }
    }
  }

  Future<void> _chooseFullAnalysisQuality(BuildContext buttonContext) async {
    final generation = _fullAnalysisGeneration;
    final button = buttonContext.findRenderObject()! as RenderBox;
    final overlay =
        Overlay.of(buttonContext).context.findRenderObject()! as RenderBox;
    final quality = await showMenu<GameAnalysisQuality>(
      context: buttonContext,
      position: RelativeRect.fromRect(
        button.localToGlobal(Offset.zero, ancestor: overlay) & button.size,
        Offset.zero & overlay.size,
      ),
      items: [
        for (final quality in GameAnalysisQuality.values)
          CheckedPopupMenuItem(
            value: quality,
            checked: quality == widget.gameAnalysisQuality,
            child: Text(localizedAnalysisQuality(context, quality)),
          ),
      ],
    );
    if (!mounted || generation != _fullAnalysisGeneration || quality == null) {
      return;
    }
    await _analyzeFullGame(quality: quality);
  }

  Future<void> _analyzeFullGame({GameAnalysisQuality? quality}) async {
    if (!_engineEnabled || !_foreground || _fullAnalysisRunning) return;
    quality ??= widget.gameAnalysisQuality;
    final line = _computerAnalysisLine;
    final previousMarks = PgnAnalysisAnnotations.read(
      _tree,
      uciMoves: line.uciMoves,
    ).classifications;
    _setGraphState(() {
      _cancelClassificationJob();
      _fullAnalysisGeneration++;
      _pgnNeedsInitialScore = false;
      _fullAnalysisClassifying = false;
      _graphLine = line;
      _graphClassifications = previousMarks;
      _pendingFullScores = [];
      _fullAnalysisQuality = quality;
      _analysisError = null;
    });
    unawaited(
      AppDiagnostics.recordEvent(
        'stockfish-full-analysis-start quality=${quality.name} '
        'depth=${quality.depth} moveTimeMs=${quality.moveTimeMs} '
        'positions=${_tree.playedPath.size + 1}',
      ),
    );
    await _continueFullAnalysis();
  }

  Future<void> _continueFullAnalysis() async {
    final scores = _pendingFullScores!;
    final generation = ++_fullAnalysisGeneration;
    final line = _computerAnalysisLine;
    final positions = line.positions;
    final quality = _fullAnalysisQuality!;
    final analysisSession = Object();
    final histories = StockfishHistory.line(_tree);
    Future<StockfishReview> evaluate(int index) =>
        widget.evaluator?.call(positions[index]) ??
        _stockfish.evaluate(
          positions[index],
          history: histories[index],
          scope: _batchScope,
          background: true,
          gameAnalysisQuality: quality,
          analysisSession: analysisSession,
        );
    for (var i = scores.length; i < positions.length; i++) {
      if (!mounted || generation != _fullAnalysisGeneration) return;
      try {
        if (widget.evaluator != null) {
          try {
            await _pendingVariationReviews[histories[i].positionCommand];
          } catch (_) {
            // A selected request's failure must not become the batch's result.
          }
        }
        if (!mounted || generation != _fullAnalysisGeneration) return;
        final review = widget.evaluator != null
            ? (_variationReviewCache[histories[i].positionCommand] ??
                  await evaluate(i))
            : await evaluate(i);
        if (!mounted || generation != _fullAnalysisGeneration) return;
        _setGraphState(() => scores.add(review));
      } catch (error, stackTrace) {
        if (!mounted || generation != _fullAnalysisGeneration) return;
        unawaited(
          AppDiagnostics.record('stockfish-full-analysis', error, stackTrace),
        );
        _analysisError = _ReviewAnalysisStatus.failed;
        break;
      }
    }
    if (!mounted || generation != _fullAnalysisGeneration) return;
    if (scores.length != positions.length) {
      _setGraphState(() {
        _analysisError ??= _ReviewAnalysisStatus.failed;
        _pendingFullScores = null;
        _fullAnalysisQuality = null;
      });
      return;
    }

    // Stockfish's complete graph and accuracy are already useful. Publish
    // them immediately instead of making the user wait for the separate
    // annotation heuristic, which can take a few more seconds on a phone.
    _setGraphState(() {
      _analysisError = null;
      _graphScores = List.unmodifiable(scores);
      _graphLine = line;
      _refreshBookReview();
      _fullAnalysisClassifying = true;
    });
    // A new graph does not replace the previous move markings. Only a
    // completed classification result (including an empty one) replaces them.
    _savePgnAnalysis(scores, null);
    try {
      await _loadReviewOpenings();
      if (!mounted || generation != _fullAnalysisGeneration) return;
      final excludedPlies = {
        for (var ply = 1; ply <= _bookReview.lastPly; ply++) ply,
      };
      // Load only the small verified asset here; parsing, board features and
      // tree inference stay in the existing cancellable classification worker.
      final exchangeModel =
          widget.evaluator == null && widget.classifier == null
          ? await OpenBrillyFinderAssets.load()
          : null;
      if (!mounted || generation != _fullAnalysisGeneration) return;
      final customClassifier = widget.classifier;
      final List<ClassifiedMove> classifications;
      if (customClassifier != null) {
        classifications = await customClassifier(
          scores: scores,
          positions: positions,
          uciMoves: line.uciMoves,
        );
      } else {
        final job = MoveClassifier.startOffMainIsolate(
          scores: scores,
          positions: positions,
          uciMoves: line.uciMoves,
          exchangeModelJson: exchangeModel,
          excludedPlies: excludedPlies,
        );
        _classificationJob = job;
        try {
          classifications = await job.result;
        } finally {
          await job.terminated;
          if (identical(_classificationJob, job)) _classificationJob = null;
        }
      }
      if (!mounted || generation != _fullAnalysisGeneration) return;
      final computed = classifications
          .where((move) => !excludedPlies.contains(move.ply))
          .toList();
      _setGraphState(() => _graphClassifications = computed);
      _savePgnAnalysis(scores, computed);
    } on MoveClassificationCancelled {
      // Stop, navigation, or a changed graph already owns the visible state.
    } catch (error, stackTrace) {
      if (!mounted || generation != _fullAnalysisGeneration) return;
      unawaited(
        AppDiagnostics.record('move-classification', error, stackTrace),
      );
      _setGraphState(() => _analysisError = _ReviewAnalysisStatus.failed);
    }
    if (!mounted || generation != _fullAnalysisGeneration) return;
    _setGraphState(() {
      _pendingFullScores = null;
      _fullAnalysisQuality = null;
      _fullAnalysisClassifying = false;
    });
  }

  void _cancelFullAnalysis() {
    if (!_fullAnalysisRunning) return;
    _stockfish.cancel(_batchScope);
    _cancelClassificationJob();
    _setGraphState(() {
      _fullAnalysisGeneration++;
      _pendingFullScores = null;
      _fullAnalysisQuality = null;
      _fullAnalysisClassifying = false;
      _analysisError = _ReviewAnalysisStatus.stopped;
    });
  }

  void _cancelClassificationJob() {
    _classificationJob?.cancel();
    _classificationJob = null;
  }

  MaiaPositionAnalysis? get _selectedMaiaAnalysis => _variationMaiaAnalysis;

  MaiaPositionAnalysis? get _selectedSecondMaiaAnalysis =>
      _secondVariationMaiaAnalysis;

  Map<String, List<Color>> get _maiaMoveColors {
    final result = <String, List<Color>>{};
    void add(MaiaPositionAnalysis? analysis, Color color) {
      final move = analysis?.topMove;
      if (move == null ||
          !RegExp(r'^[a-h][1-8][a-h][1-8][qrbn]?$').hasMatch(move)) {
        return;
      }
      result.putIfAbsent(move, () => <Color>[]).add(color);
    }

    add(_selectedMaiaAnalysis, primaryMaiaAnalysisColor);
    add(_selectedSecondMaiaAnalysis, secondaryMaiaAnalysisColor);
    return result;
  }

  Set<cg.Shape> get _arrows {
    if (!_engineEnabled) return const {};
    final stockfishMoves = _stockfishMoves;
    final maiaMoveColors = _maiaMoveColors;
    final arrows = <cg.Shape>{};
    const stockfishColors = [Color(0xff3d9be9), Color(0xff8ac8f5)];
    for (var index = 0; index < stockfishMoves.length; index++) {
      final move = stockfishMoves[index];
      if (!maiaMoveColors.containsKey(move)) {
        arrows.add(_arrow(move, stockfishColors[index]));
      }
    }
    for (final MapEntry(key: move, value: colors) in maiaMoveColors.entries) {
      if (!stockfishMoves.contains(move) && colors.length == 1) {
        arrows.add(_arrow(move, colors.single));
      }
    }
    return arrows;
  }

  List<String> get _stockfishMoves {
    final review = _variationReview;
    if (review == null) return const [];
    final valid = RegExp(r'^[a-h][1-8][a-h][1-8][qrbn]?$');
    final candidates = <String>[
      if (review.lines.isNotEmpty && review.lines.first.moves.isNotEmpty)
        review.lines.first.moves.first
      else
        review.bestMove,
      if (review.lines.length > 1 && review.lines[1].moves.isNotEmpty)
        review.lines[1].moves.first,
    ];
    return candidates
        .where(valid.hasMatch)
        .toSet()
        .take(2)
        .toList(growable: false);
  }

  List<ReviewAgreementArrow> get _agreementArrows {
    const stockfishColors = [Color(0xff3d9be9), Color(0xff8ac8f5)];
    final stockfishMoves = _stockfishMoves;
    final agreements = <ReviewAgreementArrow>[];
    for (final MapEntry(key: move, value: maiaColors)
        in _maiaMoveColors.entries) {
      final stockfishIndex = stockfishMoves.indexOf(move);
      if (stockfishIndex < 0 && maiaColors.length < 2) continue;
      agreements.add(
        ReviewAgreementArrow(
          uci: move,
          tailColors: stockfishIndex >= 0
              ? [stockfishColors[stockfishIndex]]
              : maiaColors,
          headColors: maiaColors,
        ),
      );
    }
    return agreements;
  }

  MoveClassification? _classificationAt(int graphPly) =>
      _displayBook.contains(graphPly)
      ? null
      : _graphClassifications
            .where((move) => move.ply == graphPly)
            .firstOrNull
            ?.classification;

  int get _selectedComputerAnalysisPly {
    if (_openedVariation == _rootMainline) return _variationIndex;
    // A side variation does not have a one-to-one graph position. Keep the
    // cursor at the branch point on the analyzed root line.
    return _openedVariation.basePly;
  }

  ({String square, MoveClassification? classification, bool book})?
  get _currentBoardAnnotation {
    if (_openedVariation != _rootMainline) {
      return null;
    }
    final graphPly = _variationIndex;
    final moves = _graphLine?.uciMoves ?? const <String>[];
    if (graphPly <= 0 || graphPly > moves.length) return null;
    final classification = _classificationAt(graphPly);
    final book = _displayBook.contains(graphPly);
    if (classification == null && !book) return null;
    final uci = moves[graphPly - 1];
    if (uci.length < 4) return null;
    return (
      square: uci.substring(2, 4),
      classification: classification,
      book: book,
    );
  }

  cg.Arrow _arrow(String uci, Color color) => cg.Arrow(
    color: color,
    orig: dc.Square.fromName(uci.substring(0, 2)),
    dest: dc.Square.fromName(uci.substring(2, 4)),
  );

  String _sanForUci(String fen, String uci) {
    if (uci.length < 4) return uci;
    final position = dc.Chess.fromSetup(dc.Setup.parseFen(fen));
    final move = dc.Move.parse(uci);
    return move != null && position.isLegal(move)
        ? position.makeSan(move).$2
        : uci;
  }

  String _pvSan(StockfishLine line) {
    dc.Position position = dc.Chess.fromSetup(dc.Setup.parseFen(_currentFen));
    final san = <String>[];
    for (final uci in line.moves.take(8)) {
      if (uci.length < 4) break;
      final move = dc.Move.parse(uci);
      if (move == null || !position.isLegal(move)) break;
      final next = position.makeSan(move);
      position = next.$1;
      san.add(next.$2);
    }
    return san.join(' ');
  }

  String _formatMaiaProbability(double probability) {
    final percent = probability * 100;
    if (percent > 0 && percent < 1) return '<1%';
    return '${displayNumber(context, percent.round())}%';
  }

  TextStyle? get _engineLineTextStyle =>
      Theme.of(context).textTheme.bodyMedium
          ?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

  double get _engineLabelWidth =>
      max(64, MediaQuery.textScalerOf(context).scale(56));

  Widget _engineLabel(String label, Color color) => SizedBox(
    width: _engineLabelWidth,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerRight,
      child: Text(
        label,
        textAlign: TextAlign.right,
        maxLines: 1,
        style: _engineLineTextStyle?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );

  Future<void> _showMaiaProbabilities(
    MaiaPositionAnalysis analysis,
    String fen,
    int elo,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.65,
          maxChildSize: 0.9,
          builder: (context, controller) => CustomScrollView(
            controller: controller,
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n(context).maiaMoveProbabilities(elo),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.useMoveHistory
                            ? l10n(context).maiaHistoryOn
                            : l10n(context).maiaHistoryOff,
                      ),
                      const SizedBox(height: 4),
                      Text(l10n(context).rawProbabilitiesExplanation),
                    ],
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: Divider(height: 1)),
              SliverList.builder(
                itemCount: analysis.moves.length,
                itemBuilder: (context, index) {
                  final move = analysis.moves[index];
                  final san = _sanForUci(fen, move.uci);
                  return ListTile(
                    key: ValueKey('maia-probability-${move.uci}'),
                    leading: Text(displayNumber(context, index + 1)),
                    title: Text(san),
                    subtitle: Text(move.uci),
                    trailing: Text(
                      _formatMaiaProbability(move.probability),
                      style: const TextStyle(
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _maiaProbabilityRow(
    MaiaPositionAnalysis analysis,
    String fen, {
    required int elo,
    required Color color,
    required Key lineKey,
    required Key otherKey,
  }) {
    final shown = analysis.moves.take(3).toList(growable: false);
    final shownMass = shown.fold<double>(
      0,
      (sum, move) => sum + move.probability,
    );
    final otherMass = max(0.0, 1 - shownMass);
    final descriptions = [
      for (final move in shown)
        '${_sanForUci(fen, move.uci)} ${_formatMaiaProbability(move.probability)}',
      l10n(context).otherLegalProbability(_formatMaiaProbability(otherMass)),
    ];
    final textStyle = _engineLineTextStyle;
    return Semantics(
      container: true,
      label: l10n(context).maiaProbabilitySemantics(
        l10n(context).maiaMoveProbabilities(elo),
        [
          widget.useMoveHistory
              ? l10n(context).maiaHistoryOn
              : l10n(context).maiaHistoryOff,
          ...descriptions,
        ].join(', '),
      ),
      child: ConstrainedBox(
        key: lineKey,
        // Keep ordinary Maia results as compact as the Stockfish rows. The
        // contents may grow or wrap naturally when text scaling needs it.
        constraints: const BoxConstraints(minHeight: 26),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 24),
              child: Align(
                alignment: Alignment.centerRight,
                widthFactor: 1,
                child: Tooltip(
                  message: widget.useMoveHistory
                      ? l10n(context).maiaHistoryOn
                      : l10n(context).maiaHistoryOff,
                  child: _engineLabel('M$elo', color),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Wrap(
                spacing: MediaQuery.textScalerOf(context).scale(4),
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final move in shown)
                    Text(
                      '${_sanForUci(fen, move.uci)} ${_formatMaiaProbability(move.probability)}',
                      style: textStyle,
                      softWrap: false,
                    ),
                  Tooltip(
                    message: l10n(context).showRawProbabilities,
                    child: InkWell(
                      key: otherKey,
                      borderRadius: BorderRadius.circular(4),
                      onTap: () =>
                          unawaited(_showMaiaProbabilities(analysis, fen, elo)),
                      child: ConstrainedBox(
                        // Keep the horizontal target generous without
                        // increasing the height of every engine row.
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 24,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 2,
                            vertical: 2,
                          ),
                          child: Center(
                            widthFactor: 1,
                            heightFactor: 1,
                            child: Text(
                              l10n(context).otherProbability(
                                _formatMaiaProbability(otherMass),
                              ),
                              style: textStyle?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                                decoration: TextDecoration.underline,
                              ),
                              softWrap: false,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // First-PV-move interaction follows pinned Lichess engine_lines.dart.
  // Keep the row geometry and the ordinary board/variation move boundary.
  VoidCallback? _stockfishLineTap(StockfishLine line) {
    final uci = line.moves.firstOrNull;
    if (uci == null ||
        !RegExp(r'^[a-h][1-8][a-h][1-8][qrbn]?$').hasMatch(uci)) {
      return null;
    }
    final move = dc.Move.parse(uci);
    if (!_engineEnabled || move == null || !_boardPosition.isLegal(move)) {
      return null;
    }
    final source = _stockfishContext;
    final path = _selectedPath;
    final fen = _currentFen;
    final revision = _boardNavigationRevision;
    return () {
      if (!mounted ||
          !_foreground ||
          !_engineEnabled ||
          _positionActionOpen ||
          source != _stockfishContext ||
          path != _selectedPath ||
          fen != _currentFen ||
          revision != _boardNavigationRevision ||
          !_boardPosition.isLegal(move)) {
        return;
      }
      setState(_syncBoardAfterNavigation);
      _onAnalysisMove(move);
    };
  }

  Widget _engineLinesPanel() {
    final review = _variationReview;
    final maiaAnalysis = _selectedMaiaAnalysis;
    final secondMaiaAnalysis = _selectedSecondMaiaAnalysis;
    final maiaMove = maiaAnalysis?.topMove;
    final secondMaiaMove = secondMaiaAnalysis?.topMove;
    final stockfishLines = review?.lines.isNotEmpty == true
        ? review!.lines.take(2).toList(growable: false)
        : review == null || review.bestMove == '(none)'
        ? const <StockfishLine>[]
        : [
            StockfishLine(
              evaluation: review.evaluation,
              mate: review.mate,
              moves: [review.bestMove],
            ),
          ];
    final loading = _variationLoading;
    final error = _variationError;
    final maiaLoading = _variationMaiaLoading;
    final secondMaiaLoading = _secondVariationMaiaLoading;
    final maiaTerminal = _boardPosition.isGameOver;
    Widget engineRow({
      required String label,
      required Color color,
      required String text,
      Key? key,
      VoidCallback? onTap,
    }) => SizedBox(
      key: key,
      height: max(26, MediaQuery.textScalerOf(context).scale(16) * 1.375),
      child: InkWell(
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _engineLabel(label, color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _engineLineTextStyle,
              ),
            ),
          ],
        ),
      ),
    );
    Widget maiaRow({
      required MaiaPositionAnalysis? analysis,
      required String? move,
      required bool loading,
      required int elo,
      required Color color,
      required Key lineKey,
      required Key otherKey,
    }) => analysis?.hasRawProbabilities == true
        ? _maiaProbabilityRow(
            analysis!,
            _currentFen,
            elo: elo,
            color: color,
            lineKey: lineKey,
            otherKey: otherKey,
          )
        : engineRow(
            key: lineKey,
            label: 'M$elo',
            color: color,
            text: move == null
                ? loading
                      ? l10n(context).analyzing
                      : maiaTerminal
                      ? _boardPosition.isInsufficientMaterial
                            ? l10n(context).insufficientMaterial
                            : l10n(context).noLegalMoves
                      : l10n(context).unavailable
                : _sanForUci(_currentFen, move),
          );
    return Container(
      key: const ValueKey('analysis-engine-lines'),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(6),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var index = 0; index < 2; index++)
            engineRow(
              key: ValueKey('stockfish-line-${index + 1}'),
              onTap: error == null && index < stockfishLines.length
                  ? _stockfishLineTap(stockfishLines[index])
                  : null,
              label: index < stockfishLines.length
                  ? _formatLineEvaluation(stockfishLines[index])
                  : 'SF${index + 1}',
              color: chessTextColor(context, const Color(0xff72b7ee)),
              text:
                  (error == null ? null : l10n(context).analysisFailed) ??
                  (index < stockfishLines.length
                      ? _pvSan(stockfishLines[index])
                      : loading
                      ? l10n(context).analyzing
                      : '—'),
            ),
          maiaRow(
            analysis: maiaAnalysis,
            move: maiaMove,
            loading: maiaLoading,
            elo: widget.maiaElo,
            color: chessTextColor(context, primaryMaiaAnalysisColor),
            lineKey: const ValueKey('maia-engine-line'),
            otherKey: const ValueKey('maia-other'),
          ),
          if (widget.secondMaiaElo case final elo?)
            maiaRow(
              analysis: secondMaiaAnalysis,
              move: secondMaiaMove,
              loading: secondMaiaLoading,
              elo: elo,
              color: chessTextColor(context, secondaryMaiaAnalysisColor),
              lineKey: const ValueKey('second-maia-engine-line'),
              otherKey: const ValueKey('second-maia-other'),
            ),
        ],
      ),
    );
  }

  /// Reuses the existing toolbar; score visibility never changes body geometry.
  Widget _analysisTitle() {
    final title = widget.title ?? l10n(context).gameReview;
    if (!_engineEnabled || MaiaScoreScope.maybeOf(context)?.enabled != true) {
      return Text(title);
    }
    final game = _boardPosition;
    final strings = l10n(context);
    ({String label, String value, bool? white}) score(
      MaiaPositionAnalysis? analysis,
      bool loading,
    ) {
      if (game.isGameOver) {
        if (game.isCheckmate) {
          final white = game.turn == dc.Side.black;
          return (
            label: white
                ? strings.whiteIsVictorious
                : strings.blackIsVictorious,
            value: white ? '1–0' : '0–1',
            white: null,
          );
        }
        return (label: strings.theGameIsADraw, value: '½–½', white: null);
      }
      if (loading) return (label: strings.analyzing, value: '…', white: null);
      final outcome = analysis?.outcome;
      if (outcome == null) {
        return (label: strings.unavailable, value: '—', white: null);
      }
      final white = outcome.whiteScore(_currentFen);
      final value = _formatMaiaProbability(max(white, 1 - white));
      final equal = (max(white, 1 - white) * 100).round() == 50;
      return (
        label:
            '${equal
                ? strings.maiaScoreEqual
                : white >= .5
                ? strings.white
                : strings.black} $value',
        value: equal ? '= $value' : value,
        white: equal ? null : white >= .5,
      );
    }

    final primary = score(_selectedMaiaAnalysis, _variationMaiaLoading);
    final secondary = score(
      _selectedSecondMaiaAnalysis,
      _secondVariationMaiaLoading,
    );
    final rows = [
      (
        elo: widget.maiaElo,
        score: primary,
        color: primaryMaiaAnalysisColor,
        key: 'maia-score-primary',
      ),
      if (widget.secondMaiaElo case final elo?)
        (
          elo: elo,
          score: secondary,
          color: secondaryMaiaAnalysisColor,
          key: 'maia-score-secondary',
        ),
    ];
    final labels = rows
        .map((row) => 'M${displayNumber(context, row.elo)} ${row.score.label}')
        .toList();
    void details() => showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(strings.maiaScore),
        content: MaiaScoreHelpContent(scores: labels.join('\n')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(strings.close),
          ),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final scaler = MediaQuery.textScalerOf(context);
        final scoreStyle = DefaultTextStyle.of(context).style.copyWith(
          fontSize: 12,
          height: 1,
          fontFeatures: const [ui.FontFeature.tabularFigures()],
        );
        double width(String text, TextStyle style) {
          final painter = TextPainter(
            text: TextSpan(text: text, style: style),
            textDirection: Directionality.of(context),
            textScaler: scaler,
            locale: Localizations.maybeLocaleOf(context),
          )..layout();
          final value = painter.width;
          painter.dispose();
          return value;
        }

        // Keep the full page title whenever its ordinary size and the ratings fit.
        // Narrow screens/large text omit ratings visually; the tappable details and
        // accessibility labels always retain each engine's complete identity.
        final titleWidth = width(title, DefaultTextStyle.of(context).style);
        // Reserve the same columns during loading, errors, draws and results.
        // Fit decisions must not depend on the current inference result either:
        // otherwise the rating itself can appear/disappear near the breakpoint.
        final ratingWidth = rows
            .map(
              (row) => width('M${displayNumber(context, row.elo)}', scoreStyle),
            )
            .reduce(max)
            .ceilToDouble();
        final valueWidth = [
          _formatMaiaProbability(1),
          '= ${_formatMaiaProbability(.5)}',
          '1–0',
          '0–1',
          '½–½',
          '…',
          '—',
        ].map((value) => width(value, scoreStyle)).reduce(max).ceilToDouble();
        const ratingGap = 8.0;
        const markerWidth = 13.0; // 9 dp disc followed by a 4 dp gap.
        final scoreWidth = ratingWidth + ratingGap + markerWidth + valueWidth;
        final ratingsFit = titleWidth + scoreWidth + 8 <= constraints.maxWidth;
        return Row(
          children: [
            Expanded(
              child: Tooltip(
                message: title,
                child: Text(
                  title,
                  maxLines: scaler.scale(12) <= 15 ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Semantics(
              button: true,
              label: strings.maiaScore,
              child: InkWell(
                key: const ValueKey('maia-score-details'),
                onTap: details,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: 48,
                    minWidth: 48,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < rows.length; i++)
                        Semantics(
                          key: ValueKey(rows[i].key),
                          container: true,
                          label: labels[i],
                          liveRegion: true,
                          child: ExcludeSemantics(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 1),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (ratingsFit)
                                    SizedBox(
                                      width: ratingWidth,
                                      child: Text(
                                        'M${displayNumber(context, rows[i].elo)}',
                                        style: scoreStyle.copyWith(
                                          color: chessTextColor(
                                            context,
                                            rows[i].color,
                                          ),
                                        ),
                                      ),
                                    ),
                                  if (ratingsFit)
                                    const SizedBox(width: ratingGap),
                                  SizedBox(
                                    key: ValueKey('${rows[i].key}-marker-slot'),
                                    width: markerWidth,
                                    height: 9,
                                    child: Align(
                                      alignment:
                                          AlignmentDirectional.centerStart,
                                      child: rows[i].score.white == null
                                          ? null
                                          : Container(
                                              key: ValueKey(
                                                '${rows[i].key}-disc',
                                              ),
                                              width: 9,
                                              height: 9,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: rows[i].score.white!
                                                    ? Colors.white
                                                    : Colors.black,
                                                border: Border.all(
                                                  color: Colors.grey,
                                                ),
                                              ),
                                            ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: valueWidth,
                                    child: Text(
                                      rows[i].score.value,
                                      key: ValueKey('${rows[i].key}-value'),
                                      textAlign: TextAlign.start,
                                      style: scoreStyle.copyWith(
                                        color: chessTextColor(
                                          context,
                                          rows[i].color,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  String _formatLineEvaluation(StockfishLine line) {
    if (line.mate != null) return '#${line.mate}';
    return signedPawns(context, line.evaluation);
  }

  Widget _notationMove({
    required String san,
    required bool selected,
    required VoidCallback onTap,
    VoidCallback? onLongPress,
    Key? key,
    bool variation = false,
    bool book = false,
    MoveClassification? classification,
    nt.Branch? node,
  }) {
    final colors = Theme.of(context).colorScheme;
    final nags = node?.nags ?? const <int>[];
    final annotations = moveAnnotationChar(
      book ? nags.where((n) => n < 1 || n > 6) : nags,
    );
    final fallback = book || nags.any((nag) => nag >= 1 && nag <= 6)
        ? ''
        : classification?.symbol ?? '';
    return KeyedSubtree(
      key: selected ? _selectedMoveContextKey : null,
      child: Semantics(
        key: selected ? const ValueKey('analysis-selected-move') : null,
        selected: selected,
        label: book ? '$san, ${l10n(context).classificationBook}' : null,
        excludeSemantics: book,
        child: Material(
          key: key,
          color: selected ? colors.primaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(3),
          child: InkWell(
            borderRadius: BorderRadius.circular(3),
            onTap: onTap,
            onLongPress: onLongPress,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: variation ? 3 : 6,
                vertical: variation ? 3 : 7,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      '$san$annotations$fallback',
                      style: TextStyle(
                        fontSize: variation ? 14 : 16,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: selected
                            ? colors.onPrimaryContainer
                            : book
                            ? chessTextColor(context, bookReviewColor)
                            : classification == null
                            ? null
                            : chessTextColor(context, classification.color),
                      ),
                    ),
                  ),
                  if (book)
                    Padding(
                      padding: const EdgeInsets.only(left: 3),
                      child: Tooltip(
                        message: l10n(context).classificationBookHelp,
                        child: const BookReviewIcon(size: 17),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _commentText(Iterable<dc.PgnComment>? comments) =>
      (comments ?? const <dc.PgnComment>[])
          .map((comment) => comment.text?.trim() ?? '')
          .where((text) => text.isNotEmpty)
          .join('\n');

  // Separate paragraphs bound text shaping for near-limit PGN comments. Keep
  // every grapheme readable without changing stored/exported text.
  Iterable<String> _commentChunks(String text) sync* {
    if (text.length <= 2048) {
      yield text;
      return;
    }
    var buffer = StringBuffer();
    var count = 0;
    for (final character in text.characters) {
      buffer.write(character);
      if (++count == 1024) {
        yield buffer.toString();
        buffer = StringBuffer();
        count = 0;
      }
    }
    if (count != 0) yield buffer.toString();
  }

  Widget _notationComment(String text) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    child: DefaultTextStyle.merge(
      style: TextStyle(
        fontSize: 14,
        height: 1.5,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [for (final chunk in _commentChunks(text)) Text(chunk)],
      ),
    ),
  );

  String? get _selectedMoveToken => _variationIndex == 0
      ? null
      : 'variation:${_variationKey(_openedVariation)}:$_variationIndex';

  void _scheduleSelectedMoveReveal() {
    if (_moveRevealScheduled) return;
    _moveRevealScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _moveRevealScheduled = false;
      if (!mounted || _showGraph) return;
      // Coalesce rapid navigation requests to the position actually rendered.
      final token = _selectedMoveToken;
      final selectedContext =
          (token == null ? _firstMoveContextKey : _selectedMoveContextKey)
              .currentContext;
      final landscape = _useBoardSidebar(context);
      final controller = landscape
          ? _landscapeMovesController
          : _moveListScrollController;
      final viewportContext =
          (landscape ? _landscapeMovesViewportKey : _moveListViewportKey)
              .currentContext;
      if (selectedContext == null ||
          viewportContext == null ||
          !controller.hasClients) {
        return;
      }
      final selectedBox = selectedContext.findRenderObject();
      final viewportBox = viewportContext.findRenderObject();
      if (selectedBox is! RenderBox || viewportBox is! RenderBox) return;

      final visibleHeight = viewportBox.size.height;
      final selectedTop = selectedBox
          .localToGlobal(Offset.zero, ancestor: viewportBox)
          .dy;
      final selectedBottom = selectedTop + selectedBox.size.height;
      final position = controller.position;
      final current = position.pixels;
      const margin = 4.0;
      var target = current;
      if (token == null) {
        target = position.minScrollExtent;
      } else if (selectedTop < margin) {
        target += selectedTop - margin;
      } else if (selectedBottom > visibleHeight - margin) {
        target += selectedBottom - (visibleHeight - margin);
      }
      target = target.clamp(position.minScrollExtent, position.maxScrollExtent);
      _lastRevealedMoveToken = token;
      _endpointRevealRequested = false;
      if ((target - current).abs() < 0.5) return;
      unawaited(
        controller.animateTo(
          target,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
        ),
      );
    });
  }

  int _absolutePly(int relative) {
    final root = _tree.root.position;
    return (root.fullmoves - 1) * 2 +
        (root.turn == dc.Side.black ? 1 : 0) +
        relative;
  }

  Widget _variationLine(ReviewLine variation, [int depth = 0]) {
    final branches = variation.branches;
    return Container(
      width: double.infinity,
      // Nested containers already contribute their parents' margins. Stop
      // adding indentation at Lichess's six-level cap.
      margin: EdgeInsets.only(
        left: depth == 0
            ? 34
            : depth < 6
            ? 14
            : 0,
      ),
      padding: EdgeInsets.symmetric(horizontal: depth < 6 ? 4 : 0, vertical: 1),
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 1,
            runSpacing: 0,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '(',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              for (var index = 0; index < branches.length; index++) ...[
                if (_commentText(branches[index].startingComments)
                    case final text when text.isNotEmpty)
                  SizedBox(
                    width: double.infinity,
                    child: _notationComment(text),
                  ),
                if (_absolutePly(variation.basePly + index).isEven)
                  Text(
                    '${(_absolutePly(variation.basePly + index) ~/ 2) + 1}.',
                    style: TextStyle(
                      fontSize: 13,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  )
                else if (index == 0)
                  Text(
                    '${(_absolutePly(variation.basePly + index) ~/ 2) + 1}...',
                    style: TextStyle(
                      fontSize: 13,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                _notationMove(
                  key: ValueKey('variation-${variation.hashCode}-$index'),
                  san: branches[index].sanMove.san,
                  node: branches[index],
                  variation: true,
                  selected:
                      _openedVariation == variation &&
                      _variationIndex == index + 1,
                  onTap: () => _openVariation(variation, index + 1),
                  onLongPress: () =>
                      _showMoveActions(variation, index + 1, variation: true),
                ),
                if (_commentText(branches[index].comments) case final text
                    when text.isNotEmpty)
                  SizedBox(
                    width: double.infinity,
                    child: _notationComment(text),
                  ),
              ],
              Text(
                ')',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          if (!_collapsedVariationKeys.contains(_variationKey(variation)))
            for (final child in variation.children)
              _variationLine(child, depth + 1),
        ],
      ),
    );
  }

  Widget _movesNotation({bool scrollable = true}) {
    final rootMainline = _rootMainline;
    final mainlineMoves = rootMainline.sanMoves;
    final visibleVariations = <ReviewLine>[
      ..._variations.where((line) => line != rootMainline),
      ...rootMainline.children,
    ];
    final variationsByBase = <int, List<ReviewLine>>{};
    for (final variation in visibleVariations) {
      variationsByBase.putIfAbsent(variation.basePly, () => []).add(variation);
    }
    final renderedVariations = <ReviewLine>{};
    final rows = <Widget>[SizedBox.shrink(key: _firstMoveContextKey)];
    final mainlineLength = mainlineMoves.length;
    final branches = rootMainline.branches;
    nt.Branch? nodeAt(int index) =>
        index >= 0 && index < branches.length ? branches[index] : null;
    void comments(Iterable<dc.PgnComment>? source) {
      final text = _commentText(source);
      if (text.isNotEmpty) rows.add(_notationComment(text));
    }

    void variations(int basePly) {
      for (final variation
          in variationsByBase[basePly] ?? const <ReviewLine>[]) {
        rows.add(_variationLine(variation));
        renderedVariations.add(variation);
      }
    }

    Widget row(int number, int? white, int? black) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 34,
          child: Text(
            '$number${white == null ? '...' : '.'}',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        for (final index in [white, black])
          Expanded(
            child: index == null
                ? const SizedBox.shrink()
                : _mainlineNotationMove(
                    rootMainline: rootMainline,
                    moves: mainlineMoves,
                    index: index,
                    node: nodeAt(index),
                  ),
          ),
      ],
    );
    final rootComment = _commentText(_tree.comments);
    if (rootComment.isNotEmpty) {
      rows.add(_notationComment(rootComment));
    }
    for (
      var whiteIndex = _absolutePly(0).isOdd ? -1 : 0;
      mainlineLength > 0 && whiteIndex < mainlineLength;
      whiteIndex += 2
    ) {
      final number = (_absolutePly(whiteIndex) ~/ 2) + 1;
      final blackIndex = whiteIndex + 1 < mainlineLength
          ? whiteIndex + 1
          : null;
      final white = nodeAt(whiteIndex);
      final black = blackIndex == null ? null : nodeAt(blackIndex);
      if (whiteIndex < 0) {
        comments(black?.startingComments);
        rows.add(row(number, null, blackIndex));
        comments(black?.comments);
        variations(0);
        continue;
      }
      comments(white?.startingComments);
      final split =
          _commentText(white?.comments).isNotEmpty ||
          _commentText(black?.startingComments).isNotEmpty;
      rows.add(row(number, whiteIndex, split ? null : blackIndex));
      if (split) {
        comments(white?.comments);
        variations(whiteIndex);
        if (blackIndex != null) {
          comments(black?.startingComments);
          rows.add(row(number, null, blackIndex));
        }
      }
      comments(black?.comments);
      if (!split) variations(whiteIndex);
      if (blackIndex != null) variations(blackIndex);
    }
    // A review may begin from a terminal or deliberately truncated main line.
    // Keep analysis branches visible even when there is no corresponding row.
    for (final variation in visibleVariations) {
      if (renderedVariations.add(variation)) {
        rows.add(_variationLine(variation));
      }
    }
    final landscape = _useBoardSidebar(context);
    final selectedMoveToken = _selectedMoveToken;
    final changedLayout = _notationLandscape != landscape;
    _notationLandscape = landscape;
    final moveController = landscape
        ? _landscapeMovesController
        : _moveListScrollController;
    if (_endpointRevealRequested ||
        changedLayout ||
        selectedMoveToken != _lastRevealedMoveToken ||
        !moveController.hasClients) {
      _scheduleSelectedMoveReveal();
    }
    final content = Semantics(
      key: const ValueKey('analysis-move-scroll'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(children: rows),
      ),
    );
    return Container(
      key: const ValueKey('analysis-move-list'),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(6),
      ),
      clipBehavior: Clip.antiAlias,
      child: scrollable
          ? SingleChildScrollView(
              key: landscape
                  ? _landscapeMovesViewportKey
                  : _moveListViewportKey,
              controller: landscape
                  ? _landscapeMovesController
                  : _moveListScrollController,
              child: content,
            )
          : content,
    );
  }

  Widget _mainlineNotationMove({
    required ReviewLine rootMainline,
    required List<String> moves,
    required int index,
    nt.Branch? node,
  }) {
    final move = _notationMove(
      key: ValueKey('mainline-move-$index'),
      san: moves[index],
      node: node,
      classification: _classificationAt(index + 1),
      book: _displayBook.contains(index + 1),
      selected:
          _openedVariation == rootMainline && _variationIndex == index + 1,
      onTap: () => _openVariation(rootMainline, index + 1),
      onLongPress: widget.editableMainline
          ? () => _showMoveActions(rootMainline, index + 1, variation: false)
          : null,
    );
    return move;
  }

  bool get _inSideVariation => _openedVariation != _rootMainline;

  void _returnToMainline({bool advance = false}) {
    if (!_inSideVariation) return;
    final end = _openedVariation.end;
    final mainline = _tree.playedPath;
    var ply = 0;
    while (ply < min(end.size, mainline.size) && end[ply] == mainline[ply]) {
      ply++;
    }
    // Right advances one main-line ply from the branch point, never from the
    // variation's current position or end. _showMainPly clamps at the game end.
    setState(() => _showMainPly(ply + (advance ? 1 : 0)));
  }

  void _step(int delta) {
    // Boundary taps do not cancel work or recreate unchanged board gestures.
    if (delta > 0 && _atAnalysisEnd || delta < 0 && _atAnalysisStart) return;
    _cancelSelectedWork();
    if (delta < 0 && _variationIndex <= 1 && _inSideVariation) {
      _openNativePath(_openedVariation.base);
      return;
    }
    final next = (_variationIndex + delta).clamp(
      0,
      _openedVariation.branches.length,
    );
    setState(() {
      _variationIndex = next;
      _variationReview = null;
      _variationMaiaAnalysis = null;
      _secondVariationMaiaAnalysis = null;
      _syncBoardAfterNavigation();
    });
    unawaited(_analyzeVariation());
  }

  void _jumpToStart() {
    _endpointRevealRequested = true;
    if (_atAnalysisStart) {
      // A repeated hold only reveals the list; do not restart analysis.
      setState(() {});
      return;
    }
    _openVariation(_rootMainline, 0);
  }

  void _jumpToEnd() {
    _endpointRevealRequested = true;
    if (_atAnalysisEnd) {
      setState(() {});
      return;
    }
    final root = _rootMainline;
    _openVariation(root, root.sanMoves.length);
  }

  bool get _atAnalysisStart =>
      _openedVariation == _rootMainline && _variationIndex == 0;

  bool get _atAnalysisEnd =>
      _variationIndex == _openedVariation.branches.length;

  String _exportReviewPgn() => _tree.exportPlayed();

  Future<void> _copyPgn() async => PgnFiles.copyToClipboard(
    this,
    _exportReviewPgn(),
    includeAnalysis: _includePgnAnalysis,
  );

  Future<void> _copyFen() async =>
      PgnFiles.copyToClipboard(this, _currentFen, fen: true);

  bool _positionActionOpen = false;
  bool _reviewExitAdmitted = false;
  void _positionActionFailed(Object error, StackTrace stack) {
    unawaited(AppDiagnostics.record('analysis-position-action', error, stack));
    if (mounted) _showAnalysisSaveFailed();
  }

  Future<void> _withPositionAction(Future<void> Function() action) async {
    if (_positionActionOpen) return;
    _positionActionOpen = true;
    setState(_syncBoardAfterNavigation);
    try {
      await _saveChangedContent();
      if (!mounted) return;
      await action();
    } catch (error, stack) {
      _positionActionFailed(error, stack);
    } finally {
      if (mounted) {
        setState(() {
          _positionActionOpen = false;
          _syncBoardAfterNavigation();
        });
      }
    }
  }

  Future<void> _leaveReview({bool systemBack = false}) async {
    if (_positionActionOpen || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final tree = _tree;
    _positionActionOpen = true;
    setState(_syncBoardAfterNavigation);
    try {
      await _saveChangedContent();
      if (!systemBack && !widget.returnToGame && !widget.returnToPrevious) {
        if (!await widget.onHome()) return;
      }
      if (!mounted ||
          !identical(tree, _tree) ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      setState(() => _reviewExitAdmitted = true);
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted ||
          !identical(tree, _tree) ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      if (systemBack || widget.returnToGame || widget.returnToPrevious) {
        Navigator.of(context).pop();
      } else {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } catch (error, stack) {
      _positionActionFailed(error, stack);
    } finally {
      if (mounted && identical(tree, _tree)) {
        setState(() {
          _positionActionOpen = false;
          _reviewExitAdmitted = false;
          _syncBoardAfterNavigation();
        });
      }
    }
  }

  Future<void> _continuePosition(String fen, List<String> positions) =>
      _continueFromPosition(
        context,
        fen,
        positions,
        useMoveHistory: widget.useMoveHistory,
        transport: widget.electronicBoardTransport,
        onHome: widget.onHome,
        reviewEvaluator: widget.evaluator,
      );

  Future<void> _pushAnalysis(
    AnalysisSession session, {
    bool flipped = false,
    NativeTree? initialTree,
    BuildContext? origin,
  }) => _pushChildAnalysis(
    origin ?? context,
    session,
    flipped: flipped,
    initialTree: initialTree,
    onHome: widget.onHome,
    maiaElo: widget.maiaElo,
    secondMaiaElo: widget.secondMaiaElo,
    useMoveHistory: widget.useMoveHistory,
    gameAnalysisQuality: widget.gameAnalysisQuality,
    evaluator: widget.evaluator,
    maiaEvaluator: widget.maiaEvaluator,
    maiaPolicyEvaluator: widget.maiaPolicyEvaluator,
    electronicBoardTransport: widget.electronicBoardTransport,
  );

  Future<void> _openChildAnalysis(
    AnalysisSession session, {
    bool flipped = false,
    NativeTree? initialTree,
  }) => _withPositionAction(
    () => _pushAnalysis(session, flipped: flipped, initialTree: initialTree),
  );

  Future<void> _openPgnCollection(PgnCollection collection) =>
      _withPositionAction(
        () => Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (chooserContext) => PgnGamesPage(
              collection: collection,
              onAnalyze: (session, tree) => _pushAnalysis(
                session,
                initialTree: tree,
                origin: chooserContext,
              ),
            ),
          ),
        ),
      );

  Future<void> _editBoard() => Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => BoardEditorPage(
        initialFen: _currentFen,
        initialFlipped: widget.playerIsWhite ? _flipped : !_flipped,
        onContinue: (fen) => _continuePosition(fen, [fen]),
        onAnalyze: (position) => _pushAnalysis(
          AnalysisSession.fromFen(position.fen),
          flipped: position.flipped,
        ),
      ),
    ),
  );

  void _flipAnalysisBoard() {
    setState(() => _flipped = !_flipped);
  }

  void _toggleAnalysisEngine() {
    final enabled = !_engineEnabled;
    _refinementTimer?.cancel();
    setState(() {
      _engineEnabled = enabled;
      if (!enabled) {
        _showGraph = false;
        _cancelClassificationJob();
        _fullAnalysisGeneration++;
        _pendingFullScores = null;
        _fullAnalysisQuality = null;
        _fullAnalysisClassifying = false;
      }
    });
    if (!enabled) {
      _cancelSelectedWork();
      _stockfish.cancel(_batchScope);
      if (widget.evaluator == null) {
        unawaited(
          _stockfish.close().catchError(
            (Object error, StackTrace stackTrace) => AppDiagnostics.record(
              'stockfish-toggle-off',
              error,
              stackTrace,
            ),
          ),
        );
      }
      return;
    }
    if (_pgnNeedsInitialScore) _restorePgnAnalysis();
    unawaited(_analyzeVariation());
  }

  Future<void> _showAnalysisMenu() async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.onLoadFen != null)
                ListTile(
                  leading: const Icon(Icons.content_paste),
                  title: Text(l10n(context).loadFen),
                  onTap: () => Navigator.pop(context, 'fen'),
                ),
              if (widget.onLoadPgn != null)
                ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: Text(l10n(context).importPgn),
                  onTap: () => Navigator.pop(context, 'pgn'),
                ),
              if (widget.onLoadPgnFile != null)
                ListTile(
                  leading: const Icon(Icons.folder_open),
                  title: Text(l10n(context).openPgnFile),
                  onTap: () => Navigator.pop(context, 'file'),
                ),

              if (widget.onClearMoves != null)
                ListTile(
                  leading: const Icon(Icons.delete_sweep_outlined),
                  title: Text(l10n(context).clearMoves),
                  onTap: () => Navigator.pop(context, 'clear'),
                ),
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: Text(l10n(context).boardEditor),
                onTap: () => Navigator.pop(context, 'edit'),
              ),
              ListTile(
                leading: const Icon(Icons.play_arrow),
                title: Text(l10n(context).continueFromHere),
                onTap: () => Navigator.pop(context, 'continue'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'fen':
        await widget.onLoadFen?.call();
      case 'pgn':
        await widget.onLoadPgn?.call();
      case 'file':
        await widget.onLoadPgnFile?.call();
      case 'clear':
        await widget.onClearMoves?.call();
      case 'edit':
        await _withPositionAction(_editBoard);
      case 'continue':
        await _withPositionAction(
          () => _continuePosition(
            _currentFen,
            List.unmodifiable(_variationHistory()),
          ),
        );
    }
  }

  Widget _analysisControls({bool withTabs = false}) {
    final canRevealMainline = !_tree.playedPath.isEmpty;
    return MoveHistoryNavigator(
      key: const ValueKey('analysis-controls'),
      previousKey: const ValueKey('previous-move-button'),
      nextKey: const ValueKey('next-move-button'),
      canGoBack: !_atAnalysisStart,
      canGoForward: !_atAnalysisEnd,
      canHoldPrevious: _inSideVariation || canRevealMainline,
      canHoldNext: _inSideVariation || canRevealMainline,
      onFirst: _inSideVariation ? _returnToMainline : _jumpToStart,
      onPrevious: () => _step(-1),
      onNext: () => _step(1),
      onLast: _inSideVariation
          ? () => _returnToMainline(advance: true)
          : _jumpToEnd,
      startTooltip: _inSideVariation ? l10n(context).mainLine : null,
      endTooltip: _inSideVariation
          ? l10n(context).mainLine
          : l10n(context).endPosition,
      headerActionWidth: MediaQuery.textScalerOf(context).scale(1) > 1.3
          ? 84
          : 56,
      headerActions: [
        if (withTabs) ...[
          _analysisTab(
            graph: false,
            icon: Icons.account_tree_outlined,
            tooltip: l10n(context).moves,
          ),
          _analysisTab(
            graph: true,
            icon: Icons.area_chart_outlined,
            tooltip: l10n(context).computerAnalysis,
          ),
        ],
        IconButton(
          key: const ValueKey('analysis-actions-menu'),
          onPressed: _showAnalysisMenu,
          icon: const Icon(Icons.menu),
          tooltip: l10n(context).menu,
        ),
        IconButton(
          key: const ValueKey('analysis-flip-button'),
          onPressed: _flipAnalysisBoard,
          icon: const Icon(CupertinoIcons.arrow_2_squarepath),
          tooltip: l10n(context).flipBoard,
        ),
        Tooltip(
          message: (_engineEnabled
              ? l10n(context).turnEngineOff
              : l10n(context).turnEngineOn),
          child: TextButton(
            key: const ValueKey('analysis-engine-toggle'),
            onPressed: _toggleAnalysisEngine,
            style: TextButton.styleFrom(
              minimumSize: const Size(56, 48),
              padding: const EdgeInsets.symmetric(horizontal: 2),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.power_settings_new,
                  size: 18,
                  color: _engineEnabled
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 2),
                Flexible(
                  child: Text(
                    'SF',
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      color: _engineEnabled
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _analysisTab({
    required bool graph,
    required IconData icon,
    required String tooltip,
  }) {
    final colors = Theme.of(context).colorScheme;
    final selected = _showGraph == graph;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        selected: selected,
        label: tooltip,
        child: InkWell(
          key: ValueKey(graph ? 'graph-tab' : 'moves-tab'),
          onTap: graph && !_engineEnabled
              ? null
              : () => setState(() => _showGraph = graph),
          child: Container(
            height: 48,
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: selected ? colors.primary : Colors.transparent,
                  width: 2,
                ),
              ),
            ),
            child: Icon(
              icon,
              size: 21,
              color: graph && !_engineEnabled
                  ? colors.onSurface.withValues(alpha: .28)
                  : selected
                  ? colors.primary
                  : colors.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }

  Widget _analysisTabBar() => Material(
    color: Theme.of(context).colorScheme.surface,
    child: Row(
      children: [
        Expanded(
          child: _analysisTab(
            graph: false,
            icon: Icons.account_tree_outlined,
            tooltip: l10n(context).moves,
          ),
        ),
        Expanded(
          child: _analysisTab(
            graph: true,
            icon: Icons.area_chart_outlined,
            tooltip: l10n(context).computerAnalysis,
          ),
        ),
      ],
    ),
  );

  StateSetter? _graphSheetRefresh;

  void _setGraphState(VoidCallback changes) {
    setState(changes);
    _graphSheetRefresh?.call(() {});
  }

  Future<void> _expandGraph() async {
    if (_graphSheetRefresh != null) return;
    _graphSheetRefresh = (_) {};
    var sheetOpen = true;
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (sheetContext) => FractionallySizedBox(
          heightFactor: .95,
          child: StatefulBuilder(
            builder: (context, refresh) {
              // A popped route can rebuild during its exit transition.
              if (sheetOpen) _graphSheetRefresh = refresh;
              void select(int ply) {
                Navigator.pop(sheetContext);
                _showMainPly(ply);
              }

              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 16, right: 4, top: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n(context).computerAnalysis,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        IconButton(
                          key: const ValueKey('close-expanded-analysis'),
                          tooltip: l10n(context).close,
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(sheetContext),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      key: const ValueKey('expanded-computer-analysis'),
                      child: _graphContent(onSelected: select, expanded: true),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      );
    } finally {
      sheetOpen = false;
      _graphSheetRefresh = null;
    }
  }

  Widget _graphTab({bool scrollable = true}) {
    final content = _graphContent();
    return scrollable
        ? SingleChildScrollView(
            key: const ValueKey('analysis-graph-viewport'),
            controller: _landscapeGraphController,
            child: content,
          )
        : content;
  }

  Widget _graphContent({ValueChanged<int>? onSelected, bool expanded = false}) {
    final select = onSelected ?? _showMainPly;
    final scores = _graphScores;
    final line = _graphLine;
    if (scores != null && line != null) {
      return Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 8,
          vertical: expanded ? 4 : 8,
        ),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: AccuracySummary(
                    scores: scores,
                    compact: expanded,
                    startsWithWhite: line.positions.first.split(' ')[1] == 'w',
                  ),
                ),
                if (!expanded)
                  IconButton(
                    key: const ValueKey('expand-computer-analysis'),
                    tooltip: l10n(context).expandAnalysis,
                    icon: const Icon(Icons.open_in_full),
                    onPressed: _expandGraph,
                  ),
              ],
            ),
            SizedBox(height: expanded ? 4 : 8),
            AnalysisGraph(
              scores: scores,
              positions: line.positions,
              classifications: _visibleClassifications,
              selectedPly: _selectedComputerAnalysisPly,
              onSelected: select,
              height: expanded ? 164 : 130,
            ),
            SizedBox(height: expanded ? 4 : 8),
            if (_fullAnalysisRunning) ...[
              LinearProgressIndicator(
                value: _fullAnalysisClassifying
                    ? null
                    : _fullAnalysisCompleted / line.positions.length,
              ),
              const SizedBox(height: 8),
              Text(
                _fullAnalysisClassifying
                    ? l10n(context).graphReadyClassifying
                    : l10n(context).analysisProgress(
                        _fullAnalysisCompleted,
                        line.positions.length,
                      ),
                textAlign: TextAlign.center,
              ),
              TextButton.icon(
                key: const ValueKey('cancel-computer-analysis'),
                onPressed: _cancelFullAnalysis,
                icon: const Icon(Icons.stop_circle_outlined),
                label: Text(l10n(context).stopAnalysis),
              ),
            ] else
              MoveClassificationSummary(
                moves: _visibleClassifications,
                book: _displayBook,
                compact: expanded,
                selectedPly: _selectedComputerAnalysisPly,
                onSelected: select,
              ),
            if (_analysisError != null) ...[
              const SizedBox(height: 8),
              Text(
                _analysisError == _ReviewAnalysisStatus.stopped
                    ? l10n(context).analysisStopped
                    : l10n(context).analysisFailed,
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 8),
            Builder(
              builder: (buttonContext) => TextButton.icon(
                key: const ValueKey('rerun-computer-analysis'),
                onPressed: _fullAnalysisRunning ? null : _analyzeFullGame,
                onLongPress: _fullAnalysisRunning
                    ? null
                    : () => _chooseFullAnalysisQuality(buttonContext),
                icon: const Icon(Icons.refresh),
                label: Text(l10n(context).runAnalysis),
              ),
            ),
          ],
        ),
      );
    }
    final total = _tree.playedPath.size + 1;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_fullAnalysisRunning) ...[
            LinearProgressIndicator(
              value: _fullAnalysisClassifying
                  ? null
                  : total == 0
                  ? null
                  : _fullAnalysisCompleted / total,
            ),
            const SizedBox(height: 10),
            Text(
              _fullAnalysisClassifying
                  ? l10n(context).classifyingMoves
                  : l10n(context)
                        .analysisProgress(_fullAnalysisCompleted, total),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              key: const ValueKey('cancel-computer-analysis'),
              onPressed: _cancelFullAnalysis,
              icon: const Icon(Icons.stop_circle_outlined),
              label: Text(l10n(context).stopAnalysis),
            ),
          ] else ...[
            Text(
              l10n(context).analysisExplanation,
              textAlign: TextAlign.center,
            ),
            if (_analysisError != null) ...[
              const SizedBox(height: 8),
              Text(
                _analysisError == _ReviewAnalysisStatus.stopped
                    ? l10n(context).analysisStopped
                    : l10n(context).analysisFailed,
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 12),
            Builder(
              builder: (buttonContext) => FilledButton.icon(
                key: const ValueKey('run-computer-analysis'),
                onPressed: _analyzeFullGame,
                onLongPress: () => _chooseFullAnalysisQuality(buttonContext),
                icon: const Icon(Icons.analytics_outlined),
                label: Text(l10n(context).runAnalysis),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Lichess opening_explorer_mixin.dart looks up openings only to ply 30
  /// and keeps the answer on the node; here only the plies the openings list
  /// reaches are read, and the name is kept until the path, the game or the
  /// openings table changes.
  (UciPath, String?)? _opening;
  String? _openingNameAt(UciPath path) {
    if (_opening case (final cached, final name) when cached == path) {
      return name;
    }
    final name = OpeningNames.identifyPositions(
      _tree.root
          .nodesOn(path)
          .take(OpeningNames.maxPlies + 1)
          .map((node) => node.position.fen),
    );
    _opening = (path, name);
    return name;
  }

  @override
  Widget build(BuildContext context) {
    final evaluation = _variationReview?.evaluation;
    final mate = _variationReview?.mate;
    final openingName = _openingNameAt(_selectedPath);
    final boardOrientation = _flipped
        ? (widget.playerIsWhite ? dc.Side.black : dc.Side.white)
        : (widget.playerIsWhite ? dc.Side.white : dc.Side.black);
    final agreements = _engineEnabled
        ? _agreementArrows
        : const <ReviewAgreementArrow>[];
    final boardAnnotation = _engineEnabled ? _currentBoardAnnotation : null;
    final sidebar = _useBoardSidebar(context);
    final analysisAppBar = AppBar(
      automaticallyImplyLeading: false,
      leading: IconButton(
        onPressed: _leaveReview,
        icon: Icon(
          widget.returnToGame || widget.returnToPrevious
              ? Icons.arrow_back
              : Icons.home_outlined,
        ),
        tooltip: (widget.returnToGame
            ? l10n(context).backToGame
            : widget.returnToPrevious
            ? MaterialLocalizations.of(context).backButtonTooltip
            : l10n(context).home),
      ),
      title: _analysisTitle(),
      actions: [
        PopupMenuButton<String>(
          key: const ValueKey('analysis-share-menu'),
          tooltip: l10n(context).shareAndExport,
          icon: const Icon(Icons.more_vert),
          onSelected: (value) async {
            if (value == 'pgn') await _copyPgn();
            if (value == 'fen') await _copyFen();
            if (value == 'save') {
              if (context.mounted) {
                await PgnFiles.export(
                  context,
                  _exportReviewPgn(),
                  includeAnalysis: _includePgnAnalysis,
                );
              }
            }
            if (value == 'share') {
              if (context.mounted) {
                await PgnFiles.export(
                  context,
                  _exportReviewPgn(),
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
    );
    final scaffold = Scaffold(
      appBar: sidebar ? null : analysisAppBar,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final landscape = sidebar;
            final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;
            final boardGutter =
                max(24.0, MediaQuery.textScalerOf(context).scale(24)) + 8;
            final maiaRowCount = widget.secondMaiaElo == null ? 1 : 2;
            final engineHeight = _engineEnabled
                ? 2 * max(26.0, 22.0 * textScale) +
                      maiaRowCount * max(26.0, 22.0 * textScale) +
                      20
                : 0.0;
            Widget board(double size) => SizedBox(
              key: _adaptiveReviewBoardKey,
              width: size + boardGutter,
              height: size,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: size,
                    height: size,
                    child: Stack(
                      // Key the single-child surface so the old board detaches
                      // before its replacement attaches to the same controller.
                      key: ValueKey(_boardNavigationRevision),
                      children: [
                        cg.Chessboard(
                          controller: _boardController,
                          size: size,
                          orientation: boardOrientation,
                          onMove: _onAnalysisMove,
                          shapes: _arrows,
                          settings: boardPreferencesOf(context)
                              .interactiveSettings,
                        ),
                        if (agreements.isNotEmpty || boardAnnotation != null)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: CustomPaint(
                                key: const ValueKey('review-board-overlay'),
                                painter: ReviewBoardOverlayPainter(
                                  orientation: boardOrientation,
                                  agreementArrows: agreements,
                                  annotationSquare: boardAnnotation?.square,
                                  book: boardAnnotation?.book ?? false,
                                  classification:
                                      boardAnnotation?.classification,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  EvaluationBar(
                    evaluation: evaluation,
                    mate: mate,
                    enabled: _engineEnabled,
                    orientation: boardOrientation,
                  ),
                ],
              ),
            );
            Widget details() => LayoutBuilder(
              builder: (context, available) {
                final rowMetrics = TextPainter(
                  text: TextSpan(
                    text: 'Mg',
                    style: DefaultTextStyle.of(context).style.merge(
                      const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  textDirection: Directionality.of(context),
                  textScaler: MediaQuery.textScalerOf(context),
                  locale: Localizations.maybeLocaleOf(context),
                )..layout();
                final moveMinimum = max(56.0, rowMetrics.height + 24);
                rowMetrics.dispose();
                final actionWidth =
                    MediaQuery.textScalerOf(context).scale(1) > 1.3
                    ? 84.0
                    : 56.0;
                final actionCount = landscape ? 5 : 3;
                final controlsHeight =
                    available.maxWidth >= actionWidth * actionCount + 152
                    ? 56.0
                    : 108.0;
                final tabsHeight = landscape ? 0.0 : 48.0;
                final headerMaximum = max(
                  0.0,
                  available.maxHeight -
                      controlsHeight -
                      tabsHeight -
                      min(moveMinimum, available.maxHeight * .4),
                );
                final header = ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: headerMaximum),
                  child: SingleChildScrollView(
                    key: const ValueKey('analysis-header-viewport'),
                    primary: false,
                    child: Column(
                      children: [
                        ReviewOpeningName(name: openingName),
                        if (_engineEnabled)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
                            child: _engineLinesPanel(),
                          ),
                      ],
                    ),
                  ),
                );
                final panel = SizedBox(
                  key: const ValueKey('analysis-tab-panel'),
                  width: double.infinity,
                  child: _showGraph ? _graphTab() : _movesNotation(),
                );
                // Engine output and notation have separate, bounded viewports.
                // Move gestures and reveal animations cannot scroll the header.
                if (available.maxHeight < controlsHeight + 32) {
                  return Column(
                    children: [
                      Expanded(child: panel),
                      SizedBox(
                        height: min(controlsHeight, available.maxHeight * .65),
                        child: SingleChildScrollView(
                          child: _analysisControls(withTabs: landscape),
                        ),
                      ),
                    ],
                  );
                }
                return Column(
                  children: [
                    header,
                    if (!landscape) _analysisTabBar(),
                    Expanded(child: panel),
                    _analysisControls(withTabs: landscape),
                  ],
                );
              },
            );
            if (landscape) {
              // A 4:3 tablet or resized window needs room for the analysis
              // content as well as the board. Phones remain height-limited.
              final paneMinimum = max(
                _sidebarMinimum(context),
                min(360.0, constraints.maxWidth * .45),
              );
              final size = min(
                constraints.maxHeight - 16,
                constraints.maxWidth - paneMinimum - boardGutter - 24,
              ).clamp(80.0, double.infinity);
              return Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  children: [
                    board(size),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        children: [
                          SizedBox(height: 56, child: analysisAppBar),
                          Expanded(child: details()),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }
            final width = min(constraints.maxWidth, 600.0);
            final size = min(
              width - boardGutter,
              max(80.0, constraints.maxHeight - engineHeight - 220),
            );
            return Center(
              child: SizedBox(
                width: width,
                height: constraints.maxHeight,
                child: Column(
                  children: [
                    board(size),
                    Expanded(child: details()),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
    return FocusDetector(
      onForegroundLost: () => unawaited(_saveChangedContent()),
      child: PopScope<void>(
        canPop: _reviewExitAdmitted,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) unawaited(_leaveReview(systemBack: true));
        },
        child: _WakelockWidget(child: scaffold),
      ),
    );
  }
}
