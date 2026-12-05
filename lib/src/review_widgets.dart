part of '../main.dart';

class ComputerAnalysisLine {
  ComputerAnalysisLine({
    required Iterable<String> positions,
    required Iterable<String> uciMoves,
  }) : positions = List.unmodifiable(positions),
       uciMoves = List.unmodifiable(uciMoves);

  final List<String> positions;
  final List<String> uciMoves;
}

enum MoveClassification {
  brilliant('!!', 'Brilliant', Color(0xff15aabf)),
  good('!', 'Good', Color(0xff12b886)),
  interesting('!?', 'Interesting', Color(0xff82c91e)),
  dubious('?!', 'Dubious', Color(0xfffab005)),
  mistake('?', 'Mistake', Color(0xfffd7e14)),
  blunder('??', 'Blunder', Color(0xfffa5252));

  const MoveClassification(this.symbol, this.label, this.color);

  final String symbol;
  final String label;
  final Color color;

  String localizedLabel(BuildContext context) => switch (this) {
    MoveClassification.brilliant => l10n(context).classificationBrilliant,
    MoveClassification.good => l10n(context).classificationGood,
    MoveClassification.interesting => l10n(context).classificationInteresting,
    MoveClassification.dubious => l10n(context).classificationDubious,
    MoveClassification.mistake => l10n(context).classificationMistake,
    MoveClassification.blunder => l10n(context).classificationBlunder,
  };
}

class ClassifiedMove {
  const ClassifiedMove({
    required this.ply,
    required this.classification,
    this.moverIsWhite,
    this.annotationReliable,
  });

  final int ply;
  final MoveClassification classification;
  final bool? moverIsWhite;

  /// Worker-computed reliability for a provisional Mute Exchange award.
  /// Null retains the legacy/reference confidence policy.
  final bool? annotationReliable;
  bool get whiteMoved => moverIsWhite ?? ply.isOdd;
}

class MoveClassificationCancelled implements Exception {
  const MoveClassificationCancelled();
}

class _MoveClassificationRequest {
  const _MoveClassificationRequest(
    this.reply,
    this.scores,
    this.positions,
    this.uciMoves,
    this.requireReliableComparisons,
    this.materialCache,
    this.exchangeModelJson,
  );

  final SendPort reply;
  final List<StockfishReview> scores;
  final List<String> positions;
  final List<String> uciMoves;
  final bool requireReliableComparisons;
  final Map<String, int> materialCache;
  final String? exchangeModelJson;
}

void _runMoveClassification(_MoveClassificationRequest request) {
  final materialCache = Map<String, int>.of(request.materialCache);
  final result = MoveClassifier.classify(
    scores: request.scores,
    positions: request.positions,
    uciMoves: request.uciMoves,
    requireReliableComparisons: request.requireReliableComparisons,
    materialCache: materialCache,
    exchangeModelJson: request.exchangeModelJson,
  );
  request.reply.send([0, result, materialCache]);
}

/// Owns an isolate so leaving Review can stop an unfinished capture search.
class MoveClassificationJob {
  MoveClassificationJob._(this._messages) {
    _subscription = _messages?.listen(_onMessage);
  }

  final ReceivePort? _messages;
  final Completer<List<ClassifiedMove>> _result = Completer();
  final Completer<void> _started = Completer();
  final Completer<void> _terminated = Completer();
  StreamSubscription<dynamic>? _subscription;
  Isolate? _isolate;
  bool _cancelled = false;
  Map<String, int> _materialCache = const {};

  Future<List<ClassifiedMove>> get result => _result.future;
  Future<void> get started => _started.future;
  Future<void> get terminated => _terminated.future;

  /// Per-run material values, available once [result] completes successfully.
  Map<String, int> get materialCache => _materialCache;

  static MoveClassificationJob completed(
    List<ClassifiedMove> result, {
    Map<String, int>? materialCache,
  }) {
    final job = MoveClassificationJob._(null);
    job._materialCache = Map.unmodifiable(materialCache ?? const {});
    job._result.complete(result);
    job._started.complete();
    job._terminated.complete();
    return job;
  }

  static MoveClassificationJob spawn({
    required List<StockfishReview> scores,
    required List<String> positions,
    required List<String> uciMoves,
    bool requireReliableComparisons = true,
    Map<String, int>? materialCache,
    String? exchangeModelJson,
  }) {
    final job = MoveClassificationJob._(ReceivePort());
    unawaited(
      job._spawn(
        scores,
        positions,
        uciMoves,
        requireReliableComparisons,
        Map.of(materialCache ?? const {}),
        exchangeModelJson,
      ),
    );
    return job;
  }

  Future<void> _spawn(
    List<StockfishReview> scores,
    List<String> positions,
    List<String> uciMoves,
    bool requireReliableComparisons,
    Map<String, int> materialCache,
    String? exchangeModelJson,
  ) async {
    try {
      final port = _messages!.sendPort;
      final isolate = await Isolate.spawn<_MoveClassificationRequest>(
        _runMoveClassification,
        _MoveClassificationRequest(
          port,
          scores,
          positions,
          uciMoves,
          requireReliableComparisons,
          materialCache,
          exchangeModelJson,
        ),
        onError: port,
        onExit: port,
      );
      _isolate = isolate;
      _started.complete();
      if (_cancelled || _terminated.isCompleted) {
        isolate.kill(priority: Isolate.immediate);
      }
    } catch (error, stackTrace) {
      _started.complete();
      if (!_result.isCompleted) _result.completeError(error, stackTrace);
      _finish();
    }
  }

  void _onMessage(dynamic message) {
    if (message == null) {
      if (!_result.isCompleted) {
        _result.completeError(StateError('Move classifier exited early.'));
      }
      _finish();
    } else if (message is List && message.length == 3 && message[0] == 0) {
      if (!_result.isCompleted) {
        _materialCache = Map<String, int>.unmodifiable(
          (message[2] as Map).cast<String, int>(),
        );
        _result.complete(
          List<ClassifiedMove>.unmodifiable(
            (message[1] as List).cast<ClassifiedMove>(),
          ),
        );
      }
    } else if (message is List && message.length == 2) {
      if (!_result.isCompleted) {
        _result.completeError(
          StateError('Move classifier failed: ${message[0]}'),
        );
      }
    }
  }

  void cancel() {
    if (_terminated.isCompleted) return;
    _cancelled = true;
    if (!_result.isCompleted) {
      _result.completeError(const MoveClassificationCancelled());
    }
    _isolate?.kill(priority: Isolate.immediate);
  }

  void _finish() {
    _isolate = null;
    _subscription?.cancel();
    _messages?.close();
    if (!_terminated.isCompleted) _terminated.complete();
  }
}

class OpenBrillyFinderAssets {
  static const path = 'assets/classifiers/mute-exchange-model.json';
  static const sha256 =
      '992a792a646b11e612486c4fe26796fc38ee47f395f2220b00d26db65ba1e27d';
  static Future<String>? _loaded;
  static String? _verified;
  static Future<String> load() async {
    if (_verified != null) return _verified!;
    try {
      return _verified = await (_loaded ??= _read());
    } finally {
      // Keep the immutable value, not a completed future tied to an old zone.
      _loaded = null;
    }
  }

  static Future<String> _read() async {
    final data = await rootBundle.load(path);
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    if (bytes.length != 480186 ||
        crypto.sha256.convert(bytes).toString() != sha256) {
      throw const FormatException('Open Brilly Finder checksum mismatch');
    }
    return utf8.decode(bytes);
  }
}

class MoveClassifier {
  // Adapted and translated to Dart from En Croissant v0.15.0's GPL-3.0
  // move-annotation and sacrifice-detection code:
  // https://github.com/franciscoBSalgueiro/en-croissant
  // Mobile Maia adds background-isolate execution and its own review data/UI
  // integration. The capture search must examine every legal root move, as in
  // En Croissant; a shared node cap changes the sacrifice classification.
  // See THIRD_PARTY_NOTICES.md.

  static MoveClassificationJob startOffMainIsolate({
    required List<StockfishReview> scores,
    required List<String> positions,
    required List<String> uciMoves,
    bool requireReliableComparisons = true,
    Map<String, int>? materialCache,
    String? exchangeModelJson,
  }) {
    // Threshold-only classification is cheap and common in injected tests or
    // engines without MultiPV. The sacrifice heuristic is the expensive part.
    if (exchangeModelJson == null &&
        !scores.any((score) => score.lines.length > 1)) {
      return MoveClassificationJob.completed(
        classify(
          scores: scores,
          positions: positions,
          uciMoves: uciMoves,
          requireReliableComparisons: requireReliableComparisons,
          materialCache: materialCache,
        ),
        materialCache: materialCache,
      );
    }
    return MoveClassificationJob.spawn(
      scores: scores,
      positions: positions,
      uciMoves: uciMoves,
      requireReliableComparisons: requireReliableComparisons,
      materialCache: materialCache,
      exchangeModelJson: exchangeModelJson,
    );
  }

  /// Production Review supplies the checksum-verified model. Omitting it keeps
  /// the existing En Croissant oracle available for differential tests and
  /// explicitly injected test evaluators; it is not a user-selectable fallback.
  static List<ClassifiedMove> classify({
    required List<StockfishReview> scores,
    required List<String> positions,
    required List<String> uciMoves,
    void Function(Map<String, Object?>)? trace,
    bool requireReliableComparisons = true,
    Map<String, int>? materialCache,
    String? exchangeModelJson,
  }) {
    if (exchangeModelJson == null) {
      return _legacy(
        scores: scores,
        positions: positions,
        uciMoves: uciMoves,
        trace: trace,
        requireReliableComparisons: requireReliableComparisons,
        materialCache: materialCache,
      );
    }
    final exchange = BrilliantExchange(
      BrilliantExchangeModel.fromJson(exchangeModelJson),
    );
    final prior = {
      for (final m in _legacy(
        scores: scores,
        positions: positions,
        uciMoves: uciMoves,
        requireReliableComparisons: false,
        materialCache: materialCache,
      ))
        m.ply: m,
    };
    final count = min(
      uciMoves.length,
      min(scores.length - 1, positions.length - 1),
    );
    final result = <ClassifiedMove>[];
    for (var ply = 1; ply <= count; ply++) {
      final white = positions[ply - 1].split(' ')[1] == 'w';
      var label = prior[ply]?.classification;
      // Rejected legacy Brilliants may retain the existing Interesting grade;
      // the old Brilliant predicate never awards !! in the new production path.
      if (label == MoveClassification.brilliant) {
        label = _normalized(scores[ply], white) > -200
            ? MoveClassification.interesting
            : null;
      }
      if (label == MoveClassification.good &&
          requireReliableComparisons &&
          !hasReliableAnnotation(
            scores: scores,
            positions: positions,
            uciMoves: uciMoves,
            ply: ply,
            classification: MoveClassification.good,
          )) {
        label = null;
      }
      var decision = ExchangeDecision.none;
      bool? reliable;
      final error =
          label == MoveClassification.blunder ||
          label == MoveClassification.mistake ||
          label == MoveClassification.dubious;
      if (!error) {
        decision = exchangeDecision(
          exchange,
          positions,
          uciMoves,
          ply,
          scores[ply - 1],
          scores[ply],
        );
        if (decision.brilliant) {
          reliable = _reliableExchange(
            exchange,
            scores,
            positions,
            uciMoves,
            ply,
          );
          if (!requireReliableComparisons || reliable) {
            label = MoveClassification.brilliant;
          }
        }
      }
      trace?.call({
        'ply': ply,
        'move': uciMoves[ply - 1],
        'classification': label?.name,
        'brilliantPolicy': 'mute-exchange',
        'brilliantCandidate': decision.candidate,
        'brilliantScore': decision.score,
        'comparisonReliable': reliable,
      });
      if (label != null) {
        result.add(
          ClassifiedMove(
            ply: ply,
            classification: label,
            moverIsWhite: white,
            annotationReliable: label == MoveClassification.brilliant
                ? reliable
                : null,
          ),
        );
      }
    }
    return List.unmodifiable(result);
  }

  /// Adapt actual root lines. Missing/illegal/incomplete evidence never becomes
  /// a zero evaluation, an invented alternative or an old-style Brilliant.
  @visibleForTesting
  static ExchangeDecision exchangeDecision(
    BrilliantExchange exchange,
    List<String> positions,
    List<String> moves,
    int ply,
    StockfishReview before,
    StockfishReview after,
  ) {
    if (ply < 1 ||
        ply >= positions.length ||
        ply > moves.length ||
        before.lines.isEmpty ||
        after.lines.isEmpty ||
        (before.evidence != null && !before.evidence!.complete) ||
        (after.evidence != null && !after.evidence!.complete)) {
      return ExchangeDecision.none;
    }
    final pos = dc.Chess.fromSetup(dc.Setup.parseFen(positions[ply - 1]));
    final next = dc.Chess.fromSetup(dc.Setup.parseFen(positions[ply]));
    final move = dc.Move.parse(moves[ply - 1]);
    if (move == null ||
        !pos.isLegal(move) ||
        pos.playUnchecked(move).board.fen != next.board.fen ||
        pos.turn == next.turn) {
      return ExchangeDecision.none;
    }
    final legal = pos.legalMoves;
    var legalCount = 0;
    for (final e in legal.entries) {
      for (final to in e.value.squares) {
        legalCount +=
            pos.board.roleAt(e.key) == dc.Role.pawn &&
                (to.rank == 0 || to.rank == 7)
            ? 4
            : 1;
      }
    }
    if (before.lines.length < min(2, legalCount)) return ExchangeDecision.none;
    final lines = before.lines.take(2).toList();
    bool scalarMatches(StockfishReview r) =>
        r.evaluation == r.lines.first.evaluation &&
        r.mate == r.lines.first.mate &&
        r.bestMove == r.lines.first.moves.firstOrNull;
    if (!scalarMatches(before) || !scalarMatches(after)) {
      return ExchangeDecision.none;
    }
    bool valid(StockfishLine l, dc.Position p) {
      if (l.moves.isEmpty) return false;
      final m = dc.Move.parse(l.moves.first);
      return m != null && p.isLegal(m);
    }

    if (lines.any((l) => !valid(l, pos)) ||
        !valid(after.lines.first, next) ||
        lines.map((l) => l.moves.first).toSet().length != lines.length) {
      return ExchangeDecision.none;
    }
    final white = pos.turn == dc.Side.white;
    int cp(StockfishLine l) => BrilliantExchange.lineCp(
      cp: l.evaluation,
      mate: l.mate,
      moverIsWhite: white,
    );
    // Even on the first reply of a FEN-start game, the actual root is valid
    // history for the reference feature extractor. Never invent an earlier FEN.
    return exchange.evaluate(
      ply > 1 ? positions[ply - 2] : null,
      positions[ply - 1],
      moves[ply - 1],
      ExchangeEvidence(
        [for (final l in lines) ExchangeLine(l.moves.first, cp(l))],
        cp(after.lines.first),
        after.lines.first.moves.first,
      ),
    );
  }

  static bool _reliableExchange(
    BrilliantExchange exchange,
    List<StockfishReview> scores,
    List<String> positions,
    List<String> moves,
    int ply,
  ) {
    final before = scores[ply - 1], after = scores[ply];
    final quality = before.evidence?.quality;
    if (quality == null) {
      return true; // Raw differential fixtures, same as the existing oracle.
    }
    bool complete(StockfishReview r) =>
        _complete(r) && r.evidence!.quality == quality;
    if (!complete(before) || !complete(after)) return false;
    final confirmation = before.annotationConfirmation;
    if (confirmation != null) {
      if (!complete(confirmation.before) ||
          !complete(confirmation.after) ||
          confirmation.before.evidence!.depth < before.evidence!.depth ||
          confirmation.after.evidence!.depth < after.evidence!.depth) {
        return false;
      }
      return exchangeDecision(
        exchange,
        positions,
        moves,
        ply,
        confirmation.before,
        confirmation.after,
      ).brilliant;
    }
    final previousBefore = _previousIteration(before),
        previousAfter = _previousIteration(after);
    return previousBefore != null &&
        previousAfter != null &&
        exchangeDecision(
          exchange,
          positions,
          moves,
          ply,
          previousBefore,
          previousAfter,
        ).brilliant;
  }

  static List<ClassifiedMove> _legacy({
    required List<StockfishReview> scores,
    required List<String> positions,
    required List<String> uciMoves,
    void Function(Map<String, Object?>)? trace,
    // Only the unpublished provisional pass disables annotation verification.
    bool requireReliableComparisons = true,
    Map<String, int>? materialCache,
  }) {
    final count = min(
      uciMoves.length,
      min(max(0, scores.length - 1), max(0, positions.length - 1)),
    );
    final result = <ClassifiedMove>[];
    final materialEvaluator = _NaiveMaterialEvaluator(cache: materialCache);
    for (var ply = 1; ply <= count; ply++) {
      final whiteMoved = positions[ply - 1].split(' ')[1] == 'w';
      final previous = _normalized(scores[ply - 1], whiteMoved);
      final next = _normalized(scores[ply], whiteMoved);
      final loss = _winChance(previous) - _winChance(next);
      MoveClassification? classification;
      int? materialBefore;
      int? materialAfter;
      if (loss > 20) {
        classification = MoveClassification.blunder;
      } else if (loss > 10) {
        classification = MoveClassification.mistake;
      } else if (loss > 5) {
        classification = MoveClassification.dubious;
      } else {
        final previousReview = scores[ply - 1];
        final lines = previousReview.lines;
        if (lines.length > 1 &&
            lines[0].moves.isNotEmpty &&
            lines[1].moves.isNotEmpty) {
          final best = _normalizedLine(lines[0], whiteMoved);
          final second = _normalizedLine(lines[1], whiteMoved);
          materialBefore = materialEvaluator.evaluate(positions[ply - 1]);
          materialAfter = -materialEvaluator.evaluate(positions[ply]);
          final isSacrifice =
              !dc.Chess.fromSetup(dc.Setup.parseFen(positions[ply]))
                  .isGameOver &&
              materialBefore > materialAfter + 100;
          if (_winChance(best) - _winChance(second) > 10 &&
              uciMoves[ply - 1] == lines[0].moves.first) {
            if (isSacrifice) {
              classification = MoveClassification.brilliant;
            } else {
              final beforePrevious = ply > 1
                  ? _normalized(scores[ply - 2], whiteMoved)
                  : 0;
              if (_winChance(best) - _winChance(beforePrevious) > 5) {
                classification = MoveClassification.good;
              }
            }
          } else if (isSacrifice && next > -200) {
            classification = MoveClassification.interesting;
          }
        }
      }
      final standout =
          classification == MoveClassification.brilliant ||
          classification == MoveClassification.good;
      final annotationReliable =
          !standout ||
          hasReliableAnnotation(
            scores: scores,
            positions: positions,
            uciMoves: uciMoves,
            ply: ply,
            classification: classification!,
          );
      if (requireReliableComparisons && !annotationReliable) {
        classification = null;
      }
      trace?.call({
        'ply': ply,
        'move': uciMoves[ply - 1],
        'beforeFen': positions[ply - 1],
        'afterFen': positions[ply],
        'previousCp': previous,
        'nextCp': next,
        'loss': loss,
        'materialBefore': materialBefore,
        'materialAfter': materialAfter,
        'classification': classification?.name,
        'comparisonReliable': annotationReliable,
      });
      if (classification != null) {
        result.add(
          ClassifiedMove(
            ply: ply,
            classification: classification,
            moverIsWhite: whiteMoved,
          ),
        );
      }
    }
    return List.unmodifiable(result);
  }

  /// A quality setting or a stable best-move gap alone does not establish
  /// an annotation: loss and, for Good, the preceding score also participate.
  /// Raw reference inputs without engine evidence retain upstream semantics.
  static bool hasReliableAnnotation({
    required List<StockfishReview> scores,
    required List<String> positions,
    required List<String> uciMoves,
    required int ply,
    required MoveClassification classification,
  }) {
    if (classification != MoveClassification.brilliant &&
        classification != MoveClassification.good) {
      return true;
    }
    final before = scores[ply - 1];
    if (before.evidence?.quality == null) return true;
    final whiteMoved = positions[ply - 1].split(' ')[1] == 'w';
    final needsPrevious = classification == MoveClassification.good && ply > 1;
    final terminalAfter =
        scores[ply].evidence == null &&
        dc.Chess.fromSetup(dc.Setup.parseFen(positions[ply])).isGameOver;
    final quality = before.evidence!.quality;
    bool matchingQuality(StockfishReview review) =>
        review.evidence?.quality == quality;
    if ((!terminalAfter && !matchingQuality(scores[ply])) ||
        (needsPrevious && !matchingQuality(scores[ply - 2]))) {
      return false;
    }
    bool terminalMatches(StockfishReview review) =>
        terminalAfter &&
        review.evidence == null &&
        review.evaluation == scores[ply].evaluation &&
        review.mate == scores[ply].mate;
    bool sufficient(StockfishReview checked, StockfishReview original) =>
        _complete(checked) &&
        matchingQuality(checked) &&
        checked.evidence!.depth >= (original.evidence?.depth ?? 0);
    bool agrees(
      StockfishReview candidateBefore,
      StockfishReview candidateAfter,
      StockfishReview? candidatePrevious,
    ) {
      if (!_complete(candidateBefore) ||
          !matchingQuality(candidateBefore) ||
          (!terminalMatches(candidateAfter) &&
              (!_complete(candidateAfter) ||
                  !matchingQuality(candidateAfter))) ||
          (needsPrevious &&
              (candidatePrevious == null ||
                  !_complete(candidatePrevious) ||
                  !matchingQuality(candidatePrevious)))) {
        return false;
      }
      return _standoutPredicate(
            before: candidateBefore,
            after: candidateAfter,
            beforePrevious: candidatePrevious,
            whiteMoved: whiteMoved,
            move: uciMoves[ply - 1],
            isSacrifice: classification == MoveClassification.brilliant,
          ) ==
          classification;
    }

    final confirmation = before.annotationConfirmation;
    // An explicit counterexample overrides apparent iterative stability.
    if (confirmation != null) {
      if (!sufficient(confirmation.before, before) ||
          (!terminalMatches(confirmation.after) &&
              !sufficient(confirmation.after, scores[ply])) ||
          (needsPrevious &&
              (confirmation.beforePrevious == null ||
                  !sufficient(
                    confirmation.beforePrevious!,
                    scores[ply - 2],
                  )))) {
        return false;
      }
      return agrees(
        confirmation.before,
        confirmation.after,
        confirmation.beforePrevious,
      );
    }
    final previousBefore = _previousIteration(before);
    final previousAfter = terminalAfter
        ? scores[ply]
        : _previousIteration(scores[ply]);
    final previousPrevious = needsPrevious
        ? _previousIteration(scores[ply - 2])
        : null;
    return _complete(before) &&
        (terminalAfter || _complete(scores[ply])) &&
        (!needsPrevious || _complete(scores[ply - 2])) &&
        previousBefore != null &&
        previousAfter != null &&
        agrees(previousBefore, previousAfter, previousPrevious);
  }

  static bool _complete(StockfishReview review) =>
      review.evidence?.complete == true &&
      review.lines.isNotEmpty &&
      review.lines[0].moves.isNotEmpty;

  static StockfishReview? _previousIteration(StockfishReview review) {
    final lines = review.evidence?.previousLines;
    if (lines == null || lines.isEmpty || lines[0].moves.isEmpty) return null;
    return StockfishReview(
      lines[0].evaluation,
      lines[0].moves.first,
      mate: lines[0].mate,
      lines: lines,
      evidence: StockfishSearchEvidence(
        depth: 0,
        nodes: null,
        timeMs: null,
        complete: true,
        reset: false,
        quality: review.evidence?.quality,
      ),
    );
  }

  // Pure upstream standout predicate; sacrifice is deterministic for a fixed
  // move/position and was already calculated once by the owned worker.
  static MoveClassification? _standoutPredicate({
    required StockfishReview before,
    required StockfishReview after,
    StockfishReview? beforePrevious,
    required bool whiteMoved,
    required String move,
    required bool isSacrifice,
  }) {
    final loss =
        _winChance(_normalized(before, whiteMoved)) -
        _winChance(_normalized(after, whiteMoved));
    final lines = before.lines;
    if (loss > 5 ||
        lines.length < 2 ||
        lines[0].moves.isEmpty ||
        lines[1].moves.isEmpty ||
        lines[0].moves.first != move ||
        _winChance(_normalizedLine(lines[0], whiteMoved)) -
                _winChance(_normalizedLine(lines[1], whiteMoved)) <=
            10) {
      return null;
    }
    if (isSacrifice) return MoveClassification.brilliant;
    final prior = beforePrevious == null
        ? 0
        : _normalized(beforePrevious, whiteMoved);
    return _winChance(_normalizedLine(lines[0], whiteMoved)) -
                _winChance(prior) >
            5
        ? MoveClassification.good
        : null;
  }

  /// Six search units per run: Brilliant needs before/after, Good also needs
  /// the predecessor except on the first ply. Skip a costly window when a
  /// later cheaper candidate can still fit; never change baseline scores.
  static List<int> confirmationPlies({
    required List<StockfishReview> scores,
    required List<String> positions,
    required List<String> uciMoves,
    required List<ClassifiedMove> classifiedMoves,
  }) {
    final candidates = <int>[];
    var remaining = 6;
    for (final classified in classifiedMoves) {
      final label = classified.classification;
      final ply = classified.ply;
      if (label != MoveClassification.brilliant &&
          label != MoveClassification.good) {
        continue;
      }
      if (ply < 1 ||
          ply >= scores.length ||
          ply >= positions.length ||
          ply > uciMoves.length ||
          scores[ply - 1].evidence?.quality == null ||
          (classified.annotationReliable ??
              hasReliableAnnotation(
                scores: scores,
                positions: positions,
                uciMoves: uciMoves,
                ply: ply,
                classification: label,
              ))) {
        continue;
      }
      final cost = label == MoveClassification.good && ply > 1 ? 3 : 2;
      if (cost > remaining) continue;
      candidates.add(ply);
      remaining -= cost;
    }
    return candidates;
  }

  static int _normalized(StockfishReview review, bool whiteMoved) {
    final value = review.mate == null
        ? review.evaluation.clamp(-1000, 1000)
        : 1000 * review.mate!.sign;
    return whiteMoved ? value : -value;
  }

  static int _normalizedLine(StockfishLine line, bool whiteMoved) {
    final value = line.mate == null
        ? line.evaluation.clamp(-1000, 1000)
        : 1000 * line.mate!.sign;
    return whiteMoved ? value : -value;
  }

  static double _winChance(int centipawns) =>
      50 + 50 * (2 / (1 + exp(-0.00368208 * centipawns)) - 1);

  /// Used by the optional differential harness; never logs private game data.
  static int materialEvaluation(String fen) =>
      _NaiveMaterialEvaluator().evaluate(fen);

  static int _materialForTurn(dc.Position position) {
    var white = 0;
    var black = 0;
    for (final (_, piece) in position.board.pieces) {
      final value = _pieceValue(piece.role);
      if (piece.color == dc.Side.white) {
        white += value;
      } else {
        black += value;
      }
    }
    final score = white - black;
    return position.turn == dc.Side.white ? score : -score;
  }

  static int _pieceValue(dc.Role piece) => switch (piece) {
    dc.Role.pawn => 90,
    dc.Role.knight || dc.Role.bishop => 300,
    dc.Role.rook => 500,
    dc.Role.queen => 1000,
    _ => 0,
  };
}

class _NaiveMaterialEvaluator {
  _NaiveMaterialEvaluator({Map<String, int>? cache}) : _cache = cache ?? {};

  final Map<String, int> _cache;

  int evaluate(String fen) => _cache.putIfAbsent(fen, () {
    dc.Position position = dc.Chess.fromSetup(dc.Setup.parseFen(fen));
    final moves = standardLegalMoves(position);
    if (moves.isEmpty) return position.isCheckmate ? -10000 : 0;
    var best = -10000;
    for (final move in moves) {
      best = max(
        best,
        -_captureSearch(position.playUnchecked(move), -10000, 10000),
      );
    }
    return best;
  });

  int _captureSearch(dc.Position position, int alpha, int beta) {
    var lower = alpha;
    // En Croissant treats mate as -10000 even inside a capture sequence.
    // Check only when in check, avoiding a second legal-move generation at
    // the overwhelmingly common non-check nodes.
    final standPat = position.isCheck && position.isCheckmate
        ? -10000
        : MoveClassifier._materialForTurn(position);
    if (standPat >= beta) return beta;
    lower = max(lower, standPat);
    final captures =
        standardLegalMoves(position)
            .where((move) => capturedRole(position, move) != null)
            .toList(growable: false)
          ..sort(
            (a, b) => MoveClassifier._pieceValue(
              capturedRole(position, b)!,
            ).compareTo(MoveClassifier._pieceValue(capturedRole(position, a)!)),
          );
    for (final capture in captures) {
      final value = -_captureSearch(
        position.playUnchecked(capture),
        -beta,
        -lower,
      );
      if (value >= beta) return beta;
      lower = max(lower, value);
    }
    return lower;
  }
}

class MoveClassificationSummary extends StatelessWidget {
  const MoveClassificationSummary({
    required this.moves,
    required this.selectedPly,
    required this.onSelected,
    super.key,
  });

  final List<ClassifiedMove> moves;
  final int selectedPly;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    Widget countButton(
      List<ClassifiedMove> matches,
      String side,
      MoveClassification classification,
    ) {
      final selected = matches.any((move) => move.ply == selectedPly);
      final next =
          matches.where((move) => move.ply > selectedPly).firstOrNull ??
          matches.firstOrNull;
      final label = l10n(context).classificationCount(
        matches.length,
        side,
        classification.localizedLabel(context),
      );
      return SizedBox(
        width: 48,
        height: 48,
        child: Semantics(
          button: matches.isNotEmpty,
          selected: selected,
          label: label,
          hint: matches.isEmpty ? null : l10n(context).goToNext,
          child: Tooltip(
            message: matches.isEmpty ? label : l10n(context).tapForNext(label),
            child: InkWell(
              borderRadius: BorderRadius.circular(4),
              onTap: next == null ? null : () => onSelected(next.ply),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: selected
                      ? classification.color.withValues(alpha: 0.18)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Center(
                  child: Text(displayNumber(context, matches.length)),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Card(
      key: const ValueKey('move-classification-summary'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          children: [
            Row(
              children: [
                SizedBox(
                  width: 48,
                  child: Text(
                    l10n(context).whiteShort,
                    textAlign: TextAlign.center,
                  ),
                ),
                Expanded(child: SizedBox.shrink()),
                SizedBox(
                  width: 48,
                  child: Text(
                    l10n(context).blackShort,
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
            for (final classification in MoveClassification.values)
              Builder(
                builder: (context) {
                  final white = moves
                      .where(
                        (move) =>
                            move.whiteMoved &&
                            move.classification == classification,
                      )
                      .toList(growable: false);
                  final black = moves
                      .where(
                        (move) =>
                            !move.whiteMoved &&
                            move.classification == classification,
                      )
                      .toList(growable: false);
                  return DefaultTextStyle.merge(
                    style: TextStyle(
                      color: chessTextColor(context, classification.color),
                    ),
                    child: Row(
                      children: [
                        countButton(white, l10n(context).white, classification),
                        SizedBox(
                          width: 42,
                          child: Text(
                            classification.symbol,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            classification.localizedLabel(context),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        countButton(black, l10n(context).black, classification),
                      ],
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class GamePhases {
  const GamePhases({this.middlegamePly, this.endgamePly});

  final int? middlegamePly;
  final int? endgamePly;
}

class GamePhaseDetector {
  static GamePhases detect(List<String> positions) {
    int? middlegame;
    int? endgame;
    for (var ply = 0; ply < positions.length; ply++) {
      final board = _pieces(positions[ply]);
      final majorMinorCount = board
          .where((piece) => 'qrbn'.contains(piece.piece.toLowerCase()))
          .length;
      if (middlegame == null &&
          (majorMinorCount <= 10 ||
              _backrankSparse(board) ||
              _mixedness(board) > 150)) {
        middlegame = ply;
      }
      if (middlegame != null && endgame == null && majorMinorCount <= 6) {
        endgame = ply;
      }
    }
    return GamePhases(middlegamePly: middlegame, endgamePly: endgame);
  }

  static List<({String piece, int file, int rank})> _pieces(String fen) {
    final result = <({String piece, int file, int rank})>[];
    final ranks = fen.split(' ').first.split('/');
    for (var row = 0; row < ranks.length; row++) {
      var file = 0;
      for (final rune in ranks[row].runes) {
        final value = String.fromCharCode(rune);
        final empty = int.tryParse(value);
        if (empty != null) {
          file += empty;
        } else {
          result.add((piece: value, file: file, rank: 7 - row));
          file++;
        }
      }
    }
    return result;
  }

  static bool _backrankSparse(
    List<({String piece, int file, int rank})> board,
  ) {
    final white = board
        .where(
          (piece) =>
              piece.rank == 0 && piece.piece == piece.piece.toUpperCase(),
        )
        .length;
    final black = board
        .where(
          (piece) =>
              piece.rank == 7 && piece.piece == piece.piece.toLowerCase(),
        )
        .length;
    return white < 4 || black < 4;
  }

  static int _mixedness(List<({String piece, int file, int rank})> board) {
    var total = 0;
    for (var y = 0; y <= 6; y++) {
      for (var x = 0; x <= 6; x++) {
        final region = board.where(
          (piece) =>
              piece.file >= x &&
              piece.file <= x + 1 &&
              piece.rank >= y &&
              piece.rank <= y + 1,
        );
        final white = region
            .where((piece) => piece.piece == piece.piece.toUpperCase())
            .length;
        final black = region.length - white;
        total += _regionScore(y + 1, white, black);
      }
    }
    return total;
  }

  static int _regionScore(int y, int white, int black) {
    if (white == 0 && black == 0) return 0;
    if (white == 1 && black == 0) return 1 + (8 - y);
    if (white == 2 && black == 0) return y > 2 ? 2 + (y - 2) : 0;
    if (white == 3 && black == 0) return y > 1 ? 3 + (y - 1) : 0;
    if (white == 4 && black == 0) return y > 1 ? 3 + (y - 1) : 0;
    if (white == 0 && black == 1) return 1 + y;
    if (white == 1 && black == 1) return 5 + (4 - y).abs();
    if (white == 2 && black == 1) return 4 + (y - 1);
    if (white == 3 && black == 1) return 5 + (y - 1);
    if (white == 0 && black == 2) return y < 6 ? 2 + (6 - y) : 0;
    if (white == 1 && black == 2) return 4 + (7 - y);
    if (white == 2 && black == 2) return 7;
    if (white == 0 && black == 3) return y < 7 ? 3 + (7 - y) : 0;
    if (white == 1 && black == 3) return 5 + (7 - y);
    if (white == 0 && black == 4) return y < 7 ? 3 + (7 - y) : 0;
    return 0;
  }
}

class ReviewAgreementArrow {
  const ReviewAgreementArrow({
    required this.uci,
    required this.tailColors,
    required this.headColors,
  });

  final String uci;
  final List<Color> tailColors;
  final List<Color> headColors;

  @override
  bool operator ==(Object other) =>
      other is ReviewAgreementArrow &&
      other.uci == uci &&
      listEquals(other.tailColors, tailColors) &&
      listEquals(other.headColors, headColors);

  @override
  int get hashCode =>
      Object.hash(uci, Object.hashAll(tailColors), Object.hashAll(headColors));
}

class ReviewBoardOverlayPainter extends CustomPainter {
  const ReviewBoardOverlayPainter({
    required this.orientation,
    this.agreementArrows = const [],
    this.annotationSquare,
    this.classification,
  });

  final dc.Side orientation;
  final List<ReviewAgreementArrow> agreementArrows;
  final String? annotationSquare;
  final MoveClassification? classification;

  Offset _squareCenter(String square, double squareSize) {
    final file = square.codeUnitAt(0) - 'a'.codeUnitAt(0);
    final rank = int.parse(square[1]) - 1;
    final x = orientation == dc.Side.white ? file : 7 - file;
    final y = orientation == dc.Side.white ? 7 - rank : rank;
    return Offset((x + 0.5) * squareSize, (y + 0.5) * squareSize);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final squareSize = size.width / 8;
    for (final agreement in agreementArrows) {
      if (agreement.uci.length < 4 ||
          agreement.tailColors.isEmpty ||
          agreement.headColors.isEmpty) {
        continue;
      }
      final from = _squareCenter(agreement.uci.substring(0, 2), squareSize);
      final to = _squareCenter(agreement.uci.substring(2, 4), squareSize);
      final angle = atan2(to.dy - from.dy, to.dx - from.dx);
      final start = from + Offset(cos(angle), sin(angle)) * (squareSize / 3);
      final arrowSize = squareSize * 0.48;
      final shaftWidth = squareSize / 4;
      const arrowAngle = pi / 5;
      final arrowHeight = arrowSize * sin((pi - arrowAngle * 2) / 2);
      final headOffset = Offset(cos(angle), sin(angle)) * arrowHeight;
      final shaftEnd = to - headOffset;
      if (agreement.tailColors.length == 1) {
        canvas.drawLine(
          start,
          shaftEnd,
          Paint()
            ..color = agreement.tailColors.single
            ..strokeWidth = shaftWidth
            ..strokeCap = StrokeCap.butt,
        );
      } else {
        final perpendicular = Offset(-sin(angle), cos(angle));
        for (var index = 0; index < 2; index++) {
          final offset =
              perpendicular * (index == 0 ? -shaftWidth / 4 : shaftWidth / 4);
          canvas.drawLine(
            start + offset,
            shaftEnd + offset,
            Paint()
              ..color = agreement.tailColors[index]
              ..strokeWidth = shaftWidth / 2 + 0.5
              ..strokeCap = StrokeCap.butt,
          );
        }
      }
      final left = Offset(
        to.dx - arrowSize * cos(angle - arrowAngle),
        to.dy - arrowSize * sin(angle - arrowAngle),
      );
      final right = Offset(
        to.dx - arrowSize * cos(angle + arrowAngle),
        to.dy - arrowSize * sin(angle + arrowAngle),
      );
      if (agreement.headColors.length == 1) {
        final head = Path()
          ..moveTo(left.dx, left.dy)
          ..lineTo(to.dx, to.dy)
          ..lineTo(right.dx, right.dy)
          ..close();
        canvas.drawPath(head, Paint()..color = agreement.headColors.single);
      } else {
        final baseMiddle = (left + right) / 2;
        final firstHalf = Path()
          ..moveTo(left.dx, left.dy)
          ..lineTo(to.dx, to.dy)
          ..lineTo(baseMiddle.dx, baseMiddle.dy)
          ..close();
        final secondHalf = Path()
          ..moveTo(baseMiddle.dx, baseMiddle.dy)
          ..lineTo(to.dx, to.dy)
          ..lineTo(right.dx, right.dy)
          ..close();
        canvas.drawPath(firstHalf, Paint()..color = agreement.headColors.first);
        canvas.drawPath(secondHalf, Paint()..color = agreement.headColors[1]);
      }
    }

    final square = annotationSquare;
    final moveClass = classification;
    if (square == null || moveClass == null) return;
    final center = _squareCenter(square, squareSize);
    canvas.drawRect(
      Rect.fromCenter(center: center, width: squareSize, height: squareSize),
      Paint()..color = moveClass.color.withValues(alpha: 0.22),
    );
    final badgeCenter = center + Offset(squareSize * 0.34, -squareSize * 0.34);
    canvas.drawCircle(
      badgeCenter + const Offset(0, 1),
      squareSize * 0.24,
      Paint()..color = Colors.black38,
    );
    canvas.drawCircle(
      badgeCenter,
      squareSize * 0.23,
      Paint()..color = moveClass.color,
    );
    final text = TextPainter(
      text: TextSpan(
        text: moveClass.symbol,
        style: TextStyle(
          color: Colors.white,
          fontSize: squareSize * (moveClass.symbol.length > 1 ? 0.25 : 0.32),
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, badgeCenter - Offset(text.width / 2, text.height / 2));
  }

  @override
  bool shouldRepaint(covariant ReviewBoardOverlayPainter oldDelegate) =>
      oldDelegate.orientation != orientation ||
      !listEquals(oldDelegate.agreementArrows, agreementArrows) ||
      oldDelegate.annotationSquare != annotationSquare ||
      oldDelegate.classification != classification;
}

class GameAccuracy {
  const GameAccuracy({required this.white, required this.black});

  final double? white;
  final double? black;

  static GameAccuracy fromScores(
    List<StockfishReview> scores, {
    bool startsWithWhite = true,
  }) {
    if (scores.length < 2) {
      return const GameAccuracy(white: null, black: null);
    }
    final winPercents = scores.map((score) => score.whiteWinPercent).toList();
    final windowSize = (scores.length ~/ 10).clamp(2, 8);
    final windows = <List<double>>[
      ...List.generate(
        min(windowSize, winPercents.length) - 2,
        (_) => winPercents.take(windowSize).toList(),
      ),
      for (var start = 0; start + windowSize <= winPercents.length; start++)
        winPercents.sublist(start, start + windowSize),
    ];
    final whiteMoves = <(double, double)>[];
    final blackMoves = <(double, double)>[];
    for (var ply = 0; ply + 1 < scores.length; ply++) {
      final whiteMoved = ply.isEven == startsWithWhite;
      final beforeWhite = winPercents[ply];
      final afterWhite = winPercents[ply + 1];
      final before = whiteMoved ? beforeWhite : 100 - beforeWhite;
      final after = whiteMoved ? afterWhite : 100 - afterWhite;
      final accuracy = moveAccuracy(before, after);
      final weight = _standardDeviation(windows[ply]).clamp(0.5, 12.0);
      (whiteMoved ? whiteMoves : blackMoves).add((accuracy, weight));
    }
    return GameAccuracy(
      white: _gameMean(whiteMoves),
      black: _gameMean(blackMoves),
    );
  }

  static double moveAccuracy(double before, double after) {
    if (after >= before) return 100;
    final loss = before - after;
    return (103.1668100711649 * exp(-0.04354415386753951 * loss) -
            3.166924740191411 +
            1)
        .clamp(0, 100)
        .toDouble();
  }

  static double _standardDeviation(List<double> values) {
    final mean = values.reduce((total, value) => total + value) / values.length;
    final variance =
        values
            .map((value) => pow(value - mean, 2))
            .reduce((total, value) => total + value) /
        values.length;
    return sqrt(variance);
  }

  static double? _gameMean(List<(double, double)> moves) {
    if (moves.isEmpty) return null;
    final totalWeight = moves.fold<double>(0, (total, move) => total + move.$2);
    final weighted =
        moves.fold<double>(0, (total, move) => total + move.$1 * move.$2) /
        totalWeight;
    final harmonic = moves.any((move) => move.$1 == 0)
        ? 0.0
        : moves.length /
              moves.fold<double>(0, (total, move) => total + 1 / move.$1);
    return (weighted + harmonic) / 2;
  }
}

class AccuracySummary extends StatelessWidget {
  const AccuracySummary({
    required this.scores,
    this.startsWithWhite = true,
    super.key,
  });

  final bool startsWithWhite;

  final List<StockfishReview> scores;

  @override
  Widget build(BuildContext context) {
    final accuracy = GameAccuracy.fromScores(
      scores,
      startsWithWhite: startsWithWhite,
    );
    String label(double? value) => value == null
        ? l10n(context).notEnoughMoves
        : '${displayNumber(context, value.clamp(0, 100), decimalDigits: 1)}%';
    Widget playerAccuracy(String side, double? value) => Expanded(
      child: Column(
        children: [
          Text(side, style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: 2),
          Text(
            label(value),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
    return Semantics(
      label: l10n(context).accuracy,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              const Icon(Icons.gps_fixed),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n(context).accuracy,
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        playerAccuracy(l10n(context).white, accuracy.white),
                        const SizedBox(width: 12),
                        playerAccuracy(l10n(context).black, accuracy.black),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AnalysisGraph extends StatelessWidget {
  const AnalysisGraph({
    required this.scores,
    required this.positions,
    required this.classifications,
    required this.selectedPly,
    required this.onSelected,
    super.key,
  });

  final List<StockfishReview> scores;
  final List<String> positions;
  final List<ClassifiedMove> classifications;
  final int selectedPly;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final selected = scores[selectedPly.clamp(0, scores.length - 1)];
    final scoreLabel = selected.mate == null
        ? '${selected.evaluation >= 0 ? '+' : ''}${displayNumber(context, selected.evaluation / 100, decimalDigits: 1)}'
        : '#${selected.mate}';
    final boundedPly = selectedPly.clamp(0, scores.length - 1);
    return Semantics(
      label: l10n(context).analysisGraph,
      value: l10n(context)
          .graphPosition(boundedPly, scores.length - 1, scoreLabel),
      increasedValue: boundedPly < scores.length - 1
          ? l10n(context).positionNumber(boundedPly + 1)
          : null,
      decreasedValue: boundedPly > 0
          ? l10n(context).positionNumber(boundedPly - 1)
          : null,
      onIncrease: boundedPly < scores.length - 1
          ? () => onSelected(boundedPly + 1)
          : null,
      onDecrease: boundedPly > 0 ? () => onSelected(boundedPly - 1) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              l10n(context)
                  .graphPosition(boundedPly, scores.length - 1, scoreLabel),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelMedium,
            ),
          ),
          SizedBox(
            height: 130,
            width: double.infinity,
            child: LayoutBuilder(
              builder: (context, constraints) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (details) {
                  if (scores.length < 2) return;
                  final fraction =
                      (details.localPosition.dx / constraints.maxWidth).clamp(
                        0.0,
                        1.0,
                      );
                  onSelected((fraction * (scores.length - 1)).round());
                },
                child: CustomPaint(
                  painter: AnalysisGraphPainter(
                    openingLabel: l10n(context).phaseOpening,
                    middlegameLabel: l10n(context).phaseMiddlegame,
                    endgameLabel: l10n(context).phaseEndgame,
                    scores: scores,
                    positions: positions,
                    classifications: classifications,
                    selectedPly: selectedPly,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AnalysisGraphPainter extends CustomPainter {
  AnalysisGraphPainter({
    required this.scores,
    this.positions = const [],
    this.classifications = const [],
    required this.selectedPly,
    this.openingLabel = 'Opening',
    this.middlegameLabel = 'Middlegame',
    this.endgameLabel = 'Endgame',
  });

  final String openingLabel;
  final String middlegameLabel;
  final String endgameLabel;
  final List<StockfishReview> scores;
  final List<String> positions;
  final List<ClassifiedMove> classifications;
  final int selectedPly;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(8),
    );
    canvas.save();
    canvas.clipRRect(bounds);
    final background = Paint()..color = const Color(0xff262421);
    canvas.drawRRect(bounds, background);
    if (scores.isEmpty) {
      canvas.restore();
      return;
    }
    final path = Path();
    final points = <Offset>[];
    for (var i = 0; i < scores.length; i++) {
      final normalized = scores[i].whiteWinningChances;
      final x = scores.length == 1 ? 0.0 : i * size.width / (scores.length - 1);
      final y = size.height / 2 - normalized * (size.height / 2 - 8);
      points.add(Offset(x, y));
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    final whiteArea = Path()
      ..moveTo(0, size.height)
      ..lineTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      whiteArea.lineTo(point.dx, point.dy);
    }
    whiteArea
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(
      whiteArea,
      Paint()
        ..color = const Color(0xffeeeeee)
        ..style = PaintingStyle.fill,
    );
    canvas.drawLine(
      Offset(0, size.height / 2),
      Offset(size.width, size.height / 2),
      Paint()
        ..color = Colors.black26
        ..strokeWidth = 1,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xff3d9be9)
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke,
    );
    final phases = GamePhaseDetector.detect(positions);
    void phaseLabel(double x, String label) {
      // Match Lichess AcplChart: rotate a whole single-line word clockwise.
      // Keep terminal labels inside Maia's clipped, rounded plot.
      final text = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(
            color: Color(0xffd0d0d0),
            fontSize: 10,
            fontWeight: FontWeight.w600,
            // Keep the label readable when it crosses the light score fill.
            shadows: [Shadow(color: Colors.black, blurRadius: 2)],
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      canvas.save();
      final rightAnchor = x + text.height;
      canvas.translate(
        rightAnchor <= size.width - 4
            ? rightAnchor
            : min(x - 1, size.width - 4),
        4,
      );
      canvas.rotate(pi / 2);
      text.paint(canvas, Offset.zero);
      canvas.restore();
      text.dispose();
    }

    void phaseLine(int ply, String label) {
      if (scores.length < 2 || ply <= 0 || ply >= scores.length) return;
      final x = ply * size.width / (scores.length - 1);
      final paint = Paint()
        ..color = const Color(0xffa0a0a0)
        ..strokeWidth = 1;
      for (var y = 0.0; y < size.height; y += 8) {
        canvas.drawLine(
          Offset(x, y),
          Offset(x, min(y + 4, size.height)),
          paint,
        );
      }
      phaseLabel(x, label);
    }

    final initialPhase = phases.endgamePly == 0
        ? endgameLabel
        : phases.middlegamePly == 0
        ? middlegameLabel
        : openingLabel;
    phaseLabel(5, initialPhase);
    if (phases.middlegamePly != null) {
      phaseLine(phases.middlegamePly!, middlegameLabel);
    }
    if (phases.endgamePly != null) {
      phaseLine(phases.endgamePly!, endgameLabel);
    }
    for (final move in classifications) {
      if (move.ply < 0 || move.ply >= points.length) continue;
      canvas.drawCircle(
        points[move.ply],
        4,
        Paint()
          ..color = move.classification.color
          ..style = PaintingStyle.fill,
      );
      canvas.drawCircle(
        points[move.ply],
        4,
        Paint()
          ..color = const Color(0xffeeeeee)
          ..strokeWidth = 1
          ..style = PaintingStyle.stroke,
      );
    }
    final boundedSelectedPly = selectedPly.clamp(0, scores.length - 1);
    final selectedX = scores.length == 1
        ? 0.0
        : boundedSelectedPly * size.width / (scores.length - 1);
    canvas.drawLine(
      Offset(selectedX, 0),
      Offset(selectedX, size.height),
      Paint()
        ..color = const Color(0xffe6a23c)
        ..strokeWidth = 2,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant AnalysisGraphPainter oldDelegate) =>
      oldDelegate.selectedPly != selectedPly ||
      oldDelegate.scores != scores ||
      oldDelegate.positions != positions ||
      oldDelegate.classifications != classifications ||
      oldDelegate.openingLabel != openingLabel ||
      oldDelegate.middlegameLabel != middlegameLabel ||
      oldDelegate.endgameLabel != endgameLabel;
}

class EvaluationBar extends StatelessWidget {
  const EvaluationBar({
    required this.evaluation,
    this.mate,
    this.enabled = true,
    this.orientation = dc.Side.white,
    super.key,
  });

  final int? evaluation;
  final int? mate;
  final bool enabled;
  final dc.Side orientation;

  @override
  Widget build(BuildContext context) {
    final score = enabled ? evaluation : null;
    final whiteShare = mate != null
        ? (1 +
                  StockfishReview(
                    score ?? 0,
                    '',
                    mate: mate,
                  ).whiteWinningChances) /
              2
        : score == null
        ? 0.5
        : (1 + StockfishReview(score, '').whiteWinningChances) / 2;
    return SizedBox(
      width: max(24.0, MediaQuery.textScalerOf(context).scale(24)),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final whiteHeight = constraints.maxHeight * whiteShare;
          final whiteFavored = (mate ?? score ?? 0) >= 0;
          final favoredAtBottom =
              whiteFavored == (orientation == dc.Side.white);
          return Stack(
            children: [
              Positioned.fill(
                child: ColoredBox(
                  color: enabled
                      ? const Color(0xff262421)
                      : const Color(0xff4a4d4b),
                ),
              ),
              if (enabled)
                Positioned(
                  left: 0,
                  right: 0,
                  top: orientation == dc.Side.black ? 0 : null,
                  bottom: orientation == dc.Side.white ? 0 : null,
                  height: whiteHeight,
                  child: const ColoredBox(color: Color(0xfff0f0f0)),
                ),
              if (enabled && (score != null || mate != null))
                Align(
                  alignment: favoredAtBottom
                      ? Alignment.bottomCenter
                      : Alignment.topCenter,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _scoreLabel(context, score, mate),
                        key: const ValueKey('evaluation-score-label'),
                        maxLines: 1,
                        style: TextStyle(
                          color: (mate ?? score!) < 0
                              ? Colors.white
                              : Colors.black,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                        ),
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

  String _scoreLabel(BuildContext context, int? score, int? mate) {
    if (mate != null) return '#$mate';
    if (score == null) return '';
    final pawns = score / 100;
    return '${pawns >= 0 ? '+' : ''}${displayNumber(context, pawns, decimalDigits: 1)}';
  }
}

class MaterialDifferenceSide {
  const MaterialDifferenceSide({required this.pieces, required this.score});

  final Map<String, int> pieces;
  final int score;
}

class MaterialDifferenceData {
  const MaterialDifferenceData({required this.white, required this.black});

  factory MaterialDifferenceData.fromFen(String fen) {
    final whiteCount = <String, int>{};
    final blackCount = <String, int>{};
    for (final rune in fen.split(' ').first.runes) {
      final piece = String.fromCharCode(rune);
      if (!'prnbqPRNBQ'.contains(piece)) continue;
      final target = piece == piece.toUpperCase() ? whiteCount : blackCount;
      final role = piece.toLowerCase();
      target[role] = (target[role] ?? 0) + 1;
    }
    const values = {'p': 1, 'n': 3, 'b': 3, 'r': 5, 'q': 9};
    final whitePieces = <String, int>{};
    final blackPieces = <String, int>{};
    var whiteScore = 0;
    for (final role in values.keys) {
      final difference = (whiteCount[role] ?? 0) - (blackCount[role] ?? 0);
      whiteScore += values[role]! * difference;
      if (difference > 0) {
        whitePieces[role] = difference;
      } else if (difference < 0) {
        blackPieces[role] = -difference;
      }
    }
    return MaterialDifferenceData(
      white: MaterialDifferenceSide(
        pieces: Map.unmodifiable(whitePieces),
        score: whiteScore,
      ),
      black: MaterialDifferenceSide(
        pieces: Map.unmodifiable(blackPieces),
        score: -whiteScore,
      ),
    );
  }

  final MaterialDifferenceSide white;
  final MaterialDifferenceSide black;

  MaterialDifferenceSide byColor(dc.Side color) =>
      color == dc.Side.white ? white : black;
}

class MaterialDifference extends StatelessWidget {
  const MaterialDifference({required this.fen, required this.side, super.key});

  final String fen;
  final dc.Side side;

  // These are the exact private-use glyphs used by Lichess Mobile's
  // MaterialDifferenceDisplay with its bundled LichessIcons font.
  static const _icons = {
    'b': IconData(0xf43a, fontFamily: 'LichessIcons'),
    'n': IconData(0xf441, fontFamily: 'LichessIcons'),
    'p': IconData(0xf443, fontFamily: 'LichessIcons'),
    'q': IconData(0xf445, fontFamily: 'LichessIcons'),
    'r': IconData(0xf447, fontFamily: 'LichessIcons'),
  };
  // Match dartchess Role.values as used by Lichess Mobile: low-value pieces
  // first, then queen (king is omitted because it cannot be a material extra).
  static const _order = ['p', 'n', 'b', 'r', 'q'];

  @override
  Widget build(BuildContext context) {
    final difference = MaterialDifferenceData.fromFen(fen).byColor(side);
    final pieces = <Icon>[];
    final spoken = <String>[];
    final size = MediaQuery.sizeOf(context);
    final viewPadding = MediaQuery.viewPaddingOf(context);
    final remainingHeight =
        size.height - viewPadding.vertical - size.width - kToolbarHeight - 56;
    final isShortScreen = remainingHeight < 200;
    final iconSize = isShortScreen ? 11.0 : 13.0;
    final textSize = isShortScreen ? 12.0 : 14.0;
    final shade =
        DefaultTextStyle.of(context).style.color?.withValues(alpha: 0.5) ??
        Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5);
    for (final role in _order) {
      final count = difference.pieces[role] ?? 0;
      pieces.addAll(
        List.generate(
          count,
          (_) => Icon(_icons[role], size: iconSize, color: shade),
        ),
      );
      if (count > 0) {
        spoken.add(switch (role) {
          'p' => l10n(context).materialPawn(count),
          'n' => l10n(context).materialKnight(count),
          'b' => l10n(context).materialBishop(count),
          'r' => l10n(context).materialRook(count),
          'q' => l10n(context).materialQueen(count),
          _ => '',
        });
      }
    }
    final sideName = side == dc.Side.white
        ? l10n(context).white
        : l10n(context).black;
    final score = difference.score > 0 ? '+${difference.score}' : '';
    final description = [
      if (spoken.isNotEmpty) spoken.join(', '),
      if (score.isNotEmpty) l10n(context).materialAdvantage(score),
    ].join(', ');
    return Semantics(
      key: ValueKey(
        side == dc.Side.white ? 'white-material' : 'black-material',
      ),
      label: l10n(context).materialDescription(sideName, description),
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ...pieces,
            const SizedBox(width: 3),
            Text(
              score,
              style: TextStyle(color: shade, fontSize: textSize),
            ),
          ],
        ),
      ),
    );
  }
}
