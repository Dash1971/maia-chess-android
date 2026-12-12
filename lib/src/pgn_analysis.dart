part of '../main.dart';

/// Portable annotations, not an engine cache: values are White's point of view.
class PgnAnalysisAnnotations {
  static const _quality = <int, MoveClassification>{
    1: MoveClassification.good,
    2: MoveClassification.mistake,
    3: MoveClassification.brilliant,
    4: MoveClassification.blunder,
    5: MoveClassification.interesting,
    6: MoveClassification.dubious,
  };

  /// dartchess parses `[%eval]` into [dc.PgnComment.eval], as in Lichess's tree.
  /// A malformed one is kept verbatim in `commands`; it is stripped too.
  static List<dc.PgnComment> _withoutEval(Iterable<dc.PgnComment>? comments) =>
      [
        for (final c in comments ?? const <dc.PgnComment>[])
          if (dc.PgnComment(
                text: c.text,
                shapes: c.shapes,
                clock: c.clock,
                emt: c.emt,
                commands: [
                  for (final command in c.commands)
                    if (!command.startsWith('[%eval')) command,
                ],
              )
              case final kept when kept.makeComment().isNotEmpty)
            kept,
      ];

  static List<String> _withoutEvalText(List<String>? comments) => [
    for (final c in _withoutEval(comments?.map(dc.PgnComment.fromPgn)))
      c.makeComment(),
  ];

  static List<dc.PgnComment> _withEval(
    Iterable<dc.PgnComment>? comments,
    StockfishReview score,
    dc.Position position,
  ) => [
    ..._withoutEval(comments),
    dc.PgnComment(
      eval: position.isCheckmate
          ? const dc.PgnEvaluation.mate(mate: 0)
          : score.mate != null
          ? dc.PgnEvaluation.mate(mate: score.mate)
          : dc.PgnEvaluation.pawns(pawns: score.evaluation / 100),
    ),
  ];

  static StockfishReview? _readEval(
    Iterable<dc.PgnComment>? comments,
    dc.Position position,
  ) {
    final eval = comments?.map((c) => c.eval).nonNulls.lastOrNull;
    if (eval == null) return null;
    if (eval.mate case final mate?) {
      if (mate != 0) return StockfishReview(0, '', mate: mate);
      if (!position.isCheckmate) return null;
      return StockfishReview(
        0,
        '',
        mate: position.turn == dc.Side.white ? -1 : 1,
      );
    }
    final pawns = eval.pawns;
    return pawns == null ? null : StockfishReview((pawns * 100).round(), '');
  }

  /// Validate a detached candidate before changing any original annotation.
  /// Native identity stays stable for in-flight evaluation/context guards.
  static void write(
    NativeTree tree, {
    required List<StockfishReview> scores,
    required List<String> positions,
    required List<String> uciMoves,
    List<ClassifiedMove>? classifications,
  }) {
    final nodes = tree.playedNodes.toList();
    final branches = tree.playedMoves.toList();
    if (!listEquals(tree.uciMoves.take(uciMoves.length).toList(), uciMoves) ||
        positions.length != uciMoves.length + 1 ||
        !sameChessPosition(nodes.first.position.fen, positions.first) ||
        scores.length != positions.length) {
      throw const FormatException('Analysis does not match the PGN line.');
    }
    final marks = {
      for (final mark in classifications ?? const <ClassifiedMove>[])
        mark.ply: _quality.entries
            .firstWhere((entry) => entry.value == mark.classification)
            .key,
    };
    final candidate = tree.copy();
    final path = candidate.readPath(tree.writePath(tree.playedPath))!;
    candidate.playedPath = path;
    final edits = candidate.root.branchesOn(path).toList();
    if (edits.length != branches.length) {
      throw const FormatException('Analysis does not match the PGN line.');
    }
    candidate.comments = _withEval(
      candidate.comments,
      scores.first,
      nodes.first.position,
    );
    for (var i = 0; i < uciMoves.length; i++) {
      final branch = edits[i];
      branch.comments = _withEval(
        branch.comments,
        scores[i + 1],
        nodes[i + 1].position,
      );
      if (classifications != null) {
        branch.nags = [
          for (final nag in branch.nags ?? const <int>[])
            if (!_quality.containsKey(nag)) nag,
          ?marks[i + 1],
        ];
      }
    }
    if (utf8.encode(candidate.export()).length > AnalysisSession.maxPgnBytes) {
      throw const FormatException('Annotated PGN exceeds 5 MB.');
    }
    tree.comments = candidate.comments;
    for (var i = 0; i < uciMoves.length; i++) {
      branches[i].comments = edits[i].comments;
      branches[i].nags = edits[i].nags;
    }
  }

  static SavedPgnAnalysis read(NativeTree tree, {List<String>? uciMoves}) {
    final nodes = tree.playedNodes.toList();
    final branches = tree.playedMoves.toList();
    final count = uciMoves?.length ?? branches.length;
    if (uciMoves != null &&
        !listEquals(tree.uciMoves.take(count).toList(), uciMoves)) {
      return const SavedPgnAnalysis(null, []);
    }
    final notes = <List<dc.PgnComment>?>[
      tree.comments,
      for (final branch in branches.take(count)) branch.comments,
    ];
    final scores = [
      for (var i = 0; i < notes.length; i++)
        _readEval(notes[i], nodes[i].position),
    ];
    final marks = <ClassifiedMove>[];
    var ply = 0;
    for (final move in branches.take(count)) {
      ply++;
      final nag = move.nags?.reversed.where(_quality.containsKey).firstOrNull;
      if (nag != null) {
        marks.add(
          ClassifiedMove(
            ply: ply,
            classification: _quality[nag]!,
            moverIsWhite: nodes[ply - 1].position.turn == dc.Side.white,
          ),
        );
      }
    }
    return SavedPgnAnalysis(
      scores.every((score) => score != null)
          ? scores.cast<StockfishReview>()
          : null,
      marks,
      // Game exports may omit the initial evaluation while annotating every
      // move. Preserve those scores so only the initial position needs work.
      // An explicit malformed initial annotation is not a missing annotation.
      moveScores:
          scores.length > 1 &&
              scores.first == null &&
              !notes.first!.any(
                (c) =>
                    c.commands.any((command) => command.startsWith('[%eval')),
              ) &&
              scores.skip(1).every((score) => score != null)
          ? scores.skip(1).cast<StockfishReview>().toList(growable: false)
          : null,
    );
  }

  /// Strip evaluation comments and the six quality glyphs; keep prose, clocks,
  /// variations, headers and other positional NAGs. Storage is never changed.
  static String withoutAnalysis(String source) {
    final parsed = pg.readPgnGame(source).game;
    final tree = parsed.moves.transform<dc.PgnNodeData, bool>(
      true,
      (_, data, _) => (
        true,
        dc.PgnNodeData(
          san: data.san,
          comments: _withoutEvalText(data.comments),
          startingComments: _withoutEvalText(data.startingComments),
          nags: [
            for (final nag in data.nags ?? const <int>[])
              if (!_quality.containsKey(nag)) nag,
          ],
        ),
      ),
    );
    return dc.PgnGame(
      headers: parsed.headers,
      moves: tree,
      comments: _withoutEvalText(parsed.comments),
    ).makePgn().trim();
  }
}

class SavedPgnAnalysis {
  const SavedPgnAnalysis(this.scores, this.classifications, {this.moveScores});
  final List<StockfishReview>? scores;
  final List<ClassifiedMove> classifications;

  /// All post-move scores, only when the initial evaluation alone is absent.
  final List<StockfishReview>? moveScores;
}

/// A working checkbox inside the existing Save/Share menu; toggling keeps the
/// menu open, so choosing an export action does not require a second dialog.
class PgnAnalysisExportOption<T> extends PopupMenuEntry<T> {
  const PgnAnalysisExportOption({
    required this.initialValue,
    required this.onChanged,
    super.key,
  });
  final bool initialValue;
  final ValueChanged<bool> onChanged;
  @override
  double get height => kMinInteractiveDimension;
  @override
  bool represents(T? value) => false;
  @override
  State<PgnAnalysisExportOption<T>> createState() =>
      _PgnAnalysisExportOptionState<T>();
}

class _PgnAnalysisExportOptionState<T>
    extends State<PgnAnalysisExportOption<T>> {
  late bool _value = widget.initialValue;
  @override
  Widget build(BuildContext context) => CheckboxListTile(
    key: const ValueKey('include-analysis-annotations'),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
    controlAffinity: ListTileControlAffinity.leading,
    title: Text(l10n(context).includeAnalysisAnnotations),
    value: _value,
    onChanged: (value) {
      if (value == null) return;
      setState(() => _value = value);
      widget.onChanged(value);
    },
  );
}
