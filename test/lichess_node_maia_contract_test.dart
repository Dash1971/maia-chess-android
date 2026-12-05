import 'package:dartchess/dartchess.dart';
import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/src/lichess/model/common/node.dart';
import 'package:maia_chess/src/lichess/model/common/uci.dart';

void main() {
  // Preserve metadata through the adapted native node implementation.

  test('native merges retain distinct metadata-only comments', () {
    final left = Root.fromPgnGame(PgnGame.parsePgn('1. e4 {[%eval 0.23]} *'));
    final right = Root.fromPgnGame(
      PgnGame.parsePgn('1. e4 {[%clk 0:01:01.002]} *'),
    );
    left.merge(right);
    final comments = left.children.single.comments!;
    expect(comments.any((c) => c.eval != null), isTrue);
    expect(
      comments.any((c) => c.clock == const Duration(milliseconds: 61002)),
      isTrue,
    );
    final reopened = Root.fromPgnGame(PgnGame.parsePgn(left.makePgn()));
    expect(
      reopened.children.single.comments!.any((c) => c.eval != null),
      isTrue,
    );
    expect(reopened.children.single.clock, const Duration(milliseconds: 61002));
  });

  test('native import/export and promote/delete preserve annotations and precise clocks', () {
    const fen = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR b KQkq - 0 8';
    final game = PgnGame.parsePgn(
      '[SetUp "1"]\n[FEN "$fen"]\n[Date "2001.02.03"]\n\n'
      '{Root note [%eval 0.20]} 8... e5 \$14 '
      '{Keep prose [%clk 0:01:01.002] [%eval -0.10]} '
      '9. Nf3 ( {Branch starts} 9. Nc3 \$1 {Branch note} ) Nc6 *',
    );
    final root = Root.fromPgnGame(game);
    final e5 = root.children.single;
    expect(e5.clock, const Duration(milliseconds: 61002));
    final side = UciPath.fromUciMoves(['e7e5', 'b1c3']);
    final oldMain = UciPath.fromUciMoves(['e7e5', 'g1f3']);
    root.promoteAt(side, toMainline: true);
    expect(root.mainline.map((branch) => branch.sanMove.san), ['e5', 'Nc3']);
    root.deleteAt(oldMain);
    final pgn = root.makePgn(
      game.headers.lock,
      game.comments.map(PgnComment.fromPgn).toIList(),
    );
    final reopened = PgnGame.parsePgn(pgn);
    expect(reopened.headers['FEN'], fen);
    expect(reopened.headers['Date'], '2001.02.03');
    final reloaded = Root.fromPgnGame(reopened);
    expect(reloaded.children.single.clock, const Duration(milliseconds: 61002));
    expect(reloaded.mainline.map((branch) => branch.sanMove.san), [
      'e5',
      'Nc3',
    ]);
    for (final text in [
      'Root note',
      'Keep prose',
      'Branch starts',
      'Branch note',
      r'$14',
      r'$1',
      '[%eval',
    ]) {
      expect(pgn, contains(text));
    }
    expect(pgn, isNot(contains('Nf3')));
  });
}
