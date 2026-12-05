import 'fixtures/saved_game.dart';
import 'fixtures/view.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:maia_chess/l10n/app_localizations.dart';
import 'package:maia_chess/src/lichess/widgets/clock.dart';

import 'fixtures/immediate_maia_preferences.dart';
import 'fixtures/launch_game.dart';
import 'fixtures/pump_io.dart';
import 'fixtures/widget_actions.dart';

void main() {
  final dialog = find.byKey(const ValueKey('draw-claim-dialog'));
  Future<void> choose(WidgetTester tester, String label) async {
    await tester.tapAndSettle(
      find.descendant(of: dialog, matching: find.text(label)).last,
    );
  }

  setUp(() async {
    setImmediateMaiaPreferences({});
    await ActiveSessionStore.clear();
  });

  for (final reply in <String?>[null, 'g8h8', 'a7a6']) {
    final replyBeforeClaim = reply != null;
    final zeroingReply = reply == 'a7a6';
    testWidgets(
      'Maia runs while a claim keeps billing through background return; reply=$reply',
      (tester) async {
        final maia = ControlledMaia(), clock = TestClock(0);
        await ActiveSessionStore.save(
          gameRecord(
            pgn: AnalysisSession.fromFen(
              '7k/p7/8/8/8/3Q4/P7/4K3 ${replyBeforeClaim ? 'b - - 98' : 'w - - 99'} 50',
            ).pgn,
          ),
        );
        await tester.pumpWidgetAndSettle(
          MaterialApp(
            home: GamePage(maiaEvaluator: maia.call, clockFactory: () => clock),
          ),
        );
        await tester.openRecentGame();
        await queueMove(tester, 'd3e3');
        if (replyBeforeClaim) maia.reply('h8g8'); // The premove reaches 100.
        await tester.pumpAndSettle();
        final requestCount = replyBeforeClaim ? 2 : 1;
        final humanMillis = replyBeforeClaim ? 7000 : 5000;
        expect(dialog, findsOneWidget);
        expect(maia.requests, hasLength(requestCount));
        final running = (await loadActiveSession())!;
        expect(running['clockPaused'], isFalse);
        expect(running['whiteMillis'], humanMillis);
        expect(running['blackMillis'], 5000);
        clock.milliseconds = 1200;
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          tester
              .widget<Clock>(
                find.descendant(
                  of: find.byKey(const ValueKey('black-clock')),
                  matching: find.byType(Clock),
                ),
              )
              .timeLeft,
          const Duration(milliseconds: 3800),
        );
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();
        expect(dialog, findsOneWidget);
        expect(maia.requests, hasLength(requestCount + 1));
        expect(clock.isRunning, true);
        if (replyBeforeClaim) {
          maia.reply(reply);
          await tester.pumpAndSettle();
          expect(savedGameMoves((await loadActiveSession())!), [
            'h8g8',
            'd3e3',
            reply,
          ]);
          expect(dialog, findsOneWidget);
        }
        // A quiet reply retains eligibility; a pawn reply resets the halfmove clock.
        await choose(tester, 'Claim a draw');
        final saved = (await loadActiveSession())!;
        expect(
          savedGameMoves(saved),
          replyBeforeClaim ? ['h8g8', 'd3e3', reply] : ['d3e3'],
        );
        expect(saved['whiteMillis'], humanMillis);
        expect(saved['blackMillis'], replyBeforeClaim ? 5800 : 3800);
        expect(saved['forcedResult'], zeroingReply ? null : '1/2-1/2');
        expect(clock.isRunning, zeroingReply);
        expect(maia.requests, hasLength(requestCount + 1));
        await disposeGame(tester);
      },
    );
  }

  for (final multiple in [false, true]) {
    for (final penalty in [false, true]) {
      for (final accept in [false, true]) {
        testWidgets(
          'Maia claim precedes premove; accept=$accept stacked=$multiple penalty=$penalty',
          (tester) async {
            setTestView(
              tester,
              multiple ? const Size(840, 480) : const Size(390, 844),
            );
            setImmediateMaiaPreferences({
              'multiplePremoves': multiple,
              'premovePenalty': penalty,
            });
            final maia = ControlledMaia();
            await ActiveSessionStore.save(
              gameRecord(
                pgn: AnalysisSession.fromFen(
                  '7k/8/8/8/8/3Q4/P7/4K3 b - - 99 50',
                ).pgn,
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
            expect(
              find.byKey(const ValueKey('adaptive-game')),
              multiple ? findsOneWidget : findsNothing,
            );
            final thinking = find.text(
              l10n(tester.element(find.byType(GamePage))).maiaIsThinking,
            );
            expect(thinking, findsOneWidget);
            await queueMove(tester, 'a2a3');
            maia.reply('h8g8');
            await tester.pumpAndSettle();
            expect(dialog, findsOneWidget);
            expect(thinking, findsNothing);
            expect(savedGameMoves((await loadActiveSession())!), ['h8g8']);
            await choose(tester, accept ? 'Claim a draw' : 'Continue');
            final saved = await loadActiveSession();
            expect(
              savedGameMoves(saved!),
              accept ? ['h8g8'] : ['h8g8', 'a2a3'],
            );
            expect(maia.requests.length, accept ? 1 : 2);
            expect(saved['forcedResult'], accept ? '1/2-1/2' : null);
            expect(
              saved['whiteMillis'],
              accept
                  ? 5000
                  : penalty
                  ? 6900
                  : 7000,
            );
            expect(saved['blackMillis'], 5000);
            await disposeGame(tester);
          },
        );
      }
    }
  }
  testWidgets('claim over an open game menu precedes the queued premove', (
    tester,
  ) async {
    final maia = ControlledMaia();
    await ActiveSessionStore.save(
      gameRecord(
        pgn: AnalysisSession.fromFen('7k/8/8/8/8/3Q4/P7/4K3 b - - 99 50').pgn,
        preset: 'unlimited',
      ),
    );
    await tester.pumpWidgetAndSettle(
      MaterialApp(
        navigatorObservers: [maiaRouteObserver],
        home: GamePage(maiaEvaluator: maia.call),
      ),
    );
    await tester.openRecentGame();
    await queueMove(tester, 'a2a3');
    await tester.tapAndSettle(find.byKey(const ValueKey('game-actions-menu')));
    maia.reply('h8g8');
    await tester.pumpAndSettle();
    expect(dialog, findsOneWidget);
    expect(savedGameMoves((await loadActiveSession())!), ['h8g8']);
    expect(maia.requests.length, 1);
    await choose(tester, 'Continue');
    expect(savedGameMoves((await loadActiveSession())!), ['h8g8', 'a2a3']);
    expect(maia.requests.length, 2);
    await disposeGame(tester);
  });

  for (final locale in AppLocalizations.supportedLocales) {
    for (final size in [const Size(320, 568), const Size(568, 320)]) {
      testWidgets(
        'claim dialog fits ${locale.languageCode} $size at 200 percent',
        (tester) async {
          setTestView(tester, size);
          final strings = await AppLocalizations.delegate.load(locale);
          await tester.pumpWidgetAndSettle(
            MaterialApp(
              locale: locale,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(2)),
                child: child!,
              ),
              home: const GamePage(
                startingFen: '7k/8/8/8/8/3Q4/P7/4K3 w - - 100 50',
                startingSide: PlayerSide.white,
              ),
            ),
          );
          expect(dialog, findsOneWidget);
          expect(
            find.widgetWithText(FilledButton, strings.claimADraw).hitTestable(),
            findsOneWidget,
          );
          expect(
            find
                .widgetWithText(TextButton, strings.continueAction)
                .hitTestable(),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
          await disposeGame(tester);
        },
      );
    }
  }

  for (final mandatory in [true, false]) {
    testWidgets(
      'restore preserves clocks and ${mandatory ? 'repairs mandatory draw' : 'retains completed old draw'}',
      (tester) async {
        final record = gameRecord(
          pgn:
              AnalysisSession.fromFen(
                '7k/8/8/8/8/3Q4/P7/4K3 w - - ${mandatory ? 150 : 100} 80',
              ).pgn.replaceFirst(
                '[Result "*"]',
                mandatory ? '[Result "*"]' : '[Result "1/2-1/2"]',
              ),
        );
        record['recentState'] = mandatory ? 'active' : 'completed';
        record['savedAt'] = DateTime.now()
            .subtract(const Duration(days: 1))
            .toIso8601String();
        record['clockPaused'] = false;
        await ActiveSessionStore.save(record);
        final maia = ControlledMaia();
        await tester.pumpWidgetAndSettle(
          MaterialApp(home: GamePage(maiaEvaluator: maia.call)),
        );
        await tester.openRecentGame();
        await pumpUntil(
          tester,
          () => find
              .byKey(const ValueKey('game-conclusion-dialog'))
              .evaluate()
              .isNotEmpty,
          reason: 'Restored completed draw did not show its conclusion',
        );
        expect(dialog, findsNothing);
        expect(
          find.byKey(const ValueKey('game-conclusion-dialog')),
          findsOneWidget,
        );
        final saved = await loadActiveSession();
        expect(saved!['whiteMillis'], 5000);
        expect(saved['blackMillis'], 5000);
        expect(saved['pgn'], contains('[Result "1/2-1/2"]'));
        if (mandatory) {
          expect(saved['pgn'], contains('[Termination "75-move rule"]'));
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('game-conclusion-dialog')),
              matching: find.text('75-move rule • Draw.'),
            ),
            findsOneWidget,
          );
        }
        expect(maia.requests, isEmpty);
        await disposeGame(tester);
      },
    );
  }

  for (final playerWhite in [true, false]) {
    testWidgets(
      'restored claim survives focus loss and decline; humanWhite=$playerWhite',
      (tester) async {
        await ActiveSessionStore.save(
          gameRecord(
            pgn: '1. Nf3 Nf6 2. Ng1 Ng8 3. Nf3 Nf6 4. Ng1 Ng8 *',
            preset: 'unlimited',
            playerWhite: playerWhite,
          ),
        );
        final maia = ControlledMaia();
        await tester.pumpWidgetAndSettle(
          MaterialApp(home: GamePage(maiaEvaluator: maia.call)),
        );
        await tester.openRecentGame();
        await pumpUntil(
          tester,
          () => dialog.evaluate().isNotEmpty,
          reason: 'Restored threefold position did not offer its draw claim',
        );
        expect(dialog, findsOneWidget);
        expect(maia.requests, hasLength(playerWhite ? 0 : 1));
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();
        // Returning restarts the canceled request while the claim stays open.
        expect(maia.requests, hasLength(playerWhite ? 0 : 2));
        await choose(tester, 'Continue');
        expect(maia.requests, hasLength(playerWhite ? 0 : 2));
        expect(
          boardOf(tester).controller.game.playerSide.name,
          playerWhite ? 'white' : 'black',
        );
        await tester.tapAndSettle(
          find.byKey(const ValueKey('game-actions-menu')),
        );
        await tester.tapAndSettle(find.text('Claim a draw'));
        await choose(tester, 'Claim a draw');
        final saved = await loadActiveSession();
        expect(saved!['forcedResult'], '1/2-1/2');
        expect(saved['pgn'], contains('[Termination "Threefold repetition"]'));
        expect(find.text('Threefold repetition • Draw.'), findsWidgets);
        await disposeGame(tester);
      },
    );
  }
}
