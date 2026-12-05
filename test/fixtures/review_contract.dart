import 'package:chessground/chessground.dart' as cg;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:maia_chess/src/lichess/model/common/uci.dart';

/// The real Review widget, with explicit no-op owners for non-persisting cases.
/// A supplied source is reused unchanged; callers still own source replacement.
Widget reviewContract({
  required NativeTree source,
  Key? key,
  bool host = true,
  Future<void> Function(NativeTree)? onContentSaved,
  Future<StockfishReview> Function(String)? evaluator,
  Future<String?> Function(List<String>, int)? maiaEvaluator,
  Future<List<double>?> Function(List<String>, int)? maiaPolicyEvaluator,
  MoveClassificationRunner? classifier,
  int maiaElo = defaultMaiaAnalysisElo,
  int? secondMaiaElo,
  String? initialCurrentFen,
  UciPath? initialPath,
}) {
  final page = ReviewPage(
    key: key,
    source: source,
    playerIsWhite: true,
    onHome: () => true,
    onContentSaved: onContentSaved,
    evaluator: evaluator,
    maiaEvaluator: maiaEvaluator,
    maiaPolicyEvaluator: maiaPolicyEvaluator,
    classifier: classifier,
    maiaElo: maiaElo,
    secondMaiaElo: secondMaiaElo,
    initialCurrentFen: initialCurrentFen,
    initialPath: initialPath,
  );
  return host ? MaterialApp(home: page) : page;
}

cg.Chessboard reviewBoard(WidgetTester tester) =>
    tester.widget<cg.Chessboard>(find.byType(cg.Chessboard));
ReviewBoardOverlayPainter reviewPainter(WidgetTester tester) =>
    tester
            .widget<CustomPaint>(
              find.byKey(const ValueKey('review-board-overlay')),
            )
            .painter!
        as ReviewBoardOverlayPainter;

Future<void> reviewTap(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> reviewPump(WidgetTester tester, Widget widget) async {
  await tester.pumpWidget(widget);
  await tester.pumpAndSettle();
}

List<double> certainReviewPolicy(String uci, bool black) {
  final values = List<double>.filled(4352, -20);
  values[MaiaEncoding.moveIndex(uci, black)] = 20;
  return values;
}

// Exercise the same foreground-loss save boundary as Android backgrounding.
Future<void> flushReviewContent(WidgetTester tester) async {
  await tester.pumpAndSettle();
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
  await tester.pumpAndSettle();
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await tester.pumpAndSettle();
}
