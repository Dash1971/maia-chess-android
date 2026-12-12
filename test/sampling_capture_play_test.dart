import 'fixtures/saved_game.dart';

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dartchess/dartchess.dart' as dc;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';

import 'support/sampling_replay.dart';
import 'fixtures/immediate_maia_preferences.dart';
import 'fixtures/widget_actions.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late SamplingCapture capture;
  late Completer<Float32List> response;
  var calls = 0;
  setUp(() async {
    MaiaInferenceQueue.resetForTesting();
    setImmediateMaiaPreferences({
      'temperatureV2': 0.0,
      'maxOpeningVarietyV1': false,
      'topPV2': 0.0,
    });
    dir = await Directory.systemTemp.createTemp('maia-capture-play-');
    capture = SamplingCapture(metadata: const {}, directory: dir);
    SamplingCapture.instance = capture;
    await capture.setEnabled(true);
    await ActiveSessionStore.clear();
    response = Completer<Float32List>();
    calls = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, (call) async {
          if (call.method == 'predict') {
            calls++;
            return response.future;
          }
          return null;
        });
  });
  tearDown(() async {
    if (!response.isCompleted) response.complete(Float32List(4352));
    await Future<void>.delayed(const Duration(milliseconds: 30));
    // Each case drains capture inside its own (possibly fake-clock) zone.
    capture.dispose();
    SamplingCapture.instance = SamplingCapture();
    await dir.delete(recursive: true);
    await ActiveSessionStore.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, null);
  });
  Future<void> start(WidgetTester tester) async {
    final game = playSan(dc.Chess.initial, 'e4');
    await tester.pumpWidgetAndSettle(
      MaterialApp(
        home: GamePage(
          startingFen: game.fen,
          startingSide: PlayerSide.white,
          startingUseMoveHistory: true,
          startingPositionHistory: [dc.kInitialFEN, game.fen],
        ),
      ),
    );
    for (var i = 0; i < 50 && calls == 0; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    expectSync(calls, 1);
  }

  Future<void> drive(
    WidgetTester tester,
    Future<void> Function() operation,
  ) async {
    var done = false;
    Object? error;
    unawaited(
      operation().then(
        (_) => done = true,
        onError: (Object e) {
          error = e;
          done = true;
        },
      ),
    );
    for (var i = 0; i < 200 && !done; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    expectSync(done, true, reason: 'filesystem operation completed');
    if (error != null) throw error!;
  }

  Future<void> drain(WidgetTester tester) async {
    var done = false;
    unawaited(capture.flush().then((_) => done = true));
    for (var i = 0; i < 100 && !done; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    expectSync(done, true);
  }

  testWidgets(
    'normal play path records effective history, commit, and resume identity',
    (tester) async {
      await start(tester);
      response.complete(Float32List(4352));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await tester.pumpAndSettle();
      await drain(tester);
      await drive(tester, () async {
        final record = (await readExport(capture)).single;
        expectSync(record['outcome'], 'committed');
        expectSync(record['cache'], 'no-play-policy-cache');
        expectSync(record['historyEnabled'], true);
        expectSync(record['continuationPrefix'], [dc.kInitialFEN]);
        expectSync(record['sampling']['mode'], 'argmax');
        expectSync(record['queueOutcome'], 'inference-returned');
        replay(record);
        final saved = await loadActiveSession();
        expectSync(saved!['samplingGameId'], record['gameId']);
      });
      final initial = (await loadActiveSession())!;
      final id = initial['samplingGameId'];
      final startedAt = initial['samplingStartedAt'];
      expectSync(DateTime.parse(startedAt as String).isUtc, true);
      await tester.pumpWidgetAndSettle(const SizedBox());
      await tester.pumpWidgetAndSettle(const MaterialApp(home: GamePage()));
      await tester.openRecentGame();
      final resumed = (await loadActiveSession())!;
      expectSync(resumed['samplingGameId'], id);
      expectSync(resumed['samplingStartedAt'], startedAt);
      expectSync(calls, 1);
      await tester.pumpWidgetAndSettle(const SizedBox());
    },
  );
}
