part of '../main.dart';

class PgnClockExporter {
  static final RegExp _clockTag = RegExp(r'\s*\[%clk\s+[^\]]+\]');

  /// Clock tags belong only to the played main line. If a played move becomes
  /// a takeback variation, retain its human annotations but remove clock data.
  static List<dc.PgnComment>? withoutClockTags(List<dc.PgnComment>? comments) {
    final cleaned = comments
        ?.map(
          (comment) => comment.makeComment().replaceAll(_clockTag, '').trim(),
        )
        .where((text) => text.isNotEmpty)
        .map(dc.PgnComment.fromPgn)
        .toList();
    return cleaned == null || cleaned.isEmpty ? null : cleaned;
  }

  /// Annotate only played moves. Imported clock tags are authoritative.
  static void annotate(
    NativeTree tree, {
    int? baseSeconds,
    int incrementSeconds = 0,
  }) {
    if (baseSeconds == null) return;
    tree.headers.putIfAbsent(
      'TimeControl',
      () => '$baseSeconds+$incrementSeconds',
    );
    for (final branch in tree.root.branchesOn(tree.playedPath)) {
      final reading = branch.localClockCheckpoint?.reading;
      if (reading != null && branch.clock == null) {
        final millis = branch.position.turn == dc.Side.black
            ? reading.whiteMillis
            : reading.blackMillis;
        branch.comments = [
          ...?branch.comments,
          dc.PgnComment(clock: Duration(milliseconds: max(0, millis))),
        ];
      }
    }
  }
}
