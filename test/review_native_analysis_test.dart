import 'dart:async';

import 'package:dartchess/dartchess.dart' as dc;

import 'fixtures/review_contract.dart';
import 'stockfish_failure_test.dart' show FakeStockfish;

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
  Completer<StockfishReview>? nextBatch;
  bool failNextBatch = false;

  @override
  Future<StockfishReview> evaluate(
    String fen, {
    MaiaInferenceScope? scope,
    bool background = false,
    GameAnalysisQuality? gameAnalysisQuality,
    Object? analysisSession,
    StockfishHistory? history,
  }) {
    budgets.add(gameAnalysisQuality);
    histories.add(history);
    if (gameAnalysisQuality != null) {
      final gate = nextBatch;
      nextBatch = null;
      if (failNextBatch) {
        failNextBatch = false;
        return Future.error(StateError('Batch evaluation failed'));
      }
      if (gate != null) return gate.future;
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
  GameAnalysisQuality quality = GameAnalysisQuality.fast,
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
        gameAnalysisQuality: quality,
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

Finder _runButton() {
  final buttons = find.byWidgetPredicate(
    (w) =>
        w.key == const ValueKey('run-computer-analysis') ||
        w.key == const ValueKey('rerun-computer-analysis'),
  );
  return buttons.evaluate().isEmpty ? buttons : buttons.last;
}

Future<void> _waitUntil(WidgetTester tester, bool Function() ready) async {
  for (var i = 0; i < 150; i++) {
    await tester.pump();
    if (ready()) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
  }
  fail('Review analysis did not reach the expected state');
}

Future<void> _finished(WidgetTester tester) => _waitUntil(
  tester,
  () =>
      _runButton().evaluate().isNotEmpty &&
      tester.widget<ButtonStyleButton>(_runButton()).onPressed != null,
);

Future<void> _chooseQuality(
  WidgetTester tester,
  GameAnalysisQuality quality,
) async {
  await tester.ensureVisible(_runButton());
  await tester.longPress(_runButton());
  await tester.pumpAndSettle();
  final choices = tester.widgetList<CheckedPopupMenuItem<GameAnalysisQuality>>(
    find.byWidgetPredicate(
      (w) => w is CheckedPopupMenuItem<GameAnalysisQuality>,
    ),
  );
  expect(choices.map((w) => w.value), GameAnalysisQuality.values);
  expect(
    choices.singleWhere((w) => w.checked).value,
    GameAnalysisQuality.balanced,
  );
  await tester.tap(
    find.byWidgetPredicate(
      (w) =>
          w is CheckedPopupMenuItem<GameAnalysisQuality> && w.value == quality,
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  setUpAll(OpeningNames.load);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final rerun in [false, true]) {
    for (final chosen in GameAnalysisQuality.values) {
      testWidgets(
        'long-press ${rerun ? "rerun" : "run"} uses ${chosen.name} once',
        (tester) async {
          SharedPreferences.setMockInitialValues({
            'gameAnalysisQualityV1': 'balanced',
          });
          final analyzer = _BudgetAnalyzer();
          try {
            await _mount(
              tester,
              NativeTree.fromPgn('1. e4 *'),
              analyzer: analyzer,
              quality: GameAnalysisQuality.balanced,
            );
            await tester.tap(find.byTooltip('Computer analysis'));
            await tester.pump();
            if (rerun) {
              await tester.tap(_runButton());
              await _finished(tester);
            }
            if (rerun && chosen == GameAnalysisQuality.thorough) {
              await tester.tap(
                find.byKey(const ValueKey('expand-computer-analysis')),
              );
              await tester.pumpAndSettle();
            }
            final before = analyzer.budgets.length;
            await _chooseQuality(tester, chosen);
            await _finished(tester);
            expect(
              analyzer.budgets.skip(before).whereType<GameAnalysisQuality>(),
              everyElement(chosen),
            );
            expect(
              analyzer.budgets.skip(before).whereType<GameAnalysisQuality>(),
              hasLength(2),
            );

            final next = analyzer.budgets.length;
            await tester.ensureVisible(_runButton());
            await tester.tap(_runButton());
            await _finished(tester);
            expect(
              analyzer.budgets.skip(next).whereType<GameAnalysisQuality>(),
              everyElement(GameAnalysisQuality.balanced),
            );
            final prefs = await SharedPreferences.getInstance();
            expect(prefs.getString('gameAnalysisQualityV1'), 'balanced');
            await tester.pumpWidget(const SizedBox.shrink());
            await _mount(
              tester,
              NativeTree.fromPgn('1. d4 *'),
              analyzer: analyzer,
              quality: GameAnalysisQuality.fromStoredName(
                prefs.getString('gameAnalysisQualityV1'),
              ),
            );
            await tester.tap(find.byTooltip('Computer analysis'));
            await tester.pump();
            final reopened = analyzer.budgets.length;
            await tester.tap(_runButton());
            await _finished(tester);
            expect(
              analyzer.budgets.skip(reopened).whereType<GameAnalysisQuality>(),
              everyElement(GameAnalysisQuality.balanced),
            );
          } finally {
            await tester.pumpWidget(const SizedBox.shrink());
            await analyzer.close();
          }
        },
      );
    }

    testWidgets(
      'dismissing ${rerun ? "rerun" : "run"} quality menu does no work',
      (tester) async {
        final analyzer = _BudgetAnalyzer();
        try {
          await _mount(
            tester,
            NativeTree.fromPgn('1. e4 *'),
            analyzer: analyzer,
            quality: GameAnalysisQuality.balanced,
          );
          await tester.tap(find.byTooltip('Computer analysis'));
          await tester.pump();
          if (rerun) {
            await tester.tap(_runButton());
            await _finished(tester);
          }
          final before = analyzer.budgets
              .whereType<GameAnalysisQuality>()
              .length;
          await tester.ensureVisible(_runButton());
          await tester.longPress(_runButton());
          await tester.pumpAndSettle();
          expect(
            analyzer.budgets.whereType<GameAnalysisQuality>(),
            hasLength(before),
          );
          Navigator.of(tester.element(find.text('Thorough'))).pop();
          await tester.pumpAndSettle();
          expect(
            analyzer.budgets.whereType<GameAnalysisQuality>(),
            hasLength(before),
          );
          await tester.tap(_runButton());
          await _finished(tester);
        } finally {
          await tester.pumpWidget(const SizedBox.shrink());
          await analyzer.close();
        }
      },
    );
  }

  testWidgets(
    'one-off quality survives background interruption through completion',
    (tester) async {
      final analyzer = _BudgetAnalyzer();
      final gate = Completer<StockfishReview>();
      try {
        await _mount(
          tester,
          NativeTree.fromPgn('1. e4 e5 *'),
          analyzer: analyzer,
          quality: GameAnalysisQuality.balanced,
        );
        await tester.tap(find.byTooltip('Computer analysis'));
        await tester.pump();
        analyzer.nextBatch = gate;
        await _chooseQuality(tester, GameAnalysisQuality.thorough);
        expect(analyzer.budgets.whereType<GameAnalysisQuality>(), [
          GameAnalysisQuality.thorough,
        ]);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        gate.complete(const StockfishReview(0, 'e2e4'));
        await tester.pump();
        expect(analyzer.budgets.whereType<GameAnalysisQuality>(), hasLength(1));
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await _finished(tester);
        expect(
          analyzer.budgets.whereType<GameAnalysisQuality>(),
          everyElement(GameAnalysisQuality.thorough),
        );

        await tester.ensureVisible(_runButton());
        await tester.tap(_runButton());
        await _finished(tester);
      } finally {
        if (!gate.isCompleted) gate.complete(const StockfishReview(0, 'e2e4'));
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await analyzer.close();
      }
    },
  );

  for (final ending in ['stop', 'failure', 'source change', 'engine off']) {
    testWidgets('one-off quality clears after $ending', (tester) async {
      final analyzer = _BudgetAnalyzer();
      final gate = Completer<StockfishReview>();
      try {
        await _mount(
          tester,
          NativeTree.fromPgn('1. e4 *'),
          analyzer: analyzer,
          quality: GameAnalysisQuality.balanced,
        );
        await tester.tap(find.byTooltip('Computer analysis'));
        await tester.pump();
        if (ending == 'failure') {
          analyzer.failNextBatch = true;
        } else {
          analyzer.nextBatch = gate;
        }
        await _chooseQuality(tester, GameAnalysisQuality.thorough);
        if (ending == 'stop') {
          await tester.tap(
            find.byKey(const ValueKey('cancel-computer-analysis')),
          );
        } else if (ending == 'source change') {
          await _mount(
            tester,
            NativeTree.fromPgn('1. d4 *'),
            analyzer: analyzer,
            quality: GameAnalysisQuality.balanced,
          );
        } else if (ending == 'engine off') {
          await tester.tap(
            find.byKey(const ValueKey('analysis-engine-toggle')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('analysis-engine-toggle')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('Computer analysis'));
        }
        if (!gate.isCompleted) gate.complete(const StockfishReview(0, 'e2e4'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(_runButton());
        final before = analyzer.budgets.length;
        await tester.tap(_runButton());
        await _finished(tester);
        expect(
          analyzer.budgets.skip(before).whereType<GameAnalysisQuality>(),
          hasLength(2),
        );
        expect(
          analyzer.budgets.skip(before).whereType<GameAnalysisQuality>(),
          everyElement(GameAnalysisQuality.balanced),
        );
      } finally {
        if (!gate.isCompleted) gate.complete(const StockfishReview(0, 'e2e4'));
        await tester.pumpWidget(const SizedBox.shrink());
        await analyzer.close();
      }
    });
  }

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

  testWidgets('a new game at the same path shows its own opening name', (
    tester,
  ) async {
    // Both games are shown at their start (the same, empty path); only the
    // start positions differ.
    await _mount(tester, NativeTree.fromPgn('*'), initialFen: null);
    await tester.pumpAndSettle();
    String? name() =>
        tester.widget<ReviewOpeningName>(find.byType(ReviewOpeningName)).name;
    expect(name(), isNull);
    const sicilian =
        'rnbqkbnr/pp1ppppp/8/2p5/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2';
    await _mount(
      tester,
      NativeTree.fromPgn('[SetUp "1"]\n[FEN "$sicilian"]\n\n*'),
    );
    await tester.pumpAndSettle();
    expect(name(), 'B20 · Sicilian Defense');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Review holds Stockfish while open and lets it go when closed', (
    tester,
  ) async {
    final first = StockfishAnalyzer.withFactory(FakeStockfish().create);
    final second = StockfishAnalyzer.withFactory(FakeStockfish().create);
    final source = NativeTree.fromPgn('1. e4 e5 *');
    await _mount(tester, source, analyzer: first);
    expect(first.usersForTesting, 1);
    // A different analyzer moves the hold.
    await _mount(tester, source, analyzer: second);
    expect((first.usersForTesting, second.usersForTesting), (0, 1));
    await tester.pumpWidget(const SizedBox.shrink());
    expect(second.usersForTesting, 0);
    await tester.runAsync(() async {
      await first.close();
      await second.close();
    });
  });
}
