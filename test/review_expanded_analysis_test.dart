import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/review_contract.dart';
import 'fixtures/view.dart';

void main() {
  setUpAll(OpeningNames.load);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'expanded analysis dismisses and hands graph/count selection back',
    (tester) async {
      setTestView(tester, const Size(390, 844));
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
      addTearDown(tester.view.resetPadding);
      final tree = NativeTree.fromPgn(
        '1. e4 {[%eval 0.2]} e5 {[%eval 0.1]} '
        '2. Nf3 {[%eval 0.3]} Nc6 \$4 {[%eval 0.0]} *',
      );
      var classification = Completer<List<ClassifiedMove>>();
      Future<StockfishReview> evaluate(String _) async =>
          const StockfishReview(0, '');
      Future<String?> maia(List<String> _, int elo) async => null;
      Widget page({double scale = 1, bool dark = false}) => MaterialApp(
        theme: dark ? ThemeData.dark() : ThemeData.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: reviewContract(
          source: tree,
          host: false,
          evaluator: evaluate,
          maiaEvaluator: maia,
          classifier: ({
            required scores,
            required positions,
            required uciMoves,
          }) => classification.future,
        ),
      );
      await reviewPump(tester, page());
      await reviewTap(tester, find.byTooltip('Computer analysis'));
      final expand = find.byKey(const ValueKey('expand-computer-analysis'));
      final sheet = find.byKey(const ValueKey('expanded-computer-analysis'));
      Future<void> open() async {
        await tester.ensureVisible(expand);
        await reviewTap(tester, expand);
        expect(sheet, findsOneWidget);
      }

      await open();
      // A normal portrait phone fits the entire classification table, including Book.
      final summary = find.descendant(
        of: sheet,
        matching: find.byType(MoveClassificationSummary),
      );
      expect(tester.getBottomRight(summary).dy, lessThanOrEqualTo(820));
      await reviewTap(
        tester,
        find.byKey(const ValueKey('close-expanded-analysis')),
      );
      expect(sheet, findsNothing);
      await open();
      await tester.tapAt(const Offset(5, 25));
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      await open();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      await open();
      await tester.dragFrom(
        tester.getTopLeft(find.byType(BottomSheet)) + const Offset(195, 15),
        const Offset(0, 800),
      );
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      await open();
      final graph = find.descendant(
        of: sheet,
        matching: find.byType(AnalysisGraph),
      );
      final gesture = find.descendant(
        of: graph,
        matching: find.byType(GestureDetector),
      );
      await tester.tapAt(
        tester.getTopLeft(gesture) +
            Offset(tester.getSize(gesture).width / 4, 30),
      );
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      expect(
        tester.widget<AnalysisGraph>(find.byType(AnalysisGraph)).selectedPly,
        1,
      );
      await open();
      final count = find.descendant(
        of: sheet,
        matching: find.byType(MoveClassificationSummary),
      );
      await reviewTap(
        tester,
        find
            .descendant(
              of: find.descendant(
                of: count,
                matching: find.byKey(const ValueKey('classification-row-book')),
              ),
              matching: find.byType(InkWell),
            )
            .last,
      );
      expect(sheet, findsNothing);
      expect(
        tester.widget<AnalysisGraph>(find.byType(AnalysisGraph)).selectedPly,
        2,
      );
      await open();
      Future<void> run() async {
        final action = find.descendant(
          of: sheet,
          matching: find.text('Run computer analysis'),
        );
        await tester.ensureVisible(action);
        await tester.tap(action);
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 20));
        }
        expect(
          find.descendant(of: sheet, matching: find.text('Stop')),
          findsOneWidget,
        );
      }

      await run();
      classification.complete([]);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: sheet,
          matching: find.byType(MoveClassificationSummary),
        ),
        findsOneWidget,
      );
      classification = Completer<List<ClassifiedMove>>();
      await run();
      await reviewTap(
        tester,
        find.descendant(
          of: sheet,
          matching: find.byKey(const ValueKey('cancel-computer-analysis')),
        ),
      );
      expect(
        find.descendant(
          of: sheet,
          matching: find.text('Computer analysis stopped.'),
        ),
        findsOneWidget,
      );
      classification.complete([]);
      await tester.pumpAndSettle();
      await reviewTap(
        tester,
        find.byKey(const ValueKey('close-expanded-analysis')),
      );
      // Large text, dark theme and landscape keep the same content scrollable.
      await tester.pumpWidget(page(scale: 2, dark: true));
      tester.view.physicalSize = const Size(844, 390);
      await tester.pumpAndSettle();
      await open();
      await tester.drag(sheet, const Offset(0, -1000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await reviewTap(
        tester,
        find.byKey(const ValueKey('close-expanded-analysis')),
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
