import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/src/lichess/widgets/clock.dart';

void main() {
  test(
    'offline low-time threshold follows the initial time, including drills',
    () {
      for (final (seconds, threshold) in [
        (30, 10),
        (60, 10),
        (79, 10),
        (80, 10),
        (90, 11),
        (180, 22),
        (300, 37),
        (480, 60),
        (3600, 60),
      ]) {
        expect(clockEmergencyThreshold(seconds), Duration(seconds: threshold));
      }
      // A three-minute drill gives Maia 30 additional seconds. Each clock uses
      // its own allowance, rather than sharing the human's warning threshold.
      expect(clockEmergencyThreshold(180), const Duration(seconds: 22));
      expect(clockEmergencyThreshold(210), const Duration(seconds: 26));
    },
  );

  Future<void> showClock(
    WidgetTester tester, {
    int milliseconds = 9000,
    bool active = true,
    ClockTenths? tenths,
    Brightness brightness = Brightness.dark,
    Duration threshold = const Duration(seconds: 10),
    double scale = 1,
    double width = 120,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.green,
            brightness: brightness,
          ),
        ),
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: Center(
              child: SizedBox(
                width: width,
                child: Clock(
                  timeLeft: Duration(milliseconds: milliseconds),
                  active: active,
                  clockTenths: tenths,
                  emergencyThreshold: threshold,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String display(WidgetTester tester) => tester
      .widget<Text>(
        find.descendant(of: find.byType(Clock), matching: find.byType(Text)),
      )
      .textSpan!
      .toPlainText();

  Color background(WidgetTester tester) =>
      (tester
                  .widget<Container>(
                    find
                        .descendant(
                          of: find.byType(Clock),
                          matching: find.byType(Container),
                        )
                        .first,
                  )
                  .decoration!
              as BoxDecoration)
          .color!;

  for (final brightness in Brightness.values) {
    testWidgets('clock theme, warning boundary and flag: ${brightness.name}', (
      tester,
    ) async {
      await showClock(tester, brightness: brightness, milliseconds: 10001);
      final scheme = Theme.of(tester.element(find.byType(Clock))).colorScheme;
      final style = ClockStyle.defaultStyle(brightness, scheme);
      expect(background(tester), style.activeBackgroundColor);
      for (final (milliseconds, active, color) in [
        (10001, false, style.backgroundColor),
        (10000, true, style.emergencyBackgroundColor),
        (
          10000,
          false,
          style.emergencyBackgroundColor.withValues(
            alpha: style.emergencyBackgroundColor.a * .5,
          ),
        ),
        (0, false, style.emergencyBackgroundColor),
      ]) {
        await showClock(
          tester,
          brightness: brightness,
          milliseconds: milliseconds,
          active: active,
        );
        expect(background(tester), color, reason: '$milliseconds / $active');
      }
    });
  }

  testWidgets('tenths preferences, hours and paused subsecond display', (
    tester,
  ) async {
    // Clock display cases from Lichess Mobile d675ab8 test/widgets/clock_test.dart
    // (GPL-3.0), plus Maia's exact rounding and ten-second boundary cases.
    for (final (milliseconds, active, tenths, expected) in [
      (9999, true, null, '0:09.9'),
      (10000, true, null, '0:10'),
      (12345, true, ClockTenths.always, '0:12.3'),
      (3600123, true, ClockTenths.always, '1:00:00'),
      (999, false, null, '0:00.99'),
      (999, false, ClockTenths.never, '0:00'),
      (1000, true, null, '0:01.0'),
      (988, false, null, '0:00.98'),
      (11000, true, null, '0:11'),
      (11000, true, ClockTenths.never, '0:11'),
      (1000, true, ClockTenths.never, '0:01'),
      (11000, true, ClockTenths.always, '0:11.0'),
      (1000, true, ClockTenths.always, '0:01.0'),
      (3599000, true, ClockTenths.always, '59:59.0'),
      (3601000, true, ClockTenths.always, '1:00:01'),
    ]) {
      await showClock(
        tester,
        milliseconds: milliseconds,
        active: active,
        tenths: tenths,
      );
      expect(
        display(tester),
        expected,
        reason: '$milliseconds / $active / $tenths',
      );
    }
  });

  testWidgets('large text stays on one line within a narrow player row', (
    tester,
  ) async {
    await showClock(
      tester,
      milliseconds: 3599999,
      tenths: ClockTenths.always,
      scale: 3,
      width: 68,
    );
    expect(tester.takeException(), isNull);
    expect(display(tester), '59:59.9');
    final text = tester.widget<Text>(
      find.descendant(of: find.byType(Clock), matching: find.byType(Text)),
    );
    expect(text.maxLines, 1);
    expect(text.softWrap, false);
    expect(
      MediaQuery.textScalerOf(tester.element(find.byType(Text))).scale(10),
      closeTo(19.4, 0.0001),
    );
  });
}
