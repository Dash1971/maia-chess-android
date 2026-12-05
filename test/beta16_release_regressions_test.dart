import 'support/legacy_tree_fixture.dart';

import 'dart:math';

import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';

import 'fixtures/saved_game.dart';
import 'fixtures/launch_game.dart';
import 'fixtures/immediate_maia_preferences.dart';
import 'fixtures/widget_actions.dart';

void main() {
  setUp(() {
    setImmediateMaiaPreferences({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, (_) async => null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  testWidgets(
    'legacy game variation survives equivalent en-passant FEN notation',
    (tester) async {
      final session = AnalysisSession.fromPgn('1. e4 e5 1-0');
      final fields = session.positions[1].split(' ');
      fields[3] = 'e3';
      final legacyFen = fields.join(' ');
      expect(legacyFen, isNot(session.positions[1]));
      await ActiveSessionStore.save({
        ...gameRecord(pgn: session.pgn, result: '1-0'),
        'variations': [
          LegacyVariation(
            basePly: 1,
            baseFen: legacyFen,
            sanMoves: const ['c5', 'Nf3'],
            annotations: const [
              {
                'comments': ['Keep Sicilian note'],
              },
            ],
          ).toJson(),
        ],
      });
      await tester.pumpWidgetAndSettle(const MaterialApp(home: GamePage()));
      await tester.openRecentGame();
      final saved = (await loadActiveSession())!;
      final pgn = saved['pgn'] as String;
      expect(pgn, contains('Keep Sicilian note'));
      final root = TreeFixture.parseTree(pgn).single;
      expect(root.sanMoves, ['e4', 'e5']);
      expect(root.children.single.sanMoves, ['c5', 'Nf3']);
      await disposeGame(tester);
    },
  );

  testWidgets(
    'takeback nests a legacy continuation under its abandoned parent',
    (tester) async {
      final session = AnalysisSession.fromPgn('1. e4 e5 2. d4 d5 *');
      final fields = session.positions[3].split(' ');
      fields[3] = 'd3';
      final legacyFen = fields.join(' ');
      await ActiveSessionStore.save({
        ...gameRecord(pgn: session.pgn),
        'variations': [
          LegacyVariation(
            basePly: 3,
            baseFen: legacyFen,
            sanMoves: const ['c5'],
            annotations: const [
              {
                'comments': ['Keep counterattack'],
              },
            ],
          ).toJson(),
        ],
      });
      await tester.pumpWidgetAndSettle(const MaterialApp(home: GamePage()));
      await tester.openRecentGame();
      await tester.tapAndSettle(
        find.byKey(const ValueKey('game-actions-menu')),
      );
      await tester.tapAndSettle(find.text('Takeback'));
      final saved = (await loadActiveSession())!;
      final lines = fixtureJson(saved)
          .map(
            (value) => LegacyVariation.fromJson(
              Map<String, dynamic>.from(value as Map),
            ),
          )
          .toList();
      expect(lines, hasLength(1));
      expect(lines.single.sanMoves, ['d4', 'd5']);
      expect(lines.single.children.single.sanMoves, ['c5']);
      expect(saved['pgn'], contains('Keep counterattack'));
      expect(AnalysisSession.fromPgn(saved['pgn'] as String).uciMoves, [
        'e2e4',
        'e7e5',
      ]);
      await disposeGame(tester);
    },
  );

  test(
    'variation matching preserves a legally available en-passant distinction',
    () {
      final session = AnalysisSession.fromPgn('1. e4 a6 2. e5 d5 3. Nf3 *');
      final fen = session.positions[4];
      expect(
        dc.Chess.fromSetup(dc.Setup.parseFen(fen)).fen.split(' ')[3],
        'd6',
      );
      final withoutCapture = fen.replaceFirst(' d6 ', ' - ');
      expect(
        () => TreeFixture.export(
          session.pgn,
          session.sanMoves,
          [
            LegacyVariation(
              basePly: 4,
              baseFen: withoutCapture,
              sanMoves: const ['Nc3'],
              annotations: const [
                {
                  'comments': ['Different legal position'],
                },
              ],
            ),
          ],
          mainPositions: session.positions,
          preserveEmptyMainline: true,
        ),
        throwsFormatException,
      );
    },
  );

  test('invalid orphan positions fail conversion instead of silently losing saved data', () {
    final session = AnalysisSession.fromPgn('1. e4 e5 *');
    for (final invalid in ['invalid', '8/8/8/8/8/8/8/8 b - - 0 1']) {
      expect(
        () => TreeFixture.export(session.pgn, session.sanMoves, [
          LegacyVariation(basePly: 1, baseFen: invalid, sanMoves: const ['c5']),
        ], mainPositions: session.positions),
        throwsFormatException,
      );
    }
  });

  for (final seed in [20260910, 20260911, 20260912]) {
    testWidgets(
      'release trace $seed: moves, repeated takebacks, stale replies and reopen',
      (tester) async {
        final random = Random(seed);
        dc.Position expected = dc.Chess.initial;
        final expectedHistory = <dc.Position>[expected];
        final uci = <String>[];
        final clocks = <List<int>>[
          [300000, 300000],
        ];
        final liveClocks = [300000, 300000];
        var clockActive = false;
        var maia = ControlledMaia();
        await ActiveSessionStore.save(
          gameRecord(
            pgn: '[Event "Release trace $seed"]\n\n{Keep opening note} *',
            white: 300000,
            black: 300000,
            history: clocks,
          ),
        );

        Future<void> open() async {
          await tester.pumpWidgetAndSettle(
            MaterialApp(
              home: GamePage(
                maiaEvaluator: maia.call,
                clockFactory: () => TestClock(0),
              ),
            ),
          );
          await tester.openRecentGame();
          clockActive = false;
        }

        String chooseMove() {
          final legal = standardLegalMoves(expected);
          return standardUci(expected, legal[random.nextInt(legal.length)]);
        }

        void recordMove(String move) {
          final color = expected.turn == dc.Side.white ? 0 : 1;
          expect(expected.isLegal(dc.NormalMove.fromUci(move)), isTrue);
          expected = expected.play(dc.NormalMove.fromUci(move));
          expectedHistory.add(expected);
          uci.add(move);
          // Live undo keeps elapsed/increments; historical snapshots stay
          // separate. The first move after reopening Recent is free.
          if (clockActive) liveClocks[color] += 2000;
          clockActive = true;
          clocks.add(List<int>.of(liveClocks));
        }

        Future<void> verify() async {
          final saved = (await loadActiveSession())!;
          final pgn = saved['pgn'] as String;
          expect(savedGameMoves(saved), uci);
          expect(AnalysisSession.fromPgn(pgn).uciMoves, uci);
          expect(saved['clockHistory'], clocks);
          expect([saved['whiteMillis'], saved['blackMillis']], liveClocks);
          expect(pgn, contains('Keep opening note'));
          expect(
            dc.PgnGame.parsePgn(pgn).headers['Event'],
            'Release trace $seed',
          );
          expect(dc.PgnGame.parsePgn(pgn).moves.mainline().length, uci.length);
          expect(RegExp(r'\[%clk ').allMatches(pgn).length, uci.length);
          expect(
            dc.Chess.fromSetup(
              dc.Setup.parseFen(boardOf(tester).controller.fen),
            ).fen,
            dc.Chess.fromSetup(dc.Setup.parseFen(expected.fen)).fen,
          );
          // Validate all exported branches, not only the played main line.
          TreeFixture.parseTree(pgn);
          final leaves = <String>{};
          void visit(dc.PgnNode<dc.PgnNodeData> node, List<String> path) {
            if (node.children.isEmpty) {
              expect(
                leaves.add(path.join(' ')),
                isTrue,
                reason: 'Duplicate continuation in release trace $seed: $path',
              );
            }
            for (final child in node.children) {
              visit(child, [...path, child.data.san]);
            }
          }

          visit(dc.PgnGame.parsePgn(pgn).moves, []);
          expect(tester.takeException(), isNull);
        }

        Future<void> takeBack(int count) async {
          await tester.tapAndSettle(
            find.byKey(const ValueKey('game-actions-menu')),
          );
          await tester.tapAndSettle(find.text('Takeback'));
          for (var i = 0; i < count; i++) {
            expectedHistory.removeLast();
            expected = expectedHistory.last;
            uci.removeLast();
            clocks.removeLast();
          }
        }

        await open();
        for (var turn = 0; turn < 40 && !expected.isGameOver; turn++) {
          final human = chooseMove();
          boardOf(tester).onMove!(dc.NormalMove.fromUci(human));
          recordMove(human);
          await tester.pumpAndSettle();
          if (expected.isGameOver) break;
          final actual = (await loadActiveSession())!;
          expect(
            maia.requests,
            isNotEmpty,
            reason:
                'turn=$turn human=$human expected=$uci actual=${savedGameMoves(actual)} paused=${actual['clockPaused']} result=${actual['forcedResult']} status=${actual['statusCode']} board=${boardOf(tester).controller.fen}',
          );
          final reply = chooseMove();
          if (turn % 7 == 2) {
            // Undo while inference is pending, then deliver the old result.
            await takeBack(1);
            maia.reply(reply);
            await tester.pumpAndSettle();
          } else {
            maia.reply(reply);
            recordMove(reply);
            await tester.pumpAndSettle();
            if (expected.isGameOver) break;
            if (turn % 3 == 0) await takeBack(2);
          }
          await verify();
          if (turn % 4 == 0) {
            final before = (await loadActiveSession())!['pgn'];
            await tester.tapAndSettle(
              find.byKey(const ValueKey('game-actions-menu')),
            );
            await tester.tapAndSettle(find.text('Analysis Board'));
            Navigator.of(tester.element(find.byType(ReviewPage))).pop();
            await tester.pumpAndSettle();
            expect(
              (await loadActiveSession())!['pgn'],
              before,
              reason:
                  'Review visit must preserve the complete PGN at turn $turn',
            );
            await verify();
          }
          if (turn % 5 == 0) {
            tester.binding.handleAppLifecycleStateChanged(
              AppLifecycleState.paused,
            );
            await tester.pumpAndSettle();
            await disposeGame(tester);
            tester.binding.handleAppLifecycleStateChanged(
              AppLifecycleState.resumed,
            );
            // Paused bindings suppress the earlier SizedBox disposal frame.
            await tester.pump();
            expect(find.byType(GamePage), findsNothing);
            maia = ControlledMaia();
            await open();
            // Loading must not append a clock snapshot or replay a takeback.
            await verify();
          }
        }
        await disposeGame(tester);
      },
      timeout: const Timeout(Duration(minutes: 3)),
    );
  }
}
