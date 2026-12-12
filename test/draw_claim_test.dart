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

  for (final premove in [false, true]) {
    for (final accept in [true, false]) {
      testWidgets(
        'the claim popup stops the clock and Maia until answered (D86); premove=$premove accept=$accept',
        (tester) async {
          final maia = ControlledMaia(), clock = TestClock(0);
          await ActiveSessionStore.save(
            gameRecord(
              pgn: AnalysisSession.fromFen(
                '7k/p7/8/8/8/3Q4/P7/4K3 ${premove ? 'b - - 98' : 'w - - 99'} 50',
              ).pgn,
            ),
          );
          await tester.pumpWidgetAndSettle(
            MaterialApp(
              home: GamePage(
                maiaEvaluator: maia.call,
                clockFactory: () => clock,
              ),
            ),
          );
          await tester.openRecentGame();
          await queueMove(tester, 'd3e3');
          if (premove) maia.reply('h8g8'); // The premove reaches 100.
          await tester.pumpAndSettle();
          final requestCount = premove ? 1 : 0;
          final humanMillis = premove ? 7000 : 5000;
          expect(dialog, findsOneWidget);
          expect(maia.requests, hasLength(requestCount));
          expect(clock.isRunning, isFalse);
          final waiting = (await loadActiveSession())!;
          expect(waiting['whiteMillis'], humanMillis);
          expect(waiting['blackMillis'], 5000);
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
            const Duration(milliseconds: 5000),
          );
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.paused,
          );
          await tester.pump();
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          );
          await tester.pumpAndSettle();
          // Coming back leaves the game waiting on the answer.
          expect(dialog, findsOneWidget);
          expect(maia.requests, hasLength(requestCount));
          expect(clock.isRunning, isFalse);
          await choose(tester, accept ? 'Yes' : 'No');
          final saved = (await loadActiveSession())!;
          expect(savedGameMoves(saved), premove ? ['h8g8', 'd3e3'] : ['d3e3']);
          expect(saved['whiteMillis'], humanMillis);
          expect(saved['blackMillis'], 5000);
          if (accept) {
            expect(saved['forcedResult'], '1/2-1/2');
            expect(clock.isRunning, isFalse);
            expect(maia.requests, hasLength(requestCount));
          } else {
            // A decline starts the clock again and Maia thinks.
            expect(saved['forcedResult'], isNull);
            expect(dialog, findsNothing);
            expect(clock.isRunning, isTrue);
            expect(maia.requests, hasLength(requestCount + 1));
          }
          await disposeGame(tester);
        },
      );
    }
  }

  testWidgets('a flag settled by the claim pause opens no popup', (
    tester,
  ) async {
    // Stopping the clock charges the time since the last tick. When that
    // runs Maia's clock out, the game ends on time and the popup must not
    // open over the finished game (Codex review of #510).
    final maia = ControlledMaia(), clock = TestClock(60);
    await ActiveSessionStore.save(
      gameRecord(
        pgn: AnalysisSession.fromFen('7k/p7/8/8/8/3Q4/P7/4K3 w - - 99 50').pgn,
        white: 10000,
        black: 50,
      ),
    );
    await tester.pumpWidgetAndSettle(
      MaterialApp(
        home: GamePage(maiaEvaluator: maia.call, clockFactory: () => clock),
      ),
    );
    await tester.openRecentGame();
    await queueMove(tester, 'd3e3');
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);
    expect((await loadActiveSession())!['forcedResult'], '1-0');
    await disposeGame(tester);
  });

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
            await choose(tester, accept ? 'Yes' : 'No');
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
    await choose(tester, 'No');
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
            find.widgetWithText(TextButton, strings.yes).hitTestable(),
            findsOneWidget,
          );
          expect(
            find.widgetWithText(TextButton, strings.no).hitTestable(),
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
        expect(savedGamePgn(saved), contains('[Result "1/2-1/2"]'));
        if (mandatory) {
          expect(savedGamePgn(saved), contains('[Termination "75-move rule"]'));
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
        // The popup canceled Maia's restored request, and coming back
        // does not start another while it is open (D86).
        expect(maia.requests, hasLength(playerWhite ? 0 : 1));
        await choose(tester, 'No');
        // A decline lets Maia think again.
        expect(maia.requests, hasLength(playerWhite ? 0 : 2));
        expect(
          boardOf(tester).controller.game.playerSide.name,
          playerWhite ? 'white' : 'black',
        );
        await tester.tapAndSettle(
          find.byKey(const ValueKey('game-actions-menu')),
        );
        await tester.tapAndSettle(find.text('Claim a draw'));
        await choose(tester, 'Yes');
        final saved = await loadActiveSession();
        expect(saved!['forcedResult'], '1/2-1/2');
        expect(
          savedGamePgn(saved),
          contains('[Termination "Threefold repetition"]'),
        );
        expect(find.text('Threefold repetition • Draw.'), findsWidgets);
        await disposeGame(tester);
      },
    );
  }

  for (final playerWhite in [true, false]) {
    testWidgets(
      'auto-claim ends a threefold game without the popup (D86); humanWhite=$playerWhite',
      (tester) async {
        setImmediateMaiaPreferences({'autoClaimThreefold': true});
        await ActiveSessionStore.save(
          gameRecord(
            pgn: '1. Nf3 Nf6 2. Ng1 Ng8 3. Nf3 Nf6 4. Ng1 *',
            preset: 'unlimited',
            playerWhite: playerWhite,
          ),
        );
        final maia = ControlledMaia();
        await tester.pumpWidgetAndSettle(
          MaterialApp(home: GamePage(maiaEvaluator: maia.call)),
        );
        await tester.openRecentGame();
        await tester.pumpAndSettle();
        // Black's ...Ng8 makes the third occurrence of the start position.
        if (playerWhite) {
          maia.reply('f6g8');
        } else {
          await queueMove(tester, 'f6g8');
        }
        await tester.pumpAndSettle();
        expect(dialog, findsNothing);
        final saved = (await loadActiveSession())!;
        expect(saved['forcedResult'], '1/2-1/2');
        expect(
          savedGamePgn(saved),
          contains('[Termination "Threefold repetition"]'),
        );
        // Maia is not asked for a reply after the draw.
        expect(maia.requests, hasLength(playerWhite ? 1 : 0));
        await disposeGame(tester);
      },
    );
  }
}
