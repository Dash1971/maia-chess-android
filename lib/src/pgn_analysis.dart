part of '../main.dart';

/// Portable annotations, not an engine cache: values are White's point of view.
class PgnAnalysisAnnotations {
  static final _eval = RegExp(
    r'\[%eval\s+(#[+-]?\d+|[+-]?(?:\d+(?:\.\d+)?|\.\d+))(?:\s*,\s*\d+)?\s*\]',
  );
  static const _quality = <int, MoveClassification>{
    1: MoveClassification.good,
    2: MoveClassification.mistake,
    3: MoveClassification.brilliant,
    4: MoveClassification.blunder,
    5: MoveClassification.interesting,
    6: MoveClassification.dubious,
  };

  static List<String> _withoutEval(List<String>? comments) => [
    for (final comment in comments ?? const <String>[])
      if (comment.replaceAll(_eval, '').trim().isNotEmpty)
        comment.replaceAll(_eval, '').trim(),
  ];

  static List<String> _withEval(
    List<String>? comments,
    StockfishReview score,
    dc.Position position,
  ) {
    final checkmate = position.isCheckmate;
    final value = checkmate
        ? '#0'
        : score.mate != null
        ? '#${score.mate}'
        : (score.evaluation / 100).toStringAsFixed(2);
    return [..._withoutEval(comments), '[%eval $value]'];
  }

  static StockfishReview? _readEval(
    List<String>? comments,
    dc.Position position,
  ) {
    final matches = _eval.allMatches((comments ?? const <String>[]).join(' '));
    if (matches.isEmpty) return null;
    final value = matches.last[1]!;
    if (value.startsWith('#')) {
      final mate = int.tryParse(value.substring(1));
      if (mate == null) return null;
      if (mate == 0) {
        if (!position.isCheckmate) return null;
        return StockfishReview(
          0,
          '',
          mate: position.turn == dc.Side.white ? -1 : 1,
        );
      }
      return StockfishReview(0, '', mate: mate);
    }
    final pawns = double.tryParse(value);
    if (pawns == null || !pawns.isFinite || pawns.abs() > 1000000) return null;
    return StockfishReview((pawns * 100).round(), '');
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
      candidate.comments.map((c) => c.makeComment()).toList(),
      scores.first,
      nodes.first.position,
    ).map(dc.PgnComment.fromPgn).toList();
    for (var i = 0; i < uciMoves.length; i++) {
      final branch = edits[i];
      branch.comments = _withEval(
        branch.comments?.map((c) => c.makeComment()).toList(),
        scores[i + 1],
        nodes[i + 1].position,
      ).map(dc.PgnComment.fromPgn).toList();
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
    final notes = [
      tree.comments.map((c) => c.makeComment()).toList(),
      for (final branch in branches.take(count))
        branch.comments?.map((c) => c.makeComment()).toList(),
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
              !(notes.first!.join(' ').contains('[%eval')) &&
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
          comments: _withoutEval(data.comments),
          startingComments: _withoutEval(data.startingComments),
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
      comments: _withoutEval(parsed.comments),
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
