import 'package:chessground/chessground.dart' as cg;
import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/variation_navigation_game.dart';
import 'fixtures/widget_actions.dart';

Future<void> _waitForImport(WidgetTester tester) async {
  // Real isolates complete outside the widget test's fake clock.
  for (var attempt = 0; attempt < 100; attempt++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    final pages = tester.widgetList<ReviewPage>(find.byType(ReviewPage));
    final menu = find.byKey(const ValueKey('analysis-actions-menu'));
    if (pages.any(
          (page) => page.source.mainline.sanMoves.lastOrNull == 'Ra4#',
        ) &&
        menu.evaluate().length == 1 &&
        ModalRoute.of(tester.element(menu))?.isCurrent == true &&
        tester.widget<IconButton>(menu).onPressed != null) {
      return;
    }
  }
  fail(
    'PGN import did not open the reported game; '
    '${tester.widgetList<Text>(find.byType(Text)).map((text) => text.data).whereType<String>().where((text) => text.contains("PGN"))}',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, null);
  });

  testWidgets(
    'pasted PGN uses the background parser and retains its variations',
    (tester) async {
      await tester.pumpWidgetAndSettle(
        MaterialApp(
          home: AnalysisBoardPage(
            initialSession: AnalysisSession.start(),
            maiaElo: 1600,
            evaluator: (_) async => const StockfishReview(0, ''),
            maiaEvaluator: (_, _) async => null,
          ),
        ),
      );
      await tester.tapAndSettle(
        find.byKey(const ValueKey('analysis-actions-menu')),
      );
      await tester.tapAndSettle(find.text('Import PGN'));
      await tester.enterText(find.byType(TextField), variationNavigationPgn);
      await tester.tap(find.widgetWithText(FilledButton, 'Load'));
      await _waitForImport(tester);
      expect(find.text('Qc3'), findsOneWidget);
      expect(find.text('Bxf7+'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidgetAndSettle(const SizedBox.shrink());
    },
  );

  const castles = 'r3k2r/8/8/8/8/8/8/R3K2R b KQkq - 17 42';
  for (final (shown, pasted, loaded) in [
    // Tester B's EPD (2.8.0-beta.6): no move counters.
    (
      dc.kInitialFEN,
      '8/5k2/8/3r4/8/8/3R1K2/8 w - -',
      '8/5k2/8/3r4/8/8/3R1K2/8 w - - 0 1',
    ),
    (
      dc.kInitialFEN,
      'r3k2r/8/8/8/8/8/8/R3K2R b kqKQ - 3 9',
      'r3k2r/8/8/8/8/8/8/R3K2R b KQkq - 3 9',
    ),
    // A placement alone keeps the shown side to move, castling and counters,
    // as in the Board Editor (Lichess loadFen; Codex review of #511) ...
    (castles, 'r3k2r/8/8/8/8/8/8/R3K2R', castles),
    // ... less rights whose rook is gone.
    (castles, '4k3/8/8/8/8/8/8/R3K2R', '4k3/8/8/8/8/8/8/R3K2R b KQ - 17 42'),
  ]) {
    testWidgets('Load FEN reads what the Board Editor reads: $pasted', (
      tester,
    ) async {
      expect((BoardEditorDraft(shown)..load(pasted)).validatedFen(), loaded);
      await tester.pumpWidgetAndSettle(
        MaterialApp(
          home: AnalysisBoardPage(
            initialSession: AnalysisSession.fromFen(shown),
            maiaElo: 1600,
            evaluator: (_) async => const StockfishReview(0, ''),
            maiaEvaluator: (_, _) async => null,
          ),
        ),
      );
      await tester.tapAndSettle(
        find.byKey(const ValueKey('analysis-actions-menu')),
      );
      await tester.tapAndSettle(find.text('Load a position from FEN'));
      await tester.enterText(find.byType(TextField), pasted);
      await tester.tapAndSettle(find.widgetWithText(FilledButton, 'Load'));
      expect(
        find.text('Invalid position. Check the board and FEN.'),
        findsNothing,
      );
      expect(
        tester
            .widget<cg.Chessboard>(find.byType(cg.Chessboard).first)
            .controller
            .fen,
        loaded,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidgetAndSettle(const SizedBox.shrink());
    });
  }
}
