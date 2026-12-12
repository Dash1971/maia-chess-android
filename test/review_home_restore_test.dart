import 'fixtures/saved_game.dart';
import 'fixtures/view.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/widget_actions.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, (_) async => null);
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, null);
  });
  for (final mode in ['immediate', 'background-resume', 'appearance-change']) {
    testWidgets('completed game analysis Home: $mode', (tester) async {
      setTestView(tester, const Size(800, 1000));
      SharedPreferences.setMockInitialValues({});
      final session = AnalysisSession.fromPgn('1. f3 e5 2. g4 Qh4# 0-1');
      await ActiveSessionStore.save({
        'type': 'game',
        'pgn': session.pgn,
        'positions': session.positions,
        'uciMoves': session.uciMoves,
        'playerIsWhite': true,
        'timePreset': 'unlimited',
        'clockPaused': true,
      });
      await tester.pumpWidgetAndSettle(
        MaiaChessApp(preferences: await SharedPreferences.getInstance()),
      );
      await tester.openRecentGame();
      await tester.pumpAndSettle();
      await tester.tapAndSettle(
        find.widgetWithText(TextButton, 'Analysis Board'),
      );
      expect(find.byType(ReviewPage), findsOneWidget);
      final checkpoint = (await loadActiveSession())!;
      expect(checkpoint['type'], 'game');
      expect(checkpoint.containsKey('activeGame'), isFalse);
      if (mode == 'appearance-change') {
        final context = tester.element(find.byType(ReviewPage));
        final state = tester.state(find.byType(ReviewPage));
        final appearance = AppAppearanceSettings.maybeOf(context)!;
        for (final theme in [
          const AppAppearance(mode: ThemeMode.light),
          const AppAppearance(systemColors: true, pureBlack: true),
        ]) {
          await appearance.select(theme);
          await tester.pumpAndSettle();
          expect(tester.state(find.byType(ReviewPage)), same(state));
          expect(await loadActiveSession(), checkpoint);
        }
      }
      if (mode == 'background-resume') {
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pumpAndSettle();
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();
      }
      expect(find.byType(ReviewPage), findsOneWidget);
      expect(
        tester.widget<ReviewPage>(find.byType(ReviewPage)).returnToGame,
        false,
      );
      await tester.tapAndSettle(find.byTooltip('Home'));
      expect(find.text('Play'), findsOneWidget);
      expect(find.byKey(const ValueKey('game-home-button')), findsNothing);
      expect((await loadActiveSession())!['pgn'], checkpoint['pgn']);
      expect(
        (await ActiveSessionStore.recent()).single.data['pgn'],
        checkpoint['pgn'],
      );
      await tester.pumpWidgetAndSettle(const SizedBox.shrink());
    });
  }
}
