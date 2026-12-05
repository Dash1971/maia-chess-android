import 'package:flutter_test/flutter_test.dart';
import 'package:dartchess/dartchess.dart' as dc;
import 'package:maia_chess/main.dart';
import 'package:maia_chess/src/lichess/model/common/node.dart' as nt;
import 'package:maia_chess/src/lichess/model/common/san_move.dart';
import 'package:maia_chess/src/lichess/model/common/uci.dart';

void main() {
  test(
    'existing games can keep playing beyond the document import ply cap',
    () {
      const cycle = ['Nf3', 'Nf6', 'Ng1', 'Ng8'];
      final tree = NativeTree.fromPgn(
        List.generate(1999, (ply) => cycle[ply % 4]).join(' '),
      );
      final path = tree
          .addMoveAt(tree.playedPath, dc.NormalMove.fromUci('f6g8'))
          .$1!;
      final before = tree.export();
      final move = dc.NormalMove.fromUci('g1f3');
      expect(tree.canAddMoveAt(path, move), true);
      final extended = tree.addMoveAt(path, move).$1!;
      tree.playedPath = extended;
      expect(extended.size, 2001);
      expect(
        tree.canAddMoveAt(
          path.penultimate,
          tree.root.branchAt(path)!.sanMove.move,
        ),
        true,
      );
      expect(tree.export(), startsWith(before.replaceAll(' *', '')));
      expect(NativeTree.fromJson(tree.toJson()).export(), tree.export());
    },
  );
  test('new variations stop at the same depth that saved PGN can reopen', () {
    final tree = NativeTree.fromPgn('*');
    var path = UciPath.empty;
    const cycle = ['g1f3', 'g8f6', 'f3g1', 'f6g8'];
    for (var depth = 0; depth < 64; depth++) {
      final position = tree.root.nodeAt(path).position;
      final continuation = dc.NormalMove.fromUci(cycle[depth % 4]);
      final other = standardLegalMoves(position)
          .firstWhere((m) => m != continuation);
      tree.addMoveAt(path, other);
      path = tree.addMoveAt(path, continuation).$1!;
    }
    final legal = standardLegalMoves(tree.root.nodeAt(path).position);
    tree.addMoveAt(path, legal.first); // A first child adds no RAV nesting.
    final before = tree.export();
    expect(tree.canAddMoveAt(path, legal[1]), false);
    expect(() => tree.addMoveAt(path, legal[1]), throwsFormatException);
    expect(tree.export(), before);
    expect(tree.canAddMoveAt(path, legal.first), true);
    expect(NativeTree.fromJson(tree.toJson()).export(), before);
    // Reordering an ancestor can add nesting to its former first child too.
    tree.promote(
      UciPath.fromId(tree.root.children[1].id),
      toMainline: true,
      editable: true,
    );
    final played = tree.playedPath;
    tree.playedPath = UciPath.fromId(tree.root.children[1].id);
    expect(tree.canAddMoveAt(path, legal[1]), false);
    tree.playedPath = played;
    tree.addMoveAt(path, legal[1]);
    final reordered = tree.export();
    final sibling = UciPath.fromId(tree.root.children[1].id);
    final siblingMove = tree.root.branchAt(sibling)!.sanMove.move;
    expect(tree.canAddMoveAt(UciPath.empty, siblingMove), true);
    expect(
      tree.canAddMoveAt(UciPath.empty, siblingMove, toMainline: true),
      false,
    );
    for (final mainline in [false, true]) {
      expect(
        tree.canPromote(sibling, toMainline: mainline, editable: true),
        false,
      );
    }
    expect(tree.export(), reordered);
    expect(tree.playedPath, played);
    expect(
      tree.canPromote(
        UciPath.fromId(tree.root.children.first.id),
        toMainline: true,
        editable: true,
      ),
      true,
    );
  });
  test(
    'node admission matches load/copy and permits existing moves at capacity',
    () {
      final tree = NativeTree.fromPgn('*');
      final queue = <nt.Node>[tree.root];
      var count = 0;
      for (var index = 0; count < NativeTree.maxNodes - 1; index++) {
        final parent = queue[index];
        final move = standardLegalMoves(parent.position).first;
        final (position, san) = parent.position.makeSan(move);
        for (
          var child = 0;
          child < 20 && count < NativeTree.maxNodes - 1;
          child++
        ) {
          final branch = nt.Branch(
            position: position,
            sanMove: SanMove(san, move),
          );
          parent.addChild(branch);
          queue.add(branch);
          count++;
        }
      }
      expect(tree.nodeCount, NativeTree.maxNodes - 1);
      final existing = tree.root.children.first.sanMove.move;
      final moves = standardLegalMoves(tree.root.position)
          .where((m) => m != existing)
          .take(2)
          .toList();
      expect(tree.canAddMoveAt(UciPath.empty, moves[0]), true);
      tree.addMoveAt(UciPath.empty, moves[0]);
      expect(tree.nodeCount, NativeTree.maxNodes);
      expect(tree.canAddMoveAt(UciPath.empty, moves[1]), false);
      expect(
        () => tree.addMoveAt(UciPath.empty, moves[1]),
        throwsFormatException,
      );
      expect(tree.nodeCount, NativeTree.maxNodes);
      expect(tree.canAddMoveAt(UciPath.empty, existing), true);
      tree.addMoveAt(UciPath.empty, existing);
      expect(
        tree.canAddMoveAt(UciPath.empty, existing, toMainline: true),
        true,
      );
      expect(tree.nodeCount, NativeTree.maxNodes);
      expect(tree.copy().nodeCount, NativeTree.maxNodes);
      expect(NativeTree.fromJson(tree.toJson()).nodeCount, NativeTree.maxNodes);
    },
  );

  test('wire ordinals are exact and validate every segment independently of live IDs', () {
    final tree = NativeTree.fromPgn('1. e4 {first} (1. e4 {second} e5) *');
    final second = tree.root.children[1];
    final path = UciPath.fromId(second.id) + second.children.single.id;
    tree.playedPath = path;
    tree.root.promoteAt(path, toMainline: true);
    expect(tree.toJson()['version'], 2);
    expect(tree.writePath(path), [0, 0]);
    final reopened = NativeTree.fromJson(tree.toJson());
    expect(
      reopened.root.branchAt(reopened.readPath([0])!)!.comments!.single.text,
      'second',
    );
    for (final invalid in [
      [-1],
      [2],
      [0, 1],
      [0, '0'],
      path.value,
    ]) {
      expect(() => reopened.readPath(invalid), throwsFormatException);
    }
    expect(
      () => NativeTree.fromJson({...tree.toJson(), 'version': 1}),
      throwsA(isA<UnsupportedSessionFormatException>()),
    );
  });
}
