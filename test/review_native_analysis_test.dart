import 'dart:async';

import 'package:dartchess/dartchess.dart' as dc;

import 'fixtures/review_contract.dart';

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
  final histories = <StockfishHistory?>[];
  final budgets = <GameAnalysisQuality?>[];

  @override
  Future<StockfishReview> evaluate(
    String fen, {
    MaiaInferenceScope? scope,
    bool background = false,
    GameAnalysisQuality? gameAnalysisQuality,
    Object? analysisSession,
    bool verifyAnnotation = false,
    StockfishHistory? history,
  }) {
    budgets.add(gameAnalysisQuality);
    histories.add(history);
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

  testWidgets(
    'production batch supplies every actual prefix, including repeated positions',
    (tester) async {
      final analyzer = _BudgetAnalyzer();
      final tree = NativeTree.fromPgn('1. Nf3 Nf6 2. Ng1 Ng8 3. Nf3 *');
      try {
        await _mount(tester, tree, analyzer: analyzer);
        await tester.tap(find.byTooltip('Computer analysis'));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('run-computer-analysis')));
        for (var i = 0; i < 12; i++) {
          await tester.pump();
        }
        final batch = [
          for (var i = 0; i < analyzer.budgets.length; i++)
            if (analyzer.budgets[i] != null) analyzer.histories[i]!,
        ];
        expect(
          batch.map((h) => h.uciMoves.length),
          containsAllInOrder([0, 1, 2, 3, 4, 5]),
        );
        expect(batch.last.uciMoves, ['g1f3', 'g8f6', 'f3g1', 'f6g8', 'g1f3']);
        expect(analyzer.histories.every((h) => h != null), isTrue);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await analyzer.close();
      }
    },
  );

  testWidgets(
    'Review does not reuse a transposed selected-position cache entry',
    (tester) async {
      final analyzer = _BudgetAnalyzer();
      final source = NativeTree.fromPgn('1. Nf3 Nf6 2. Nc3 Nc6 *');
      try {
        await _mount(
          tester,
          source,
          analyzer: analyzer,
          initialFen: source.root.nodeAt(source.playedPath).position.fen,
        );
        await tester.pumpAndSettle();
        final original = analyzer.histories.last!.positionCommand;
        for (var i = 0; i < 4; i++) {
          await tester.tap(find.byKey(const ValueKey('previous-move-button')));
          await tester.pumpAndSettle();
        }
        for (final uci in ['b1c3', 'b8c6', 'g1f3', 'g8f6']) {
          reviewBoard(tester).onMove!(dc.NormalMove.fromUci(uci));
          await tester.pumpAndSettle();
        }
        final selected = analyzer.histories.last!;
        expect(
          selected.fen,
          source.root.nodeAt(source.playedPath).position.fen,
        );
        expect(selected.positionCommand, isNot(original));
        expect(selected.uciMoves, ['b1c3', 'b8c6', 'g1f3', 'g8f6']);
        expect(
          analyzer.histories.map((h) => h!.positionCommand),
          contains(original),
        );
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await analyzer.close();
      }
    },
  );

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
