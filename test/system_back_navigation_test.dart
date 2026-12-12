import 'fixtures/saved_game.dart';
import 'fixtures/widget_actions.dart';
import 'fixtures/view.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:maia_chess/l10n/app_localizations.dart';

import 'fixtures/launch_game.dart';
import 'fixtures/immediate_maia_preferences.dart';

Future<void> _gesture(WidgetTester tester, String method) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/backgesture',
    const StandardMethodCodec().encodeMethodCall(
      MethodCall(
        method,
        method == 'startBackGesture'
            ? <String, dynamic>{
                'touchOffset': <double>[0, 300],
                'progress': 0.0,
                'swipeEdge': 0,
              }
            : null,
      ),
    ),
    (_) {},
  );
}

void main() {
  group('Core behavior', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    final platformCalls = <MethodCall>[];
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      platformCalls.clear();
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        platformCalls.add(call);
        return null;
      });
      messenger.setMockMethodCallHandler(maiaEngineChannel, (_) async => null);
    });
    tearDown(() {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
      messenger.setMockMethodCallHandler(maiaEngineChannel, null);
    });
    Future<void> mount(WidgetTester tester) async {
      setTestView(tester, const Size(800, 1000));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpWidget(
        MaiaChessApp(preferences: await SharedPreferences.getInstance()),
      );
      await tester.pumpAndSettle();
    }

    void expectAppHandlesBack() {
      expect(
        platformCalls
            .where(
              (call) =>
                  call.method == 'SystemNavigator.setFrameworkHandlesBack',
            )
            .last
            .arguments,
        isTrue,
      );
    }

    void expectNoExit() => expect(
      platformCalls.where((call) => call.method == 'SystemNavigator.pop'),
      isEmpty,
    );
    for (final predictive in [false, true]) {
      final mode = predictive ? 'predictive gesture' : 'system Back';
      Future<void> back(WidgetTester tester) async {
        if (predictive) {
          await _gesture(tester, 'startBackGesture');
          await _gesture(tester, 'commitBackGesture');
        } else {
          await tester.binding.handlePopRoute();
        }
        await tester.pumpAndSettle();
      }

      for (final screen in ['Settings', 'Recent games']) {
        testWidgets('$mode returns from $screen to Home', (tester) async {
          await mount(tester);
          await tester.tap(
            screen == 'Settings'
                ? find.byKey(const ValueKey('home-settings-button'))
                : find.text('Recent games'),
          );
          await tester.pumpAndSettle();
          expectAppHandlesBack();
          await back(tester);
          expect(find.text('Play'), findsOneWidget);
          expectNoExit();
        });
      }

      for (final state in ['fresh', 'unfinished', 'completed']) {
        final finished = state == 'completed';
        testWidgets('$mode from $state game', (tester) async {
          final session = AnalysisSession.fromPgn(
            finished
                ? '1. f3 e5 2. g4 Qh4# 0-1'
                : state == 'fresh'
                ? '*'
                : '1. e4 e5 *',
          );
          if (state != 'fresh') {
            await ActiveSessionStore.save({
              'type': 'game',
              'pgn': session.pgn,
              'positions': session.positions,
              'uciMoves': session.uciMoves,
              'playerIsWhite': true,
              'timePreset': 'unlimited',
              'clockPaused': true,
            });
          }
          await mount(tester);
          if (state == 'fresh') {
            await tester.tapAndSettle(
              find.byKey(const ValueKey('home-start-game')),
            );
          } else {
            await tester.openRecentGame();
            await tester.pumpAndSettle();
          }
          if (finished) {
            expect(
              find.byKey(const ValueKey('game-conclusion-dialog')),
              findsOneWidget,
            );
            // The conclusion is a separate route: Back dismisses it first.
            await back(tester);
          }
          await back(tester);
          expectNoExit();
          if (state == 'unfinished') {
            expect(find.text('Leave current game?'), findsOneWidget);
            // Cancel the confirmation without leaving the game.
            await back(tester);
            expect(
              find.byKey(const ValueKey('game-home-button')),
              findsOneWidget,
            );
            expect(await loadActiveSession(), isNotNull);
            await back(tester);
            await tester.tap(find.widgetWithText(TextButton, 'Yes'));
            await tester.pumpAndSettle();
          }
          if (state != 'fresh') {
            expect(find.byType(RecentGamesPage), findsOneWidget);
            await back(tester);
          }
          expect(find.text('Play'), findsOneWidget);
          expect(find.text('Leave current game?'), findsNothing);
          final saved = await loadActiveSession();
          final recent = await ActiveSessionStore.recent();
          expect(recent, state == 'fresh' ? isEmpty : hasLength(1));
          expect(saved, state == 'fresh' ? isNull : recent.single.data);
          expectNoExit();
        });
      }
    }
    testWidgets('system Back at Home retains Android exit behavior', (
      tester,
    ) async {
      await mount(tester);
      await tester.binding.handlePopRoute();
      expect(
        platformCalls.where((call) => call.method == 'SystemNavigator.pop'),
        hasLength(1),
      );
    });
  });
  group('Game interaction', () {
    setUp(() {
      setImmediateMaiaPreferences({});

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {}
            return null;
          });
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, (_) async => null);
    });
    tearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, null),
    );
    testWidgets('Back cancels promotion before asking to leave the game', (
      tester,
    ) async {
      await ActiveSessionStore.clear();
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: GamePage(
            startingFen: '7k/P7/8/8/8/8/8/7K w - - 0 1',
            startingSide: PlayerSide.white,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final fen = boardOf(tester).controller.fen;
      await queueMove(tester, 'a7a8');
      expect(boardOf(tester).controller.pendingPromotion, isNotNull);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(boardOf(tester).controller.pendingPromotion, isNull);
      expect(boardOf(tester).controller.fen, fen);
      expect(find.text('Leave current game?'), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Leave current game?'), findsOneWidget);
      await tester.tap(find.text('No'));
      await tester.pumpAndSettle();
      await disposeGame(tester);
    });
  });
}
