import 'fixtures/saved_game.dart';

import 'dart:io';

import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';

import 'fixtures/immediate_maia_preferences.dart';

import 'fixtures/clock.dart';

GameController start({
  String fen = dc.kInitialFEN,
  int elapsed = 17,
  bool continuation = false,
}) {
  final controller = GameController(
    clockFactory: () => TestClock(elapsed),
    startingFen: continuation ? fen : null,
  );
  controller.startNewGame(
    initialPosition: dc.Chess.fromSetup(dc.Setup.parseFen(fen)),
    headers: {'Result': '*', if (fen != dc.kInitialFEN) 'FEN': fen},
    playerSide: dc.Side.white,
    whiteMillis: 60000,
    blackMillis: 60000,
    incrementMillis: 2000,
    timed: true,
  );
  return controller;
}

void main() {
  setUp(() => setImmediateMaiaPreferences({}));
  for (final kind in [
    'fresh',
    'reopened empty',
    'continuation',
    'played',
    'completed',
    'takeback',
    'custom setup',
  ]) {
    testWidgets(
      'Home retains $kind only when it contains a game or source context',
      (tester) async {
        final controller = start(
          continuation: kind == 'continuation',
          fen: kind == 'custom setup'
              ? '4k3/8/8/8/8/8/8/R3K3 w - - 0 1'
              : dc.kInitialFEN,
        );
        if (kind == 'played' || kind == 'takeback') {
          controller.clock.resume(controller.position.turn, activated: true);
          expect(controller.makeMove(dc.Move.parse('e2e4')!), isTrue);
          if (kind == 'takeback') controller.takeback(1);
        }
        if (kind == 'completed') controller.resign();
        await controller
            .saveGame(); // Include the real zero-move autosave before Home.
        RecentSession? archived;
        if (kind == 'reopened empty') {
          await ActiveSessionStore.clear();
          archived = (await ActiveSessionStore.recent()).single;
          await ActiveSessionStore.open(archived.id);
          await controller.restoreGameRecord((await loadActiveSession())!);
        }
        expect(await loadActiveSession(), isNotNull);
        expect(await controller.goHome(), isTrue);
        final saved = await loadActiveSession();
        final recent = await ActiveSessionStore.recent();
        expect(recent, kind == 'fresh' ? isEmpty : hasLength(1));
        expect(
          saved,
          const ['fresh', 'reopened empty'].contains(kind)
              ? isNull
              : recent.single.data,
        );
        if (archived != null) {
          expect(recent.single.id, archived.id);
          expect(recent.single.data, archived.data);
        }
        if (kind == 'takeback') {
          expect(savedGamePgn(recent.single.data), contains('e4'));
        }
        controller.dispose();
      },
    );
  }

  for (final (pgn, termination, status) in [
    ('[FEN "7k/5Q2/6K1/8/8/8/8/8 b - - 0 1"]\n\n*', 'Stalemate', 'stalemate'),
    (
      '[FEN "7k/8/6K1/8/8/8/8/8 w - - 0 1"]\n\n*',
      'Insufficient material',
      'insufficientMaterial',
    ),
    (
      '1. Nf3 Nf6 2. Ng1 Ng8 3. Nf3 Nf6 4. Ng1 Ng8 5. Nf3 Nf6 6. Ng1 Ng8 7. Nf3 Nf6 8. Ng1 Ng8 *',
      'Fivefold repetition',
      'fivefoldRepetition',
    ),
  ]) {
    testWidgets('natural $termination is named and exported after restore', (
      tester,
    ) async {
      final controller = start();
      controller.loadGame(
        tree: NativeTree.fromPgn(pgn),
        clockHistory: null,
        playerSide: dc.Side.white,
        whiteMillis: 12345,
        blackMillis: 23456,
        incrementMillis: 0,
        timed: true,
        paused: false,
        activated: true,
        savedStatus: 'gameInProgress',
      );
      expect(controller.result, '1/2-1/2');
      expect(controller.statusCode, status);
      expect(controller.clock.paused, isTrue);
      expect(controller.tree.headers['Termination'], termination);
      expect(controller.exportPgn(), contains('[Termination "$termination"]'));
      final saved = controller.snapshot();
      await controller.restoreGameRecord(saved);
      expect(controller.statusCode, status);
      expect(controller.tree.headers['Termination'], termination);
      expect(pair(controller.clock.value), [12345, 23456]);
      controller.dispose();
    });
  }

  testWidgets(
    'active clock move records one native played node and paired increment',
    (tester) async {
      final controller = start();
      controller.clock.resume(controller.position.turn, activated: true);
      expect(controller.makeMove(dc.Move.parse('e2e4')!), isTrue);
      expect(
        controller.position.fen,
        'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1',
      );
      expect(controller.ply, 1);
      expect(controller.sanMoves, ['e4']);
      expect(controller.uciMoves, ['e2e4']);
      expect(pair(controller.clockAt(1)), [61983, 60000]);
      expect(controller.savedClockHistory, [
        [60000, 60000],
        [61983, 60000],
      ]);
      expect(controller.tree.root.children, hasLength(1));
      controller.dispose();
    },
  );

  testWidgets('expired clock prevents a move or an increment', (tester) async {
    late TestClock watch;
    final controller = GameController(clockFactory: () => watch = TestClock(0));
    controller.startNewGame(
      initialPosition: dc.Chess.initial,
      headers: {'Result': '*'},
      playerSide: dc.Side.white,
      whiteMillis: 1000,
      blackMillis: 7000,
      incrementMillis: 2000,
      timed: true,
    );
    controller.clock.resume(controller.position.turn, activated: true);
    watch.milliseconds = 1000;
    expect(controller.makeMove(dc.Move.parse('e2e4')!), isFalse);
    expect(controller.ply, 0);
    expect(controller.tree.root.children, isEmpty);
    expect(controller.result, '0-1');
    expect(controller.tree.headers['Termination'], 'Time forfeit');
    expect(pair(controller.clock.value), [0, 7000]);
    expect(pair(controller.clockAt(0)), [1000, 7000]);
    controller.dispose();
  });

  testWidgets('human can claim after their own 100th reversible halfmove', (
    tester,
  ) async {
    final controller = start(fen: '4k3/8/8/8/8/8/8/R3K3 w - - 99 1');
    controller.clock.resume(controller.position.turn, activated: true);
    expect(controller.makeMove(dc.Move.parse('a1a2')!), isTrue);
    expect(controller.isPlayerTurn, isFalse);
    expect(controller.drawClaimAvailable, isTrue);
    expect(await controller.claimDraw(), isTrue);
    expect(controller.result, '1/2-1/2');
    expect(controller.tree.headers['Termination'], '50-move rule');
    expect(pair(controller.clockAt(1)), [61983, 60000]);
    expect(pair(controller.clock.value), [61983, 59983]);
    controller.dispose();
  });

  testWidgets('mandatory 150th halfmove freezes the increment checkpoint', (
    tester,
  ) async {
    final controller = start(fen: '4k3/8/8/8/8/8/8/R3K3 w - - 149 1');
    controller.clock.resume(controller.position.turn, activated: true);
    expect(controller.makeMove(dc.Move.parse('a1a2')!), isTrue);
    expect(controller.result, '1/2-1/2');
    expect(controller.naturalGameOver, isTrue);
    expect(controller.tree.headers['Termination'], '75-move rule');
    expect(controller.statusCode, 'seventyFiveMoveRule');
    expect(controller.forcedResult, isNull);
    expect(pair(controller.clock.value), [61983, 60000]);
    expect(controller.clock.value.activeClock, isNull);
    controller.dispose();
  });

  testWidgets('mate precedes the mandatory 150-halfmove ending', (
    tester,
  ) async {
    final controller = start(fen: '7k/8/5KQ1/8/8/8/8/8 w - - 149 1');
    controller.clock.resume(controller.position.turn, activated: true);
    expect(controller.makeMove(dc.Move.parse('g6g7')!), isTrue);
    expect(controller.position.isCheckmate, isTrue);
    expect(controller.position.halfmoves, 150);
    expect(controller.result, '1-0');
    expect(pair(controller.clock.value), [61983, 60000]);
    controller.dispose();
  });

  for (final unknown in [false, true]) {
    testWidgets(
      'imported clock and local ${unknown ? 'unknown' : 'paired'} undo reading stay distinct',
      (tester) async {
        final tree = NativeTree.fromPgn(
          '1. e4 {[%clk 0:00:09]} e5 {Keep note} *',
        );
        final controller = GameController(clockFactory: () => TestClock(17));
        controller.loadGame(
          tree: tree,
          clockHistory: unknown
              ? [
                  null,
                  null,
                  [61001, 61002],
                ]
              : [
                  [60000, 60000],
                  [61001, 60000],
                  [61001, 61002],
                ],
          playerSide: dc.Side.black,
          whiteMillis: 7000,
          blackMillis: 9000,
          incrementMillis: 2000,
          timed: true,
          paused: true,
          activated: true,
          savedStatus: 'gameInProgress',
        );
        controller.takeback(1);
        expect(controller.sanMoves, ['e4']);
        expect(
          controller.tree.mainline.branches.single.clock,
          const Duration(seconds: 9),
        );
        expect(pair(controller.clock.value), [7000, 9000]);
        expect(controller.clock.paused, isTrue);
        expect(pair(controller.clockAt(1)), unknown ? null : [61001, 60000]);
        expect(controller.tree.root.mainline.last.localClockCheckpoint, isNull);
        expect(controller.tree.export(), contains('Keep note'));
        expect(controller.tree.export(), contains('[%clk 0:00:09]'));
        if (unknown) expect(controller.savedClockHistory, [null, null]);
        controller.dispose();
      },
    );
  }

  for (final notes in ['mixed', 'empty', 'absent']) {
    testWidgets(
      'takeback preserves $notes native annotations through export/reopen',
      (tester) async {
        final tree = NativeTree.fromPgn('1. e4 {Played [%clk 0:00:09]} e5 *');
        final undone = tree.root.mainline.last;
        undone.nags = [1, 14, 146];
        if (notes == 'mixed') {
          undone.comments = [
            dc.PgnComment.fromPgn(
              'Keep prose [%eval 0.42,12] [%emt 0:00:03] '
              '[%cal Ge2e4] [%csl Ye4] [%foo bar] [%clk 0:00:08]',
            ),
            const dc.PgnComment(text: 'Raw [%clk broken] prose [%clk]'),
            const dc.PgnComment(clock: Duration(seconds: 7)),
          ];
          undone.startingComments = [
            dc.PgnComment.fromPgn(
              'Starting prose [%clk invalid] [%emt 0:00:02]',
            ),
          ];
        } else if (notes == 'empty') {
          undone.comments = [];
          undone.startingComments = [
            const dc.PgnComment(clock: Duration(seconds: 7)),
          ];
        }
        final controller = GameController();
        controller.loadGame(
          tree: tree,
          clockHistory: [
            [60000, 60000],
            [59000, 60000],
            [59000, 58000],
          ],
          playerSide: dc.Side.black,
          whiteMillis: 59000,
          blackMillis: 58000,
          incrementMillis: 0,
          timed: true,
          paused: true,
          activated: true,
          savedStatus: 'gameInProgress',
        );
        expect(undone.localClockCheckpoint, isNotNull);
        controller.takeback(1);
        expect(controller.sanMoves, ['e4']);
        expect(undone.localClockCheckpoint, isNull);
        expect(
          controller.tree.root.mainline.first.clock,
          const Duration(seconds: 9),
        );
        if (notes == 'mixed') {
          expect(
            undone.startingComments!.single.makeComment(),
            dc.PgnComment.fromPgn('Starting prose [%emt 0:00:02]')
                .makeComment(),
          );
        }
        controller.clock.resume(controller.position.turn, activated: true);
        expect(controller.makeMove(dc.Move.parse('c7c5')!), isTrue);
        expect(controller.sanMoves, ['e4', 'c5']);
        final reopened = NativeTree.fromJson(controller.tree.toJson());
        final reopenedUndone = reopened.root.mainline.first.children
            .singleWhere((branch) => branch.sanMove.san == 'e5');
        for (final branch in [undone, reopenedUndone]) {
          expect(branch.nags, [1, 14, 146]);
          expect(branch.clock, isNull);
          if (notes == 'mixed') {
            expect(branch.comments!.map((c) => c.makeComment()), [
              dc.PgnComment.fromPgn(
                'Keep prose [%eval 0.42,12] [%emt 0:00:03] '
                '[%cal Ge2e4] [%csl Ye4] [%foo bar]',
              ).makeComment(),
              dc.PgnComment.fromPgn('Raw prose [%clk]').makeComment(),
            ]);
            expect(
              branch.startingComments!.single.makeComment(),
              dc.PgnComment.fromPgn('Starting prose [%emt 0:00:02]')
                  .makeComment(),
            );
          } else {
            expect(branch.comments, isNull);
            expect(branch.startingComments, isNull);
          }
        }
        if (notes == 'mixed') {
          expect(controller.exportPgn(), contains('Keep prose'));
          expect(controller.exportPgn(), isNot(contains('[%clk broken]')));
        }
        controller.dispose();
      },
    );
  }

  testWidgets('free first move preserves the Black-to-move root checkpoint', (
    tester,
  ) async {
    const fen = '4k3/8/8/8/8/8/p7/4K3 b - - 0 1';
    final controller = GameController(clockFactory: () => TestClock(17));
    controller.loadGame(
      tree: NativeTree.fromPgn(AnalysisSession.fromFen(fen).pgn),
      clockHistory: [
        [30000, 60000],
      ],
      playerSide: dc.Side.black,
      whiteMillis: 30000,
      blackMillis: 60000,
      incrementMillis: 2000,
      timed: true,
      paused: true,
      activated: false,
      savedStatus: 'gameInProgress',
    );
    controller.resume();
    await tester.pump(const Duration(seconds: 10));
    expect(pair(controller.clock.value), [30000, 60000]);
    expect(pair(controller.clockAt(0)), [30000, 60000]);
    expect(controller.makeMove(dc.Move.parse('a2a1q')!), isTrue);
    expect(pair(controller.clockAt(1)), [30000, 60000]);
    expect(pair(controller.clockAt(0)), [30000, 60000]);
    expect(controller.uciMoves, ['a2a1q']);
    controller.dispose();
  });
  testWidgets(
    'Review annotations retain source headers and local clock pairs',
    (tester) async {
      final source = NativeTree.fromPgn(
        '[White "Original Player"]\n[Date "2026.12.01"]\n\n1. e4 {[%clk 0:00:09]} e5 *',
      );
      final controller = GameController(clockFactory: () => TestClock(17));
      controller.timePreset = TimePreset.custom;
      controller.customMinutes = 1;
      controller.loadGame(
        tree: source,
        clockHistory: [
          [60000, 60000],
          null,
          [61001, 61002],
        ],
        playerSide: dc.Side.white,
        whiteMillis: 61001,
        blackMillis: 61002,
        incrementMillis: 0,
        timed: true,
        paused: true,
        activated: true,
        savedStatus: 'gameInProgress',
      );
      final edited = source.copy();
      edited.headers['White'] = 'Annotation import';
      edited.headers['Date'] = '2026.12.03';
      controller.acceptAnnotations(edited);
      final saved = controller.snapshot();
      expect(controller.tree.headers['White'], 'Original Player');
      expect(controller.tree.headers['Date'], '2026.12.01');
      expect(saved['clockHistory'], [
        [60000, 60000],
        null,
        [61001, 61002],
      ]);
      expect(
        controller.tree.mainline.branches.first.clock,
        const Duration(seconds: 9),
      );
      expect(controller.clockAt(1), isNull);
      expect(controller.tree.export(), contains('[%clk 0:00:09]'));
      controller.dispose();
    },
  );
  testWidgets(
    'live takeback keeps charged time and historical metadata distinct',
    (tester) async {
      final watch = TestClock(0);
      final controller = GameController(clockFactory: () => watch);
      controller.loadGame(
        tree: NativeTree.fromPgn('1. e4 e5 *'),
        clockHistory: [
          [60000, 60000],
          [60000, 60000],
          [60000, 62000],
        ],
        playerSide: dc.Side.white,
        whiteMillis: 5000,
        blackMillis: 7000,
        incrementMillis: 2000,
        timed: true,
        paused: false,
        activated: true,
        savedStatus: 'gameInProgress',
      );
      watch.milliseconds = 500;
      controller.takeback(2);
      expect(controller.ply, 0);
      expect(pair(controller.clock.value), [4500, 7000]);
      expect(controller.clock.value.activeClock, dc.Side.white);
      expect(pair(controller.clockAt(0)), [60000, 60000]);
      expect(controller.savedClockHistory, [
        [60000, 60000],
      ]);
      watch.milliseconds = 100;
      controller.pause();
      controller.resume();
      expect(pair(controller.clock.value), [4400, 7000]);
      expect(controller.clock.value.activeClock, dc.Side.white);
      expect(controller.makeMove(dc.Move.parse('e2e4')!), isTrue);
      expect(pair(controller.clockAt(1)), [6400, 7000]);
      controller.dispose();
    },
  );

  testWidgets(
    'paused drill takeback preserves its pair and activation without starting a watch',
    (tester) async {
      final watch = TestClock(0);
      final drill = EndgameDrillController()
        ..config = const DrillConfig(kind: EndgameKind.queen, seconds: 30);
      final controller = GameController(
        clockFactory: () => watch,
        drill: drill,
      );
      controller.loadGame(
        tree: NativeTree.fromPgn('1. e4 e5 *'),
        clockHistory: [
          [60000, 60000],
        ],
        playerSide: dc.Side.white,
        whiteMillis: 5000,
        blackMillis: 7000,
        incrementMillis: 2000,
        timed: true,
        paused: false,
        activated: true,
        savedStatus: 'gameInProgress',
      );
      watch.milliseconds = 500;
      controller.pause();
      await controller.takeBack();
      expect(controller.ply, 0);
      expect(pair(controller.clock.value), [4500, 7000]);
      expect(controller.clock.paused, true);
      expect(controller.clock.activated, true);
      expect(watch.isRunning, false);
      controller.resume();
      expect(controller.clock.value.activeClock, dc.Side.white);
      expect(controller.clock.activated, true);
      expect(pair(controller.clock.value), [4500, 7000]);
      controller.dispose();
      drill.dispose();
    },
  );

  for (final (name, pgn) in [
    ('free first move', '*'),
    ('Black to move', '1. e4 *'),
    ('White to move', '1. e4 e5 *'),
    ('completed timeout', '1. e4 e5 0-1'),
    ('legacy unfinished', 'incomplete_game.pgn'),
    ('legacy checkmate', 'checkmate.pgn'),
    ('legacy checkmate without recorded result', 'checkmate.pgn'),
  ]) {
    testWidgets('saved clock restore: $name', (tester) async {
      final legacy = pgn.endsWith('.pgn');
      var source = legacy
          ? File('tool/hardening/fixtures/$pgn').readAsStringSync()
          : pgn;
      final naturalMate = name == 'legacy checkmate without recorded result';
      if (naturalMate) {
        source = source
            .replaceFirst('[Result "0-1"]', '[Result "*"]')
            .replaceFirst(RegExp(r'0-1\s*$'), '*');
      }
      final root = source == '*', timeout = name == 'completed timeout';
      final mate = name.startsWith('legacy checkmate');
      final completed = timeout || mate;
      final watch = TestClock(0);
      final controller = GameController(clockFactory: () => watch);
      final tree = NativeTree.fromPgn(
        root || legacy
            ? source
            : '[Date "2000.01.02"]\n${timeout ? '[Termination "Time forfeit"]\n' : ''}\n$source',
      );
      final history = timeout
          ? [
              [60000, 60000],
              [58000, 60000],
              [0, 23456],
            ]
          : List.generate(
              tree.playedPath.size + 1,
              (ply) => legacy
                  ? [60000 - ply * 137, 60000 - ply * 213]
                  : [60000, 60000],
            );
      final expected = [timeout ? 0 : 12345, 23456];
      await controller.restoreGameRecord({
        'type': 'game',
        'pgn': legacy ? source : (root ? tree.export() : tree.exportPlayed()),
        if (!root && !legacy) 'tree': tree.toJson(),
        if (legacy) ...{
          'schema': 1,
          'positions': [for (final node in tree.playedNodes) node.position.fen],
          'uciMoves': tree.uciMoves.toList(),
          'recentState': completed ? 'completed' : 'incomplete',
          'customMinutes': 15,
          'customIncrement': 10,
        },
        'timePreset': root || legacy ? 'custom' : 'blitz',
        if (root) ...{'customMinutes': 1, 'customIncrement': 2},
        'playerIsWhite':
            completed ||
            tree.root.nodeAt(tree.playedPath).position.turn == dc.Side.white,
        'whiteMillis': expected[0],
        'blackMillis': expected[1],
        'clockHistory': history,
        'clockPaused': false,
        'savedAt': root ? '2001-01-01T00:00:00Z' : '2000-01-02T00:00:00Z',
        if (completed) ...{
          'forcedResult': '0-1',
          if (timeout) 'statusCode': 'whiteOutOfTime',
        },
      });
      expect(pair(controller.clock.value), expected);
      expect(controller.savedClockHistory, history);
      if (!root && !legacy) {
        expect(controller.tree.headers['Date'], '2000.01.02');
      }
      if (completed) {
        expect(controller.result, '0-1');
        expect(controller.position.isCheckmate, mate);
        expect(controller.naturalGameOver, naturalMate);
        if (naturalMate) expect(controller.statusCode, 'checkmateMaiaWins');
        if (timeout) {
          expect(controller.statusCode, 'whiteOutOfTime');
          expect(controller.tree.headers['Termination'], 'Time forfeit');
        }
        expect(controller.clock.value.activeClock, isNull);
      } else {
        expect(controller.finished, false);
        if (root) {
          expect(pair(controller.clockAt(0)), [60000, 60000]);
          expect(controller.clock.value.activeClock, isNull);
          watch.milliseconds = 900000;
        }
        await tester.pump(
          root ? const Duration(minutes: 1) : const Duration(milliseconds: 100),
        );
        expect(pair(controller.clock.value), expected);
        expect(controller.finished, false);
        if (root) {
          expect(controller.makeMove(dc.Move.parse('e2e4')!), isTrue);
          expect(pair(controller.clockAt(1)), expected);
          expect(controller.clock.value.activeClock, dc.Side.black);
        }
      }
      controller.dispose();
    });
  }

  for (final publicCommand in [false, true]) {
    testWidgets(
      'takeback public=$publicCommand cannot replace an expired position or its timeout material',
      (tester) async {
        final watch = TestClock(0);
        final controller = GameController(clockFactory: () => watch);
        controller.loadGame(
          tree: NativeTree.fromPgn(
            '[SetUp "1"]\n[FEN "4k3/8/8/8/8/8/8/R3K3 w - - 0 1"]\n\n1. Ra2 Kd7 *',
          ),
          clockHistory: null,
          playerSide: dc.Side.white,
          whiteMillis: 1000,
          blackMillis: 7000,
          incrementMillis: 2000,
          timed: true,
          paused: false,
          activated: true,
          savedStatus: 'gameInProgress',
        );
        watch.milliseconds = 1000;
        if (publicCommand) {
          await controller.takeBack();
        } else {
          controller.takeback(1);
        }
        expect(controller.ply, 2);
        expect(controller.result, '1/2-1/2');
        expect(controller.statusCode, 'timeoutInsufficientMaterial');
        expect(controller.tree.headers['Termination'], 'Time forfeit');
        expect(pair(controller.clock.value), [0, 7000]);
        controller.dispose();
      },
    );
  }
  testWidgets('claim command checks deadline before presentation tick', (
    tester,
  ) async {
    late TestClock watch;
    final controller = GameController(clockFactory: () => watch = TestClock(0));
    controller.startNewGame(
      initialPosition: dc.Chess.fromSetup(
        dc.Setup.parseFen('4k2r/8/8/8/8/8/8/R3K3 w - - 100 1'),
      ),
      headers: {'Result': '*'},
      playerSide: dc.Side.white,
      whiteMillis: 1000,
      blackMillis: 7000,
      incrementMillis: 2000,
      timed: true,
    );
    controller.clock.resume(controller.position.turn, activated: true);
    expect(controller.drawClaimAvailable, isTrue);
    watch.milliseconds = 1000;
    expect(await controller.claimDraw(), isFalse);
    expect(controller.result, '0-1');
    expect(controller.tree.headers['Termination'], 'Time forfeit');
    expect(controller.ply, 0);
    expect(pair(controller.clock.value), [0, 7000]);
    controller.dispose();
  });
}
