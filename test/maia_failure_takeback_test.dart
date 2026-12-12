import 'fixtures/pump_io.dart';

import 'dart:async';
import 'dart:typed_data';

import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';

import 'drill_board_interaction_test.dart' show DrillBoardFixture;
import 'fixtures/saved_game.dart';
import 'fixtures/full_native_tree.dart';
import 'fixtures/immediate_maia_preferences.dart';
import 'fixtures/launch_game.dart';
import 'fixtures/widget_actions.dart';

import 'dart:io';

import 'package:flutter/services.dart';

Future<void> undo(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('game-actions-menu')));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(ListTile, 'Takeback'));
  await tester.pumpAndSettle();
}

void main() {
  group('Core behavior', () {
    setUp(() {
      setImmediateMaiaPreferences({});
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, (_) async => null);
    });
    tearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, null),
    );
    for (final failure in ['inference', 'restored', 'tree-limit']) {
      testWidgets('$failure failure takeback restores real human input', (
        tester,
      ) async {
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        setImmediateMaiaPreferences({
          maiaTimePresetPreferenceKey: TimePreset.blitz.name,
        });
        final record = gameRecord(
          pgn: failure == 'inference' ? '*' : '1. e4 *',
        );
        if (failure == 'restored') record['maiaFailed'] = true;
        if (failure == 'tree-limit') {
          final tree = NativeTree.fromPgn('1. e4 *');
          fillNativeTree(tree);
          record['tree'] = tree.toJson();
        }
        if (failure != 'inference') await ActiveSessionStore.save(record);
        var requests = 0;
        final pending = Completer<Float32List>();
        await tester.pumpWidget(
          MaterialApp(
            home: GamePage(
              clockFactory: () => TestClock(0),
              maiaEvaluator: (_, _) async {
                requests++;
                if (requests == 1 && failure != 'restored') {
                  if (failure == 'inference') {
                    throw StateError('inference failure');
                  }
                  return Float32List(4352)
                    ..fillRange(0, 4352, -1000)
                    ..[MaiaEncoding.moveIndex('e7e5', true)] = 1000;
                }
                return pending.future;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (failure == 'inference') {
          final start = find.byKey(const ValueKey('home-start-game'));
          await pumpUntil(
            tester,
            () =>
                start.evaluate().isNotEmpty &&
                tester.widget<FilledButton>(start).onPressed != null,
          );
          await tester.tapAndSettle(start);
        } else {
          await tester.openRecentGame();
        }
        final initial = (await loadActiveSession())!;
        final initialClocks = [
          initial['whiteMillis'] as int,
          initial['blackMillis'] as int,
        ];
        if (failure == 'inference') {
          await queueMove(tester, 'e2e4');
          await tester.pumpAndSettle();
        }
        expect((await loadActiveSession())!['maiaFailed'], true);
        expect(boardOf(tester).controller.game.playerSide.name, 'none');
        await undo(tester);
        expect(savedGameMoves((await loadActiveSession())!), isEmpty);
        expect((await loadActiveSession())!['maiaFailed'], false);
        final afterUndo = (await loadActiveSession())!;
        expect([
          afterUndo['whiteMillis'],
          afterUndo['blackMillis'],
        ], initialClocks);
        expect(boardOf(tester).controller.game.playerSide.name, 'white');
        await queueMove(tester, 'e2e4');
        await tester.pumpAndSettle();
        expect(savedGameMoves((await loadActiveSession())!), ['e2e4']);
        final repeatedFirstMove = (await loadActiveSession())!;
        expect(
          [repeatedFirstMove['whiteMillis'], repeatedFirstMove['blackMillis']],
          [
            initialClocks[0] + (failure == 'inference' ? 2000 : 0),
            initialClocks[1],
          ],
          reason: 'Takeback preserves activation; only the original first move has no increment',
        );
        expect(requests, failure == 'restored' ? 1 : 2);
        await disposeGame(tester);
        pending.complete(Float32List(4352));
        await tester.pump();
      });
    }
    testWidgets(
      'failure takeback restores drill input after a background return',
      (tester) async {
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        final fixture = DrillBoardFixture(white: true);
        await fixture.mount(tester, const Size(390, 844));
        await fixture.move(tester, 'd3d4');
        fixture.maia.requests.last.$2.completeError(
          StateError('inference failure'),
        );
        await tester.pumpAndSettle();
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();
        await undo(tester);
        expect(fixture.controller.moves, isEmpty);
        expect(fixture.controller.clockActivated, true);
        expect(boardOf(tester).controller.game.playerSide.name, 'white');
        await fixture.move(tester, 'd3d4');
        expect(fixture.controller.moves, ['d3d4']);
        expect(fixture.maia.requests, hasLength(2));
        await fixture.close(tester);
      },
    );
    testWidgets(
      'failure at an empty played root keeps Retry when undo is unavailable',
      (tester) async {
        final controller = GameController(
          clockFactory: () => TestClock(0),
          maiaEvaluator: (_, _) async => throw StateError('inference failure'),
        );
        controller.startNewGame(
          initialPosition: dc.Chess.initial,
          headers: {'Result': '*'},
          playerSide: dc.Side.black,
          whiteMillis: 4000,
          blackMillis: 7000,
          incrementMillis: 2000,
          timed: true,
        );
        controller.humanTiming = false;
        controller.clock.resume(controller.position.turn);
        await controller.playMaiaMove();
        expect(controller.maiaFailed, true);
        expect(controller.clock.paused, true);
        await controller.takeBack();
        expect(controller.ply, 0);
        expect(controller.maiaFailed, true);
        expect(controller.statusCode, 'maiaErrorPleaseRetry');
        expect(controller.clock.paused, true);
        controller.dispose();
      },
    );
    testWidgets(
      'ordinary intentionally paused public takeback remains paused',
      (tester) async {
        final controller = GameController(clockFactory: () => TestClock(0));
        controller.loadGame(
          tree: NativeTree.fromPgn('1. e4 e5 *'),
          clockHistory: null,
          playerSide: dc.Side.white,
          whiteMillis: 4000,
          blackMillis: 7000,
          incrementMillis: 2000,
          timed: true,
          paused: true,
          activated: true,
          savedStatus: 'gameInProgress',
        );
        await controller.takeBack();
        expect(controller.ply, 0);
        expect(controller.maiaFailed, false);
        expect(controller.clock.paused, true);
        expect(controller.clock.committedSnapshot.whiteMillis, 4000);
        expect(controller.clock.committedSnapshot.blackMillis, 7000);
        controller.dispose();
      },
    );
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
    testWidgets('Retry completes the failed Maia turn once', (tester) async {
      var attempts = 0;
      await tester.pumpWidgetAndSettle(
        MaterialApp(
          home: GamePage(
            startingFen: dc.kInitialFEN,
            startingSide: PlayerSide.black,
            maiaEvaluator: (_, _) async {
              if (++attempts == 1) throw StateError('unavailable');
              final policy = Float32List(4352)..fillRange(0, 4352, -100);
              policy[MaiaEncoding.moveIndex('e2e4', false)] = 100;
              return policy;
            },
          ),
        ),
      );
      expect(find.textContaining('Maia error'), findsOneWidget);
      await tester.tapAndSettle(find.textContaining('Retry'));
      expect(attempts, 2);
      expect(find.textContaining('Maia error'), findsNothing);
      expect(savedGameMoves((await loadActiveSession())!), ['e2e4']);
    });
  });
}
