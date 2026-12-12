import 'fixtures/platform_plugins.dart';
import 'fixtures/saved_game.dart';

import 'dart:async';

import 'package:chessground/chessground.dart' as cg;
import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/material.dart';
import 'package:dartchess/dartchess.dart' as chess_types;
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:maia_chess/l10n/app_localizations.dart';
import 'package:maia_chess/src/lichess/widgets/clock.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'drill_board_interaction_test.dart' show DrillBoardFixture;
import 'fixtures/immediate_maia_preferences.dart';
import 'human_timing_test.dart' show SequenceRandom;
import 'fixtures/launch_game.dart' show ControlledMaia;
import 'endgame_drill_controller_test.dart'
    show MemoryDrillStore, FixedPositions, ManualWatch, policy;

Future<void> menu(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('game-actions-menu')));
  await tester.pumpAndSettle();
}

Future<void> action(WidgetTester tester, String label) async {
  await menu(tester);
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

/// Resigns the drill and waits for the result dialog, where Save is offered.
Future<void> resignDrill(WidgetTester tester) async {
  final s = AppLocalizations.of(tester.element(find.byType(GamePage)))!;
  await action(tester, s.resign);
  await tester.tap(find.widgetWithText(TextButton, s.yes));
  await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 1600));
  await tester.pumpAndSettle();
}

Future<void> saveFromResult(WidgetTester tester) async {
  final s = AppLocalizations.of(tester.element(find.byType(GamePage)))!;
  await tester.tap(find.text(s.drillSaveGame));
  await tester.pumpAndSettle();
}

bool _inactiveClocks(WidgetTester tester) => tester
    .widgetList<Clock>(find.byType(Clock))
    .every((clock) => !clock.active);

String clockText(WidgetTester tester, String side) => tester
    .widget<Text>(
      find.descendant(
        of: find.byKey(ValueKey('$side-clock')),
        matching: find.byType(Text),
      ),
    )
    .textSpan!
    .toPlainText();

void main() {
  testWidgets('drill pacing uses Maia allowance across the 2+1 boundary', (
    tester,
  ) async {
    setImmediateMaiaPreferences({'humanTiming': true});
    Duration? requested;
    final gate = Completer<void>();
    final f = DrillBoardFixture(
      white: true,
      seconds: 120,
      increment: 1,
      timingRandom: SequenceRandom([1, 0, .5]),
      delay: (value) {
        requested = value;
        return gate.future;
      },
    );
    await f.mount(tester, const Size(390, 844));
    Clock clock(String side) => tester.widget<Clock>(
      find.descendant(
        of: find.byKey(ValueKey('$side-clock')),
        matching: find.byType(Clock),
      ),
    );
    expect(clock('white').emergencyThreshold, const Duration(seconds: 15));
    expect(clock('black').emergencyThreshold, const Duration(seconds: 18));
    await f.move(tester, 'd3d4');
    f.maia.reply('a7a6');
    await tester.pumpAndSettle();
    // Maia's extra 30 seconds selects the middle range, not human's bullet range.
    expect(requested, const Duration(milliseconds: 1237));
    expect(f.controller.moves, ['d3d4']);
    gate.complete();
    await tester.pumpAndSettle();
    expect(f.controller.moves, ['d3d4', 'a7a6']);
    await f.close(tester);
  });

  testWidgets('drill uses regular history navigation and board flip', (
    tester,
  ) async {
    setImmediateMaiaPreferences({});
    final f = DrillBoardFixture(white: true);
    await f.mount(tester, const Size(390, 844));
    await f.move(tester, 'd3d4');
    await f.reply(tester, 'a7a6');
    await f.move(tester, 'd4d5');
    await f.reply(tester, 'a6a5');
    final played = List<String>.of(f.controller.moves);
    await tester.tap(find.byKey(const ValueKey('game-previous-move-button')));
    await tester.pumpAndSettle();
    expect(f.board(tester).controller.fen, f.controller.history[3]);
    expect(f.board(tester).controller.game.playerSide, cg.PlayerSide.none);
    await tester.longPress(
      find.byKey(const ValueKey('game-previous-move-button')),
    );
    await tester.pumpAndSettle();
    expect(f.board(tester).controller.fen, f.controller.history.first);
    await tester.longPress(find.byKey(const ValueKey('game-next-move-button')));
    await tester.pumpAndSettle();
    expect(f.board(tester).controller.fen, f.controller.fen);
    await action(tester, 'Flip board');
    expect(f.board(tester).orientation, dc.Side.black);
    expect(f.controller.moves, played);
    await f.close(tester);
  });

  testWidgets('drill menu keeps billing elapsed time', (tester) async {
    setImmediateMaiaPreferences({});
    final f = DrillBoardFixture(white: true);
    await f.mount(tester, const Size(390, 844));
    await f.move(tester, 'd3d4');
    await f.reply(tester, 'a7a6');
    await menu(tester);
    expect(f.controller.paused, false);
    f.watches.first.millis = 1200;
    await tester.pump(const Duration(milliseconds: 200));
    expect(clockText(tester, 'white'), '0:28');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(f.controller.paused, false);
    await f.close(tester);
  });

  testWidgets('drill menu permits Maia work and queued premoves', (
    tester,
  ) async {
    setImmediateMaiaPreferences({});
    final f = DrillBoardFixture(white: true);
    await f.mount(tester, const Size(390, 844));
    await f.move(tester, 'd3d4');
    await f.move(tester, 'd4d5'); // Queue a premove before opening Menu.
    await menu(tester);
    expect(f.board(tester).controller.premove?.uci, 'd4d5');
    expect(f.controller.paused, false);
    f.maia.reply('a7a6');
    await tester.pumpAndSettle();
    expect(f.controller.moves, ['d3d4', 'a7a6', 'd4d5']);
    expect(f.maia.requests, hasLength(2));
    expect(_inactiveClocks(tester), isFalse);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await f.close(tester);
  });

  testWidgets('closing a drill menu preserves an already paused failure', (
    tester,
  ) async {
    setImmediateMaiaPreferences({});
    final f = DrillBoardFixture(white: true);
    await f.mount(tester, const Size(390, 844));
    await f.move(tester, 'd3d4');
    f.maia.requests.last.$2.completeError(StateError('inference failure'));
    await tester.pumpAndSettle();
    expect(f.controller.paused, true);
    await menu(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(f.controller.paused, true);
    expect(f.maia.requests, hasLength(1));
    expect(_inactiveClocks(tester), isTrue);
    await f.close(tester);
  });

  testWidgets('new position from a drill menu stays in free inspection', (
    tester,
  ) async {
    setImmediateMaiaPreferences({});
    final f = DrillBoardFixture(white: true, increment: 2);
    await f.mount(tester, const Size(390, 844));
    await f.move(tester, 'd3d4');
    await f.reply(tester, 'a7a6');
    final before = f.controller.attemptId;
    await action(
      tester,
      AppLocalizations.of(tester.element(find.byType(GamePage)))!
          .drillNewPosition,
    );
    expect(f.controller.busy, true);
    f.maia.requests.last.$2.complete(policy());
    await tester.pumpAndSettle();
    expect(f.controller.attemptId, isNot(before));
    expect(f.controller.moves, isEmpty);
    expect(f.controller.clockActivated, false);
    expect(f.controller.remainingMillis, 30000);
    expect(f.controller.maiaRemainingMillis, 60000);
    expect(_inactiveClocks(tester), isTrue);
    expect(find.text('Move to start'), findsOneWidget);
    await f.close(tester);
  });

  testWidgets(
    'temporary inactivity keeps clock billing and shares wake-lock behavior',
    (tester) async {
      setImmediateMaiaPreferences({});
      final wake = <bool>[];
      installPlatformActions((call) async {
        if (call.method == 'toggle') {
          wake.add((call.arguments as Map)['enabled'] as bool);
        }
        return null;
      });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(maiaEngineChannel, null),
      );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      final f = DrillBoardFixture(white: true);
      await f.mount(tester, const Size(390, 844));
      await f.move(tester, 'd3d4');
      await f.reply(tester, 'a7a6');
      expect(wake.last, true);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pumpAndSettle();
      expect(f.controller.paused, false);
      expect(wake.last, false);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(wake.last, true);
      f.watches.first.millis = 1200;
      await tester.pump(const Duration(milliseconds: 200));
      expect(clockText(tester, 'white'), '0:28');
      // Review keeps the screen on, and the live game keeps it on after,
      // with the device's batched focus reports (D73).
      final visibility = VisibilityDetectorController.instance;
      visibility.updateInterval = const Duration(milliseconds: 500);
      addTearDown(() => visibility.updateInterval = Duration.zero);
      await action(
        tester,
        AppLocalizations.of(tester.element(find.byType(GamePage)))!
            .analysisBoard,
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(ReviewPage), findsOneWidget);
      expect(wake.last, true);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(ReviewPage), findsNothing);
      expect(wake.last, true);
      visibility.updateInterval = Duration.zero;
      await f.close(tester);
      expect(wake.last, false);
    },
  );

  testWidgets(
    'takeback refunds neither elapsed time nor increments or inspection',
    (tester) async {
      setImmediateMaiaPreferences({});
      final f = DrillBoardFixture(white: true, increment: 2);
      await f.mount(tester, const Size(390, 844));
      await f.move(tester, 'd3d4');
      await f.reply(tester, 'a7a6');
      f.watches.first.millis = 1500;
      await tester.pump(const Duration(milliseconds: 200));
      await action(
        tester,
        AppLocalizations.of(tester.element(find.byType(GamePage)))!
            .takeBackMove,
      );
      expect(f.controller.moves, isEmpty);
      expect(f.controller.remainingMillis, 28500);
      expect(f.controller.maiaRemainingMillis, 62000);
      expect(f.controller.clockActivated, true);
      expect(find.text('Move to start'), findsNothing);
      await f.close(tester);
    },
  );

  testWidgets(
    'analysis uses analysis preferences and returns to running play',
    (tester) async {
      MaiaInferenceQueue.resetForTesting();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, (_) async => null);
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(maiaEngineChannel, null),
      );
      setImmediateMaiaPreferences({
        'analysisElo': 1800,
        secondMaiaEnabledPreferenceKey: true,
        secondMaiaEloPreferenceKey: 2400,
        gameAnalysisQualityPreferenceKey: 'balanced',
      });
      final f = DrillBoardFixture(white: true);
      await f.mount(tester, const Size(390, 844));
      await f.move(tester, 'd3d4');
      await f.reply(tester, 'a7a6');
      await action(
        tester,
        AppLocalizations.of(tester.element(find.byType(GamePage)))!
            .analysisBoard,
      );
      final review = tester.widget<ReviewPage>(find.byType(ReviewPage));
      expect(review.maiaElo, 1800);
      expect(review.secondMaiaElo, 2400);
      expect(review.gameAnalysisQuality, GameAnalysisQuality.balanced);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(_inactiveClocks(tester), isFalse);
      expect(f.controller.pgn, contains('[%clk '));
      await f.close(tester);
    },
  );

  testWidgets(
    'retry clears history without animating pieces from the previous board',
    (tester) async {
      setImmediateMaiaPreferences({});
      final f = DrillBoardFixture(white: true);
      await f.mount(tester, const Size(390, 844));
      await f.move(tester, 'd3d4');
      await f.reply(tester, 'a7a6');
      final controller = f.board(tester).controller;
      final animationFrames = <bool>[];
      void record() => animationFrames.add(
        // Observe renderer frames to catch transient reset animations.
        // ignore: invalid_use_of_internal_member
        controller.translatingPiecesNotifier.value.isNotEmpty,
      );
      controller.addListener(record);
      await action(tester, 'Retry');
      expect(f.controller.busy, true);
      f.maia.reply('d3d4'); // Complete the new root's warmup.
      await tester.pumpAndSettle();
      expect(f.controller.moves, isEmpty);
      expect(f.controller.clockActivated, false);
      expect(animationFrames.every((moving) => !moving), true);
      controller.removeListener(record);
      await f.close(tester);
    },
  );
  testWidgets('inspection stops both clocks until the first legal move', (
    tester,
  ) async {
    setImmediateMaiaPreferences({});
    final f = DrillBoardFixture(white: true, increment: 2);
    await f.mount(tester, const Size(390, 844));
    final clocks = tester.widgetList<Clock>(find.byType(Clock)).toList();
    expect(clocks, hasLength(2));
    expect(clocks.every((clock) => !clock.active), isTrue);
    for (final watch in f.watches) {
      watch.millis = 300000;
    }
    await tester.pump(const Duration(seconds: 5));
    expect(clockText(tester, 'white'), '0:30');
    expect(clockText(tester, 'black'), '1:00');
    expect(f.controller.clockActivated, false);
    await f.move(tester, 'd3d4');
    expect(f.controller.clockActivated, true);
    expect(f.controller.remainingMillis, 30000);
    await f.close(tester);
  });

  testWidgets(
    'ordinary recovery is untouched; only explicit Save adds a drill',
    (tester) async {
      setImmediateMaiaPreferences({});
      await ActiveSessionStore.clear();
      await ActiveSessionStore.save({
        'type': 'game',
        'pgn': '1. e4 *',
        'elo': 1400,
      });
      final before = await loadActiveSession();
      final f = DrillBoardFixture(white: true);
      await f.mount(tester, const Size(390, 844));
      await f.move(tester, 'd3d4');
      await f.reply(tester, 'a7a6');
      expect(await loadActiveSession(), before);
      expect(f.store.archives, isEmpty);
      await resignDrill(tester);
      expect(f.store.archives, isEmpty);
      await saveFromResult(tester);
      expect(f.store.archives.length, 1);
      expect(f.store.archives.values.single['pgn'], contains('[%clk '));
      expect(await loadActiveSession(), before);
      await f.close(tester);
    },
  );

  testWidgets(
    'failed live checkpoint retries the new position, not the old disk record',
    (tester) async {
      setImmediateMaiaPreferences({});
      final f = DrillBoardFixture(white: true);
      await f.mount(tester, const Size(390, 844));
      await f.move(tester, 'd3d4');
      await f.reply(tester, 'a7a6');
      f.store.fail = true;
      await f.move(tester, 'd4d5');
      expect(f.controller.moves, ['d3d4', 'a7a6', 'd4d5']);
      expect(f.controller.problem, DrillProblem.storage);
      f.store.fail = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(f.controller.problem, isNull);
      expect((f.store.data!['game'] as Map)['uciMoves'], [
        'd3d4',
        'a7a6',
        'd4d5',
      ]);
      expect(f.board(tester).controller.fen, f.controller.fen);
      await f.close(tester);
    },
  );

  for (final maiaFlags in [true, false]) {
    testWidgets(
      'drill timeout uses the regular delayed feedback, Maia flags=$maiaFlags',
      (tester) async {
        setImmediateMaiaPreferences({});
        final watches = <ManualWatch>[];
        final c = EndgameDrillController(
          store: MemoryDrillStore(),
          positions: FixedPositions(),
          evaluator: (_, _) async => policy(),
        );
        addTearDown(c.dispose);
        await c.newPosition(
          const DrillConfig(kind: EndgameKind.queen, seconds: 1),
        );
        final maia = ControlledMaia(), events = <GameFeedbackEvent>[];
        await tester.pumpWidget(
          MaterialApp(
            home: GamePage(
              drill: c,
              maiaEvaluator: maia.call,
              clockFactory: () {
                final clock = ManualWatch();
                watches.add(clock);
                return clock;
              },
              gameFeedbackPlayer: (event, _, _) async => events.add(event),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final board = tester.widget<cg.Chessboard>(find.byType(cg.Chessboard));
        board.onMove!(chess_types.NormalMove.fromUci('e1d2'));
        await tester.pumpAndSettle();
        if (!maiaFlags) {
          maia.reply('h8g8');
          await tester.pumpAndSettle();
        }
        for (final watch in watches) {
          watch.millis = 40000;
        }
        if (maiaFlags) {
          await tester.pump(const Duration(milliseconds: 200));
        } else {
          // A legal move arriving at the instant of flagging must not be
          // treated as an illegal move or receive its sound/haptic.
          board.onMove!(chess_types.NormalMove.fromUci('d2c3'));
          await tester.pump();
        }
        expect(events, isNot(contains(GameFeedbackEvent.invalid)));
        expect(events.where((e) => e == GameFeedbackEvent.gameEnd), isEmpty);
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pumpAndSettle();
        expect(events.where((e) => e == GameFeedbackEvent.gameEnd).length, 1);
        if (maiaFlags) {
          maia.reply('h8g8');
          await tester.pumpAndSettle();
        }
        expect(events, isNot(contains(GameFeedbackEvent.invalid)));
        expect(c.moves.length, maiaFlags ? 1 : 2);
        expect(
          c.result,
          maiaFlags ? '1-0' : '1/2-1/2',
        ); // Bare king cannot win on time.
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
      },
    );
  }
  for (final multiple in [false, true]) {
    for (final mandatory in [false, true]) {
      testWidgets(
        'Maia draw in a drill never executes the queued move, stacked=$multiple mandatory=$mandatory',
        (tester) async {
          setImmediateMaiaPreferences({'multiplePremoves': multiple});
          final f = DrillBoardFixture(
            white: true,
            rootFen: '8/p7/7k/8/8/3Q4/8/4K3 w - - ${mandatory ? 148 : 98} 80',
          );
          await f.mount(tester, const Size(390, 844));
          if (mandatory) {
            await tester.tap(find.text('No'));
            await tester.pumpAndSettle();
          }
          await f.move(tester, 'd3d4');
          await f.move(tester, 'd4d5');
          await f.reply(tester, 'h6h5');
          if (!mandatory) {
            expect(
              find.byKey(const ValueKey('draw-claim-dialog')),
              findsOneWidget,
            );
            await tester.tap(find.widgetWithText(TextButton, 'Yes'));
            await tester.pumpAndSettle();
          }
          expect(f.controller.moves, ['d3d4', 'h6h5']);
          expect(f.controller.result, '1/2-1/2');
          expect(f.maia.requests.length, 1);
          expect(find.byKey(const ValueKey('premove-queue')), findsNothing);
          expect(f.store.archives, isEmpty);
          await tester.pump(const Duration(milliseconds: 600));
          await f.close(tester);
        },
      );
    }
  }
  testWidgets('timing off makes no timing draw or artificial delay', (
    tester,
  ) async {
    setImmediateMaiaPreferences({'humanTiming': false});
    final random = SequenceRandom([]);
    final f = DrillBoardFixture(
      white: true,
      timingRandom: random,
      delay: (_) => throw StateError('Timing is off'),
    );
    await f.mount(tester, const Size(390, 844));
    await f.move(tester, 'd3d4');
    await f.reply(tester, 'a7a6');
    expect(f.controller.moves, ['d3d4', 'a7a6']);
    expect(random.calls, 0);
    await f.close(tester);
  });

  testWidgets(
    'resigning before the first move reports a loss and restores safely',
    (tester) async {
      setImmediateMaiaPreferences({});
      final f = DrillBoardFixture(white: true);
      await f.mount(tester, const Size(390, 844));
      final s = AppLocalizations.of(tester.element(find.byType(GamePage)))!;
      await action(tester, s.resign);
      await tester.tap(find.widgetWithText(TextButton, s.yes));
      await tester.pumpAndSettle();
      expect(find.text(s.maiaWins), findsOneWidget);
      expect(find.text(s.drillCheckmated), findsNothing);
      expect(f.controller.moves, isEmpty);
      expect(f.controller.result, '0-1');
      final restore = EndgameDrillController(store: f.store);
      addTearDown(restore.dispose);
      await restore.restore();
      expect(restore.problem, isNull);
      expect(restore.result, '0-1');
      expect(restore.clockActivated, false);
      await tester.pump(const Duration(milliseconds: 600));
      await f.close(tester);
    },
  );

  testWidgets(
    'failed new-position warmup reports the error and retains the game',
    (tester) async {
      setImmediateMaiaPreferences({});
      final f = DrillBoardFixture(white: true);
      await f.mount(tester, const Size(390, 844));
      await f.move(tester, 'd3d4');
      await f.reply(tester, 'a7a6');
      final id = f.controller.attemptId, fen = f.controller.fen;
      final s = AppLocalizations.of(tester.element(find.byType(GamePage)))!;
      await action(tester, s.drillNewPosition);
      expect(f.controller.busy, true);
      f.maia.requests.last.$2.complete(policy()..[0] = double.nan);
      await tester.pumpAndSettle();
      expect(f.controller.attemptId, id);
      expect(f.controller.fen, fen);
      expect(f.board(tester).controller.fen, fen);
      expect(find.text(s.maiaErrorPleaseRetry), findsOneWidget);
      await f.close(tester);
    },
  );
  testWidgets('reopening an unplayed drill retains its saved play settings', (
    tester,
  ) async {
    setImmediateMaiaPreferences({'temperatureV2': 1.0, 'topPV2': 1.0});
    final c = EndgameDrillController(
      store: MemoryDrillStore(),
      positions: FixedPositions(),
      evaluator: (_, _) async => policy(),
    );
    addTearDown(c.dispose);
    await c.newPosition(const DrillConfig(kind: EndgameKind.queen));
    await c.persistGame({
      ...c.gameRecord,
      'maiaUseMoveHistory': true,
      'maiaSampling': {
        'version': 1,
        'temperature': 0.4,
        'topP': 0.6,
        'maxOpeningVariety': false,
      },
    }, c.attemptId!);
    await tester.pumpWidget(MaterialApp(home: GamePage(drill: c)));
    await tester.pumpAndSettle();
    expect(c.gameRecord['maiaUseMoveHistory'], true);
    expect((c.gameRecord['maiaSampling'] as Map)['temperature'], 0.4);
    expect((c.gameRecord['maiaSampling'] as Map)['topP'], 0.6);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
