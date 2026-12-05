import 'fixtures/saved_game.dart';
import 'fixtures/review_contract.dart';
import 'fixtures/view.dart';

import 'dart:async';
import 'dart:ui' as ui;

import 'package:chessground/chessground.dart' as cg;
import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:maia_chess/src/lichess/model/common/uci.dart';
import 'package:shared_preferences/shared_preferences.dart';

StockfishReview pv(List<String> moves, [List<String> second = const []]) =>
    StockfishReview(
      20,
      moves.firstOrNull ?? '(none)',
      lines: [
        StockfishLine(evaluation: 20, moves: moves),
        if (second.isNotEmpty) StockfishLine(evaluation: 10, moves: second),
      ],
    );

Future<StockfishReview> firstLegal(String fen) async {
  final position = dc.Chess.fromSetup(dc.Setup.parseFen(fen));
  final moves = standardLegalMoves(position);
  return moves.isEmpty
      ? const StockfishReview(0, '(none)')
      : pv([standardUci(position, moves.first)]);
}

Finder sfRow([int number = 1]) =>
    find.byKey(ValueKey('stockfish-line-$number'));
InkWell sfAction(WidgetTester tester, [int number = 1]) =>
    tester.widget<InkWell>(
      find.descendant(of: sfRow(number), matching: find.byType(InkWell)),
    );
cg.Chessboard board(WidgetTester tester) => reviewBoard(tester);
Future<void> play(WidgetTester tester, String uci) async {
  board(tester).onMove!(dc.NormalMove.fromUci(uci));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(OpeningNames.load);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final black in [false, true]) {
    testWidgets(
      'SF row plays only the first PV move (${black ? 'black' : 'white'})',
      (tester) async {
        if (!black) {
          setTestView(tester, const Size(840, 480));
        }
        final source = black
            ? '1. e4 e5 (1... c5 {Keep this note} 2. Nf3) 2. Nf3 *'
            : '[Event "White"]\n\n*';
        final session = AnalysisSession.fromPgn(source);
        final original = NativeTree.fromPgn(source);
        final untouched = original.export();
        String? exported;
        await reviewPump(
          tester,
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(black ? 1 : 2)),
              child: child!,
            ),
            home: reviewContract(
              host: false,
              source: original,
              initialCurrentFen: black ? session.positions[1] : null,
              onContentSaved: (tree) async {
                exported = tree.export();
              },
              evaluator: (_) async => black
                  ? pv(['e7e5', 'g1f3'], ['c7c5', 'g1f3'])
                  : pv(['e2e4', 'e7e5', 'g1f3']),
            ),
          ),
        );
        final size = tester.getSize(sfRow(black ? 2 : 1));
        expect(sfAction(tester, black ? 2 : 1).onTap, isNotNull);
        final semantics = tester.ensureSemantics();
        expect(
          tester
              .getSemantics(
                find.descendant(
                  of: sfRow(black ? 2 : 1),
                  matching: find.byType(InkWell),
                ),
              )
              .getSemanticsData()
              .hasAction(ui.SemanticsAction.tap),
          isTrue,
        );
        semantics.dispose();
        await reviewTap(tester, sfRow(black ? 2 : 1));
        final before = dc.Chess.fromSetup(
          dc.Setup.parseFen(black ? session.positions[1] : dc.kInitialFEN),
        );
        final expected = playSan(before, black ? 'c5' : 'e4');
        expect(board(tester).controller.fen, expected.fen);
        expect(tester.getSize(sfRow()), size);
        expect(original.export(), untouched);
        await flushReviewContent(tester);
        if (black) {
          expect(exported, isNull); // An existing variation is navigation only.
          expect(original.export(), contains('Keep this note'));
        } else {
          expect(exported, contains('1. e4 *'));
          expect(exported, isNot(contains('e5')));
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('old row action cannot change a different path at the same FEN', (
    tester,
  ) async {
    await reviewPump(
      tester,
      reviewContract(
        source: NativeTree.fromPgn('*'),
        evaluator: (fen) async =>
            dc.Chess.fromSetup(dc.Setup.parseFen(fen)).turn == dc.Side.white
            ? pv(['a2a3'])
            : pv(['a7a6']),
      ),
    );
    for (final move in ['g1f3', 'g8f6', 'b1c3', 'b8c6']) {
      await play(tester, move);
    }
    final fen = board(tester).controller.fen;
    final stale = sfAction(tester).onTap!;
    await tester.longPress(find.byKey(const ValueKey('previous-move-button')));
    await tester.pumpAndSettle();
    expect(board(tester).controller.fen, dc.kInitialFEN);
    for (final move in ['b1c3', 'b8c6', 'g1f3', 'g8f6']) {
      await play(tester, move);
    }
    expect(board(tester).controller.fen, fen);
    stale();
    await tester.pumpAndSettle();
    expect(board(tester).controller.fen, fen);
    expect(sfAction(tester).onTap, isNotNull);
    await reviewTap(tester, sfRow());
    expect(board(tester).controller.fen, isNot(fen));
    expect(tester.takeException(), isNull);
  });

  for (final completed in [false, true]) {
    testWidgets(
      'source replacement rejects ${completed ? 'cached action' : 'late reply'}',
      (tester) async {
        final oldReply = Completer<StockfishReview>();
        String? saved;
        Widget page(
          String event,
          Future<StockfishReview> Function(String) evaluator,
        ) => reviewContract(
          key: const ValueKey('same-state'),
          source: NativeTree.fromPgn('[Event "$event"]\n\n*'),
          onContentSaved: (tree) async {
            saved = tree.export();
          },
          evaluator: evaluator,
        );
        await tester.pumpWidget(page('Old', (_) => oldReply.future));
        await tester.pump();
        final state = tester.state(find.byType(ReviewPage));
        VoidCallback? stale;
        if (completed) {
          oldReply.complete(pv(['g1f3']));
          await tester.pumpAndSettle();
          stale = sfAction(tester).onTap;
        }
        await reviewPump(
          tester,
          page('New', (_) async => pv(['d2d4', 'd7d5'])),
        );
        expect(tester.state(find.byType(ReviewPage)), same(state));
        if (!completed) {
          oldReply.complete(pv(['g1f3']));
        }
        stale?.call();
        await tester.pumpAndSettle();
        expect(board(tester).controller.fen, dc.kInitialFEN);
        expect(
          find.descendant(of: sfRow(), matching: find.text('d4 d5')),
          findsOneWidget,
        );
        await reviewTap(tester, sfRow());
        expect(
          board(tester).controller.fen,
          playSan(dc.Chess.initial, 'd4').fen,
        );
        await flushReviewContent(tester);
        expect(saved, contains('[Event "New"]'));
        expect(saved, isNot(contains('[Event "Old"]')));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'source selection replacement rejects a same-FEN sibling action',
    (tester) async {
      const pgn = '1. e4 {First} (1. e4 {Second}) *';
      final tree = NativeTree.fromPgn(pgn);
      final first = tree.mainline.end;
      final second = tree.lines[1].end;
      expect(first, isNot(second));
      Future<StockfishReview> evaluate(String _) async => pv(['e7e5']);
      Widget page(UciPath path) => reviewContract(
        source: tree,
        initialPath: path,
        initialCurrentFen: dc.kInitialFEN,
        evaluator: evaluate,
      );
      await reviewPump(tester, page(first));
      final state = tester.state(find.byType(ReviewPage));
      final fen = board(tester).controller.fen;
      final stale = sfAction(tester).onTap!;
      await reviewPump(tester, page(second));
      expect(tester.state(find.byType(ReviewPage)), same(state));
      expect(board(tester).controller.fen, fen);
      stale();
      await tester.pumpAndSettle();
      expect(board(tester).controller.fen, fen);
      await reviewTap(tester, sfRow());
      expect(board(tester).controller.fen, isNot(fen));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('engine-off and invalid/empty PV rows never play a move', (
    tester,
  ) async {
    for (final moves in [
      <String>[],
      ['bad'],
      ['e7e5'],
    ]) {
      await reviewPump(
        tester,
        reviewContract(
          key: UniqueKey(),
          source: NativeTree.fromPgn('*'),
          evaluator: (_) async => pv(moves),
        ),
      );
      expect(sfAction(tester).onTap, isNull);
      await reviewTap(tester, sfRow());
      expect(board(tester).controller.fen, dc.kInitialFEN);
    }
    await reviewPump(
      tester,
      reviewContract(
        key: UniqueKey(),
        source: NativeTree.fromPgn('*'),
        evaluator: (_) async => pv(['e2e4']),
      ),
    );
    final stale = sfAction(tester).onTap!;
    await reviewTap(
      tester,
      find.byKey(const ValueKey('analysis-engine-toggle')),
    );
    stale();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('analysis-engine-lines')), findsNothing);
    expect(board(tester).controller.fen, dc.kInitialFEN);
    await reviewTap(
      tester,
      find.byKey(const ValueKey('analysis-engine-toggle')),
    );
    await reviewTap(tester, sfRow());
    expect(board(tester).controller.fen, playSan(dc.Chess.initial, 'e4').fen);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tap uses normal castling/promotion legality', (tester) async {
    for (final entry in [
      ('r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1', 'e1g1'),
      ('7k/P7/8/8/8/8/8/7K w - - 0 1', 'a7a8n'),
    ]) {
      final session = AnalysisSession.fromFen(entry.$1);
      await reviewPump(
        tester,
        reviewContract(
          key: UniqueKey(),
          source: NativeTree.fromPgn(session.pgn),
          evaluator: (_) async => pv([entry.$2]),
        ),
      );
      await reviewTap(tester, sfRow());
      final position = dc.Chess.fromSetup(dc.Setup.parseFen(entry.$1));
      final expected = position.play(dc.Move.parse(entry.$2)!);
      expect(board(tester).controller.fen, expected.fen);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('child line tap and Back preserve source analysis in memory', (
    tester,
  ) async {
    final session = AnalysisSession.fromPgn(
      '1. e4 e5 (1... c5 {Original comment}) *',
    );
    Future<StockfishReview> evaluate(String fen) async {
      final position = dc.Chess.fromSetup(dc.Setup.parseFen(fen));
      final move = dc.Move.parse('g1f3')!;
      return position.isLegal(move) ? pv(['g1f3', 'b8c6']) : firstLegal(fen);
    }

    await reviewPump(
      tester,
      MaterialApp(
        navigatorObservers: [maiaRouteObserver],
        home: AnalysisBoardPage(
          initialSession: session,
          maiaElo: 1500,
          initialCurrentFen: session.positions[1],
          initialFlipped: true,
          evaluator: evaluate,
          maiaEvaluator: (_, _) async => null,
        ),
      ),
    );
    final source = tester.state(find.byType(ReviewPage));
    final before = await loadActiveSession();
    final originalFen = board(tester).controller.fen;
    await reviewTap(
      tester,
      find.byKey(const ValueKey('analysis-actions-menu')),
    );
    await reviewTap(tester, find.text('Board Editor'));
    await reviewTap(tester, find.byKey(const ValueKey('editor-analyze')));
    await reviewTap(tester, sfRow());
    expect(board(tester).controller.fen, isNot(originalFen));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(BoardEditorPage), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(ReviewPage)), same(source));
    expect(board(tester).controller.fen, originalFen);
    expect(board(tester).orientation, dc.Side.black);
    expect(await loadActiveSession(), before);
    expect(tester.takeException(), isNull);
  });
}
