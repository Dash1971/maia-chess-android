import 'support/legacy_tree_fixture.dart';

import 'package:chessground/chessground.dart' as cg;
import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';

import 'endgame_drill_controller_test.dart' show MemoryDrillStore, policy;
import 'fixtures/saved_game.dart';
import 'fixtures/review_contract.dart' show flushReviewContent;
import 'fixtures/immediate_maia_preferences.dart';
import 'fixtures/launch_game.dart' show ControlledMaia;
import 'fixtures/widget_actions.dart';

class CastlingDrillPositions extends EndgamePositions {
  CastlingDrillPositions(this.fen, this.white);
  final String fen;
  final bool white;
  @override
  EndgameStart choose(EndgameKind kind, {required bool noPawns}) =>
      EndgameStart(fen, 'castling-interaction-fixture', white);
}

String root(bool white, {bool rights = true}) =>
    'r3k2r/8/8/8/8/8/8/R3K2R ${white ? 'w' : 'b'} '
    '${rights ? 'KQkq' : '-'} - 0 1';

cg.Chessboard board(WidgetTester tester) =>
    tester.widget<cg.Chessboard>(find.byType(cg.Chessboard));

Offset center(WidgetTester tester, String name) {
  final b = board(tester);
  final rect = tester.getRect(find.byType(cg.Chessboard));
  final square = dc.Square.fromName(name);
  final white = b.orientation == dc.Side.white;
  return rect.topLeft +
      Offset(
        ((white ? square.file : 7 - square.file) + .5) * b.size / 8,
        ((white ? 7 - square.rank : square.rank) + .5) * b.size / 8,
      );
}

void main() {
  setUp(() async {
    setImmediateMaiaPreferences({});
    await ActiveSessionStore.clear();
  });

  for (final flow in ['live', 'review', 'drill']) {
    for (final white in [true, false]) {
      for (final kingside in [true, false]) {
        for (final ontoRook in [true, false]) {
          for (final drag in [true, false]) {
            final rank = white ? '1' : '8';
            final from = 'e$rank';
            final canonical = '$from${kingside ? 'g' : 'c'}$rank';
            final gesture =
                '$from${ontoRook ? (kingside ? 'h' : 'a') : (kingside ? 'g' : 'c')}$rank';
            final san = kingside ? 'O-O' : 'O-O-O';
            testWidgets(
              '$flow ${white ? 'White' : 'Black'} $san '
              '${ontoRook ? 'onto rook' : 'two squares'} ${drag ? 'drag' : 'tap'}',
              (tester) async {
                final fen = root(white);
                final maia = ControlledMaia();
                EndgameDrillController? drill;
                String? reviewPgn;
                Widget page;
                if (flow == 'review') {
                  // Keep a different mainline so castling must create a RAV.
                  final session = AnalysisSession.fromPgn(
                    '[SetUp "1"]\n[FEN "$fen"]\n\n'
                    '${white ? '1.' : '1...'} Rb${white ? '1' : '8'} *',
                  );
                  page = ReviewPage(
                    source: NativeTree.fromPgn(session.pgn),
                    playerIsWhite: white,
                    initialCurrentFen: fen,
                    maiaElo: 1600,
                    evaluator: (_) async => const StockfishReview(0, ''),
                    maiaEvaluator: (_, _) async => null,
                    onHome: () => true,
                    onContentSaved: (tree) async {
                      reviewPgn = tree.export();
                    },
                  );
                } else {
                  if (flow == 'drill') {
                    drill = EndgameDrillController(
                      store: MemoryDrillStore(),
                      positions: CastlingDrillPositions(fen, white),
                      evaluator: (_, _) async => policy(),
                    );
                    expect(
                      await drill.newPosition(
                        const DrillConfig(
                          kind: EndgameKind.queen,
                          noPawns: true,
                          elo: 1600,
                          seconds: 0,
                          increment: 0,
                        ),
                      ),
                      isTrue,
                    );
                  }
                  page = GamePage(
                    drill: drill,
                    startingFen: flow == 'live' ? fen : null,
                    startingSide: white ? PlayerSide.white : PlayerSide.black,
                    startingTimePreset: TimePreset.unlimited,
                    maiaEvaluator: maia.call,
                  );
                }
                await tester.pumpWidgetAndSettle(
                  MaterialApp(
                    navigatorObservers: [maiaRouteObserver],
                    home: page,
                  ),
                );
                expect(board(tester).controller.fen, fen);
                final start = center(tester, from);
                final end = center(tester, gesture.substring(2));
                if (drag) {
                  await tester.dragFrom(start, end - start);
                } else {
                  await tester.tapAt(start);
                  await tester.pump();
                  await tester.tapAt(end);
                }
                await tester.pumpAndSettle();
                final expected = playSan(
                  dc.Chess.fromSetup(dc.Setup.parseFen(fen)),
                  san,
                );
                expect(board(tester).controller.fen, expected.fen);
                if (flow == 'review') {
                  expect(reviewPgn, isNull);
                  await flushReviewContent(tester);
                  final tree = TreeFixture.parseTree(reviewPgn!);
                  expect(tree, hasLength(2));
                  expect(tree.first.sanMoves, ['Rb${white ? '1' : '8'}']);
                  final line = tree.singleWhere(
                    (line) => line.sanMoves.first == san,
                  );
                  expect(line.sanMoves, [san]);
                  final reimported = AnalysisSession.fromPgn(
                    '[SetUp "1"]\n[FEN "$fen"]\n\n'
                    '${white ? '1.' : '1...'} ${line.sanMoves.single} *',
                  );
                  expect(reimported.uciMoves, [canonical]);
                } else {
                  final saved =
                      drill?.gameRecord ?? (await loadActiveSession())!;
                  expect(savedGameMoves(saved), [canonical]);
                  expect(
                    AnalysisSession.fromPgn(savedGamePgn(saved)).uciMoves,
                    [canonical],
                  );
                  expect(savedGamePgn(saved), contains(san));
                  expect(maia.requests, hasLength(1));
                }
                expect(tester.takeException(), isNull);
                await tester.pumpWidgetAndSettle(const SizedBox.shrink());
                drill?.dispose();
              },
            );
          }
        }
      }
    }
  }

  for (final white in [true, false]) {
    testWidgets(
      'normalization does not grant missing castling rights (${white ? 'White' : 'Black'})',
      (tester) async {
        final fen = root(white, rights: false);
        final maia = ControlledMaia();
        await tester.pumpWidgetAndSettle(
          MaterialApp(
            home: GamePage(
              startingFen: fen,
              startingSide: white ? PlayerSide.white : PlayerSide.black,
              startingTimePreset: TimePreset.unlimited,
              maiaEvaluator: maia.call,
            ),
          ),
        );
        board(tester).onMove!(dc.NormalMove.fromUci(white ? 'e1h1' : 'e8h8'));
        await tester.pumpAndSettle();
        expect(board(tester).controller.fen, fen);
        expect(savedGameMoves((await loadActiveSession())!), isEmpty);
        expect(maia.requests, isEmpty);
        expect(tester.takeException(), isNull);
        await tester.pumpWidgetAndSettle(const SizedBox.shrink());
      },
    );
  }
}
