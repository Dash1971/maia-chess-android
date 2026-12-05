import 'package:maia_chess/main.dart';

SavedPgnAnalysis read(String source, {List<String>? uciMoves}) =>
    PgnAnalysisAnnotations.read(NativeTree.fromPgn(source), uciMoves: uciMoves);

String write(
  String source, {
  required List<StockfishReview> scores,
  required List<String> positions,
  required List<String> uciMoves,
  List<ClassifiedMove>? classifications,
}) {
  final tree = NativeTree.fromPgn(source);
  PgnAnalysisAnnotations.write(
    tree,
    scores: scores,
    positions: positions,
    uciMoves: uciMoves,
    classifications: classifications,
  );
  return tree.export();
}
