import 'fixtures/platform_plugins.dart';

import 'package:dartchess/dartchess.dart' as dc;

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:maia_chess/src/lichess/widgets/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/saved_game.dart';
import 'fixtures/pump_io.dart';
import 'fixtures/immediate_maia_preferences.dart';
import 'fixtures/full_native_tree.dart';
import 'fixtures/launch_game.dart' show ControlledMaia;
import 'fixtures/home_board_setup.dart';
import 'fixtures/widget_actions.dart';

const _startingPayload = <int>[
  0x58,
  0x23,
  0x31,
  0x85,
  0x44,
  0x44,
  0x44,
  0x44,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x00,
  0x77,
  0x77,
  0x77,
  0x77,
  0xa6,
  0xc9,
  0x9b,
  0x6a,
];

Map<String, String> _after(dc.Position game, String uci) {
  dc.Position next = dc.Chess.fromSetup(dc.Setup.parseFen(game.fen));
  final move = standardLegalMoves(next)
      .singleWhere((candidate) => standardUci(next, candidate) == uci);
  expect(next.isLegal(move), isTrue);
  next = next.play(move);
  return ChessnutProtocol.pieceMapFromFen(next.fen);
}

Future<void> _openSettings(WidgetTester tester) async {
  await tester.tapAndSettle(find.byKey(const ValueKey('home-settings-button')));
}

Future<void> _enableChessnut(WidgetTester tester) async {
  await openHomeBoardSetup(tester);
  final toggle = find.byKey(const ValueKey('chessnut-connect-button'));
  await tester.ensureVisible(toggle);
  await tester.tapAndSettle(toggle);
}

Future<void> _pumpBoard(
  WidgetTester tester,
  _FakeElectronicBoard board, {
  Future<Float32List> Function(List<String>, int)? evaluate,
}) async {
  await tester.pumpWidgetAndSettle(
    MaterialApp(
      home: GamePage(electronicBoardTransport: board, maiaEvaluator: evaluate),
    ),
  );
  await pumpUntil(tester, () {
    if (find.byKey(const ValueKey('game-board')).evaluate().isNotEmpty) {
      return true;
    }
    final home = find.byKey(const ValueKey('home-board-button'));
    return home.evaluate().isNotEmpty &&
        tester.widget<IconButton>(home).onPressed != null;
  }, reason: 'Game restoration or Home initialization did not complete');
  await tester.pumpAndSettle();
}

Future<void> _saveBoardGame(String pgn, {bool playerIsWhite = true}) =>
    ActiveSessionStore.save({
      'type': 'game',
      'pgn': pgn,
      'playerIsWhite': playerIsWhite,
      'timePreset': 'unlimited',
      'clockPaused': false,
      'electronicBoard': 'chessnut-go',
    });

class _FakeElectronicBoard implements ElectronicBoardTransport {
  final StreamController<ElectronicBoardEvent> _events =
      StreamController<ElectronicBoardEvent>.broadcast(sync: true);
  final List<List<String>> ledCommands = [];
  final List<List<int>> beepCommands = [];
  bool connected = false;
  Completer<void>? beepGate;
  bool failLeds = false;
  int connectCalls = 0;
  Map<String, String>? nextConnectPosition;

  @override
  Stream<ElectronicBoardEvent> get events => _events.stream;

  @override
  Future<void> connect() async {
    connectCalls++;
    connected = true;
    _events.add(
      const ElectronicBoardEvent(
        type: 'status',
        connectionState: ElectronicBoardConnectionState.ready,
        message: 'Chessnut Go is ready.',
        deviceName: 'Chessnut Go',
      ),
    );
    position(
      nextConnectPosition ?? ChessnutProtocol.pieceMapFromFen(dc.kInitialFEN),
    );
    nextConnectPosition = null;
  }

  @override
  Future<void> disconnect() async {
    connected = false;
    _events.add(
      const ElectronicBoardEvent(
        type: 'status',
        connectionState: ElectronicBoardConnectionState.disconnected,
        message: 'Chessnut Go is disconnected.',
      ),
    );
  }

  @override
  Future<void> setLeds(Iterable<String> squares) async {
    if (failLeds) throw PlatformException(code: 'write_failed');
    ledCommands.add(squares.toList(growable: false));
  }

  @override
  Future<void> beep({int frequencyHz = 1000, int durationMs = 200}) async {
    beepCommands.add([frequencyHz, durationMs]);
    await beepGate?.future;
  }

  void position(Map<String, String> pieces) {
    _events.add(ElectronicBoardEvent(type: 'position', position: pieces));
  }

  void battery(int percent, {bool charging = false}) {
    _events.add(
      ElectronicBoardEvent(
        type: 'battery',
        batteryPercent: percent,
        charging: charging,
      ),
    );
  }

  void error(String diagnostic) {
    _events.add(
      ElectronicBoardEvent(
        type: 'status',
        connectionState: ElectronicBoardConnectionState.error,
        message: 'Chessnut position could not be decoded.',
        diagnostic: diagnostic,
      ),
    );
  }

  void ready(Map<String, String> pieces) {
    connected = true;
    _events.add(
      const ElectronicBoardEvent(
        type: 'status',
        connectionState: ElectronicBoardConnectionState.ready,
        message: 'Chessnut Go is ready.',
        deviceName: 'Chessnut Go',
      ),
    );
    position(pieces);
  }

  Future<void> close() => _events.close();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('decodes Chessnut starting-position payload', () {
    final pieces = ChessnutProtocol.decodePosition(_startingPayload);

    expect(pieces, hasLength(32));
    expect(pieces['a1'], 'R');
    expect(pieces['e1'], 'K');
    expect(pieces['d8'], 'q');
    expect(pieces['h8'], 'r');
  });

  test('decodes a full Chessnut notification', () {
    final pieces = ChessnutProtocol.decodePosition([
      0x01,
      0x24,
      ..._startingPayload,
      0x00,
      0x00,
    ]);

    expect(pieces['e1'], 'K');
    expect(pieces['e8'], 'k');
  });

  test('rejects malformed Chessnut payloads', () {
    expect(
      () => ChessnutProtocol.decodePosition(const [0x01, 0x24]),
      throwsFormatException,
    );
  });

  testWidgets('repeated board errors retain diagnostic reasons', (
    tester,
  ) async {
    setImmediateMaiaPreferences({});
    final board = _FakeElectronicBoard();
    await _pumpBoard(tester, board);
    await _enableChessnut(tester);

    const detail =
        'errorSource=position-decode reason=invalidPayload nativeReady=true gattPresent=true';
    board.error(detail);
    board.error(detail);
    await tester.pumpAndSettle();
    final entries = (await SharedPreferences.getInstance()).getStringList(
      'diagnosticEntriesV1',
    );
    expect(
      entries?.where((entry) => entry.contains('chessnut-state=error $detail')),
      hasLength(2),
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await board.close();
  });

  test('encodes move LEDs in Chessnut row order', () {
    expect(ChessnutProtocol.encodeLedCommand(const ['e2', 'e4']), const [
      0x0a,
      0x08,
      0,
      0,
      0,
      0,
      0x08,
      0,
      0x08,
      0,
    ]);
  });

  test('encodes the same default buzzer command as the Chessnut CLI', () {
    expect(ChessnutProtocol.encodeBeepCommand(), const [
      0x0b,
      0x04,
      0x03,
      0xe8,
      0x00,
      0xc8,
    ]);
    expect(
      () => ChessnutProtocol.encodeBeepCommand(frequencyHz: 0),
      throwsArgumentError,
    );
    expect(
      () => ChessnutProtocol.encodeBeepCommand(durationMs: 0),
      throwsArgumentError,
    );
  });

  test('parses FEN piece placement', () {
    final pieces = ChessnutProtocol.pieceMapFromFen(dc.kInitialFEN);

    expect(pieces, hasLength(32));
    expect(pieces['a2'], 'P');
    expect(pieces['g8'], 'n');
  });

  test('strictly infers quiet moves and captures', () {
    dc.Position game = dc.Chess.initial;
    expect(ChessnutProtocol.inferLegalMove(game, _after(game, 'e2e4')), 'e2e4');
    game = game.play(game.parseSan('e4')!);
    game = game.play(game.parseSan('d5')!);
    expect(ChessnutProtocol.inferLegalMove(game, _after(game, 'e4d5')), 'e4d5');
  });

  test('strictly infers castling only after king and rook are placed', () {
    dc.Position game = dc.Chess.fromSetup(
      dc.Setup.parseFen(
        'rnbqkbnr/pppppppp/8/8/8/5N2/PPPPBPPP/RNBQK2R w KQkq - 2 3',
      ),
    );
    expect(ChessnutProtocol.inferLegalMove(game, _after(game, 'e1g1')), 'e1g1');

    final partial =
        Map<String, String>.of(ChessnutProtocol.pieceMapFromFen(game.fen))
          ..remove('e1')
          ..remove('h1')
          ..['f1'] = 'R';
    expect(ChessnutProtocol.inferLegalMove(game, partial), isNull);
  });

  test('strictly infers en passant and promotion piece identity', () {
    dc.Position enPassant = dc.Chess.initial;
    for (final san in const ['e4', 'a6', 'e5', 'd5']) {
      expect(enPassant.isLegal(enPassant.parseSan(san)!), isTrue);
      enPassant = enPassant.play(enPassant.parseSan(san)!);
    }
    expect(
      ChessnutProtocol.inferLegalMove(enPassant, _after(enPassant, 'e5d6')),
      'e5d6',
    );

    final promotion = dc.Chess.fromSetup(
      dc.Setup.parseFen('8/P7/8/8/8/8/7k/4K3 w - - 0 1'),
    );
    expect(
      ChessnutProtocol.inferLegalMove(promotion, _after(promotion, 'a7a8q')),
      'a7a8q',
    );
  });

  test('reports every square that differs from the expected position', () {
    expect(
      ChessnutProtocol.mismatchSquares(const {'e4': 'P'}, const {'e2': 'P'}),
      const ['e2', 'e4'],
    );
  });

  testWidgets('physical move drives Maia and LEDs gate the next turn', (
    tester,
  ) async {
    setImmediateMaiaPreferences({});
    final board = _FakeElectronicBoard();
    final policy = Float32List(4352)..fillRange(0, 4352, -100);
    policy[MaiaEncoding.moveIndex('e7e5', true)] = 100;
    await _pumpBoard(tester, board, evaluate: (_, _) async => policy);

    await _enableChessnut(tester);
    expect(board.connected, isTrue);
    board.battery(87, charging: true);
    await tester.pump();
    expect(find.text('87% ⚡'), findsOneWidget);

    await closeHomeBoardSetup(tester);
    final start = find.widgetWithText(FilledButton, 'Play');
    await tester.ensureVisible(start);
    await tester.tap(start);
    await pumpUntil(
      tester,
      () => find
          .byKey(const ValueKey('chessnut-status-banner'))
          .evaluate()
          .isNotEmpty,
      reason: 'Physical game did not finish its initial checkpoint write',
    );
    expect(
      find.byKey(const ValueKey('chessnut-status-banner')),
      findsOneWidget,
    );

    dc.Position game = dc.Chess.initial;
    board.position(_after(game, 'e2e4'));
    await tester.pump();
    await tester.pump();
    expect(
      board.ledCommands.any(
        (command) => command.toSet().containsAll(const {'e7', 'e5'}),
      ),
      isTrue,
    );
    expect(find.text('e4'), findsOneWidget);
    expect(find.text('e5'), findsOneWidget);

    final litMoveCommands = board.ledCommands
        .where((command) => command.toSet().containsAll(const {'e7', 'e5'}))
        .length;
    await tester.pump(const Duration(seconds: 1));
    expect(
      board.ledCommands
          .where((command) => command.toSet().containsAll(const {'e7', 'e5'}))
          .length,
      litMoveCommands,
      reason: 'Pending LEDs must not be flooded with immediate retries.',
    );
    await tester.pump(const Duration(milliseconds: 1100));
    expect(
      board.ledCommands
          .where((command) => command.toSet().containsAll(const {'e7', 'e5'}))
          .length,
      greaterThan(litMoveCommands),
    );

    game = game.play(game.parseSan('e4')!);
    game = game.play(game.parseSan('e5')!);
    board.position(ChessnutProtocol.pieceMapFromFen(game.fen));
    await tester.pump();
    expect(board.ledCommands.last, isEmpty);
    expect(find.text('Your turn on Chessnut.'), findsOneWidget);
    final clearIndex = board.ledCommands.lastIndexWhere(
      (command) => command.isEmpty,
    );
    await tester.pump(const Duration(seconds: 3));
    expect(
      board.ledCommands
          .skip(clearIndex + 1)
          .every((command) => command.isEmpty),
      isTrue,
      reason: 'A canceled LED burst must not relight a completed move.',
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await board.close();
  });

  testWidgets('Chessnut always starts and returns home with Unlimited time', (
    tester,
  ) async {
    setImmediateMaiaPreferences({
      maiaTimePresetPreferenceKey: TimePreset.blitzFive.name,
    });
    final board = _FakeElectronicBoard();
    await _pumpBoard(tester, board);
    expect(find.byKey(const ValueKey('time-preset-blitzFive')), findsOneWidget);

    await _enableChessnut(tester);
    expect(find.byKey(const ValueKey('time-preset-unlimited')), findsOneWidget);
    await closeHomeBoardSetup(tester);
    final start = find.widgetWithText(FilledButton, 'Play');
    await tester.ensureVisible(start);
    await tester.tapAndSettle(start);
    expect((await loadActiveSession())!['timePreset'], 'unlimited');

    await tester.tapAndSettle(find.byKey(const ValueKey('game-home-button')));
    expect(find.text('Leave current game?'), findsNothing);
    expect(await ActiveSessionStore.recent(), isEmpty);
    await openHomeBoardSetup(tester);
    expect(find.widgetWithText(OutlinedButton, 'Disconnect'), findsOneWidget);
    expect(find.byKey(const ValueKey('time-preset-unlimited')), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await board.close();
  });

  testWidgets('inline reconnect rescans without losing the live game', (
    tester,
  ) async {
    setImmediateMaiaPreferences({});
    final board = _FakeElectronicBoard();
    final policy = Float32List(4352)..fillRange(0, 4352, -100);
    policy[MaiaEncoding.moveIndex('e7e5', true)] = 100;
    await _pumpBoard(tester, board, evaluate: (_, _) async => policy);
    await _enableChessnut(tester);
    await closeHomeBoardSetup(tester);
    final start = find.widgetWithText(FilledButton, 'Play');
    await tester.ensureVisible(start);
    await tester.tap(start);
    await tester.pump();

    final afterE4 = _after(dc.Chess.initial, 'e2e4');
    board.position(afterE4);
    await tester.pump();
    await tester.pump();
    expect(find.text('e4'), findsOneWidget);
    expect(find.text('e5'), findsOneWidget);

    await board.disconnect();
    await tester.pump();
    final reconnect = find.byKey(const ValueKey('chessnut-inline-reconnect'));
    expect(reconnect, findsOneWidget);
    board.nextConnectPosition = afterE4;
    await tester.tap(reconnect);
    await tester.pump();
    await tester.pump();

    expect(board.connectCalls, 2);
    expect(find.text('e4'), findsOneWidget);
    expect(find.text('e5'), findsOneWidget);
    expect(board.ledCommands.last.toSet(), containsAll(const {'e7', 'e5'}));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await board.close();
  });

  testWidgets(
    'completed illegal moves beep once while piece lifts stay silent',
    (tester) async {
      setImmediateMaiaPreferences({});
      final board = _FakeElectronicBoard();
      final pendingMaia = Completer<Float32List>();
      await _pumpBoard(tester, board, evaluate: (_, _) => pendingMaia.future);
      await _enableChessnut(tester);
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Play'));
      await closeHomeBoardSetup(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Play'));
      await tester.pump();

      dc.Position game = dc.Chess.initial;
      final lifted = Map<String, String>.of(
        ChessnutProtocol.pieceMapFromFen(game.fen),
      )..remove('e2');
      board.position(lifted);
      await tester.pump();
      expect(board.beepCommands, isEmpty);

      final illegal = Map<String, String>.of(lifted)..['e5'] = 'P';
      board.position(illegal);
      await tester.pump(const Duration(milliseconds: 250));
      expect(board.beepCommands, const [
        [1000, 200],
      ]);

      board.position(illegal);
      await tester.pump(const Duration(milliseconds: 250));
      expect(board.beepCommands, hasLength(1));

      board.position(lifted);
      await tester.pump();
      board.position(illegal);
      await tester.pump(const Duration(milliseconds: 250));
      expect(board.beepCommands, hasLength(2));

      await tester.pumpWidget(const SizedBox.shrink());
      pendingMaia.complete(Float32List(4352));
      await tester.pump();
      await board.close();
    },
  );

  testWidgets('the persistent Chessnut board-sounds setting can mute alerts', (
    tester,
  ) async {
    setImmediateMaiaPreferences({'chessnutBoardSounds': false});
    final board = _FakeElectronicBoard();
    await _pumpBoard(
      tester,
      board,
      evaluate: (_, _) async => Float32List(4352),
    );
    await _openSettings(tester);
    await tester.ensureVisible(
      find.byKey(const ValueKey('chessnut-sounds-toggle')),
    );
    final sounds = tester.widget<SwitchSettingTile>(
      find.byKey(const ValueKey('chessnut-sounds-toggle')),
    );
    expect(sounds.value, isFalse);
    await tester.tapAndSettle(
      find.byKey(const ValueKey('settings-back-button')),
    );

    await _enableChessnut(tester);
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Play'));
    await closeHomeBoardSetup(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Play'));
    await tester.pump();
    final illegal =
        Map<String, String>.of(ChessnutProtocol.pieceMapFromFen(dc.kInitialFEN))
          ..remove('e2')
          ..['e5'] = 'P';
    board.position(illegal);
    await tester.pump(const Duration(milliseconds: 250));
    expect(board.beepCommands, isEmpty);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await board.close();
  });

  testWidgets('Chessnut takeback restores the physical board before play', (
    tester,
  ) async {
    setImmediateMaiaPreferences({});
    final board = _FakeElectronicBoard();
    final policy = Float32List(4352)..fillRange(0, 4352, -100);
    policy[MaiaEncoding.moveIndex('e7e5', true)] = 100;
    await _pumpBoard(tester, board, evaluate: (_, _) async => policy);
    await _enableChessnut(tester);
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Play'));
    await closeHomeBoardSetup(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Play'));
    await tester.pump();

    dc.Position game = dc.Chess.initial;
    final afterE4 = _after(game, 'e2e4');
    board.position(afterE4);
    await tester.pump();
    await tester.pump();
    expect(find.text('e5'), findsOneWidget);

    await tester.tapAndSettle(find.byKey(const ValueKey('game-actions-menu')));
    expect(find.text('Takeback'), findsOneWidget);
    await tester.tap(find.text('Takeback'));
    await tester.pump();
    expect(
      find.text('Takeback: restore the lit squares on Chessnut.'),
      findsOneWidget,
    );
    expect(board.ledCommands.last.toSet(), containsAll(const {'e2', 'e4'}));

    await board.disconnect();
    await tester.pump();
    board.ready(afterE4);
    await tester.pump();
    expect(board.ledCommands.last.toSet(), containsAll(const {'e2', 'e4'}));

    board.position(ChessnutProtocol.pieceMapFromFen(dc.kInitialFEN));
    await tester.pump();
    expect(
      find.text('Takeback complete. Your turn on Chessnut.'),
      findsOneWidget,
    );
    await tester.pump();
    final saved = await loadActiveSession();
    final tree = NativeTree.fromJson(saved!['tree'] as Map);
    expect(tree.playedPath.size, 0);
    expect(tree.root.children, hasLength(1));
    expect(tree.root.mainline.map((node) => node.sanMove.san), ['e4', 'e5']);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await board.close();
  });

  for (final ending in ['resign', 'agree', 'claim']) {
    testWidgets('Chessnut takeback restoration cannot reopen $ending ending', (
      tester,
    ) async {
      setImmediateMaiaPreferences({});
      const fen = '4k2r/8/8/8/8/8/8/R3K3 w - - 100 1';
      final board = _FakeElectronicBoard();
      final maia = ControlledMaia();
      final controller = GameController(
        transport: board,
        maiaEvaluator: maia.call,
      );
      try {
        await controller.restoreGameRecord({
          'type': 'game',
          'pgn': AnalysisSession.fromFen(fen).pgn,
          'electronicBoard': 'chessnut-go',
          'chessnutTakebackRestore': true,
        });
        board.ready(_after(controller.position, 'a1a2'));
        await tester.pumpAndSettle();
        expect(controller.snapshot()['chessnutTakebackRestore'], true);
        expect(controller.statusCode, 'restoreLitSquares');
        expect(switch (ending) {
          'resign' => controller.resign(),
          'agree' => controller.agreeDraw(),
          _ => await controller.claimDraw(),
        }, true);
        expect(controller.snapshot()['chessnutTakebackRestore'], isNull);
        final pgn = controller.exportPgn();
        board.position(ChessnutProtocol.pieceMapFromFen(fen));
        await tester.pumpAndSettle();
        expect(controller.finished, true);
        expect(controller.statusCode, switch (ending) {
          'resign' => 'maiaWins',
          'agree' => 'drawByAgreement',
          _ => 'fiftyMoveRule',
        });
        expect(controller.result, ending == 'resign' ? '0-1' : '1/2-1/2');
        expect(controller.snapshot()['chessnutTakebackRestore'], isNull);
        expect(controller.exportPgn(), pgn);
        expect(controller.clock.value.activeClock, isNull);
        expect(controller.canTakeBack, false);
        expect(maia.requests, isEmpty);
      } finally {
        controller.dispose();
        await tester.pump();
        await board.close();
      }
    });
  }

  testWidgets('disconnect still closes the board if clearing LEDs fails', (
    tester,
  ) async {
    setImmediateMaiaPreferences({});
    final board = _FakeElectronicBoard();
    await _pumpBoard(tester, board);
    await openHomeBoardSetup(tester);
    final toggle = find.byKey(const ValueKey('chessnut-connect-button'));
    await tester.ensureVisible(toggle);
    await tester.tapAndSettle(toggle);
    expect(board.connected, isTrue);
    board.failLeds = true;
    await tester.tapAndSettle(toggle);
    expect(board.connected, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
    await board.close();
  });

  testWidgets(
    'pausing during a Maia check alert retains physical move guidance',
    (tester) async {
      setImmediateMaiaPreferences({});
      const pgn = '[Result "*"]\n\n1. e4 e5 2. d4 Nc6 3. Nf3 *';
      final session = AnalysisSession.fromPgn(pgn);
      await _saveBoardGame(pgn);
      final board = _FakeElectronicBoard()..beepGate = Completer<void>();
      final policy = Float32List(4352)..fillRange(0, 4352, -100);
      policy[MaiaEncoding.moveIndex('f8b4', true)] = 100;
      await _pumpBoard(tester, board, evaluate: (_, _) async => policy);
      await tester.openRecentGame();
      board.ready(ChessnutProtocol.pieceMapFromFen(session.positions.last));
      await tester.pump();
      expect(board.beepCommands, hasLength(1));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      final saved = await loadActiveSession();
      expect(saved!['pendingPhysicalMaiaMove'], 'f8b4');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(board.ledCommands.last.toSet(), containsAll(['f8', 'b4']));
      board.beepGate!.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(seconds: 3));
      expect(board.ledCommands.last.toSet(), containsAll(['f8', 'b4']));
      await tester.pumpWidget(const SizedBox.shrink());
      await board.close();
    },
  );

  testWidgets('full tree rejects physical input and releases the transaction', (
    tester,
  ) async {
    setImmediateMaiaPreferences({});
    final tree = NativeTree.fromPgn('*');
    fillNativeTree(tree);
    final existing = tree.root.children.first.sanMove.move;
    final fresh = standardLegalMoves(tree.root.position)
        .firstWhere((m) => m != existing);
    await ActiveSessionStore.save({
      'type': 'game',
      'pgn': tree.exportPlayed(),
      'tree': tree.toJson(),
      'playerIsWhite': true,
      'timePreset': 'unlimited',
      'clockPaused': false,
      'electronicBoard': 'chessnut-go',
    });
    final board = _FakeElectronicBoard();
    final policy = Completer<Float32List>();
    var requests = 0;
    await _pumpBoard(
      tester,
      board,
      evaluate: (_, _) {
        requests++;
        return policy.future;
      },
    );
    await tester.openRecentGame();
    final expected = ChessnutProtocol.pieceMapFromFen(dc.kInitialFEN);
    board.ready(expected);
    await tester.pumpAndSettle();
    final rejected = dc.Chess.initial.play(fresh);
    board.position(ChessnutProtocol.pieceMapFromFen(rejected.fen));
    await tester.pumpAndSettle();
    expect(requests, 0);
    expect(savedGamePgn((await loadActiveSession())!), tree.exportPlayed());
    expect(
      board.ledCommands.last.toSet(),
      ChessnutProtocol.mismatchSquares(
        ChessnutProtocol.pieceMapFromFen(rejected.fen),
        expected,
      ).toSet(),
    );
    // Restore the physical setup, then follow an existing context. This proves
    // rejection did not strand the physical input gate or alter the app board.
    board.position(expected);
    await tester.pumpAndSettle();
    board.position(
      ChessnutProtocol.pieceMapFromFen(dc.Chess.initial.play(existing).fen),
    );
    await tester.pumpAndSettle();
    expect(requests, 1);
    expect(savedGameMoves((await loadActiveSession())!), [
      standardUci(dc.Chess.initial, existing),
    ]);
    expect((await loadActiveSession())!['pendingPhysicalMaiaMove'], isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await board.close();
    policy.complete(Float32List(4352));
    await tester.pump();
  });

  for (final background in [false, true]) {
    testWidgets(
      'failed Maia takeback waits for physical restoration background=$background',
      (tester) async {
        setImmediateMaiaPreferences({});
        final board = _FakeElectronicBoard();
        final maia = ControlledMaia();
        try {
          await _pumpBoard(tester, board, evaluate: maia.call);
          await _enableChessnut(tester);
          await closeHomeBoardSetup(tester);
          await tester.tapAndSettle(
            find.byKey(const ValueKey('home-start-game')),
          );
          board.ready(ChessnutProtocol.pieceMapFromFen(dc.kInitialFEN));
          await tester.pumpAndSettle();
          final afterE4 = dc.Chess.initial.play(dc.Move.parse('e2e4')!);
          board.position(ChessnutProtocol.pieceMapFromFen(afterE4.fen));
          await tester.pumpAndSettle();
          expect(maia.requests, hasLength(1));
          maia.reply('e7e5');
          await tester.pumpAndSettle();
          final afterE5 = afterE4.play(dc.Move.parse('e7e5')!);
          board.position(ChessnutProtocol.pieceMapFromFen(afterE5.fen));
          await tester.pumpAndSettle();
          final afterNf3 = afterE5.play(dc.Move.parse('g1f3')!);
          board.position(ChessnutProtocol.pieceMapFromFen(afterNf3.fen));
          await tester.pumpAndSettle();
          expect(maia.requests, hasLength(2));
          maia.requests.last.$2.completeError(StateError('inference failure'));
          await tester.pumpAndSettle();
          expect((await loadActiveSession())!['maiaFailed'], true);
          await tester.tapAndSettle(
            find.byKey(const ValueKey('game-actions-menu')),
          );
          await tester.tapAndSettle(find.widgetWithText(ListTile, 'Takeback'));
          final waiting = (await loadActiveSession())!;
          expect(savedGameMoves(waiting), ['e2e4']);
          expect(waiting['maiaFailed'], false);
          expect(
            waiting['clockPaused'],
            false,
            reason: 'Restoration must be able to request Maia after the board matches',
          );
          expect(waiting['chessnutTakebackRestore'], true);
          expect(waiting['pendingPhysicalMaiaMove'], isNull);
          expect(
            maia.requests,
            hasLength(2),
            reason: 'Physical board still shows e4 e5 Nf3, not the restored e4',
          );
          expect(
            board.ledCommands.last.toSet(),
            containsAll(['e7', 'e5', 'g1', 'f3']),
          );
          if (background) {
            tester.binding.handleAppLifecycleStateChanged(
              AppLifecycleState.paused,
            );
            await tester.pump();
            tester.binding.handleAppLifecycleStateChanged(
              AppLifecycleState.resumed,
            );
            await tester.pumpAndSettle();
            expect(
              maia.requests,
              hasLength(2),
              reason:
                  'Foreground return must wait for the physical restore target',
            );
          }
          board.position(ChessnutProtocol.pieceMapFromFen(afterE4.fen));
          await tester.pumpAndSettle();
          expect(maia.requests, hasLength(3));
          expect(
            (await loadActiveSession())!['chessnutTakebackRestore'],
            isNot(true),
          );
          expect(savedGameMoves((await loadActiveSession())!), ['e2e4']);
        } finally {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          await board.close();
          for (final request in maia.requests) {
            if (!request.$2.isCompleted) request.$2.complete(Float32List(4352));
          }
          await tester.pump();
        }
      },
    );
  }

  testWidgets(
    'pausing during a human check alert releases committed board input',
    (tester) async {
      setImmediateMaiaPreferences({});
      const pgn = '[Result "*"]\n\n1. e4 e5 2. Bc4 Nc6 *';
      final session = AnalysisSession.fromPgn(pgn);
      await _saveBoardGame(pgn);
      final alert = Completer<void>();
      final board = _FakeElectronicBoard()..beepGate = alert;
      var replies = 0;
      await _pumpBoard(
        tester,
        board,
        evaluate: (positions, _) async {
          final uci = replies++ == 0 ? 'e8f7' : 'g8f6';
          final position = dc.Chess.fromSetup(
            dc.Setup.parseFen(positions.last),
          );
          expect(position.isLegal(dc.Move.parse(uci)!), isTrue);
          return Float32List(4352)
            ..fillRange(0, 4352, -1000)
            ..[MaiaEncoding.moveIndex(uci, true)] = 1000;
        },
      );
      await tester.openRecentGame();
      dc.Position physical = dc.Chess.fromSetup(
        dc.Setup.parseFen(session.positions.last),
      );
      board.ready(ChessnutProtocol.pieceMapFromFen(physical.fen));
      await tester.pumpAndSettle();
      physical = physical.play(physical.parseSan('Bxf7+')!);
      board.position(ChessnutProtocol.pieceMapFromFen(physical.fen));
      await tester.pump();
      expect(board.beepCommands, const [
        [1000, 200],
      ]);
      expect(replies, 0);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(savedGameMoves((await loadActiveSession())!), [
        'e2e4',
        'e7e5',
        'f1c4',
        'b8c6',
        'c4f7',
      ]);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(replies, 1);
      expect((await loadActiveSession())!['pendingPhysicalMaiaMove'], 'e8f7');
      alert.complete();
      board.beepGate = null;
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      expect(board.beepCommands, const [
        [1000, 200],
      ]);
      physical = physical.play(physical.parseSan('Kxf7')!);
      board.position(ChessnutProtocol.pieceMapFromFen(physical.fen));
      await tester.pumpAndSettle();
      expect((await loadActiveSession())!['pendingPhysicalMaiaMove'], isNull);
      physical = physical.play(physical.parseSan('d3')!);
      board.position(ChessnutProtocol.pieceMapFromFen(physical.fen));
      await tester.pumpAndSettle();
      final afterSecondHuman = await loadActiveSession();
      final finalReplies = replies;
      await tester.tapAndSettle(
        find.byKey(const ValueKey('game-actions-menu')),
      );
      final takebackEnabled = tester
          .widget<ListTile>(find.widgetWithText(ListTile, 'Takeback'))
          .enabled;
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await board.close();
      expect(savedGameMoves(afterSecondHuman!), [
        'e2e4',
        'e7e5',
        'f1c4',
        'b8c6',
        'c4f7',
        'e8f7',
        'd2d3',
        'g8f6',
      ]);
      expect(finalReplies, 2);
      expect(takebackEnabled, isTrue);
    },
  );

  testWidgets('a delayed check alert cannot update a disposed game', (
    tester,
  ) async {
    setImmediateMaiaPreferences({});
    const pgn = '[Result "*"]\n\n1. e4 e5 2. Bc4 Nc6 *';
    final session = AnalysisSession.fromPgn(pgn);
    await _saveBoardGame(pgn);
    final board = _FakeElectronicBoard()..beepGate = Completer<void>();
    await _pumpBoard(
      tester,
      board,
      evaluate: (_, _) async => Float32List(4352),
    );
    await tester.openRecentGame();
    final before = dc.Chess.fromSetup(
      dc.Setup.parseFen(session.positions.last),
    );
    board.ready(ChessnutProtocol.pieceMapFromFen(before.fen));
    await tester.pump();
    board.position(_after(before, 'c4f7'));
    await tester.pump();
    expect(board.beepCommands, hasLength(1));
    await tester.pumpWidget(const SizedBox.shrink());
    board.beepGate!.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump();
    final preferences = await SharedPreferences.getInstance();
    final diagnostics = preferences.getStringList('diagnosticEntriesV1') ?? [];
    expect(
      diagnostics.join('\n'),
      isNot(contains('setState() called after dispose')),
    );
    await board.close();
  });

  testWidgets('Chessnut checkmate records and displays the winning result', (
    tester,
  ) async {
    setImmediateMaiaPreferences({});
    const pgn = '''
[Event "Mobile Maia Game"]
[Site "Mobile Maia"]
[Date "2026.09.06"]
[Round "-"]
[White "Player"]
[Black "Maia-3 79M (1600)"]
[Result "*"]

1. b4 e5 2. Bb2 d6 3. c4 Nf6 4. Nc3 Be7 5. e3 O-O 6. Nf3 Bg4
7. Be2 Nc6 8. O-O Nxb4 9. Qb3 a5 10. a3 Nc6 11. Qxb7 Qd7 12. Qb3 Rfb8
13. Qc2 Bf5 14. Bd3 Bxd3 15. Qxd3 Rxb2 16. Nd5 Nxd5 17. cxd5 Nd8
18. h4 Rab8 19. Ng5 Bxg5 20. hxg5 Qb5 21. Qf5 Qxd5 22. g6 hxg6
23. g3 gxf5 24. f4 Rxd2 25. Rf2 Rxf2 26. Rd1 *
''';
    final session = AnalysisSession.fromPgn(pgn);
    await _saveBoardGame(pgn);
    final board = _FakeElectronicBoard();
    final policy = Float32List(4352)..fillRange(0, 4352, -100);
    policy[MaiaEncoding.moveIndex('d5g2', true)] = 100;

    await _pumpBoard(tester, board, evaluate: (_, _) async => policy);
    await tester.openRecentGame();
    dc.Position beforeMate = dc.Chess.fromSetup(
      dc.Setup.parseFen(session.positions.last),
    );
    board.ready(ChessnutProtocol.pieceMapFromFen(beforeMate.fen));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump(const Duration(milliseconds: 250));
    expect(
      board.ledCommands.any(
        (command) => command.toSet().containsAll(const {'d5', 'g2'}),
      ),
      isTrue,
    );
    expect(board.beepCommands, const [
      [1000, 200],
      [1000, 200],
    ]);

    expect(beforeMate.isLegal(beforeMate.parseSan('Qg2#')!), isTrue);
    beforeMate = beforeMate.play(beforeMate.parseSan('Qg2#')!);
    board.position(ChessnutProtocol.pieceMapFromFen(beforeMate.fen));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('Black is victorious'), findsOneWidget);
    expect(find.text('The game is a draw'), findsNothing);
    expect(find.text('Checkmate — Maia wins.'), findsOneWidget);
    final saved = await loadActiveSession();
    expect(savedGamePgn(saved!), contains('[Result "0-1"]'));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await board.close();
  });

  testWidgets('a physical human checkmate sounds two distinct alerts', (
    tester,
  ) async {
    setImmediateMaiaPreferences({});
    const pgn = '''
[Event "Mobile Maia Game"]
[Result "*"]

1. f3 e5 2. g4 *
''';
    final session = AnalysisSession.fromPgn(pgn);
    await _saveBoardGame(pgn, playerIsWhite: false);
    final board = _FakeElectronicBoard();

    await _pumpBoard(
      tester,
      board,
      evaluate: (_, _) async => Float32List(4352),
    );
    await tester.openRecentGame();
    dc.Position beforeMate = dc.Chess.fromSetup(
      dc.Setup.parseFen(session.positions.last),
    );
    board.ready(ChessnutProtocol.pieceMapFromFen(beforeMate.fen));
    await tester.pump();
    board.position(_after(beforeMate, 'd8h4'));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();

    expect(board.beepCommands, const [
      [1000, 200],
      [1000, 200],
    ]);
    expect(find.text('Checkmate — you win!'), findsOneWidget);
    final saved = await loadActiveSession();
    expect(savedGamePgn(saved!), contains('[Result "0-1"]'));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await board.close();
  });

  testWidgets('restored Rxe1 checkmate repairs a stale unfinished result', (
    tester,
  ) async {
    setImmediateMaiaPreferences({});
    const pgn = '''
[Event "Mobile Maia Game"]
[Site "Mobile Maia"]
[SetUp "1"]
[FEN "8/8/8/8/8/6k1/4r3/4R1K1 b - - 0 1"]
[White "Player"]
[Black "Maia-3 79M (1600)"]
[Result "*"]

1... Rxe1# *
''';
    final session = AnalysisSession.fromPgn(pgn);
    expect(session.sanMoves, const ['Rxe1#']);
    expect(
      dc.Chess.fromSetup(dc.Setup.parseFen(session.positions.last)).isCheckmate,
      isTrue,
    );
    await _saveBoardGame(pgn);

    await tester.pumpWidgetAndSettle(const MaterialApp(home: GamePage()));
    await tester.openRecentGame();
    await pumpUntil(
      tester,
      () => find.text('Black is victorious').evaluate().isNotEmpty,
      reason: 'Restored checkmate did not complete its result checkpoint',
    );
    expect(find.text('Black is victorious'), findsOneWidget);
    expect(find.text('The game is a draw'), findsNothing);
    final saved = await loadActiveSession();
    expect(savedGamePgn(saved!), contains('[Result "0-1"]'));
  });

  testWidgets('unlimited mobile games keep the screen awake', (tester) async {
    setImmediateMaiaPreferences({});
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final values = <bool>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    installPlatformActions((call) async {
      if (call.method == 'toggle') {
        values.add(call.arguments['enabled'] as bool);
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(maiaEngineChannel, null),
    );

    await tester.pumpWidgetAndSettle(
      const MaterialApp(
        home: GamePage(
          startingFen: dc.kInitialFEN,
          startingSide: PlayerSide.white,
        ),
      ),
    );
    expect(values, contains(true));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(values.last, isFalse);
  });
}
