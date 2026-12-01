part of '../main.dart';

typedef DrillStockfishEvaluator = Future<StockfishReview> Function(String fen);
typedef DrillMaiaPolicyEvaluator =
    Future<List<double>?> Function(List<String> positions, int elo);

/// Runs Stockfish over a finished drill, then classifies the moves with the
/// same pipeline as Game Review. Maia ratings are scored separately so the
/// report can appear before the slower rating estimate finishes.
class DrillAnalyzer {
  DrillAnalyzer({
    this.evaluator,
    this.maiaPolicyEvaluator,
    this.quality = GameAnalysisQuality.fast,
    this.useMoveHistory = false,
  });

  final DrillStockfishEvaluator? evaluator;
  final DrillMaiaPolicyEvaluator? maiaPolicyEvaluator;
  final GameAnalysisQuality quality;
  final bool useMoveHistory;
  final MaiaInferenceScope _scope = MaiaInferenceScope();
  MoveClassificationJob? _job;
  bool _cancelled = false;

  void cancel() {
    _cancelled = true;
    _scope.invalidate();
    StockfishAnalyzer.instance.cancel(_scope);
    _job?.cancel();
  }

  Future<DrillReport?> analyze(
    DrillGame game, {
    void Function(int completed, int total)? onProgress,
  }) async {
    final start = game.startPly;
    final positions = List<String>.unmodifiable(game.positions.sublist(start));
    final uciMoves = List<String>.unmodifiable(game.uciMoves.sublist(start));
    final sanMoves = List<String>.unmodifiable(game.sanMoves.sublist(start));
    final analysisSession = Object();
    final evaluate =
        evaluator ??
        (String fen) => StockfishAnalyzer.instance.evaluate(
          fen,
          scope: _scope,
          background: true,
          gameAnalysisQuality: quality,
          analysisSession: analysisSession,
        );
    final scores = <StockfishReview>[];
    for (final fen in positions) {
      if (_cancelled) return null;
      scores.add(await evaluate(fen));
      onProgress?.call(scores.length, positions.length);
    }
    if (_cancelled) return null;
    var materialCache = <String, int>{};
    if (evaluator == null) {
      // Match Game Review: confirm provisional standout moves with a deeper
      // search before publishing the final classification.
      final provisional = MoveClassifier.startOffMainIsolate(
        scores: scores,
        positions: positions,
        uciMoves: uciMoves,
        requireReliableComparisons: false,
      );
      _job = provisional;
      final List<ClassifiedMove> provisionalMoves;
      try {
        provisionalMoves = await provisional.result;
        materialCache = provisional.materialCache;
      } finally {
        await provisional.terminated;
        _job = null;
      }
      if (_cancelled) return null;
      final confirmed = await StockfishAnalyzer.instance.confirmAnnotations(
        quality: quality,
        scores: scores,
        positions: positions,
        uciMoves: uciMoves,
        classifiedMoves: provisionalMoves,
        scope: _scope,
        isCurrent: () => !_cancelled,
      );
      scores
        ..clear()
        ..addAll(confirmed);
    }
    if (_cancelled) return null;
    final job = MoveClassifier.startOffMainIsolate(
      scores: scores,
      positions: positions,
      uciMoves: uciMoves,
      materialCache: materialCache,
    );
    _job = job;
    final List<ClassifiedMove> classifications;
    try {
      classifications = await job.result;
    } finally {
      await job.terminated;
      _job = null;
    }
    if (_cancelled) return null;
    return DrillReport(
      positions: positions,
      uciMoves: uciMoves,
      sanMoves: sanMoves,
      playerIsWhite: game.instance.playerIsWhite,
      scores: List.unmodifiable(scores),
      classifications: classifications,
    );
  }

  /// Scores every player move under each Maia rating. Uses the full game
  /// history, including the preset line, as Maia's move-history input.
  Future<DrillRatingEstimate?> estimateRating(
    DrillGame game, {
    List<int>? ratings,
    void Function(int completed, int total)? onProgress,
  }) async {
    final levels = ratings ?? drillRatingEstimateRatings;
    final plies = [
      for (var ply = game.startPly + 1; ply < game.positions.length; ply++)
        if ((game.positions[ply - 1].split(' ')[1] == 'w') ==
            game.instance.playerIsWhite)
          ply,
    ];
    if (plies.isEmpty) return null;
    final policy = maiaPolicyEvaluator ?? _predict;
    final probabilities = {for (final rating in levels) rating: <double>[]};
    final total = plies.length * levels.length;
    var completed = 0;
    for (final ply in plies) {
      final history = game.positions.sublist(0, ply);
      final before = chess.Chess.fromFEN(history.last);
      for (final rating in levels) {
        if (_cancelled) return null;
        final logits = await policy(history, rating);
        if (_cancelled) return null;
        completed++;
        if (logits != null && logits.length == 4352) {
          probabilities[rating]!.add(
            MaiaEncoding.reviewMove(
              before,
              game.uciMoves[ply - 1],
              logits,
            ).probability,
          );
        }
        onProgress?.call(completed, total);
      }
    }
    return estimateDrillRating(probabilities);
  }

  Future<List<double>?> _predict(List<String> positions, int elo) async {
    final tokens = MaiaEncoding.historicalTokens(
      positions,
      useMoveHistory: useMoveHistory,
    );
    // No replaceable scope: each request supersedes the previous one in a
    // scope, which would cancel this sequential batch against itself.
    final response = await MaiaInferenceQueue.predict({
      'tokens': tokens,
      'selfElo': elo,
      'opponentElo': elo,
    });
    if (response == null || response.any((value) => !value.isFinite)) {
      return null;
    }
    return response.toList(growable: false);
  }
}
