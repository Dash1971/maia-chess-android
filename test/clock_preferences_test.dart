import 'fixtures/widget_actions.dart';
import 'fixtures/view.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:maia_chess/l10n/app_localizations.dart';
import 'package:maia_chess/src/lichess/widgets/clock.dart';
import 'package:maia_chess/src/lichess/widgets/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/launch_game.dart' show TestClock, ControlledMaia;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, (_) async => null);
    await ActiveSessionStore.clear();
  });
  tearDown(() async {
    await ActiveSessionStore.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, null);
  });

  Finder setting() => find.byKey(const ValueKey('clock-tenths-setting'));
  Future<void> openSettings(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    double scale = 1,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: const GamePage(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-settings-button')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(setting());
  }

  ClockTenths? selection(WidgetTester tester) {
    final labels = AppLocalizations.of(tester.element(setting()))!;
    return {
      labels.never: ClockTenths.never,
      labels.whenTimeRemainingLessThanTenSeconds: ClockTenths.lessThan10s,
      labels.always: ClockTenths.always,
    }[tester.widget<SettingsListTile>(setting()).settingsValue];
  }

  // Opens the picker from the row and taps [label] inside the dialog.
  Future<void> choose(WidgetTester tester, String label) async {
    await tester.tap(setting());
    await tester.pumpAndSettle();
    final choice = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text(label),
    );
    await tester.ensureVisible(choice);
    await tester.pumpAndSettle();
    await tester.tap(choice);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  }

  testWidgets(
    'tenths choice persists across pages and resets to the upstream default',
    (tester) async {
      SharedPreferences.setMockInitialValues({'clockTenths': 'always'});
      setTestView(tester, const Size(800, 1200));
      await openSettings(tester);
      expect(selection(tester), ClockTenths.always);
      await choose(tester, 'Never');
      expect(selection(tester), ClockTenths.never);
      expect(
        (await SharedPreferences.getInstance()).getString('clockTenths'),
        'never',
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await openSettings(tester);
      expect(selection(tester), ClockTenths.never);
      await tester.ensureVisible(
        find.byKey(const ValueKey('reset-settings-defaults')),
      );
      await tester.tap(find.byKey(const ValueKey('reset-settings-defaults')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('confirm-reset-settings')));
      await tester.pumpAndSettle();
      expect(
        (await SharedPreferences.getInstance()).getString('clockTenths'),
        'lessThan10s',
      );
      await tester.ensureVisible(setting());
      expect(selection(tester), ClockTenths.lessThan10s);
    },
  );

  for (final invalid in ['unknown', 42]) {
    testWidgets('invalid tenths preference falls back safely: $invalid', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'clockTenths': invalid});
      await openSettings(tester);
      expect(selection(tester), ClockTenths.lessThan10s);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('live clock displays each tenth without skipping readings', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'humanTiming': false});
    final watch = TestClock(0);
    final maia = ControlledMaia();
    await ActiveSessionStore.save({
      'type': 'game',
      'recentState': 'incomplete',
      'pgn': '1. e4 *',
      'timePreset': 'blitz',
      'whiteMillis': 1500,
      'blackMillis': 180000,
      'clockPaused': true,
    });
    await tester.pumpWidget(
      MaterialApp(
        home: GamePage(clockFactory: () => watch, maiaEvaluator: maia.call),
      ),
    );
    await tester.pumpAndSettle();
    await tester.openRecentGame();
    maia.reply('e7e5');
    await tester.pumpAndSettle();
    expect(watch.isRunning, isTrue);
    final display = find.descendant(
      of: find.byKey(const ValueKey('white-clock')),
      matching: find.byType(Clock),
    );
    for (final elapsed in [100, 200, 300]) {
      // Each reset-aware watch interval represents another 100 ms.
      watch.milliseconds = 100;
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        tester.widget<Clock>(display).timeLeft.inMilliseconds,
        1500 - elapsed,
      );
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final locale in [const Locale('ja'), const Locale('de')]) {
    for (final size in [const Size(320, 568), const Size(568, 320)]) {
      testWidgets(
        'clock choice is readable and selectable at 200%: $locale $size',
        (tester) async {
          setTestView(tester, size);
          await openSettings(tester, locale: locale, scale: 2);
          final labels = AppLocalizations.of(tester.element(setting()))!;
          await choose(tester, labels.never);
          expect(selection(tester), ClockTenths.never);
          expect(
            (await SharedPreferences.getInstance()).getString('clockTenths'),
            'never',
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
