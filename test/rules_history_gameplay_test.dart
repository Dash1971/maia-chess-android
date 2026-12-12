import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';

import 'fixtures/saved_game.dart';
import 'fixtures/immediate_maia_preferences.dart';
import 'fixtures/launch_game.dart';
import 'endgame_drill_controller_test.dart' show MemoryDrillStore, checkpoint;
import 'fixtures/widget_actions.dart';

const claimKey = ValueKey('draw-claim-dialog');

String fromFen(String fen, String moves) =>
    '[SetUp "1"]\n[FEN "$fen"]\n\n$moves *';

Future<ControlledMaia> mountGame(
  WidgetTester tester,
  String pgn, {
  bool playerWhite = true,
}) async {
  await ActiveSessionStore.save(
    gameRecord(pgn: pgn, playerWhite: playerWhite, preset: 'unlimited'),
  );
  final maia = ControlledMaia();
  await tester.pumpWidgetAndSettle(
    MaterialApp(
      home: GamePage(
        maiaEvaluator: maia.call,
        clockFactory: () => TestClock(0),
      ),
    ),
  );
  await tester.openRecentGame();
  await waitForGameBoard(tester);
  expect(maia.requests, isEmpty);
  return maia;
}

Future<void> movePair(
  WidgetTester tester,
  ControlledMaia maia,
  String human,
  String reply,
) async {
  final previous = maia.requests.length;
  await queueMove(tester, human);
  await tester.pumpAndSettle();
  expect(find.byKey(claimKey), findsNothing);
  expect(maia.requests, hasLength(previous + 1));
  maia.reply(reply);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() async {
    setImmediateMaiaPreferences({
      'temperatureV2': 0.0,
      'topPV2': 1.0,
      'maxOpeningVarietyV1': false,
    });
    await ActiveSessionStore.clear();
  });

  for (final (label, fen, moves) in [
    ('50-move', '7k/3p4/8/4P3/8/8/8/K7 w - - 99 1', ['a1b1']),
    (
      'threefold',
      'r6k/8/8/8/8/8/8/R3K3 w - - 0 1',
      ['e1f1', 'h8g8', 'f1e1', 'g8h8', 'e1f1', 'h8g8', 'f1e1', 'g8h8'],
    ),
  ]) {
    testWidgets(
      'finished v1 $label drill cannot reopen on the shared GamePage',
      (tester) async {
        final store = MemoryDrillStore()
          ..data = checkpoint(
            const DrillConfig(kind: EndgameKind.philidor, seconds: 30),
            fen,
            moves: moves,
            remaining: 24000,
          );
        final drill = EndgameDrillController(store: store);
        addTearDown(drill.dispose);
        await drill.restore();
        final maia = ControlledMaia();
        await tester.pumpWidgetAndSettle(
          MaterialApp(
            home: GamePage(
              drill: drill,
              maiaEvaluator: maia.call,
              clockFactory: () => TestClock(0),
            ),
          ),
        );
        expect(drill.finished, isTrue);
        expect(drill.result, '1/2-1/2');
        expect(drill.success, isTrue);
        expect(maia.requests, isEmpty);
        boardOf(tester).onMove!(dc.NormalMove.fromUci('e1f1'));
        await tester.pumpAndSettle();
        expect(drill.moves, moves);
        expect(maia.requests, isEmpty);
        expect(drill.remainingMillis, 24000);
        await disposeGame(tester);
      },
    );
  }

  testWidgets('returning rooks does not restore castling repetition rights', (
    tester,
  ) async {
    final maia = await mountGame(
      tester,
      fromFen('r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1', '1. Rh2 Rh7 2. Rh1 Rh8'),
    );
    await movePair(tester, maia, 'h1h2', 'h8h7');
    expect(find.byKey(claimKey), findsNothing);
    await movePair(tester, maia, 'h2h1', 'h7h8');
    expect(find.byKey(claimKey), findsNothing);
    // The original board with KQkq is not an extra occurrence of Qq.
    expect(
      boardOf(tester).controller.fen,
      'r3k2r/8/8/8/8/8/8/R3K2R w Qq - 8 5',
    );
    await movePair(tester, maia, 'h1h2', 'h8h7');
    expect(find.byKey(claimKey), findsOneWidget);
    final saved = (await loadActiveSession())!;
    expect(savedGameMoves(saved), hasLength(10));
    expect(saved['forcedResult'], isNull);
    await disposeGame(tester);
  });

  testWidgets('a real double push adds a distinct capturable EP occurrence', (
    tester,
  ) async {
    final maia = await mountGame(
      tester,
      fromFen(
        '7k/3p4/8/4P3/8/8/8/K7 b - - 0 1',
        '1... d5 2. Kb1 Kg8 3. Ka1 Kh8',
      ),
    );
    await movePair(tester, maia, 'a1b1', 'h8g8');
    expect(find.byKey(claimKey), findsNothing);
    await movePair(tester, maia, 'b1a1', 'g8h8');
    expect(find.byKey(claimKey), findsNothing);
    // d5's original capturable d6 target cannot count as this EP-free board.
    expect(boardOf(tester).controller.fen, '7k/8/8/3pP3/8/8/8/K7 w - - 8 6');
    final previous = maia.requests.length;
    await queueMove(tester, 'a1b1');
    await tester.pumpAndSettle();
    expect(find.byKey(claimKey), findsOneWidget);
    // Maia waits for the answer to the claim (D86).
    expect(maia.requests, hasLength(previous));
    final saved = (await loadActiveSession())!;
    expect(savedGamePositions(saved)[1], contains(' w - d6 '));
    expect(savedGameMoves(saved), hasLength(10));
    await disposeGame(tester);
  });

  testWidgets(
    'takeback removes abandoned repetition occurrences before replay',
    (tester) async {
      final maia = await mountGame(
        tester,
        '1. Nf3 Nf6 2. Ng1 Ng8 3. Nf3 Nf6 *',
      );
      await tester.tapAndSettle(
        find.byKey(const ValueKey('game-actions-menu')),
      );
      await tester.tapAndSettle(find.text('Takeback'));
      expect(savedGameMoves((await loadActiveSession())!), [
        'g1f3',
        'g8f6',
        'f3g1',
        'f6g8',
      ]);
      await movePair(tester, maia, 'g1f3', 'g8f6');
      expect(find.byKey(claimKey), findsNothing);
      await movePair(tester, maia, 'f3g1', 'f6g8');
      expect(find.byKey(claimKey), findsOneWidget);
      expect(savedGameMoves((await loadActiveSession())!), hasLength(8));
      await disposeGame(tester);
    },
  );

  for (final white in [true, false]) {
    for (final kingside in [true, false]) {
      testWidgets(
        '${white ? 'White' : 'Black'} king-on-rook ${kingside ? 'O-O' : 'O-O-O'} survives Maia sampling and save/restore',
        (tester) async {
          final turn = white ? 'w' : 'b';
          final rank = white ? '1' : '8';
          final other = white ? '8' : '1';
          final file = kingside ? 'g' : 'c';
          final human = 'e$rank$file$rank';
          final maiaMove = 'e$other$file$other';
          final maia = await mountGame(
            tester,
            fromFen('r3k2r/3p1p2/8/8/8/8/3P1P2/R3K2R $turn KQkq - 0 1', ''),
            playerWhite: white,
          );
          await queueMove(tester, 'e$rank${kingside ? 'h' : 'a'}$rank');
          await tester.pumpAndSettle();
          expect(maia.requests, hasLength(1));
          maia.reply(maiaMove);
          await tester.pumpAndSettle();
          final expected = kingside
              ? 'r4rk1/3p1p2/8/8/8/8/3P1P2/R4RK1 $turn - - 2 2'
              : '2kr3r/3p1p2/8/8/8/8/3P1P2/2KR3R $turn - - 2 2';
          expect(boardOf(tester).controller.fen, expected);
          final saved = (await loadActiveSession())!;
          expect(savedGameMoves(saved), [human, maiaMove]);
          final replay = AnalysisSession.fromPgn(savedGamePgn(saved));
          expect(replay.uciMoves, [human, maiaMove]);
          expect(replay.sanMoves, List.filled(2, kingside ? 'O-O' : 'O-O-O'));
          await disposeGame(tester);
          final restored = ControlledMaia();
          await tester.pumpWidgetAndSettle(
            MaterialApp(
              home: GamePage(
                maiaEvaluator: restored.call,
                clockFactory: () => TestClock(0),
              ),
            ),
          );
          await tester.openRecentGame();
          await waitForGameBoard(tester);
          expect(boardOf(tester).controller.fen, expected);
          expect(restored.requests, isEmpty);
          expect(savedGameMoves((await loadActiveSession())!), [
            human,
            maiaMove,
          ]);
          await disposeGame(tester);
        },
      );
    }
  }
}
