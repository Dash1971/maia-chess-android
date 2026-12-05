import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _BudgetAnalyzer extends StockfishAnalyzer {
  _BudgetAnalyzer({this.holdInteractive = false})
    : super.withFactory(
        () async => throw StateError('No native engine needed'),
      );

  final bool holdInteractive;
  final interactive = Completer<StockfishReview>();
  final budgets = <GameAnalysisQuality?>[];

  @override
  Future<StockfishReview> evaluate(
    String fen, {
    MaiaInferenceScope? scope,
    bool background = false,
    GameAnalysisQuality? gameAnalysisQuality,
    Object? analysisSession,
    bool verifyAnnotation = false,
  }) {
    budgets.add(gameAnalysisQuality);
    if (gameAnalysisQuality != null) {
      return Future.value(const StockfishReview(125, 'e2e4'));
    }
    return holdInteractive
        ? interactive.future
        : Future.value(const StockfishReview(900, 'e2e4'));
  }
}

Future<void> _mount(
  WidgetTester tester,
  NativeTree source, {
  StockfishAnalyzer? analyzer,
  String? initialFen,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: ReviewPage(
        source: source,
        initialCurrentFen: initialFen,
        playerIsWhite: true,
        onHome: () => true,

        stockfishAnalyzer: analyzer,
        evaluator: analyzer == null
            ? (_) async => const StockfishReview(0, '')
            : null,
        maiaEvaluator: (_, _) async => null,
        gameAnalysisQuality: GameAnalysisQuality.fast,
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  setUpAll(OpeningNames.load);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('restored graph root uses the production game-analysis budget', (
    tester,
  ) async {
    final analyzer = _BudgetAnalyzer();
    await _mount(
      tester,
      NativeTree.fromPgn('1. e4 {[%eval 0.42]} *'),
      analyzer: analyzer,
    );
    await tester.tap(find.byTooltip('Computer analysis'));
    await tester.pump();
    final graph = tester.widget<AnalysisGraph>(find.byType(AnalysisGraph));
    expect(graph.scores.map((s) => s.evaluation), [125, 42]);
    expect(analyzer.budgets, contains(GameAnalysisQuality.fast));
    await tester.pumpWidget(const SizedBox.shrink());
    await analyzer.close();
  });

  testWidgets('production batch starts without awaiting interactive work', (
    tester,
  ) async {
    final analyzer = _BudgetAnalyzer(holdInteractive: true);
    try {
      await _mount(tester, NativeTree.fromPgn('1. e4 *'), analyzer: analyzer);
      expect(analyzer.interactive.isCompleted, isFalse);
      await tester.tap(find.byTooltip('Computer analysis'));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('run-computer-analysis')));
      await tester.pump();
      await tester.pump();
      expect(analyzer.budgets, contains(GameAnalysisQuality.fast));
      expect(analyzer.interactive.isCompleted, isFalse);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      analyzer.interactive.complete(const StockfishReview(900, 'e2e4'));
      await tester.pump();
      await analyzer.close();
    }
  });

  testWidgets('nested variation opening follows the full selected path', (
    tester,
  ) async {
    final source = NativeTree.fromPgn('1. e4 e5 (1... c5 2. a3 (2. h3)) *');
    final selected = AnalysisSession.fromPgn('1. e4 c5 2. h3 *');
    await _mount(tester, source, initialFen: selected.positions.last);
    expect(
      tester.widget<ReviewOpeningName>(find.byType(ReviewOpeningName)).name,
      'B20 · Sicilian Defense',
    );
    expect(find.text("C20 · King's Pawn Game"), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
