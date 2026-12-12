import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/src/lichess/widgets/clock.dart';

import 'fixtures/saved_game.dart';

import 'dart:io';

import 'package:chessground/chessground.dart' as cg;
import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/services.dart';
import 'package:maia_chess/main.dart';

import 'fixtures/immediate_maia_preferences.dart';
import 'fixtures/widget_actions.dart';
import 'fixtures/launch_game.dart' show ControlledMaia;

class ManualStopwatch extends Stopwatch {
  int milliseconds = 0;
  @override
  int get elapsedMilliseconds => milliseconds;
  @override
  Duration get elapsed => Duration(milliseconds: milliseconds);
  @override
  void reset() {
    milliseconds = 0;
  }
}

void main() {
  group('Core behavior', () {
    test('offline low-time threshold follows the initial time, including drills', () {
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
    });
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
      testWidgets(
        'clock theme, warning boundary and flag: ${brightness.name}',
        (tester) async {
          await showClock(tester, brightness: brightness, milliseconds: 10001);
          final scheme = Theme.of(tester.element(find.byType(Clock)))
              .colorScheme;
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
            expect(
              background(tester),
              color,
              reason: '$milliseconds / $active',
            );
          }
        },
      );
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
  });
  group('Lifecycle and recovery', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    setUpAll(() async {
      final directory = Platform.environment['MAIA_FONT_DIR'];
      if (directory == null) return;
      for (final (family, path) in [
        ('Roboto', '$directory/Roboto-Regular.ttf'),
        ('MaterialIcons', '$directory/MaterialIcons-Regular.otf'),
        ('LichessIcons', 'assets/fonts/LichessIcons.ttf'),
      ]) {
        final loader = FontLoader(family)
          ..addFont(File(path).readAsBytes().then(ByteData.sublistView));
        await loader.load();
      }
    });
    setUp(() {
      setImmediateMaiaPreferences({});
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, (_) async => null);
    });
    tearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, null),
    );
    testWidgets('a move arriving after flag fall cannot gain an increment', (
      tester,
    ) async {
      final clock = ManualStopwatch();
      final maia = ControlledMaia();
      final session = AnalysisSession.fromPgn('1. e4 *');
      await ActiveSessionStore.save({
        'type': 'game',
        'pgn': session.pgn,
        'positions': session.positions,
        'uciMoves': session.uciMoves,
        'timePreset': 'blitz',
        'whiteMillis': 50,
        'blackMillis': 180000,
        'clockPaused': true,
        'playerIsWhite': true,
      });
      await tester.pumpWidgetAndSettle(
        MaterialApp(
          home: GamePage(clockFactory: () => clock, maiaEvaluator: maia.call),
        ),
      );
      await tester.openRecentGame();
      maia.reply('e7e5');
      await tester.pumpAndSettle();
      expect(clock.isRunning, isTrue);
      clock.milliseconds = 51;
      tester.widget<cg.Chessboard>(find.byType(cg.Chessboard)).onMove!(
        dc.NormalMove.fromUci('g1f3'),
      );
      await tester.pumpAndSettle();
      final saved = await loadActiveSession();
      expect(savedGameMoves(saved!), ['e2e4', 'e7e5']);
      expect(saved['whiteMillis'], 0);
      expect(saved['forcedResult'], '0-1');
    });
    for (final whiteFlags in [true, false]) {
      testWidgets(
        '${whiteFlags ? 'White' : 'Black'} flagging against a bare king draws',
        (tester) async {
          final clock = ManualStopwatch();
          final maia = ControlledMaia();
          final root = whiteFlags
              ? '7k/8/8/8/8/8/P7/K7 w - - 0 1'
              : '7k/7p/8/8/8/8/8/K7 b - - 0 1';
          final session = AnalysisSession.fromPgn(
            '[SetUp "1"]\n[FEN "$root"]\n\n'
            '${whiteFlags ? '1. Kb1' : '1... Kg8'} *',
          );
          await ActiveSessionStore.save({
            'type': 'game',
            'pgn': session.pgn,
            'timePreset': 'blitz',
            'whiteMillis': whiteFlags ? 50 : 180000,
            'blackMillis': whiteFlags ? 180000 : 50,
            'clockPaused': true,
            'playerIsWhite': whiteFlags,
          });
          await tester.pumpWidgetAndSettle(
            MaterialApp(
              home: GamePage(
                clockFactory: () => clock,
                maiaEvaluator: maia.call,
              ),
            ),
          );
          await tester.openRecentGame();
          maia.reply(whiteFlags ? 'h8g8' : 'a1b1');
          await tester.pumpAndSettle();
          expect(clock.isRunning, isTrue);
          clock.milliseconds = 51;
          await tester.pump(const Duration(milliseconds: 200));
          await tester.pumpAndSettle();
          final saved = await loadActiveSession();
          expect(saved!['forcedResult'], '1/2-1/2');
          expect(savedGamePgn(saved), contains('[Result "1/2-1/2"]'));
          expect(saved['statusCode'], 'timeoutInsufficientMaterial');
        },
      );
    }
    test(
      'timeout adjudication distinguishes possible mate from forced mate',
      () {
        for (final (fen, expected) in [
          ('7k/8/8/8/8/8/P7/K7 w - - 0 1', '1/2-1/2'),
          ('7k/7p/8/8/8/8/8/K7 b - - 0 1', '1/2-1/2'),
          ('6nk/8/8/8/8/8/8/KQ6 w - - 0 1', '1/2-1/2'),
          ('6nk/8/8/8/8/8/P7/K7 w - - 0 1', '0-1'),
          ('6bk/8/8/8/8/8/P7/K7 w - - 0 1', '0-1'),
          ('6rk/8/8/8/8/8/8/K7 w - - 0 1', '0-1'),
          ('7k/8/8/8/8/8/8/KR6 b - - 0 1', '1-0'),
        ]) {
          expect(
            timeoutGameResult(dc.Chess.fromSetup(dc.Setup.parseFen(fen))),
            expected,
            reason: fen,
          );
        }
      },
    );
    testWidgets('a future saved timestamp cannot add clock time', (
      tester,
    ) async {
      final clock = ManualStopwatch();
      final session = AnalysisSession.start();
      await ActiveSessionStore.save({
        'type': 'game',
        'pgn': session.pgn,
        'positions': session.positions,
        'uciMoves': <String>[],
        'timePreset': 'blitz',
        'whiteMillis': 1000,
        'blackMillis': 180000,
        'clockPaused': false,
        'savedAt': DateTime.now()
            .add(const Duration(minutes: 1))
            .toUtc()
            .toIso8601String(),
        'playerIsWhite': true,
      });

      await tester.pumpWidgetAndSettle(
        MaterialApp(home: GamePage(clockFactory: () => clock)),
      );
      await tester.openRecentGame();

      expect(find.text('0:01.0'), findsOneWidget);
      expect(find.text('1:01'), findsNothing);
    });
  });
}
