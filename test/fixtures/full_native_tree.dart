import 'package:maia_chess/main.dart';
import 'package:maia_chess/src/lichess/model/common/node.dart' as nt;
import 'package:maia_chess/src/lichess/model/common/san_move.dart';

/// Legal, shallow annotation contexts fill the actual native node budget.
/// Only the first legal move exists at each parent; other legal moves are new.
void fillNativeTree(NativeTree tree) {
  final queue = <nt.Node>[tree.root];
  var count = tree.nodeCount;
  for (var index = 0; count < NativeTree.maxNodes; index++) {
    final parent = queue[index];
    final move = standardLegalMoves(parent.position).first;
    final (position, san) = parent.position.makeSan(move);
    for (var child = 0; child < 20 && count < NativeTree.maxNodes; child++) {
      final branch = nt.Branch(position: position, sanMove: SanMove(san, move));
      parent.addChild(branch);
      queue.add(branch);
      count++;
    }
  }
}
