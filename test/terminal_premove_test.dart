import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';

import 'fixtures/saved_game.dart';
import 'fixtures/pump_io.dart';
import 'fixtures/immediate_maia_preferences.dart';
import 'fixtures/launch_game.dart';
import 'fixtures/widget_actions.dart';

void main() {
  for (final multiple in [false, true]) {
    for (final scenario in [
      ('mate', '8/8/8/8/8/6k1/P3q3/6K1 b - - 0 1', 'e2e1', 'a2a3', '0-1'),
      (
        'stalemate',
        '8/8/8/8/8/p5k1/P3q3/7K b - - 0 1',
        'e2f2',
        'h1g1',
        '1/2-1/2',
      ),
      (
        'seventy-five moves',
        '7k/8/8/8/8/3Q4/P7/4K3 b - - 149 75',
        'h8g8',
        'a2a3',
        '1/2-1/2',
      ),
      (
        'insufficient material',
        '8/8/8/8/8/6k1/5P2/K7 b - - 0 1',
        'g3f2',
        'a1b1',
        '1/2-1/2',
      ),
      ('fivefold', '', 'f6g8', 'e2e4', '1/2-1/2'),
    ]) {
      testWidgets(
        'Maia ${scenario.$1} cancels premoves without invalid feedback, stacked=$multiple',
        (tester) async {
          setImmediateMaiaPreferences({'multiplePremoves': multiple});
          await ActiveSessionStore.clear();
          if (scenario.$1 == 'fivefold') {
            await ActiveSessionStore.save(
              gameRecord(
                pgn: '1. Nf3 Nf6 2. Ng1 Ng8 3. Nf3 Nf6 4. Ng1 Ng8 5. Nf3 Nf6 6. Ng1 Ng8 7. Nf3 Nf6 8. Ng1 *',
                preset: 'unlimited',
              ),
            );
          }
          final maia = ControlledMaia();
          final events = <GameFeedbackEvent>[];
          await tester.pumpWidgetAndSettle(
            MaterialApp(
              home: GamePage(
                startingFen: scenario.$2.isEmpty ? null : scenario.$2,
                startingSide: PlayerSide.white,
                maiaEvaluator: maia.call,
                gameFeedbackPlayer: (event, _, _) async => events.add(event),
              ),
            ),
          );
          if (scenario.$1 == 'fivefold') await tester.openRecentGame();
          await pumpUntil(
            tester,
            () =>
                find.byKey(const ValueKey('game-board')).evaluate().isNotEmpty,
            reason: 'Terminal-move game did not finish restoring',
          );
          await tester.pumpAndSettle();
          if (find
              .byKey(const ValueKey('draw-claim-dialog'))
              .evaluate()
              .isNotEmpty) {
            await tester.tapAndSettle(find.text('No'));
          }
          // The claim popup cancels Maia's restored request and a decline
          // asks again (D86), so count from here.
          final requests = maia.requests.length;
          await queueMove(tester, scenario.$4);
          if (multiple) {
            expect(find.byKey(const ValueKey('premove-queue')), findsOneWidget);
          } else {
            expect(boardOf(tester).controller.premove, isNotNull);
          }
          maia.reply(scenario.$3);
          await tester.pumpAndSettle();
          await tester.pump(const Duration(milliseconds: 600));
          await tester.pumpAndSettle();
          expect(
            maia.requests.length,
            requests,
            reason: 'No inference after a terminal reply',
          );
          expect(find.byKey(const ValueKey('premove-queue')), findsNothing);
          expect(
            find.byKey(const ValueKey('game-conclusion-dialog')),
            findsOneWidget,
          );
          expect(events, isNot(contains(GameFeedbackEvent.invalid)));
          expect(
            events.where((event) => event == GameFeedbackEvent.gameEnd).length,
            1,
          );
          final saved = await loadActiveSession();
          expect(savedGameMoves(saved!), [
            if (scenario.$1 == 'fivefold') ...[
              'g1f3',
              'g8f6',
              'f3g1',
              'f6g8',
              'g1f3',
              'g8f6',
              'f3g1',
              'f6g8',
              'g1f3',
              'g8f6',
              'f3g1',
              'f6g8',
              'g1f3',
              'g8f6',
              'f3g1',
            ],
            scenario.$3,
          ]);
          expect(savedGamePgn(saved), contains('[Result "${scenario.$5}"]'));
          await disposeGame(tester);
        },
      );
    }
  }
}
