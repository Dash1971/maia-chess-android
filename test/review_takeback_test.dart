import 'support/legacy_tree_fixture.dart';

import 'package:chessground/chessground.dart' as cg;
import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/widget_actions.dart';

import 'dart:math';

import 'package:flutter/services.dart';

import 'fixtures/saved_game.dart';
import 'fixtures/launch_game.dart';
import 'fixtures/immediate_maia_preferences.dart';
import 'fixtures/nested_takeback_game.dart';

void main() {
  group('Position boundaries', () {
    testWidgets('audit: first-move takeback does not replace the actual game', (
      tester,
    ) async {
      await tester.pumpWidgetAndSettle(
        MaterialApp(
          home: ReviewPage(
            source: NativeTree.fromPgn('[Result "*"]\n\n1. d4 (1. e4 e5) d5 *'),
            playerIsWhite: true,
            onHome: () => true,

            evaluator: (_) async => const StockfishReview(0, 'e2e4'),
          ),
        ),
      );
      expect(find.text('d4'), findsOneWidget);
      expect(find.text('d5'), findsOneWidget);
    });
    testWidgets(
      'audit: replaying a saved first move preserves its continuation',
      (tester) async {
        await tester.pumpWidgetAndSettle(
          MaterialApp(
            home: ReviewPage(
              source: NativeTree.fromPgn('[Result "*"]\n\n*'),
              playerIsWhite: true,
              onHome: () => true,

              evaluator: (_) async => const StockfishReview(0, 'e2e4'),
            ),
          ),
        );
        for (final uci in ['e2e4', 'e7e5', 'g1f3']) {
          tester.widget<cg.Chessboard>(find.byType(cg.Chessboard)).onMove!(
            dc.NormalMove.fromUci(uci),
          );
          await tester.pumpAndSettle();
        }
        for (var i = 0; i < 3; i++) {
          await tester.tapAndSettle(find.byTooltip('Previous move'));
        }
        tester.widget<cg.Chessboard>(find.byType(cg.Chessboard)).onMove!(
          dc.NormalMove.fromUci('e2e4'),
        );
        await tester.pumpAndSettle();
        expect(find.text('e5'), findsOneWidget);
        expect(find.text('Nf3'), findsOneWidget);
      },
    );
  });
  group('Legacy continuations', () {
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
        expect(savedGamePgn(saved), contains('Keep counterattack'));
        expect(AnalysisSession.fromPgn(savedGamePgn(saved)).uciMoves, [
          'e2e4',
          'e7e5',
        ]);
        await disposeGame(tester);
      },
    );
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
            final pgn = savedGamePgn(saved);
            expect(savedGameMoves(saved), uci);
            expect(AnalysisSession.fromPgn(pgn).uciMoves, uci);
            expect(saved['clockHistory'], clocks);
            expect([saved['whiteMillis'], saved['blackMillis']], liveClocks);
            expect(pgn, contains('Keep opening note'));
            expect(
              dc.PgnGame.parsePgn(pgn).headers['Event'],
              'Release trace $seed',
            );
            expect(
              dc.PgnGame.parsePgn(pgn).moves.mainline().length,
              uci.length,
            );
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
                  reason:
                      'Duplicate continuation in release trace $seed: $path',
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
              final before = savedGamePgn((await loadActiveSession())!);
              await tester.tapAndSettle(
                find.byKey(const ValueKey('game-actions-menu')),
              );
              await tester.tapAndSettle(find.text('Analysis Board'));
              Navigator.of(tester.element(find.byType(ReviewPage))).pop();
              await tester.pumpAndSettle();
              expect(
                savedGamePgn((await loadActiveSession())!),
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
  });
  group('Nested takebacks', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({
        'humanTiming': false,
        'temperatureV2': 0.0,
      });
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
    Future<void> action(WidgetTester tester, String label) async {
      await tester.tapAndSettle(
        find.byKey(const ValueKey('game-actions-menu')),
      );
      await tester.tapAndSettle(find.text(label));
    }

    void expectSingleAbandonedLine(String pgn) {
      final moves = dc.PgnGame.parsePgn(pgn).moves;
      var parent = moves;
      for (var ply = 0; ply < 23; ply++) {
        parent = parent.children.first;
      }
      // Replaying Qxe7 shares its native prefix; the actual divergence is the
      // next move Kg2 versus the unplayed Qe2 continuation.
      expect(parent.children, hasLength(1));
      expect(parent.children.single.data.san, 'Qxe7');
      parent = parent.children.single;
      expect(parent.children, hasLength(2));
      expect(parent.children.first.data.san, 'Kg2');
      final line = parent.children[1];
      expect(
        [line.data.san, ...line.mainline().map((n) => n.san)],
        ['Qe2', 'Qd7', 'Qe3'],
      );
      expect(RegExp('Queen note').allMatches(pgn), hasLength(1));
      expect(RegExp('Reply note').allMatches(pgn), hasLength(1));
    }

    testWidgets(
      'nested takebacks stay unique through review visits and reopen',
      (tester) async {
        final maia = ControlledMaia();
        await ActiveSessionStore.save(
          gameRecord(
            pgn: nestedTakebackGame,
            playerWhite: false,
            white: 300000,
            black: 300000,
            history: [
              for (var i = 0; i <= 27; i++) [300000 + i * 37, 300000 + i * 43],
            ],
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
        }

        await open();
        await action(tester, 'Takeback');
        expect(savedGameMoves((await loadActiveSession())!), hasLength(25));
        await action(tester, 'Takeback');
        expect(savedGameMoves((await loadActiveSession())!), hasLength(23));
        boardOf(tester).onMove!(dc.NormalMove.fromUci('d8e7'));
        await tester.pumpAndSettle();
        maia.reply('g1g2');
        await tester.pumpAndSettle();
        final before = (await loadActiveSession())!;
        expectSingleAbandonedLine(savedGamePgn(before));
        for (var visit = 0; visit < 8; visit++) {
          await action(tester, 'Analysis Board');
          expect(find.byType(ReviewPage), findsOneWidget);
          Navigator.of(tester.element(find.byType(ReviewPage))).pop();
          await tester.pumpAndSettle();
          final saved = (await loadActiveSession())!;
          expectSingleAbandonedLine(savedGamePgn(saved));
          for (final key in [
            'uciMoves',
            'positions',
            'clockHistory',
            'whiteMillis',
            'blackMillis',
            'pgn',
          ]) {
            expect(saved[key], before[key], reason: 'visit $visit: $key');
          }
          if (visit.isOdd) {
            tester.binding.handleAppLifecycleStateChanged(
              AppLifecycleState.paused,
            );
            await tester.pumpAndSettle();
            tester.binding.handleAppLifecycleStateChanged(
              AppLifecycleState.resumed,
            );
            await disposeGame(tester);
            await open();
          }
        }
        await disposeGame(tester);
        expect(tester.takeException(), isNull);
      },
    );
    testWidgets(
      'imported same-move annotated RAVs retain their contexts without growth',
      (tester) async {
        final original = duplicatedTakebackGame.replaceFirst('*', '1-0');
        final expected = NativeTree.fromPgn(original).export();
        void expectImported(String pgn) {
          var parent = dc.PgnGame.parsePgn(pgn).moves;
          for (var ply = 0; ply < 23; ply++) {
            parent = parent.children.first;
          }
          expect(parent.children, hasLength(4));
          expect(parent.children.first.mainline().map((n) => n.san), ['Kg2']);
          final annotations = <String>[];
          for (final branch in parent.children.skip(1)) {
            expect(
              [branch.data.san, ...branch.mainline().map((n) => n.san)],
              ['Qxe7', 'Qe2', 'Qd7', 'Qe3'],
            );
            annotations.add(
              [
                branch.data,
                ...branch.mainline(),
              ].expand((n) => n.comments ?? const <String>[]).join('|'),
            );
          }
          expect(annotations, [
            'Queen note',
            'Reply note',
            'Queen note|Reply note',
          ]);
          final actualTree = NativeTree.fromPgn(pgn);
          expect(actualTree.headers['TimeControl'], '180+2');
          actualTree.headers.remove('TimeControl');
          expect(actualTree.export(), expected);
        }

        await ActiveSessionStore.save(
          gameRecord(pgn: original, playerWhite: false, result: '1-0'),
        );
        for (var reopen = 0; reopen < 3; reopen++) {
          await tester.pumpWidgetAndSettle(const MaterialApp(home: GamePage()));
          await tester.openRecentGame();
          await tester.pumpAndSettle();
          final before = (await loadActiveSession())!;
          expectImported(savedGamePgn(before));
          await tester.tapAndSettle(
            find.widgetWithText(TextButton, 'Analysis Board'),
          );
          Navigator.of(tester.element(find.byType(ReviewPage))).pop();
          await tester.pumpAndSettle();
          final saved = (await loadActiveSession())!;
          expectImported(savedGamePgn(saved));
          expect(saved['clockHistory'], before['clockHistory']);
          expect(
            AnalysisSession.fromPgn(savedGamePgn(saved)).uciMoves,
            hasLength(25),
          );
          expect(saved['forcedResult'], '1-0');
          await disposeGame(tester);
        }
        expect(tester.takeException(), isNull);
      },
    );
  });
}
