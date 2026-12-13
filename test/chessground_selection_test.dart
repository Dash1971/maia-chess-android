// ignore_for_file: invalid_use_of_internal_member
import 'package:chessground/chessground.dart' as cg;
import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';

void main() {
  test('Mobile Maia keeps move on release disabled', () {
    expect(mobileMaiaInteractiveBoardSettings.moveOnRelease, isFalse);
    expect(const BoardPreferences().interactiveSettings.moveOnRelease, isFalse);
  });

  for (final release in [false, true]) {
    for (final premove in [false, true]) {
      testWidgets(
        'second-piece selection retains gesture policy (release=$release, premove=$premove)',
        (tester) async {
          final moves = <dc.Move>[];
          final controller = cg.ChessboardController(
            game: cg.GameData(
              fen: premove
                  ? dc.Chess.initial.fen.replaceFirst(' w ', ' b ')
                  : dc.Chess.initial.fen,
              playerSide: cg.PlayerSide.white,
              sideToMove: premove ? dc.Side.black : dc.Side.white,
              validMoves: premove
                  ? const {}
                  : const {
                      dc.Square.g1: {dc.Square.h3, dc.Square.f3},
                      dc.Square.h2: {dc.Square.h3, dc.Square.h4},
                    },
            ),
          );
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Center(
                  child: cg.Chessboard(
                    size: 280,
                    orientation: dc.Side.white,
                    controller: controller,
                    settings: mobileMaiaInteractiveBoardSettings.copyWith(
                      moveOnRelease: release,
                    ),
                    onMove: (move, {bool? viaDragAndDrop}) => moves.add(move),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          Offset point(dc.Square square) =>
              tester.getTopLeft(find.byType(cg.Chessboard)) +
              Offset((square.file + .5) * 35, (7 - square.rank + .5) * 35);
          await tester.tapAt(point(dc.Square.g1));
          await tester.pumpAndSettle();
          expect(controller.highlightNotifier.selected, dc.Square.g1);
          final drag = await tester.startGesture(point(dc.Square.h2));
          await tester.pump();
          // The unchanged move-on-press premove path clears the selection;
          // the upstream fix applies to move-on-release selection instead.
          final clearsSelection = premove && !release;
          expect(
            controller.highlightNotifier.selected,
            clearsSelection ? isNull : dc.Square.h2,
          );
          await drag.moveTo(point(dc.Square.h3));
          await tester.pump();
          await drag.up();
          await tester.pumpAndSettle();
          if (premove) {
            expect(controller.premove?.uci, clearsSelection ? isNull : 'h2h3');
            expect(moves, isEmpty);
          } else {
            expect(moves.single.uci, 'h2h3');
          }
          await tester.pumpWidget(const SizedBox.shrink());
          controller.dispose();
        },
      );
    }
  }
}
