import 'dart:async';

import 'package:chessground/chessground.dart' as cg;
import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';

import 'fixtures/widget_actions.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, (_) async => null);
  });
  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, null),
  );
  testWidgets(
    'both engines receive only selected history and reject old mode results',
    (tester) async {
      dc.Position game = dc.Chess.initial;
      final prefix = [game.fen];
      game = game.play(game.parseSan('e4')!);
      final fen = game.fen;
      final requests =
          <
            ({int elo, List<String> positions, Completer<List<double>?> reply})
          >[];
      Future<List<double>?> evaluate(List<String> positions, int elo) {
        final reply = Completer<List<double>?>();
        requests.add((elo: elo, positions: List.of(positions), reply: reply));
        return reply.future;
      }

      final source = NativeTree.fromPgn(AnalysisSession.fromFen(fen).pgn);
      Widget page(bool mode) => MaterialApp(
        home: ReviewPage(
          source: source,
          historyPrefix: prefix,
          useMoveHistory: mode,
          playerIsWhite: true,
          maiaElo: 600,
          secondMaiaElo: 700,

          onHome: () => true,
          evaluator: (_) async => const StockfishReview(0, 'e7e5'),
          maiaPolicyEvaluator: evaluate,
        ),
      );
      await tester.pumpWidgetAndSettle(page(false));
      expect(requests.map((r) => r.elo), [600, 700]);
      expect(
        requests.every(
          (r) => r.positions.length == 2 && r.positions.last == fen,
        ),
        isTrue,
      );
      await tester.pumpWidgetAndSettle(page(true));
      expect(requests, hasLength(4));
      List<double> policy(String move) {
        final result = List<double>.filled(4352, -10);
        result[MaiaEncoding.moveIndex(move, true)] = 10;
        return result;
      }

      for (final r in requests.skip(2)) {
        r.reply.complete(policy('e7e5'));
      }
      await tester.pumpAndSettle();
      for (final r in requests.take(2)) {
        r.reply.complete(policy('d7d5'));
      }
      await tester.pumpAndSettle();
      final rows = [
        find.byKey(const ValueKey('maia-engine-line')),
        find.byKey(const ValueKey('second-maia-engine-line')),
      ];
      for (final row in rows) {
        final text = tester
            .widgetList<RichText>(
              find.descendant(of: row, matching: find.byType(RichText)),
            )
            .map((widget) => widget.text.toPlainText())
            .join(' ');
        expect(text, contains('e5'));
        expect(text, isNot(contains('d5')));
      }
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'transposed variations use separate history and continuation follows selected branch',
    (tester) async {
      final histories = <List<String>>[];
      final transposedReplies = <Completer<String?>>[];
      await tester.pumpWidgetAndSettle(
        MaterialApp(
          home: ReviewPage(
            source: NativeTree.fromPgn('*'),
            playerIsWhite: true,
            useMoveHistory: true,

            onHome: () => true,
            evaluator: (_) async => const StockfishReview(0, ''),
            maiaEvaluator: (positions, _) async {
              histories.add(List.of(positions));
              if (positions.length == 5) {
                final reply = Completer<String?>();
                transposedReplies.add(reply);
                return reply.future;
              }
              dc.Position game = dc.Chess.fromSetup(
                dc.Setup.parseFen(positions.last),
              );
              final move = standardLegalMoves(game).first;
              return standardUci(game, move);
            },
          ),
        ),
      );
      Future<void> move(String uci) async {
        tester.widget<cg.Chessboard>(find.byType(cg.Chessboard)).onMove!(
          dc.NormalMove.fromUci(uci),
        );
        await tester.pumpAndSettle();
      }

      for (final uci in ['g1f3', 'g8f6', 'f3g1', 'f6g8']) {
        await move(uci);
      }
      final first = List<String>.of(histories.last);
      for (var i = 0; i < 4; i++) {
        await tester.ensureVisible(find.byTooltip('Previous move'));
        await tester.tapAndSettle(find.byTooltip('Previous move'));
      }
      for (final uci in ['b1c3', 'b8c6', 'c3b1', 'c6b8']) {
        await move(uci);
      }
      final second = histories.last;
      expect(first.last, second.last);
      expect(first, hasLength(5));
      expect(second, hasLength(5));
      expect(first[1], isNot(second[1]));
      expect(
        MaiaEncoding.historyKey(first, useMoveHistory: true),
        isNot(MaiaEncoding.historyKey(second, useMoveHistory: true)),
      );
      expect(transposedReplies, hasLength(2));
      transposedReplies.last.complete('e2e4');
      await tester.pumpAndSettle();
      transposedReplies.first.complete('d2d4');
      await tester.pumpAndSettle();
      final row = find.byKey(const ValueKey('maia-engine-line'));
      expect(
        find.descendant(of: row, matching: find.text('e4')),
        findsOneWidget,
      );
      expect(find.descendant(of: row, matching: find.text('d4')), findsNothing);
      // The completed first branch must never leak into the selected second one.
      expect(second, isNot(contains(first[1])));
      await tester.tapAndSettle(find.byTooltip('Menu'));
      await tester.tapAndSettle(find.text('Continue from here'));
      await tester.tapAndSettle(
        find.byKey(const ValueKey('continuation-start-game')),
      );
      final continuation = tester.widget<GamePage>(find.byType(GamePage));
      expect(continuation.startingPositionHistory, second);
      expect(continuation.startingUseMoveHistory, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
