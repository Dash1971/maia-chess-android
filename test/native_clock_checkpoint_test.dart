import 'dart:convert';

import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:maia_chess/src/lichess/model/common/node.dart' as nt;
import 'package:maia_chess/src/lichess/model/common/uci.dart';

nt.LocalClockCheckpoint paired(int white, int black) =>
    (reading: (whiteMillis: white, blackMillis: black));
const nt.LocalClockCheckpoint unknown = (reading: null);

GameController _loadClockGame(NativeTree tree, Object? history) {
  final controller = GameController();
  controller.loadGame(
    tree: tree,
    clockHistory: history,
    playerSide: dc.Side.black,
    whiteMillis: 7000,
    blackMillis: 9000,
    incrementMillis: 0,
    timed: true,
    paused: true,
    activated: true,
    savedStatus: 'gameInProgress',
  );
  return controller;
}

void main() {
  test(
    'promoted Review context preserves the recorded path and paired readings',
    () {
      final source = NativeTree.fromPgn(
        '{Root} 1. e4 {Source [%clk 0:00:09]} '
        '(1. e4 \$14 {Other [%clk 0:00:07] [%csl Ge4] [%anno Author]} e5) e5 {Source reply} *',
      );
      source.root.localClockCheckpoint = paired(60000, 60001);
      final original = source.playedMoves.toList();
      original[0].localClockCheckpoint = unknown;
      original[1].localClockCheckpoint = paired(61001, 61002);
      final other = source.root.children[1];
      other.localClockCheckpoint = paired(45001, 38002);
      other.children.single.localClockCheckpoint = paired(45001, 37003);
      other.isCollapsed = true;
      final edited = source.copy();
      final copiedOther = edited.root.children[1];
      expect(copiedOther.isCollapsed, true);
      copiedOther.comments!.single.shapes.clear();
      copiedOther.comments!.single.commands.clear();
      copiedOther.nags!.clear();
      edited.comments.clear();
      edited.headers['Event'] = 'Edited';
      expect(other.comments!.single.shapes, hasLength(1));
      expect(other.comments!.single.commands, ['[%anno Author]']);
      expect(other.nags, [14]);
      expect(source.comments.single.text, 'Root');
      expect(source.headers['Event'], isNull);
      final selected = UciPath.fromId(other.id) + other.children.single.id;
      edited.promote(selected, toMainline: true, editable: false);
      expect(edited.playedPath, source.playedPath);
      final controller = _loadClockGame(source, [
        [60000, 60001],
        null,
        [61001, 61002],
      ]);
      controller.acceptAnnotations(edited);
      final returned = controller.tree;
      final actual = returned.playedMoves.toList();
      expect(actual.first, isNot(same(original.first)));
      expect(actual.first.comments!.single.text, 'Source');
      expect(actual.first.clock, const Duration(seconds: 9));
      expect(actual.first.localClockCheckpoint, unknown);
      expect(actual.last.comments!.single.text, 'Source reply');
      expect(actual.last.localClockCheckpoint, paired(61001, 61002));
      expect(returned.root.localClockCheckpoint, paired(60000, 60001));
      final retainedOther = returned.root.children.singleWhere(
        (node) => node.comments!.single.text == 'Other',
      );
      expect(retainedOther.localClockCheckpoint, paired(45001, 38002));
      expect(
        retainedOther.children.single.localClockCheckpoint,
        paired(45001, 37003),
      );
      controller.dispose();
    },
  );

  testWidgets(
    'wire history follows only the played path and never infers local readings from PGN clocks',
    (tester) async {
      final tree = NativeTree.fromPgn(
        '1. e4 {[%clk 0:00:09]} e5 {Unplayed [%clk 0:00:08]} *',
      );
      tree.playedPath = tree.playedPath.truncate(1);
      tree.root.localClockCheckpoint = paired(60001, 60002);
      tree.root.mainline.first.localClockCheckpoint = unknown;
      tree.root.mainline.last.localClockCheckpoint = paired(1234, 5678);
      final controller = _loadClockGame(tree.copy(), [
        [60001, 60002],
        null,
      ]);
      final encoded = jsonDecode(
        jsonEncode({
          'tree': controller.tree.toJson(),
          'clockHistory': controller.savedClockHistory,
        }),
      ) as Map;
      expect(encoded['clockHistory'], [
        [60001, 60002],
        null,
      ]);
      expect(
        (encoded['tree'] as Map).keys,
        unorderedEquals(['version', 'pgn', 'playedPath']),
      );
      final reopened = NativeTree.fromJson(encoded['tree'] as Map);
      reopened.root.updateAll(
        (node) => expect(node.localClockCheckpoint, isNull),
      );
      expect(reopened.root.mainline.first.clock, const Duration(seconds: 9));
      expect(reopened.root.mainline.last.clock, const Duration(seconds: 8));
      final restored = _loadClockGame(reopened, encoded['clockHistory']);
      expect(restored.savedClockHistory, [
        [60001, 60002],
        null,
      ]);
      expect(restored.clockAt(1), isNull);
      expect(restored.tree.root.localClockCheckpoint, paired(60001, 60002));
      expect(restored.tree.root.mainline.first.localClockCheckpoint, unknown);
      expect(restored.tree.root.mainline.last.localClockCheckpoint, isNull);
      expect(restored.tree.export(), contains('Unplayed'));
      restored.dispose();
      controller.dispose();
    },
  );
}
