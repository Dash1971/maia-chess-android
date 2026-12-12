import 'dart:typed_data';
import 'dart:io';

import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';

import 'fixtures/full_native_tree.dart';
import 'fixtures/immediate_maia_preferences.dart';
import 'fixtures/clock.dart';
import 'support/sampling_replay.dart' show readExport;

GameController fullController({bool maia = false, bool existing = false}) {
  late GameController controller;
  controller = GameController(
    clockFactory: () => TestClock(0),
    maiaEvaluator: (_, _) async {
      final old = controller.tree.root.children.first.sanMove.move;
      final move = existing
          ? old
          : standardLegalMoves(controller.position).firstWhere((m) => m != old);
      return Float32List(4352)
        ..fillRange(0, 4352, -1000)
        ..[MaiaEncoding.moveIndex(
              standardUci(controller.position, move),
              false,
            )] =
            1000;
    },
  );
  controller.startNewGame(
    initialPosition: dc.Chess.initial,
    headers: {'Result': '*'},
    playerSide: maia ? dc.Side.black : dc.Side.white,
    whiteMillis: 60000,
    blackMillis: 70000,
    incrementMillis: 2000,
    timed: true,
  );
  controller.humanTiming = false;
  controller.clock.resume(dc.Side.white, activated: true);
  fillNativeTree(controller.tree);
  return controller;
}

void main() {
  setUp(() => setImmediateMaiaPreferences({}));

  testWidgets('full tree rejects a new human move before clock handoff', (
    tester,
  ) async {
    final controller = fullController();
    final before = pair(controller.clock.committedSnapshot);
    final old = controller.tree.root.children.first.sanMove.move;
    final fresh = standardLegalMoves(controller.position)
        .firstWhere((m) => m != old);
    expect(controller.makeMove(fresh), false);
    expect(controller.position, dc.Chess.initial);
    expect(controller.ply, 0);
    expect(controller.tree.nodeCount, NativeTree.maxNodes);
    expect(pair(controller.clock.committedSnapshot), before);
    expect(controller.clock.activeClock, dc.Side.white);
    expect(controller.result, isNull);
    // Existing annotation contexts remain playable at the limit.
    expect(controller.makeMove(old), true);
    expect(controller.ply, 1);
    expect(controller.tree.nodeCount, NativeTree.maxNodes);
    expect(controller.clock.committedSnapshot.whiteMillis, 62000);
    expect(controller.clock.activeClock, dc.Side.black);
    controller.dispose();
  });

  testWidgets(
    'timeout during a rejected Maia turn takes precedence over Retry',
    (tester) async {
      final watches = <TestClock>[];
      late GameController controller;
      controller = GameController(
        clockFactory: () {
          final watch = TestClock(0);
          watches.add(watch);
          return watch;
        },
        maiaEvaluator: (_, _) async {
          watches.first.milliseconds = 60000;
          final old = controller.tree.root.children.first.sanMove.move;
          final fresh = standardLegalMoves(controller.position)
              .firstWhere((m) => m != old);
          return Float32List(4352)
            ..fillRange(0, 4352, -1000)
            ..[MaiaEncoding.moveIndex(
                  standardUci(controller.position, fresh),
                  false,
                )] =
                1000;
        },
      );
      controller.startNewGame(
        initialPosition: dc.Chess.initial,
        headers: {'Result': '*'},
        playerSide: dc.Side.black,
        whiteMillis: 60000,
        blackMillis: 70000,
        incrementMillis: 2000,
        timed: true,
      );
      controller.humanTiming = false;
      controller.clock.resume(dc.Side.white, activated: true);
      fillNativeTree(controller.tree);
      await controller.playMaiaMove();
      expect(controller.thinking, false);
      expect(controller.maiaFailed, false);
      expect(controller.ply, 0);
      expect(controller.result, '0-1');
      expect(controller.statusCode, 'whiteOutOfTime');
      expect(controller.tree.headers['Termination'], 'Time forfeit');
      expect(controller.clock.committedSnapshot.whiteMillis, 0);
      expect(controller.clock.committedSnapshot.blackMillis, 70000);
      controller.dispose();
    },
  );

  for (final existing in [false, true]) {
    testWidgets('Maia at capacity existing=$existing has truthful completion', (
      tester,
    ) async {
      final controller = fullController(maia: true, existing: existing);
      await controller.playMaiaMove();
      expect(controller.thinking, false);
      expect(controller.tree.nodeCount, NativeTree.maxNodes);
      expect(controller.result, isNull);
      if (existing) {
        expect(controller.ply, 1);
        expect(controller.maiaFailed, false);
        expect(controller.clock.committedSnapshot.whiteMillis, 62000);
      } else {
        expect(controller.ply, 0);
        expect(controller.position, dc.Chess.initial);
        expect(controller.maiaFailed, true);
        expect(controller.statusCode, 'maiaErrorPleaseRetry');
        expect(controller.clock.paused, true);
        expect(controller.clock.committedSnapshot.whiteMillis, 60000);
        expect(controller.clock.committedSnapshot.blackMillis, 70000);
      }
      controller.dispose();
    });
  }
  test(
    'rejected Maia capture records proposal without a fabricated commit',
    () async {
      final original = SamplingCapture.instance;
      final directory = await Directory.systemTemp.createTemp(
        'maia-controller-capacity-',
      );
      final capture = SamplingCapture(metadata: const {}, directory: directory);
      SamplingCapture.instance = capture;
      await capture.setEnabled(true);
      final controller = fullController(maia: true);
      try {
        await controller.playMaiaMove();
        await capture.flush();
        final record = (await readExport(capture)).single;
        expect(record['outcome'], 'tree-limit');
        expect(record['error'], 'tree-limit');
        expect(record['committedMove'], isNull);
        expect(record['committedFen'], isNull);
        expect(record['sampling'], isA<Map>());
        expect(record['logits'], isA<Map>());
        expect(controller.ply, 0);
        expect(controller.result, isNull);
      } finally {
        controller.dispose();
        SamplingCapture.instance = original;
        await capture.flush();
        capture.dispose();
        await directory.delete(recursive: true);
      }
    },
  );
}
