import 'fixtures/saved_game.dart';
import 'fixtures/view.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/launch_game.dart';
import 'fixtures/widget_actions.dart';

void main() {
  setUp(() {
    // Control/increment cases use an explicit immediate-play preference.
    SharedPreferences.setMockInitialValues({'humanTiming': false});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, (_) async => null);
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, null);
  });

  test(
    'time controls are ordered and existing saved names retain their meaning',
    () {
      expect(TimePreset.values.map((p) => p.label), [
        'Unlimited',
        '1 + 0',
        '2 + 1',
        '3 + 0',
        '3 + 2',
        '5 + 0',
        '5 + 3',
        '10 + 0',
        '10 + 5',
        '15 + 10',
        '30 + 0',
        '30 + 20',
        'Custom',
      ]);
      for (final (name, minutes, increment) in [
        ('bullet', 1, 0),
        ('bulletTwo', 2, 1),
        ('blitzThree', 3, 0),
        ('blitzFiveZero', 5, 0),
        ('blitz', 3, 2),
        ('blitzFive', 5, 3),
        ('rapid', 10, 0),
        ('classical', 15, 10),
        ('rapidFive', 10, 5),
        ('classicalThirty', 30, 0),
        ('classicalThirtyTwenty', 30, 20),
      ]) {
        final preset = TimePreset.values.byName(name);
        expect((preset.minutes, preset.increment), (minutes, increment));
      }
    },
  );

  testWidgets('long dropdown scrolls to 30+20 on a small phone', (
    tester,
  ) async {
    setTestView(tester, const Size(320, 640));
    await tester.pumpWidgetAndSettle(
      MaterialApp(home: GamePage(maiaEvaluator: ControlledMaia().call)),
    );
    final control = find.byType(DropdownButtonFormField<TimePreset>);
    await tester.ensureVisible(control);
    await tester.pumpAndSettle();
    await tester.tapAndSettle(control);
    await tester.scrollUntilVisible(
      find.text('30 + 20'),
      80,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tapAndSettle(find.text('30 + 20').last);
    expect(
      find.byKey(const ValueKey('time-preset-classicalThirtyTwenty')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await disposeGame(tester);
  });

  for (final preset in [
    TimePreset.bulletTwo,
    TimePreset.blitzThree,
    TimePreset.blitzFiveZero,
    TimePreset.rapidFive,
    TimePreset.classicalThirty,
    TimePreset.classicalThirtyTwenty,
  ]) {
    testWidgets(
      '${preset.label} selects, persists, applies increment and restores',
      (tester) async {
        setTestView(tester, const Size(800, 1100));
        final maia = ControlledMaia();
        Future<void> open() async {
          await tester.pumpWidgetAndSettle(
            MaterialApp(
              home: GamePage(
                maiaEvaluator: maia.call,
                clockFactory: () => TestClock(0),
              ),
            ),
          );
        }

        await open();
        await tester.tapAndSettle(
          find.byType(DropdownButtonFormField<TimePreset>),
        );
        await tester.scrollUntilVisible(
          find.text(preset.label),
          80,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.pumpAndSettle();
        await tester.tapAndSettle(find.text(preset.label).last);
        expect(
          (await SharedPreferences.getInstance()).getString(
            maiaTimePresetPreferenceKey,
          ),
          preset.name,
        );
        await disposeGame(tester);
        await open();
        expect(
          find.byKey(ValueKey('time-preset-${preset.name}')),
          findsOneWidget,
        );
        await tester.tapAndSettle(find.widgetWithText(FilledButton, 'Play'));
        var saved = (await loadActiveSession())!;
        expect(saved['timePreset'], preset.name);
        expect(saved['whiteMillis'], preset.minutes * 60000);
        expect(saved['blackMillis'], preset.minutes * 60000);
        await queueMove(tester, 'e2e4');
        saved = (await loadActiveSession())!;
        expect(savedGameMoves(saved), ['e2e4']);
        expect(saved['whiteMillis'], preset.minutes * 60000);
        maia.reply('e7e5');
        await tester.pumpAndSettle();
        expect(
          (await loadActiveSession())!['blackMillis'],
          preset.minutes * 60000 + preset.increment * 1000,
        );
        await disposeGame(tester);
        await open();
        await tester.openRecentGame();
        expect(find.text('e4'), findsOneWidget);
        expect((await loadActiveSession())!['timePreset'], preset.name);
        expect(tester.takeException(), isNull);
        await disposeGame(tester);
      },
    );

    testWidgets('${preset.label} is available in Continue from here', (
      tester,
    ) async {
      await tester.pumpWidgetAndSettle(
        MaterialApp(
          home: AnalysisBoardPage(
            initialSession: AnalysisSession.start(),
            maiaElo: 1600,
            evaluator: (_) async => const StockfishReview(0, 'e2e4'),
            maiaEvaluator: (_, _) async => null,
          ),
        ),
      );
      await tester.tapAndSettle(
        find.byKey(const ValueKey('analysis-actions-menu')),
      );
      await tester.ensureVisible(find.text('Continue from here'));
      await tester.tapAndSettle(find.text('Continue from here'));
      final control = find.byKey(const ValueKey('continuation-time-control'));
      await tester.tapAndSettle(control);
      await tester.scrollUntilVisible(
        find.text(preset.label),
        80,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tapAndSettle(find.text(preset.label).last);
      await tester.tapAndSettle(
        find.byKey(const ValueKey('continuation-start-game')),
      );
      expect(
        tester.widget<GamePage>(find.byType(GamePage)).startingTimePreset,
        preset,
      );
      final saved = (await loadActiveSession())!;
      expect(saved['timePreset'], preset.name);
      expect(saved['blackMillis'], preset.minutes * 60000);
      expect(tester.takeException(), isNull);
      await disposeGame(tester);
    });
  }
}
