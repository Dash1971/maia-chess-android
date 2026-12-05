import 'fixtures/saved_game.dart';
import 'fixtures/view.dart';

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'board_connection_widget_test.dart' show DiscoveryBoard;
import 'fixtures/immediate_maia_preferences.dart';
import 'fixtures/home_board_setup.dart';
import 'fixtures/widget_actions.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('only Chessnut and Grand Kingdom have supported adapters', () {
    expect(BoardKind.values.map((kind) => kind.name), [
      'chessnut',
      'squareOff',
    ]);
    for (final flavor in [
      'production',
      'unknown',
      'stable',
      '',
      null,
      'preview',
      'dev',
    ]) {
      expect(BoardChannelPolicy.supports(flavor, BoardKind.chessnut), isTrue);
      expect(
        BoardChannelPolicy.supports(flavor, BoardKind.squareOff),
        const {'dev', 'preview', 'stable', '', null}.contains(flavor),
      );
    }
  });

  for (final legacySave in [false, true]) {
    testWidgets(
      'platform transport filters candidates by channel (legacy save: $legacySave)',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        if (legacySave) {
          await ActiveSessionStore.save({
            'type': 'game',
            'pgn': '1. e4 e5 *',
            'electronicBoard': 'chessnut-go',
            'playerIsWhite': true,
            'clockPaused': true,
          });
        }
        const methods = MethodChannel('maia_chess/chessnut');
        const events = MethodChannel('maia_chess/chessnut/events');
        const codec = StandardMethodCodec();
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        final calls = <MethodCall>[];
        messenger.setMockMethodCallHandler(methods, (call) async {
          calls.add(call);
          return null;
        });
        messenger.setMockMethodCallHandler(events, (_) async => null);
        messenger.setMockMethodCallHandler(
          maiaEngineChannel,
          (_) async => null,
        );
        addTearDown(() {
          messenger.setMockMethodCallHandler(methods, null);
          messenger.setMockMethodCallHandler(events, null);
          messenger.setMockMethodCallHandler(maiaEngineChannel, null);
        });
        setTestView(tester, const Size(1000, 1600));
        // Exercise native-event decoding before the chooser; retired kinds
        // must never become selectable supported boards.
        await tester.pumpWidgetAndSettle(
          MaterialApp(
            home: GamePage(
              electronicBoardTransport: ChessnutPlatformTransport.instance,
              maiaEvaluator: (_, _) async => Float32List(4352),
            ),
          ),
        );
        if (legacySave) await tester.openRecentGame();
        if (!legacySave) await openHomeBoardSetup(tester);
        final toggle = find.byKey(
          ValueKey(
            legacySave
                ? 'chessnut-inline-reconnect'
                : 'chessnut-connect-button',
          ),
        );
        await tester.ensureVisible(toggle);
        await tester.tapAndSettle(toggle);
        if (legacySave) {
          expect(calls.where((c) => c.method == 'connect').last.arguments, {
            'mode': 'reconnect',
          });
        }
        final delivered = Completer<void>();
        messenger.handlePlatformMessage(
          events.name,
          codec.encodeSuccessEnvelope({
            'type': 'candidates',
            'candidates': [
              {'id': 'go', 'name': 'Chessnut Go', 'kind': 'chessnut'},
              {'id': 'air', 'name': 'Chessnut Air', 'kind': 'chessnut'},
              {'id': 'dgt', 'name': 'DGT Pegasus', 'kind': 'pegasus'},
              {'id': 'kingdom', 'name': 'Square Off', 'kind': 'squareOff'},
            ],
          }),
          (_) => delivered.complete(),
        );
        await delivered.future;
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('board-candidate-go')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('board-candidate-air')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('board-candidate-dgt')), findsNothing);
        expect(
          find.byKey(const ValueKey('board-candidate-kingdom')),
          BoardChannelPolicy.supports(appFlavor, BoardKind.squareOff) &&
                  !legacySave
              ? findsOneWidget
              : findsNothing,
        );
        final selectedId =
            BoardChannelPolicy.supports(appFlavor, BoardKind.squareOff) &&
                !legacySave
            ? 'kingdom'
            : 'go';
        await tester.tapAndSettle(
          find.byKey(ValueKey('board-candidate-$selectedId')),
        );
        expect(calls.where((c) => c.method == 'selectBoard').single.arguments, {
          'candidateId': selectedId,
        });
        expect(find.byType(AlertDialog), findsNothing);
        if (legacySave) {
          expect((await loadActiveSession())!['pgn'], contains('e4'));
        }
        await tester.pumpWidgetAndSettle(const SizedBox.shrink());
      },
    );
  }
  testWidgets(
    'retired and unknown native events never replace the connected board',
    (tester) async {
      setImmediateMaiaPreferences({});
      final board = DiscoveryBoard();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, (_) async => null);
      addTearDown(() async {
        await board.controller.close();
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(maiaEngineChannel, null);
      });
      await tester.pumpWidgetAndSettle(
        MaterialApp(home: GamePage(electronicBoardTransport: board)),
      );
      await openHomeBoardSetup(tester);
      final toggle = find.byKey(const ValueKey('chessnut-connect-button'));
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      board.status(BoardKind.chessnut);
      await tester.pumpAndSettle();
      expect(find.text('Chessnut connected'), findsOneWidget);
      final decoder = ChessnutEventDecoder();
      for (final kind in ['pegasus', 'unrecognized']) {
        for (final type in ['status', 'boardData', 'position', 'newGame']) {
          final event = decoder.decode({
            'type': type,
            'state': 'ready',
            'boardKind': kind,
            'connectionSession': 'session-selected-board',
            'data': 'e2e4'.codeUnits,
          });
          expect(event.type, 'unsupported');
          expect(event.connectionState, isNull);
          board.controller.add(event);
          await tester.pumpAndSettle();
          expect(find.text('Chessnut connected'), findsOneWidget);
          expect(find.text('Confirm board setup'), findsNothing);
          expect(board.starts, isEmpty);
          expect(board.motorMoves, isEmpty);
        }
      }
      await tester.pumpWidgetAndSettle(const SizedBox.shrink());
    },
  );

  testWidgets(
    'retired Dev board saves recover on the phone without reconnecting',
    (tester) async {
      setImmediateMaiaPreferences({});
      await ActiveSessionStore.save({
        'type': 'game',
        'pgn': '1. e4 e5 *',
        'electronicBoard': 'pegasus',
        'electronicBoardId': 'retired-board',
        'playerIsWhite': true,
        'clockPaused': true,
        'timePreset': TimePreset.blitzFiveZero.name,
        'whiteMillis': 1,
        'blackMillis': 1,
        'pendingPhysicalMaiaMove': 'e7e5',
      });
      final board = DiscoveryBoard();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, (_) async => null);
      addTearDown(() async {
        await board.controller.close();
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(maiaEngineChannel, null);
      });
      await tester.pumpWidgetAndSettle(
        MaterialApp(home: GamePage(electronicBoardTransport: board)),
      );
      await tester.openRecentGame();
      expect(find.byKey(const ValueKey('game-home-button')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('chessnut-status-banner')),
        findsNothing,
      );
      expect(board.discoveries, 0);
      expect(board.reconnects, isEmpty);
      expect(board.motorMoves, isEmpty);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pumpAndSettle();
      final saved = (await loadActiveSession())!;
      expect(saved['timePreset'], TimePreset.unlimited.name);
      expect(saved['pendingPhysicalMaiaMove'], isNull);
      expect(saved['pgn'], contains('e4 e5'));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpWidgetAndSettle(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Grand Kingdom requires setup and never replays a pending motor move',
    (tester) async {
      setImmediateMaiaPreferences({});
      final board = DiscoveryBoard();
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(maiaEngineChannel, (_) async => null);
      addTearDown(() async {
        await board.controller.close();
        messenger.setMockMethodCallHandler(maiaEngineChannel, null);
      });
      setTestView(tester, const Size(1000, 1600));
      Future<void> launch() async {
        await tester.pumpWidgetAndSettle(
          MaterialApp(
            home: GamePage(
              electronicBoardTransport: board,
              maiaEvaluator: (_, _) async => Float32List(4352),
            ),
          ),
        );
      }

      await launch();
      await tester.tapAndSettle(find.text('Black').first);
      await openHomeBoardSetup(tester);
      await tester.ensureVisible(
        find.byKey(const ValueKey('chessnut-connect-button')),
      );
      await tester.tapAndSettle(
        find.byKey(const ValueKey('chessnut-connect-button')),
      );
      board.status(BoardKind.squareOff);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Play'))
            .onPressed,
        isNull,
      );
      expect(board.starts, isEmpty);
      await tester.tapAndSettle(
        find.byKey(const ValueKey('board-confirm-setup')),
      );
      await closeHomeBoardSetup(tester);
      await tester.tapAndSettle(find.widgetWithText(FilledButton, 'Play'));
      expect(board.starts, ['black']);
      expect(board.motorMoves, hasLength(1));
      final saved = (await loadActiveSession())!;
      final pending = saved['pendingPhysicalMaiaMove'];
      expect(pending, isNotNull);
      expect(saved['timePreset'], TimePreset.unlimited.name);
      board.bytes(BoardKind.squareOff, 'OK'.codeUnits);
      await tester.pumpAndSettle();
      expect(
        (await loadActiveSession())!['pendingPhysicalMaiaMove'],
        pending,
      );
      expect(board.confirmations, isEmpty);

      await tester.pumpWidgetAndSettle(const SizedBox.shrink());
      // Repair stale timed metadata before applying wall-clock loss on restore.
      await ActiveSessionStore.save({
        ...saved,
        'timePreset': TimePreset.blitzFiveZero.name,
        'clockPaused': false,
        'whiteMillis': 1,
        'blackMillis': 1,
        'savedAt': DateTime(2020).toIso8601String(),
      });
      await launch();
      await tester.openRecentGame();
      expect(board.starts, ['black']);
      expect(board.motorMoves, hasLength(1));
      await tester.tapAndSettle(
        find.byKey(const ValueKey('chessnut-play-in-app')),
      );
      final continued = (await loadActiveSession())!;
      expect(continued['pendingPhysicalMaiaMove'], isNull);
      expect(continued['timePreset'], TimePreset.unlimited.name);
      expect(savedGameMoves(continued), savedGameMoves(saved));
      expect(board.motorMoves, hasLength(1));
      await tester.pumpWidgetAndSettle(const SizedBox.shrink());
    },
    skip: !BoardChannelPolicy.supports(appFlavor, BoardKind.squareOff),
  );
}
