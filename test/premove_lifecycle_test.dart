import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';

import 'fixtures/saved_game.dart';
import 'fixtures/immediate_maia_preferences.dart';
import 'fixtures/launch_game.dart';
import 'fixtures/widget_actions.dart';

void main() {
  for (final state in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ]) {
    for (final penalty in [false, true]) {
      for (final stacked in [false, true]) {
        testWidgets(
          'authorized premove survives $state penalty=$penalty stacked=$stacked',
          (tester) async {
            tester.binding.handleAppLifecycleStateChanged(
              AppLifecycleState.resumed,
            );
            setImmediateMaiaPreferences({
              'premovePenalty': penalty,
              'multiplePremoves': stacked,
            });
            final maia = ControlledMaia();
            await ActiveSessionStore.save(gameRecord(pgn: '1. e4 *'));
            await tester.pumpWidgetAndSettle(
              MaterialApp(
                home: GamePage(
                  maiaEvaluator: maia.call,
                  clockFactory: () => TestClock(0),
                ),
              ),
            );
            await tester.openRecentGame();
            await queueMove(tester, 'g1f3');
            if (stacked) await queueMove(tester, 'f3g5');
            tester.binding.handleAppLifecycleStateChanged(state);
            expect(
              boardOf(tester).controller.game.playerSide.name,
              state == AppLifecycleState.paused ? 'none' : 'white',
            );
            if (state == AppLifecycleState.paused) {
              maia.reply('e7e5'); // The old request must not move while hidden.
              await tester.pump();
              expect(savedGameMoves((await loadActiveSession())!), ['e2e4']);
              tester.binding.handleAppLifecycleStateChanged(
                AppLifecycleState.resumed,
              );
              await tester.pumpAndSettle();
              expect(maia.requests, hasLength(2));
            }
            maia.reply('e7e5');
            await tester.pump();
            await tester.pump();
            final saved = (await loadActiveSession())!;
            expect(savedGameMoves(saved), ['e2e4', 'e7e5', 'g1f3']);
            expect((saved['clockHistory'] as List).last, [
              penalty ? 6900 : 7000,
              5000,
            ]);
            tester.binding.handleAppLifecycleStateChanged(
              AppLifecycleState.resumed,
            );
            await tester.pumpAndSettle();
            if (stacked) {
              maia.reply('a7a6');
              await tester.pumpAndSettle();
              final next = (await loadActiveSession())!;
              expect(savedGameMoves(next), [
                'e2e4',
                'e7e5',
                'g1f3',
                'a7a6',
                'f3g5',
              ]);
              expect((next['clockHistory'] as List).last, [
                penalty ? 8800 : 9000,
                7000,
              ]);
            }
            await disposeGame(tester);
          },
        );
      }
    }
  }
  for (final stacked in [false, true]) {
    for (final penalty in [false, true]) {
      testWidgets(
        'real background retains a premove until the claim choice stacked=$stacked penalty=$penalty',
        (tester) async {
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          );
          setImmediateMaiaPreferences({
            'multiplePremoves': stacked,
            'premovePenalty': penalty,
          });
          final maia = ControlledMaia();
          await ActiveSessionStore.save(
            gameRecord(
              pgn: AnalysisSession.fromFen('7k/8/8/8/8/3Q4/P7/4K3 b - - 99 50')
                  .pgn,
            ),
          );
          await tester.pumpWidgetAndSettle(
            MaterialApp(
              home: GamePage(
                maiaEvaluator: maia.call,
                clockFactory: () => TestClock(0),
              ),
            ),
          );
          await tester.openRecentGame();
          await queueMove(tester, 'a2a3');
          maia.reply('h8g8');
          await tester.pumpAndSettle();
          final dialog = find.byKey(const ValueKey('draw-claim-dialog'));
          expect(dialog, findsOneWidget);
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.paused,
          );
          await tester.pump();
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          );
          await tester.pumpAndSettle();
          await tester.tapAndSettle(
            find.descendant(of: dialog, matching: find.text('Continue')).last,
          );
          final saved = (await loadActiveSession())!;
          expect(savedGameMoves(saved), ['h8g8', 'a2a3']);
          expect((saved['clockHistory'] as List).last, [
            penalty ? 6900 : 7000,
            5000,
          ]);
          expect(maia.requests, hasLength(2));
          await disposeGame(tester);
        },
      );
    }
  }
}
