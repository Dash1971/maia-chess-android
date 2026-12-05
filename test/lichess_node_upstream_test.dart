// Focused contracts adapted from Lichess Mobile d675ab8; GPL-3.0.
// This is a selected, locally maintained subset, not the complete upstream suite.
// Provenance and canonical coverage: lib/src/lichess/UPSTREAM.md.

import 'package:dartchess/dartchess.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/src/lichess/model/common/san_move.dart';
import 'package:maia_chess/src/lichess/model/common/node.dart';
import 'package:maia_chess/src/lichess/model/common/uci.dart';

void main() {
  test('addNodeAt, navigates to existing sibling even if only disambiguated id exists', () {
    const pgn = '1. e4 (1. e4 e5) 1... c6 *';
    final root = Root.fromPgnGame(PgnGame.parsePgn(pgn));
    // Delete the mainline (1. e4 c6)
    root.deleteAt(UciPath.fromId(root.children[0].id));
    expect(root.children.length, 1);
    final remainingDisambiguatedId = root.children[0].id;
    expect(
      remainingDisambiguatedId,
      equals(UciCharPair.disambiguated(UciCharPair.fromUci('e2e4'), 1)),
    );

    // User plays 'e4' (which has base ID)
    final branch = Branch(
      sanMove: SanMove('e4', Move.parse('e2e4')!),
      position: Chess.initial,
    );
    final (newPath, isNewNode) = root.addNodeAt(UciPath.empty, branch);

    expect(isNewNode, isFalse);
    expect(newPath, equals(UciPath.fromId(remainingDisambiguatedId)));
    expect(root.children.length, 1);
  });

  test('merge keeps the existing continuation and imported sidelines', () {
    final root = Root.fromPgnMoves('e4 e5 Nf3');
    final other = Root.fromPgnGame(
      PgnGame.parsePgn('1. e4 {[%clk 0:00:59.123]} e5 (1... c5 {Imported}) *'),
    );
    root.merge(other);
    expect(root.mainline.map((node) => node.sanMove.san), ['e4', 'e5', 'Nf3']);
    final e4 = root.children.single;
    expect(e4.clock, const Duration(milliseconds: 59123));
    expect(e4.children.map((node) => node.sanMove.san), ['e5', 'c5']);
    final imported = e4.children[1];
    expect(imported.comments!.single.text, 'Imported');
    final reopened = Root.fromPgnGame(PgnGame.parsePgn(root.makePgn()));
    expect(
      reopened.children.single.children[1].comments!.single.text,
      'Imported',
    );
    expect(reopened.mainline.last.sanMove.san, 'Nf3');
  });

  for (final (name, pgn, standard, native) in [
    ('e1g1 -> e1h1', '1. e4 e5 2. Nf3 Nf6 3. Bc4 Bc5 4. O-O', 'e1g1', 'e1h1'),
    (
      'e8g8 -> e8h8',
      '1. e4 e5 2. Nf3 Nf6 3. Bc4 Bc5 4. O-O O-O',
      'e8g8',
      'e8h8',
    ),
    (
      'e1c1 -> e1a1',
      '1. d4 d5 2. Nc3 Nc6 3. Be3 Be6 4. Qd3 Qd6 5. O-O-O',
      'e1c1',
      'e1a1',
    ),
    (
      'e8c8 -> e8a8',
      '1. d4 d5 2. Nc3 Nc6 3. Be3 Be6 4. Qd3 Qd6 5. O-O-O O-O-O',
      'e8c8',
      'e8a8',
    ),
  ]) {
    test(name, () {
      final root = Root.fromPgnGame(PgnGame.parsePgn(pgn));
      final path = root.mainlinePath;
      final original = root.makePgn();
      final move = Move.parse(standard)!;
      expect(root.normalizeMove(root.position, move), Move.parse(native));
      expect(root.mainline.last.sanMove.move, Move.parse(native));
      final (selected, added) = root.addMoveAt(path.penultimate, move);
      expect(selected, path);
      expect(added, isFalse);
      expect(root.makePgn(), original);
    });
  }

  test('only convert king moves in altCastlingMove', () {
    final root = Root.fromPgnGame(
      PgnGame.parsePgn(
        '1. e4 e5 2. Bc4 Qh4 3. Nf3 Qxh2 4. Ke2 Qxh1 5. Qe1 Qh5 6. Qh1',
      ),
    );
    final original = root.makePgn();
    root.addMoveAt(root.mainlinePath.penultimate, Move.parse('e1g1')!);
    expect(root.makePgn(), isNot(original));
  });

  test('do not convert castling move if rook is on the alternative castling square', () {
    final root = Root.fromPgnGame(
      PgnGame.parsePgn(
        '[FEN "rnbqkbnr/pppppppp/8/8/8/2NBQ3/PPPPPPPP/2R1KBNR w KQkq - 0 1"]',
      ),
    );
    final original = root.makePgn();
    final move = Move.parse('e1c1')!;
    root.addMoveAt(root.mainlinePath.penultimate, move);
    expect(root.makePgn(), isNot(original));
    expect(root.mainline.last.sanMove.move, move);
  });
}
