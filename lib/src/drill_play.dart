part of '../main.dart';

const _drillMaiaMinimumReplyDelay = Duration(milliseconds: 350);

String drillEndReasonLabel(BuildContext context, DrillGame game) =>
    switch (game.endReason) {
      DrillEndReason.target => l10n(context).drillEndTarget,
      DrillEndReason.checkmate =>
        game.playerToMove
            ? l10n(context).checkmateMaiaWins
            : l10n(context).checkmateYouWin,
      DrillEndReason.stalemate => l10n(context).drillEndStalemate,
      DrillEndReason.repetition => l10n(context).drillEndRepetition,
      DrillEndReason.insufficientMaterial =>
        l10n(context).drillEndInsufficientMaterial,
      DrillEndReason.fiftyMoves => l10n(context).drillEndFiftyMoves,
      DrillEndReason.manual => l10n(context).drillEndManual,
      null => '',
    };

/// Subtitle for one concrete drill, including the sampled endgame position.
String? drillInstanceSubtitle(BuildContext context, DrillInstance instance) {
  final selection = instance.selection;
  if (selection.kind != DrillKind.endgame) {
    return drillSubtitle(context, selection);
  }
  return [
    if (instance.endgameMotif case final motif?)
      drillMotifLabel(context, motif),
    if (instance.endgameTrait case final trait?)
      drillTraitLabel(context, trait),
  ].join(' · ');
}

/// Move text with numbers. Moves before [highlightFrom] are the preset line.
InlineSpan drillMoveText(
  BuildContext context, {
  required List<String> positions,
  required List<String> sanMoves,
  required int highlightFrom,
}) {
  final muted = Theme.of(context).colorScheme.onSurfaceVariant;
  final spans = <InlineSpan>[];
  for (var index = 0; index < sanMoves.length; index++) {
    final fields = positions[index].split(' ');
    final white = fields[1] == 'w';
    final number = fields.length == 6 ? fields[5] : '';
    final prefix = white
        ? '$number. '
        : (index == 0 ? '$number... ' : '');
    spans.add(
      TextSpan(
        text: '$prefix${sanMoves[index]} ',
        style: index < highlightFrom
            ? TextStyle(color: muted)
            : const TextStyle(fontWeight: FontWeight.w600),
      ),
    );
  }
  return TextSpan(children: spans);
}

class _DrillResult {
  _DrillResult(this.game);

  final DrillGame game;

  /// Localized while the page is mounted; history is written later.
  String? title;
  DrillReport? report;
  DrillRatingEstimate? rating;
  bool recorded = false;
}

class DrillSessionPage extends StatefulWidget {
  const DrillSessionPage({
    required this.instances,
    required this.catalog,
    this.maiaEvaluator,
    super.key,
  });

  final List<DrillInstance> instances;
  final DrillCatalog catalog;

  /// Tests inject Maia logits instead of the native engine.
  final Future<List<double>?> Function(List<String> positions, int elo)?
  maiaEvaluator;

  @override
  State<DrillSessionPage> createState() => _DrillSessionPageState();
}

class _DrillSessionPageState extends State<DrillSessionPage> {
  final MaiaInferenceScope _scope = MaiaInferenceScope();
  final List<_DrillResult?> _results = [];
  late final cg.ChessboardController _board;
  late DrillGame _game;
  int _index = 0;
  int _generation = 0;
  bool _thinking = false;
  bool _maiaFailed = false;
  bool _flipped = false;
  late final Future<void> _settingsLoaded;
  double _temperature = defaultMaiaTemperature;
  double _topP = defaultMaiaTopP;
  bool _maxOpeningVariety = defaultMaxOpeningVariety;
  bool _useMoveHistory = false;
  bool _sounds = false;
  bool _haptics = true;
  GameAnalysisQuality _quality = GameAnalysisQuality.fast;

  @override
  void initState() {
    super.initState();
    _results.addAll(List.filled(widget.instances.length, null));
    _game = DrillGame(widget.instances.first);
    _results[0] = _DrillResult(_game);
    _board = cg.ChessboardController(game: _boardData());
    _settingsLoaded = _loadSettings();
    // Maia may open the drill; its first setState must follow initState.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_maiaMove());
    });
  }

  @override
  void dispose() {
    _generation++;
    _scope.invalidate();
    _recordCurrent();
    _board.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      double unit(String key, double fallback) => _readValidatedPreference<double>(
        preferences,
        key,
        fallback: fallback,
        decode: (value) =>
            value is num && value.isFinite && value >= 0 && value <= 1
            ? value.toDouble()
            : null,
      );
      bool flag(String key, bool fallback) => _readValidatedPreference<bool>(
        preferences,
        key,
        fallback: fallback,
        decode: (value) => value is bool ? value : null,
      );
      _temperature = unit('temperatureV2', defaultMaiaTemperature);
      _topP = unit('topPV2', defaultMaiaTopP);
      _maxOpeningVariety = flag(
        'maxOpeningVarietyV1',
        defaultMaxOpeningVariety,
      );
      _useMoveHistory = flag('maiaUseMoveHistoryV1', false);
      _sounds = flag(gameSoundsPreferenceKey, false);
      _haptics = flag(gameHapticsPreferenceKey, true);
      final quality = preferences.get(gameAnalysisQualityPreferenceKey);
      _quality = GameAnalysisQuality.fromStoredName(
        quality is String ? quality : null,
      );
    } catch (error, stackTrace) {
      unawaited(AppDiagnostics.record('drill-settings', error, stackTrace));
    }
  }

  cg.GameData _boardData() {
    final fen = _game.fen;
    final position = dc.Chess.fromSetup(dc.Setup.parseFen(fen));
    final interactive = !_game.finished && !_thinking && _game.playerToMove;
    return cg.GameData(
      fen: fen,
      playerSide: !interactive
          ? cg.PlayerSide.none
          : _game.instance.playerIsWhite
          ? cg.PlayerSide.white
          : cg.PlayerSide.black,
      sideToMove: position.turn,
      validMoves: dc.makeLegalMoves(position),
      kingSquareInCheck: position.isCheck
          ? position.board.kingOf(position.turn)
          : null,
      lastMove: _game.uciMoves.isEmpty
          ? null
          : dc.NormalMove.fromUci(_game.uciMoves.last),
    );
  }

  void _syncBoard({bool animate = true}) {
    _board.updatePosition(_boardData(), animate: animate, resetPremove: true);
  }

  void _emit(GameFeedbackEvent event) {
    if (!_sounds && !_haptics) return;
    final generation = _generation;
    unawaited(
      GameFeedbackService.instance.play(
        event,
        soundsEnabled: _sounds,
        hapticsEnabled: _haptics,
        isCurrent: () => mounted && generation == _generation,
      ),
    );
  }

  void _moveFeedback(chess.Move move) => _emit(
    acceptedMoveFeedbackEvent(
      capture: move.captured != null,
      check: _game.inCheck,
    ),
  );

  void _onBoardMove(dc.Move move, {bool? viaDragAndDrop}) {
    if (_game.finished || _thinking || !_game.playerToMove) return;
    final played = _game.play(move.uci);
    if (played == null) {
      _emit(GameFeedbackEvent.invalid);
      _syncBoard(animate: false);
      return;
    }
    _moveFeedback(played);
    setState(() {});
    _syncBoard();
    if (_game.finished) {
      _onFinished();
    } else {
      unawaited(_maiaMove());
    }
  }

  Future<void> _maiaMove() async {
    final game = _game;
    if (game.finished || game.playerToMove || _thinking) return;
    final generation = _generation;
    setState(() {
      _thinking = true;
      _maiaFailed = false;
    });
    _syncBoard(animate: false);
    try {
      await _settingsLoaded;
      if (!mounted || generation != _generation) return;
      final stopwatch = Stopwatch()..start();
      final elo = game.instance.selection.elo;
      final positions = List<String>.unmodifiable(game.positions);
      final List<double>? logits = widget.maiaEvaluator != null
          ? await widget.maiaEvaluator!(positions, elo)
          : (await MaiaInferenceQueue.predict({
              'tokens': MaiaEncoding.historicalTokens(
                positions,
                useMoveHistory: _useMoveHistory,
              ),
              'selfElo': elo,
              'opponentElo': elo,
            }, replaceableScope: _scope))?.toList(growable: false);
      if (!mounted || generation != _generation) return;
      if (logits == null ||
          logits.length != 4352 ||
          logits.any((value) => !value.isFinite)) {
        throw StateError('Maia returned an invalid policy vector.');
      }
      final settings = MaiaPlaySettings(
        temperature: _temperature,
        topP: _topP,
        // Opening variety only applies to the opening phase of opening drills.
        maxOpeningVariety:
            _maxOpeningVariety &&
            game.instance.selection.kind == DrillKind.opening,
      );
      final sampling = settings.forFen(game.fen);
      final move = MaiaEncoding.sampleLegalMove(
        game.position,
        game.legalMoves,
        logits,
        temperature: sampling.temperature,
        topP: sampling.topP,
      );
      final remaining = _drillMaiaMinimumReplyDelay - stopwatch.elapsed;
      if (remaining > Duration.zero) await Future<void>.delayed(remaining);
      if (!mounted || generation != _generation) return;
      final played = game.play(MaiaEncoding.uci(move));
      setState(() => _thinking = false);
      if (played != null) _moveFeedback(played);
      _syncBoard();
      if (game.finished) _onFinished();
    } catch (error, stackTrace) {
      if (!mounted || generation != _generation) return;
      unawaited(AppDiagnostics.record('drill-maia-move', error, stackTrace));
      setState(() {
        _thinking = false;
        _maiaFailed = true;
      });
      _syncBoard(animate: false);
    }
  }

  void _onFinished() {
    _emit(GameFeedbackEvent.gameEnd);
    final result = _results[_index];
    if (result != null) {
      result.title = _historyTitle(result.game.instance);
      result.report = null;
      result.rating = null;
    }
    if (mounted) setState(() {});
    _syncBoard(animate: false);
  }

  void _startDrill(int index) {
    _recordCurrent();
    _generation++;
    _scope.invalidate();
    setState(() {
      _index = index;
      _game = DrillGame(widget.instances[index]);
      _results[index] = _DrillResult(_game);
      _thinking = false;
      _maiaFailed = false;
    });
    _syncBoard(animate: false);
    unawaited(_maiaMove());
  }

  void _restart() {
    final previous = _results[_index];
    // An unfinished attempt is not history.
    if (previous != null && !previous.game.finished) previous.recorded = true;
    _startDrill(_index);
  }

  void _endDrill() {
    if (_game.finished) return;
    _generation++;
    _scope.invalidate();
    _game.endManually();
    setState(() => _thinking = false);
    _onFinished();
  }

  void _keepPlaying() {
    final extension =
        _game.instance.selection.targetMoves ?? drillDefaultTargetMoves;
    if (!_game.extend(extension)) return;
    final result = _results[_index];
    if (result != null) {
      result.report = null;
      result.rating = null;
    }
    setState(() {});
    _syncBoard(animate: false);
    unawaited(_maiaMove());
  }

  String _historyTitle(DrillInstance instance) {
    final subtitle = drillInstanceSubtitle(context, instance);
    final title = drillTitle(context, instance.selection, widget.catalog);
    return subtitle == null || subtitle.isEmpty ? title : '$title · $subtitle';
  }

  void _recordCurrent() {
    final result = _results[_index];
    if (result == null || result.recorded || !result.game.finished) return;
    final game = result.game;
    final title = result.title;
    result.recorded = true;
    // Never reads the BuildContext: this also runs from dispose().
    if (game.playerMoves == 0 || title == null) return;
    unawaited(
      DrillStore.addHistory(
        DrillHistoryEntry(
          title: title,
          completedAt: DateTime.now(),
          playerMoves: game.playerMoves,
          elo: game.instance.selection.elo,
          accuracy: result.report?.accuracy,
          estimatedRating: result.rating?.rating,
        ),
      ).catchError(
        (Object error, StackTrace stackTrace) =>
            AppDiagnostics.record('drill-history-write', error, stackTrace),
      ),
    );
  }

  Future<void> _openReport() async {
    final result = _results[_index];
    if (result == null) return;
    await _settingsLoaded;
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DrillReportPage(
          game: result.game,
          title: drillTitle(
            context,
            result.game.instance.selection,
            widget.catalog,
          ),
          subtitle: drillInstanceSubtitle(context, result.game.instance),
          quality: _quality,
          useMoveHistory: _useMoveHistory,
          initialReport: result.report,
          initialRating: result.rating,
          onReport: (report) => result.report = report,
          onRating: (rating) => result.rating = rating,
        ),
      ),
    );
  }

  void _next() {
    if (_index + 1 < widget.instances.length) {
      _startDrill(_index + 1);
      return;
    }
    _recordCurrent();
    final completed = [
      for (final result in _results)
        if (result != null && result.game.finished) result,
    ];
    unawaited(
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => DrillSummaryPage(
            entries: [
              for (final result in completed)
                (
                  title:
                      result.title ?? _historyTitle(result.game.instance),
                  playerMoves: result.game.playerMoves,
                  accuracy: result.report?.accuracy,
                  rating: result.rating?.rating,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _boardWidget(double size) => SizedBox(
    width: size,
    height: size,
    child: cg.Chessboard(
      key: const ValueKey('drill-board'),
      size: size,
      orientation: (_game.instance.playerIsWhite != _flipped)
          ? dc.Side.white
          : dc.Side.black,
      controller: _board,
      onMove: _onBoardMove,
      settings: boardPreferencesOf(
        context,
      ).interactiveSettings.copyWith(enablePremoves: false),
    ),
  );

  Widget _panel() {
    final instance = _game.instance;
    final subtitle = drillInstanceSubtitle(context, instance);
    final theme = Theme.of(context);
    final target = _game.targetMoves;
    final progress = target == null
        ? l10n(context).drillPlayerMovesUnlimited(
            displayNumber(context, _game.playerMoves),
          )
        : l10n(context).drillPlayerMovesValue(
            displayNumber(context, _game.playerMoves),
            displayNumber(context, target),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          drillTitle(context, instance.selection, widget.catalog),
          style: theme.textTheme.titleMedium,
        ),
        if (subtitle != null && subtitle.isNotEmpty)
          Text(subtitle, style: theme.textTheme.bodySmall),
        const SizedBox(height: 4),
        Text(
          l10n(context).drillPlayingAs(
            instance.playerIsWhite ? l10n(context).white : l10n(context).black,
            displayNumber(context, instance.selection.elo),
          ),
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _game.finished
                  ? Text(
                      drillEndReasonLabel(context, _game),
                      key: const ValueKey('drill-status'),
                      style: theme.textTheme.titleSmall,
                    )
                  : _maiaFailed
                  ? Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        key: const ValueKey('drill-maia-retry'),
                        onPressed: _maiaMove,
                        child: Text(l10n(context).maiaErrorRetry),
                      ),
                    )
                  : Text(
                      _thinking || !_game.playerToMove
                          ? l10n(context).maiaIsThinking
                          : l10n(context).yourMove,
                      key: const ValueKey('drill-status'),
                      style: theme.textTheme.titleSmall,
                    ),
            ),
            Text(progress, style: theme.textTheme.labelMedium),
          ],
        ),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 120),
          child: SingleChildScrollView(
            reverse: true,
            child: Text.rich(
              drillMoveText(
                context,
                positions: _game.positions,
                sanMoves: _game.sanMoves,
                highlightFrom: _game.startPly,
              ),
              key: const ValueKey('drill-moves'),
            ),
          ),
        ),
        if (_game.finished) ...[
          const SizedBox(height: 12),
          _completionCard(),
        ],
      ],
    );
  }

  Widget _completionCard() {
    final last = _index + 1 >= widget.instances.length;
    return Card(
      key: const ValueKey('drill-complete'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n(context).drillComplete,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (_game.endReason == DrillEndReason.target)
                  OutlinedButton.icon(
                    key: const ValueKey('drill-keep-playing'),
                    onPressed: _keepPlaying,
                    icon: const Icon(Icons.add),
                    label: Text(l10n(context).drillKeepPlaying),
                  ),
                if (_game.playerMoves > 0)
                  OutlinedButton.icon(
                    key: const ValueKey('drill-view-report'),
                    onPressed: _openReport,
                    icon: const Icon(Icons.insights_outlined),
                    label: Text(l10n(context).drillViewReport),
                  ),
                FilledButton.icon(
                  key: const ValueKey('drill-next'),
                  onPressed: _next,
                  icon: Icon(last ? Icons.flag_outlined : Icons.skip_next),
                  label: Text(
                    last ? l10n(context).drillFinish : l10n(context).drillNext,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        l10n(context).drillProgress(
          displayNumber(context, _index + 1),
          displayNumber(context, widget.instances.length),
        ),
      ),
      actions: [
        IconButton(
          key: const ValueKey('drill-flip'),
          tooltip: l10n(context).flipBoard,
          onPressed: () => setState(() => _flipped = !_flipped),
          icon: const Icon(Icons.swap_vert),
        ),
        IconButton(
          key: const ValueKey('drill-restart'),
          tooltip: l10n(context).drillRestart,
          onPressed: _restart,
          icon: const Icon(Icons.replay),
        ),
        if (!_game.finished)
          IconButton(
            key: const ValueKey('drill-end'),
            tooltip: l10n(context).drillEnd,
            onPressed: _endDrill,
            icon: const Icon(Icons.stop_circle_outlined),
          ),
      ],
    ),
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide =
              constraints.maxWidth >= 600 &&
              constraints.maxWidth > constraints.maxHeight;
          if (wide) {
            final size = min(
              constraints.maxHeight - 16,
              constraints.maxWidth * 0.6,
            );
            return Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _boardWidget(size),
                  const SizedBox(width: 16),
                  Expanded(child: SingleChildScrollView(child: _panel())),
                ],
              ),
            );
          }
          final size = min(constraints.maxWidth, constraints.maxHeight * 0.6);
          return SingleChildScrollView(
            child: Column(
              children: [
                Center(child: _boardWidget(size)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: _panel(),
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}

class DrillReportPage extends StatefulWidget {
  const DrillReportPage({
    required this.game,
    required this.title,
    required this.quality,
    required this.useMoveHistory,
    this.subtitle,
    this.initialReport,
    this.initialRating,
    this.onReport,
    this.onRating,
    this.analyzer,
    super.key,
  });

  final DrillGame game;
  final String title;
  final String? subtitle;
  final GameAnalysisQuality quality;
  final bool useMoveHistory;
  final DrillReport? initialReport;
  final DrillRatingEstimate? initialRating;
  final ValueChanged<DrillReport>? onReport;
  final ValueChanged<DrillRatingEstimate?>? onRating;

  /// Tests inject engines through a prepared analyzer.
  final DrillAnalyzer? analyzer;

  @override
  State<DrillReportPage> createState() => _DrillReportPageState();
}

class _DrillReportPageState extends State<DrillReportPage> {
  late DrillAnalyzer _analyzer = _createAnalyzer();
  late DrillReport? _report = widget.initialReport;
  late DrillRatingEstimate? _rating = widget.initialRating;
  late bool _ratingDone = widget.initialRating != null;
  bool _failed = false;
  int _completed = 0;
  int _total = 0;
  int _ratingCompleted = 0;
  int _ratingTotal = 0;
  int _selectedPly = 0;

  DrillAnalyzer _createAnalyzer() =>
      widget.analyzer ??
      DrillAnalyzer(
        quality: widget.quality,
        useMoveHistory: widget.useMoveHistory,
      );

  @override
  void initState() {
    super.initState();
    if (_report == null) {
      _total = widget.game.positions.length - widget.game.startPly;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_analyze());
      });
    } else {
      _selectedPly = _report!.scores.length - 1;
      if (!_ratingDone) unawaited(_estimateRating());
    }
  }

  @override
  void dispose() {
    _analyzer.cancel();
    super.dispose();
  }

  Future<void> _analyze() async {
    setState(() {
      _failed = false;
      _completed = 0;
      _total = widget.game.positions.length - widget.game.startPly;
    });
    try {
      final report = await _analyzer.analyze(
        widget.game,
        onProgress: (completed, total) {
          if (mounted) {
            setState(() {
              _completed = completed;
              _total = total;
            });
          }
        },
      );
      if (!mounted || report == null) return;
      widget.onReport?.call(report);
      setState(() {
        _report = report;
        _selectedPly = report.scores.length - 1;
      });
      if (!_ratingDone) await _estimateRating();
    } on AnalysisCancelled {
      // Leaving the page cancels analysis.
    } on MoveClassificationCancelled {
      // Leaving the page cancels classification.
    } catch (error, stackTrace) {
      unawaited(AppDiagnostics.record('drill-analysis', error, stackTrace));
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _estimateRating() async {
    try {
      final rating = await _analyzer.estimateRating(
        widget.game,
        onProgress: (completed, total) {
          if (mounted) {
            setState(() {
              _ratingCompleted = completed;
              _ratingTotal = total;
            });
          }
        },
      );
      if (!mounted) return;
      widget.onRating?.call(rating);
      setState(() {
        _rating = rating;
        _ratingDone = true;
      });
    } catch (error, stackTrace) {
      unawaited(AppDiagnostics.record('drill-rating', error, stackTrace));
      if (mounted) setState(() => _ratingDone = true);
    }
  }

  void _retry() {
    _analyzer.cancel();
    _analyzer = _createAnalyzer();
    unawaited(_analyze());
  }

  Future<void> _openAnalysisBoard() async {
    final elo = widget.game.instance.selection.elo;
    final AnalysisSession session;
    try {
      session = AnalysisSession.fromPgn(
        widget.game.pgn(event: 'Mobile Maia drill', elo: elo),
      );
      await ActiveSessionStore.startNew();
    } catch (error, stackTrace) {
      unawaited(AppDiagnostics.record('drill-analysis-board', error, stackTrace));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n(context).analysisFailed)),
        );
      }
      return;
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AnalysisBoardPage(
          initialSession: session,
          maiaElo: elo,
          useMoveHistory: widget.useMoveHistory,
          gameAnalysisQuality: widget.quality,
          initialCurrentFen: session.positions.last,
          initialFlipped: !widget.game.instance.playerIsWhite,
        ),
      ),
    );
  }

  String? _bestMoveSan(DrillReport report, int ply) {
    final best = report.scores[ply - 1].bestMove;
    if (best.length < 4 || best == report.uciMoves[ply - 1]) return null;
    try {
      final position = chess.Chess.fromFEN(report.positions[ply - 1]);
      final move = position
          .moves({'asObjects': true})
          .cast<chess.Move>()
          .where((candidate) => MaiaEncoding.uci(candidate) == best)
          .firstOrNull;
      return move == null ? null : position.move_to_san(move);
    } catch (_) {
      return null;
    }
  }

  String _moveLabel(DrillReport report, int ply) {
    final fields = report.positions[ply - 1].split(' ');
    final number = fields.length == 6 ? fields[5] : '';
    final dots = fields[1] == 'w' ? '.' : '...';
    return '$number$dots ${report.sanMoves[ply - 1]}';
  }

  Widget _summaryCard(DrillReport report) {
    final accuracy = report.accuracy;
    final theme = Theme.of(context);
    const shown = [
      MoveClassification.brilliant,
      MoveClassification.good,
      MoveClassification.interesting,
      MoveClassification.dubious,
      MoveClassification.mistake,
      MoveClassification.blunder,
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n(context).drillYourAccuracy, style: theme.textTheme.labelLarge),
            Text(
              accuracy == null
                  ? l10n(context).notEnoughMoves
                  : '${displayNumber(context, accuracy.clamp(0, 100), decimalDigits: 1)}%',
              key: const ValueKey('drill-accuracy'),
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final classification in shown)
                  Chip(
                    avatar: Text(
                      classification.symbol,
                      style: TextStyle(
                        color: classification.color,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    label: Text(
                      '${classification.localizedLabel(context)}: ${displayNumber(context, report.count(classification))}',
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _ratingCard() {
    final theme = Theme.of(context);
    final rating = _rating;
    Widget body;
    if (!_ratingDone) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n(context).drillEstimatingRating(
              displayNumber(context, _ratingCompleted),
              displayNumber(context, _ratingTotal),
            ),
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: _ratingTotal == 0 ? null : _ratingCompleted / _ratingTotal,
          ),
        ],
      );
    } else if (rating == null) {
      body = Text(l10n(context).drillRatingUnavailable);
    } else {
      final values = rating.meanLogLikelihood;
      final lowest = values.values.reduce(min);
      final highest = values.values.reduce(max);
      final span = highest - lowest;
      final ratings = values.keys.toList()..sort();
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n(
              context,
            ).drillEstimatedRatingValue(displayNumber(context, rating.rating)),
            key: const ValueKey('drill-estimated-rating'),
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          Semantics(
            excludeSemantics: true,
            child: SizedBox(
              height: 56,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final level in ratings)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 1),
                        child: FractionallySizedBox(
                          heightFactor: span <= 0
                              ? 1.0
                              : 0.15 + 0.85 * (values[level]! - lowest) / span,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: level == rating.rating
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.primaryContainer,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                displayNumber(context, ratings.first),
                style: theme.textTheme.labelSmall,
              ),
              Text(
                displayNumber(context, ratings.last),
                style: theme.textTheme.labelSmall,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            l10n(context).drillRatingHelp,
            style: theme.textTheme.bodySmall,
          ),
        ],
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n(context).drillEstimatedRating, style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            body,
          ],
        ),
      ),
    );
  }

  Widget _positionCard(DrillReport report) {
    final ply = _selectedPly.clamp(0, report.positions.length - 1);
    final classification = report.classifications
        .where((move) => move.ply == ply)
        .firstOrNull;
    final best = ply == 0 ? null : _bestMoveSan(report, ply);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AnalysisGraph(
              scores: report.scores,
              positions: report.positions,
              classifications: report.classifications,
              selectedPly: ply,
              onSelected: (value) => setState(() => _selectedPly = value),
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final size = min(constraints.maxWidth, 360.0);
                return Center(
                  child: cg.StaticChessboard(
                    size: size,
                    orientation: report.playerIsWhite
                        ? dc.Side.white
                        : dc.Side.black,
                    fen: report.positions[ply],
                    lastMove: ply == 0
                        ? null
                        : dc.NormalMove.fromUci(report.uciMoves[ply - 1]),
                    settings: boardPreferencesOf(context).editorSettings,
                  ),
                );
              },
            ),
            if (ply > 0) ...[
              const SizedBox(height: 8),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: _moveLabel(report, ply),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    if (classification != null)
                      TextSpan(
                        text:
                            '${classification.classification.symbol} ${classification.classification.localizedLabel(context)}',
                        style: TextStyle(
                          color: classification.classification.color,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    if (best != null)
                      TextSpan(text: ' · ${l10n(context).drillBestMove(best)}'),
                  ],
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _keyMoments(DrillReport report) {
    const notable = {
      MoveClassification.dubious,
      MoveClassification.mistake,
      MoveClassification.blunder,
    };
    final moments = [
      for (final move in report.playerClassifications)
        if (notable.contains(move.classification)) move,
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              title: Text(
                l10n(context).drillKeyMoments,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            if (moments.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(l10n(context).drillNoMistakes),
              ),
            for (final move in moments)
              ListTile(
                leading: Text(
                  move.classification.symbol,
                  style: TextStyle(
                    color: move.classification.color,
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                  ),
                ),
                title: Text(_moveLabel(report, move.ply)),
                subtitle: Text(
                  [
                    move.classification.localizedLabel(context),
                    if (_bestMoveSan(report, move.ply) case final best?)
                      l10n(context).drillBestMove(best),
                  ].join(' · '),
                ),
                selected: move.ply == _selectedPly,
                onTap: () => setState(() => _selectedPly = move.ply),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n(context).drillReport),
        actions: [
          IconButton(
            key: const ValueKey('drill-report-analysis-board'),
            tooltip: l10n(context).analysisBoard,
            onPressed: _openAnalysisBoard,
            icon: const Icon(Icons.analytics_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                Text(widget.title, style: Theme.of(context).textTheme.titleLarge),
                if (widget.subtitle != null && widget.subtitle!.isNotEmpty)
                  Text(widget.subtitle!),
                const SizedBox(height: 8),
                if (report == null && !_failed)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(l10n(context).analysisProgress(_completed, _total)),
                          const SizedBox(height: 8),
                          LinearProgressIndicator(
                            value: _total == 0 ? null : _completed / _total,
                          ),
                        ],
                      ),
                    ),
                  ),
                if (_failed)
                  Card(
                    child: ListTile(
                      title: Text(l10n(context).analysisFailed),
                      trailing: TextButton(
                        onPressed: _retry,
                        child: Text(l10n(context).retry),
                      ),
                    ),
                  ),
                if (report != null) ...[
                  _summaryCard(report),
                  _ratingCard(),
                  _positionCard(report),
                  _keyMoments(report),
                ],
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _openAnalysisBoard,
                  icon: const Icon(Icons.analytics_outlined),
                  label: Text(l10n(context).analysisBoard),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

typedef DrillSummaryEntry = ({
  String title,
  int playerMoves,
  double? accuracy,
  int? rating,
});

class DrillSummaryPage extends StatelessWidget {
  const DrillSummaryPage({required this.entries, super.key});

  final List<DrillSummaryEntry> entries;

  @override
  Widget build(BuildContext context) {
    final accuracies = [
      for (final entry in entries)
        if (entry.accuracy != null) entry.accuracy!,
    ];
    final average = accuracies.isEmpty
        ? null
        : accuracies.reduce((a, b) => a + b) / accuracies.length;
    return Scaffold(
      appBar: AppBar(title: Text(l10n(context).drillSessionComplete)),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            key: const ValueKey('drill-summary-done'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n(context).done),
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Card(
              child: ListTile(
                leading: const Icon(Icons.emoji_events_outlined),
                title: Text(
                  l10n(
                    context,
                  ).drillCompletedCount(displayNumber(context, entries.length)),
                ),
                subtitle: average == null
                    ? null
                    : Text(
                        '${l10n(context).accuracy}: ${displayNumber(context, average, decimalDigits: 1)}%',
                      ),
              ),
            ),
            for (final entry in entries)
              ListTile(
                title: Text(entry.title),
                subtitle: Text(
                  [
                    l10n(
                      context,
                    ).drillMovesCompact(displayNumber(context, entry.playerMoves)),
                    if (entry.accuracy != null)
                      '${l10n(context).accuracy}: ${displayNumber(context, entry.accuracy!, decimalDigits: 1)}%',
                    if (entry.rating != null)
                      l10n(context).drillEstimatedRatingShort(
                        displayNumber(context, entry.rating!),
                      ),
                  ].join(' · '),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
