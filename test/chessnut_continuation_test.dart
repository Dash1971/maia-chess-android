import 'support/legacy_tree_fixture.dart';

import 'dart:async';
import 'dart:typed_data';

import 'package:chessground/chessground.dart' as cg;
import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/saved_game.dart';
import 'fixtures/electronic_board.dart';
import 'fixtures/immediate_maia_preferences.dart';
import 'fixtures/home_board_setup.dart';
import 'fixtures/widget_actions.dart';

Map<String, Object?> savedGame({
  String pgn = '1. e4 e5 *',
  Map<String, Object?> extra = const {},
}) => {
  'type': 'game',
  'recentState': 'incomplete',
  'pgn': pgn,
  'playerIsWhite': true,
  'electronicBoard': 'chessnut-go',
  'timePreset': 'unlimited',
  'elo': 1700,
  'clockPaused': true,
  ...extra,
};

cg.Chessboard boardWidget(WidgetTester tester) =>
    tester.widget<cg.Chessboard>(find.byType(cg.Chessboard));

Float32List policy(String uci, {bool black = true}) =>
    Float32List(4352)..[MaiaEncoding.moveIndex(uci, black)] = 100;

Future<void> mountGame(
  WidgetTester tester,
  SimulatedElectronicBoard board, {
  Future<Float32List> Function(List<String>, int)? evaluator,
}) async {
  await tester.pumpWidgetAndSettle(
    MaterialApp(
      home: GamePage(
        electronicBoardTransport: board,
        maiaEvaluator: evaluator ?? (_, _) async => policy('b8c6'),
      ),
    ),
  );
}

Future<void> playInApp(WidgetTester tester) async {
  await tester.tapAndSettle(find.text('Play in app'));
}

Future<void> disposeGame(
  WidgetTester tester,
  SimulatedElectronicBoard board,
) async {
  await tester.pumpWidgetAndSettle(const SizedBox.shrink());
  await board.close();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    setImmediateMaiaPreferences({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, (_) async => null);
  });
  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, null),
  );

  testWidgets(
    'valid native position recovers decode error and applies one move',
    (tester) async {
      final board = SimulatedElectronicBoard();
      board.connectFen =
          'rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq e6 0 2';
      await ActiveSessionStore.save(savedGame(extra: {'clockPaused': false}));
      await mountGame(tester, board);
      await tester.openRecentGame();
      await tester.tapAndSettle(find.text('Reconnect'));
      final decoder = ChessnutEventDecoder(detailed: true);
      board.controller.add(
        decoder.decode({
          'type': 'position',
          'data': [0x0e, ...List<int>.filled(31, 0)],
          'nativeReady': true,
          'gattPresent': true,
        }),
      );
      await tester.pumpAndSettle();
      expect(find.text('Reconnect'), findsOneWidget);
      final bytes = <int>[];
      const codes = {
        '.': 0,
        'q': 1,
        'k': 2,
        'b': 3,
        'p': 4,
        'n': 5,
        'R': 6,
        'P': 7,
        'r': 8,
        'B': 9,
        'N': 10,
        'Q': 11,
        'K': 12,
      };
      final after = ChessnutProtocol.pieceMapFromFen(
        'rnbqkbnr/pppp1ppp/8/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R b KQkq - 1 2',
      );
      for (var rank = 8; rank >= 1; rank--) {
        for (var file = 7; file >= 1; file -= 2) {
          final a = after['${String.fromCharCode(97 + file)}$rank'] ?? '.';
          final b = after['${String.fromCharCode(96 + file)}$rank'] ?? '.';
          bytes.add(codes[a]! | (codes[b]! << 4));
        }
      }
      board.controller.add(
        decoder.decode({
          'type': 'position',
          'data': bytes,
          'nativeReady': true,
          'gattPresent': true,
        }),
      );
      await tester.pumpAndSettle();
      expect(find.text('Reconnect'), findsNothing);
      expect(savedGameMoves((await loadActiveSession())!), [
        'e2e4',
        'e7e5',
        'g1f3',
        'b8c6',
      ]);
      expect(board.leds.last, containsAll(['b8', 'c6']));
      final preferences = await SharedPreferences.getInstance();
      expect(
        preferences.getStringList('diagnosticEntriesV1')!.join(),
        contains('recovery=valid-position'),
      );
      await disposeGame(tester, board);
    },
  );

  for (final (name, pgn, result) in [
    ('checkmate', '1. f3 e5 2. g4 Qh4# 0-1', null),
    ('resignation', '[Result "0-1"]\n1. e4 e5 0-1', '0-1'),
    ('agreed draw', '[Result "1/2-1/2"]\n1. e4 e5 1/2-1/2', '1/2-1/2'),
    ('legacy PGN result', '[Result "1-0"]\n1. e4 e5 1-0', null),
  ]) {
    testWidgets('completed $name restores without Chessnut mode', (
      tester,
    ) async {
      final board = SimulatedElectronicBoard();
      await ActiveSessionStore.save(
        savedGame(
          pgn: pgn,
          extra: {
            'recentState': 'completed',
            'forcedResult': result,
            'pendingPhysicalMaiaMove': 'd8h4',
            'chessnutTakebackRestore': true,
          },
        ),
      );
      await mountGame(tester, board);
      await tester.openRecentGame();
      expect(
        find.byKey(const ValueKey('chessnut-status-banner')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('game-conclusion-dialog')),
        findsOneWidget,
      );
      expect(board.connects, 0);
      await tester.tapAt(const Offset(10, 100));
      await tester.pumpAndSettle();
      await tester.tapAndSettle(find.byKey(const ValueKey('game-home-button')));
      await openHomeBoardSetup(tester);
      expect(
        find.widgetWithText(OutlinedButton, 'Connect board'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('chessnut-setup-status')), findsNothing);
      await disposeGame(tester, board);
    });
  }

  testWidgets(
    'saved board game can continue on screen and remembers the choice',
    (tester) async {
      final board = SimulatedElectronicBoard();
      await ActiveSessionStore.save(savedGame(extra: {'flipped': true}));
      await mountGame(tester, board);
      await tester.openRecentGame();
      final fen = boardWidget(tester).controller.fen;
      expect(find.text('Reconnect'), findsOneWidget);
      expect(
        boardWidget(tester).controller.game.playerSide,
        cg.PlayerSide.none,
      );
      await playInApp(tester);
      expect(boardWidget(tester).controller.fen, fen);
      expect(
        boardWidget(tester).controller.game.playerSide,
        cg.PlayerSide.white,
      );
      final saved = (await loadActiveSession())!;
      expect(saved['electronicBoard'], isNull);
      expect(saved['pendingPhysicalMaiaMove'], isNull);
      expect(saved['timePreset'], 'unlimited');
      expect(saved['elo'], 1700);
      expect(saved['flipped'], isTrue);
      expect(saved['recentState'], 'incomplete');
      boardWidget(tester).onMove!(dc.NormalMove.fromUci('g1f3'));
      await tester.pumpAndSettle();
      expect(savedGameMoves((await loadActiveSession())!), [
        'e2e4',
        'e7e5',
        'g1f3',
        'b8c6',
      ]);
      await tester.pumpWidgetAndSettle(const SizedBox.shrink());
      await mountGame(tester, board);
      await tester.openRecentGame();
      expect(
        find.byKey(const ValueKey('chessnut-status-banner')),
        findsNothing,
      );
      expect(
        boardWidget(tester).controller.game.playerSide,
        cg.PlayerSide.white,
      );
      expect(board.connects, 0);
      await disposeGame(tester, board);
    },
  );

  testWidgets('reconnect remains available without switching the saved game', (
    tester,
  ) async {
    final board = SimulatedElectronicBoard();
    final game = savedGame();
    board.connectFen = AnalysisSession.fromPgn(game['pgn']! as String)
        .positions
        .last;
    await ActiveSessionStore.save(game);
    await mountGame(tester, board);
    await tester.openRecentGame();
    await tester.tapAndSettle(
      find.byKey(const ValueKey('chessnut-inline-reconnect')),
    );
    expect(board.connects, 1);
    expect(boardWidget(tester).controller.game.playerSide, cg.PlayerSide.none);
    expect(find.text('Your turn on Chessnut.'), findsOneWidget);
    board.status(ElectronicBoardConnectionState.disconnected);
    await tester.pumpAndSettle();
    expect(find.text('Reconnect'), findsOneWidget);
    expect(find.text('Play in app'), findsOneWidget);
    await playInApp(tester);
    expect(boardWidget(tester).controller.game.playerSide, cg.PlayerSide.white);
    await disposeGame(tester, board);
  });
  Future<void> openBoardPanel(WidgetTester tester) async {
    await tester.tapAndSettle(
      find.byKey(const ValueKey('chessnut-status-button')),
    );
  }

  testWidgets('connected board can be left before connection is lost', (
    tester,
  ) async {
    final board = SimulatedElectronicBoard();
    await ActiveSessionStore.save(savedGame());
    await mountGame(tester, board);
    await tester.openRecentGame();
    board.connectFen = boardWidget(tester).controller.fen;
    await tester.tapAndSettle(find.text('Reconnect'));
    await openBoardPanel(tester);
    expect(find.text('Disconnect'), findsOneWidget);
    await playInApp(tester);
    expect(board.disconnects, 1);
    expect(boardWidget(tester).controller.interactive, isTrue);
    await disposeGame(tester, board);
  });

  for (final failDisconnect in [false, true]) {
    testWidgets(
      'switch during reconnect ignores late events; disconnect failure=$failDisconnect',
      (tester) async {
        final board = SimulatedElectronicBoard();
        final connect = board.connectGate = Completer<void>();
        final disconnect = board.disconnectGate = Completer<void>();
        await ActiveSessionStore.save(savedGame());
        await mountGame(tester, board);
        await tester.openRecentGame();
        final fen = boardWidget(tester).controller.fen;
        await tester.tap(find.text('Reconnect'));
        await tester.pump();
        expect(find.text('Connecting to Chessnut…'), findsOneWidget);
        expect(
          tester
              .widget<TextButton>(
                find.byKey(const ValueKey('chessnut-inline-reconnect')),
              )
              .onPressed,
          isNull,
        );
        await playInApp(tester);
        expect(boardWidget(tester).controller.interactive, isTrue);
        expect((await loadActiveSession())!['electronicBoard'], isNull);
        connect.complete();
        await tester.pump();
        board.controller.addError(PlatformException(code: 'late-error'));
        if (failDisconnect) {
          disconnect.completeError(
            PlatformException(code: 'disconnect_failed'),
          );
        } else {
          // An absent completion must time out without blocking on-screen moves.
          await tester.pump(const Duration(seconds: 3));
          disconnect.complete();
        }
        await tester.pumpAndSettle();
        expect(boardWidget(tester).controller.fen, fen);
        expect(
          find.byKey(const ValueKey('chessnut-status-banner')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
        await disposeGame(tester, board);
      },
    );
  }

  testWidgets(
    'switch cancels an obsolete Maia reply and applies exactly one current reply',
    (tester) async {
      final board = SimulatedElectronicBoard();
      final replies = <Completer<Float32List>>[];
      await ActiveSessionStore.save(savedGame(pgn: '1. e4 *'));
      await mountGame(
        tester,
        board,
        evaluator: (_, _) {
          final reply = Completer<Float32List>();
          replies.add(reply);
          return reply.future;
        },
      );
      await tester.openRecentGame();
      board.connectFen = boardWidget(tester).controller.fen;
      await tester.tapAndSettle(find.text('Reconnect'));
      expect(replies, hasLength(1));
      board.status(ElectronicBoardConnectionState.disconnected);
      await tester.pump();
      await playInApp(tester);
      expect(replies, hasLength(2));
      replies[1].complete(policy('e7e5'));
      await tester.pumpAndSettle();
      replies[0].complete(policy('c7c5'));
      await tester.pumpAndSettle();
      expect(savedGameMoves((await loadActiveSession())!), [
        'e2e4',
        'e7e5',
      ]);
      expect(boardWidget(tester).controller.interactive, isTrue);
      expect(
        (await loadActiveSession())!['pendingPhysicalMaiaMove'],
        isNull,
      );
      await disposeGame(tester, board);
    },
  );

  for (final takeback in [false, true]) {
    testWidgets(
      'switch clears ${takeback ? 'takeback' : 'pending Maia'} guidance despite a late LED write',
      (tester) async {
        final board = SimulatedElectronicBoard();
        await ActiveSessionStore.save(
          savedGame(
            extra: {
              if (takeback) 'chessnutTakebackRestore': true,
              if (!takeback) 'pendingPhysicalMaiaMove': 'e7e5',
              'variations': [
                LegacyVariation(
                  basePly: 0,
                  baseFen: AnalysisSession.start().positions.first,
                  sanMoves: ['d4'],
                ).toJson(),
              ],
            },
          ),
        );
        await mountGame(tester, board);
        await tester.openRecentGame();
        final before = boardWidget(tester).controller.fen;
        board.status(ElectronicBoardConnectionState.ready);
        await tester.pump();
        final gate = board.writeGate = Completer<void>();
        // A new physical position triggers a different mismatch command.
        board.position(AnalysisSession.fromPgn('1. d4 *').positions.last);
        await tester.pump();
        expect(board.writeGate, isNull);
        await openBoardPanel(tester);
        await playInApp(tester);
        gate.complete();
        await tester.pumpAndSettle();
        final commandCount = board.leds.length;
        await tester.pump(const Duration(seconds: 5));
        expect(board.leds, hasLength(commandCount));
        final saved = (await loadActiveSession())!;
        expect(savedGameMoves(saved), ['e2e4', 'e7e5']);
        expect(saved['pendingPhysicalMaiaMove'], isNull);
        expect(saved['chessnutTakebackRestore'], isNull);
        final tree = NativeTree.fromJson(saved['tree'] as Map);
        expect(tree.playedPath.size, 2);
        expect(tree.root.mainline.map((node) => node.sanMove.san), [
          'e4',
          'e5',
        ]);
        expect(tree.root.children.map((node) => node.sanMove.san), [
          'e4',
          'd4',
        ]);
        expect(saved['status'], 'Your move.');
        expect(boardWidget(tester).controller.fen, before);
        expect(boardWidget(tester).controller.interactive, isTrue);
        await disposeGame(tester, board);
      },
    );
  }

  testWidgets(
    'an uncommitted physical move cannot arrive after switching input',
    (tester) async {
      final board = SimulatedElectronicBoard();
      await ActiveSessionStore.save(savedGame());
      await mountGame(tester, board);
      await tester.openRecentGame();
      board.status(ElectronicBoardConnectionState.ready);
      await tester.pump();
      final gate = board.writeGate = Completer<void>();
      board.position(
        AnalysisSession.fromPgn('1. e4 e5 2. Nf3 *').positions.last,
      );
      await tester.pump();
      expect(board.writeGate, isNull);
      await openBoardPanel(tester);
      await playInApp(tester);
      gate.complete();
      await tester.pumpAndSettle();
      expect(savedGameMoves((await loadActiveSession())!), [
        'e2e4',
        'e7e5',
      ]);
      await disposeGame(tester, board);
    },
  );

  testWidgets('failed Maia turn stays retryable after switching input', (
    tester,
  ) async {
    final board = SimulatedElectronicBoard();
    var calls = 0;
    await ActiveSessionStore.save(
      savedGame(pgn: '1. e4 *', extra: {'maiaFailed': true}),
    );
    await mountGame(
      tester,
      board,
      evaluator: (_, _) async {
        calls++;
        return policy('e7e5');
      },
    );
    await tester.openRecentGame();
    await playInApp(tester);
    expect(calls, 0);
    await tester.tapAndSettle(find.text('Maia error. Retry'));
    expect(calls, 1);
    expect(savedGameMoves((await loadActiveSession())!), [
      'e2e4',
      'e7e5',
    ]);
    await disposeGame(tester, board);
  });

  testWidgets(
    'switching cancels a pending draw decision without blocking play',
    (tester) async {
      final board = SimulatedElectronicBoard();
      final draw = Completer<StockfishReview>();
      final session = AnalysisSession.fromFen('7k/8/8/8/8/8/P7/KR6 w - - 0 1');
      await ActiveSessionStore.save(savedGame(pgn: session.pgn));
      await tester.pumpWidgetAndSettle(
        MaterialApp(
          home: GamePage(
            electronicBoardTransport: board,
            drawEvaluator: (_) => draw.future,
          ),
        ),
      );
      await tester.openRecentGame();
      board.connectFen = session.positions.single;
      await tester.tapAndSettle(find.text('Reconnect'));
      await tester.tapAndSettle(
        find.byKey(const ValueKey('game-actions-menu')),
      );
      await tester.tapAndSettle(find.text('Offer draw'));
      await tester.tapAndSettle(
        find.widgetWithText(FilledButton, 'Offer draw'),
      );
      board.status(ElectronicBoardConnectionState.disconnected);
      await tester.pump();
      await playInApp(tester);
      expect(boardWidget(tester).controller.interactive, isTrue);
      draw.complete(const StockfishReview(0, ''));
      await tester.pumpAndSettle();
      expect((await loadActiveSession())!['forcedResult'], isNull);
      expect(
        find.byKey(const ValueKey('game-conclusion-dialog')),
        findsNothing,
      );
      await disposeGame(tester, board);
    },
  );
  testWidgets(
    'switching after Maia checkmate releases the physical acknowledgment gate',
    (tester) async {
      final board = SimulatedElectronicBoard();
      await ActiveSessionStore.save(savedGame(pgn: '1. f3 e5 2. g4 *'));
      await mountGame(tester, board, evaluator: (_, _) async => policy('d8h4'));
      await tester.openRecentGame();
      board.connectFen = boardWidget(tester).controller.fen;
      await tester.tapAndSettle(find.text('Reconnect'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(
        (await loadActiveSession())!['pendingPhysicalMaiaMove'],
        'd8h4',
      );
      expect(
        find.byKey(const ValueKey('game-conclusion-dialog')),
        findsNothing,
      );
      board.status(ElectronicBoardConnectionState.disconnected);
      await tester.pump();
      await playInApp(tester);
      expect(find.text('Black is victorious'), findsOneWidget);
      final saved = (await loadActiveSession())!;
      expect(saved['pendingPhysicalMaiaMove'], isNull);
      expect(saved['recentState'], 'completed');
      expect(savedGameMoves(saved), ['f2f3', 'e7e5', 'g2g4', 'd8h4']);
      await disposeGame(tester, board);
    },
  );
}
