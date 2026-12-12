import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';

import 'board_connection_widget_test.dart' show DiscoveryBoard;
import 'fixtures/saved_game.dart';
import 'fixtures/pump_io.dart';
import 'fixtures/electronic_board.dart';
import 'fixtures/home_board_setup.dart';
import 'fixtures/immediate_maia_preferences.dart';
import 'fixtures/launch_game.dart';
import 'fixtures/view.dart';
import 'fixtures/widget_actions.dart';

const _cycle = ['g1f3', 'g8f6', 'f3g1', 'f6g8'];
const _repeatedPgn =
    '[SetUp "1"]\n'
    '[FEN "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 92 1"]\n\n'
    '1. Nf3 Nf6 2. Ng1 Ng8 3. Nf3 Nf6 4. Ng1 Ng8 *';
final _claim = find.byKey(const ValueKey('draw-claim-dialog'));
final _ending = find.byKey(const ValueKey('game-conclusion-dialog'));

void position(DiscoveryBoard board, dc.Position game) => board.controller.add(
  ElectronicBoardEvent(
    type: 'position',
    boardKind: BoardKind.chessnut,
    boardId: 'selected-board',
    connectionSession: 'session-selected-board',
    position: ChessnutProtocol.pieceMapFromFen(game.fen),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final kind in [BoardKind.chessnut, BoardKind.squareOff]) {
    for (final humanEnds in [false, true]) {
      testWidgets(
        '$kind third occurrence after ${humanEnds ? 'human' : 'Maia'} confirmation',
        (tester) async {
          setTestView(tester, const Size(1000, 1600));
          setImmediateMaiaPreferences({
            maiaPlaySidePreferenceKey: humanEnds ? 'black' : 'white',
          });
          await ActiveSessionStore.clear();
          final board = DiscoveryBoard();
          final maia = ControlledMaia();
          await tester.pumpWidgetAndSettle(
            MaterialApp(
              home: GamePage(
                electronicBoardTransport: board,
                maiaEvaluator: maia.call,
              ),
            ),
          );
          await openHomeBoardSetup(tester);
          await tester.tapAndSettle(
            find.byKey(const ValueKey('chessnut-connect-button')),
          );
          board.status(kind);
          var game = dc.Chess.initial as dc.Position;
          if (kind == BoardKind.chessnut) {
            position(board, game);
          } else {
            await tester.pumpAndSettle();
            await tester.tap(find.byKey(const ValueKey('board-confirm-setup')));
          }
          await tester.pumpAndSettle();
          await closeHomeBoardSetup(tester);
          final start = find.widgetWithIcon(FilledButton, Icons.play_arrow);
          await tester.ensureVisible(start.first);
          await tester.tapAndSettle(start.first);
          for (var ply = 0; ply < 8; ply++) {
            final uci = _cycle[ply % 4];
            final human = (game.turn == dc.Side.white) != humanEnds;
            final before = game;
            game = game.play(dc.NormalMove.fromUci(uci));
            if (human) {
              if (kind == BoardKind.chessnut) {
                position(board, game);
              } else {
                board.bytes(kind, uci.codeUnits);
              }
            } else {
              maia.reply(uci);
              await tester.pumpAndSettle();
              final pending = (await loadActiveSession())!;
              expect(pending['pendingPhysicalMaiaMove'], uci);
              expect(pending['forcedResult'], isNull);
              expect(_ending, findsNothing);
              expect(_claim, findsNothing);
              if (ply == 7 && kind == BoardKind.chessnut) {
                board.controller.add(
                  const ElectronicBoardEvent(
                    type: 'status',
                    connectionState:
                        ElectronicBoardConnectionState.disconnected,
                  ),
                );
                await tester.pumpAndSettle();
                board.status(kind);
                position(board, before);
                await tester.pumpAndSettle();
                expect(_ending, findsNothing);
              }
              if (kind == BoardKind.chessnut) {
                position(board, game);
              } else {
                expect(board.motorMoves.last, uci);
                await tester.tapAndSettle(
                  find.byKey(const ValueKey('board-confirm-motor')),
                );
                expect(_ending, findsNothing);
                await tester.tap(
                  find.byKey(const ValueKey('board-motor-confirm')),
                );
              }
            }
            await tester.pumpAndSettle();
            expect(_claim, findsNothing);
            if (ply < 7) expect(_ending, findsNothing);
          }
          final saved = (await loadActiveSession())!;
          expect(saved['forcedResult'], '1/2-1/2');
          expect(saved['pendingPhysicalMaiaMove'], isNull);
          expect(
            savedGamePgn(saved),
            contains('[Termination "Threefold repetition"]'),
          );
          expect(savedGameMoves(saved), [..._cycle, ..._cycle]);
          expect(maia.requests, hasLength(4));
          expect(_ending, findsOneWidget);
          expect(
            find.descendant(
              of: _ending,
              matching: find.text('Threefold repetition • Draw.'),
            ),
            findsOneWidget,
          );
          await disposeGame(tester);
          await board.controller.close();
        },
      );
    }
  }
  testWidgets(
    'restored e-board threefold waits for reconnect and preserves completed result',
    (tester) async {
      setImmediateMaiaPreferences({});
      await ActiveSessionStore.clear();
      await ActiveSessionStore.save({
        ...gameRecord(pgn: _repeatedPgn, preset: 'unlimited'),
        'electronicBoard': 'chessnut-go',
      });
      final board = SimulatedElectronicBoard();
      final maia = ControlledMaia();
      Future<void> mount() async {
        await tester.pumpWidget(
          MaterialApp(
            home: GamePage(
              electronicBoardTransport: board,
              maiaEvaluator: maia.call,
            ),
          ),
        );
        await tester.openRecentGame();
        await pumpUntil(
          tester,
          () => find.byKey(const ValueKey('game-board')).evaluate().isNotEmpty,
          reason: 'Saved physical repetition game did not finish restoring',
        );
      }

      await mount();
      await tester.pumpAndSettle();
      expect(_ending, findsNothing);
      expect(_claim, findsNothing);
      await board.connect();
      await tester.pumpAndSettle();
      final completed = (await loadActiveSession())!;
      expect(completed['forcedResult'], '1/2-1/2');
      expect(savedGamePositions(completed).last, endsWith(' 100 5'));
      expect(
        savedGamePgn(completed),
        contains('[Termination "Threefold repetition"]'),
      );
      expect(maia.requests, isEmpty);
      await disposeGame(tester);
      await mount();
      await tester.pumpAndSettle();
      expect(
        savedGamePgn((await loadActiveSession())!),
        savedGamePgn(completed),
      );
      expect(_ending, findsOneWidget);
      await disposeGame(tester);
      await board.close();
    },
  );
}
