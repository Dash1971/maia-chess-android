// Test-only descriptors for pre-native saved-data fixtures. Production has no
// legacy line model, parser, normalization, mutation, or exporter implementation.
import 'package:maia_chess/main.dart';
import 'package:dartchess/dartchess.dart';

class LegacyVariation {
  const LegacyVariation({
    required this.basePly,
    required this.baseFen,
    required this.sanMoves,
    this.children = const [],
    this.annotations = const [],
  });
  final int basePly;
  final String baseFen;
  final List<String> sanMoves;
  final List<LegacyVariation> children;
  final List<Map<String, dynamic>> annotations;
  Map<String, dynamic> toJson() => {
    'basePly': basePly,
    'baseFen': baseFen,
    'sanMoves': sanMoves,
    'children': children.map((c) => c.toJson()).toList(),
    'annotations': annotations,
  };
  factory LegacyVariation.fromJson(Map<String, dynamic> json) =>
      LegacyVariation(
        basePly: json['basePly'] as int,
        baseFen: json['baseFen'] as String,
        sanMoves: (json['sanMoves'] as List).cast<String>(),
        children: (json['children'] as List? ?? [])
            .map(
              (v) =>
                  LegacyVariation.fromJson(Map<String, dynamic>.from(v as Map)),
            )
            .toList(),
        annotations: (json['annotations'] as List? ?? [])
            .map((v) => Map<String, dynamic>.from(v as Map))
            .toList(),
      );
  factory LegacyVariation.fromLine(ReviewLine line) => LegacyVariation(
    basePly: line.basePly,
    baseFen: line.tree.root.nodeAt(line.base).position.fen,
    sanMoves: line.sanMoves,
    annotations: [
      for (final node in line.branches)
        {
          if (node.comments != null)
            'comments': [
              for (final comment in node.comments!) comment.makeComment(),
            ],
          if (node.startingComments != null)
            'startingComments': [
              for (final comment in node.startingComments!)
                comment.makeComment(),
            ],
          if (node.nags != null) 'nags': node.nags,
        },
    ],
    children: line.children.map(LegacyVariation.fromLine).toList(),
  );
}

class TreeFixture {
  static NativeTree native(
    String pgn,
    List<LegacyVariation> lines, {
    bool promoteFirst = true,
  }) {
    final tree = readSessionTree({
      'variations': lines.map((v) => v.toJson()).toList(),
    }, pgn);
    if (promoteFirst &&
        tree.playedPath.isEmpty &&
        lines.firstOrNull?.basePly == 0) {
      tree.playedPath = tree.root.mainlinePath;
    }
    return tree;
  }

  static List<LegacyVariation> parseTree(String pgn) =>
      NativeTree.fromPgn(pgn).lines
          .where((l) => l.sanMoves.isNotEmpty)
          .map(LegacyVariation.fromLine)
          .toList();
  static List<LegacyVariation> annotationsForMainline(
    List<String> mainSan,
    List<LegacyVariation> lines,
  ) => [
    for (final line in lines)
      if (line.basePly == 0 && _same(line.sanMoves, mainSan))
        ...line.children
      else
        line,
  ];
  static bool _same(List<String> a, List<String> b) =>
      a.length == b.length &&
      List.generate(a.length, (i) => a[i] == b[i]).every((v) => v);
  static String export(
    String pgn,
    List<String> mainSan,
    List<LegacyVariation> lines, {
    List<String>? mainPositions,
    List<Map<String, dynamic>>? mainAnnotations,
    List<String>? startingComments,
    bool preserveEmptyMainline = false,
  }) {
    final source = PgnGame.parsePgn(pgn);
    final bare = PgnGame(
      headers: source.headers,
      moves: PgnNode<PgnNodeData>(),
      comments: source.comments,
    ).makePgn();
    final selected = mainSan.isNotEmpty
        ? [
            LegacyVariation(
              basePly: 0,
              baseFen:
                  mainPositions?.first ?? source.headers['FEN'] ?? kInitialFEN,
              sanMoves: mainSan,
              annotations:
                  mainAnnotations ??
                  parseTree(pgn).firstOrNull?.annotations ??
                  [],
              children: lines.where((line) => line.basePly > 0).toList(),
            ),
            ...lines.where((line) => line.basePly == 0),
          ]
        : lines;
    final tree = native(bare, selected, promoteFirst: !preserveEmptyMainline);
    if (mainSan.isNotEmpty || preserveEmptyMainline) {
      tree.playedPath = tree.root.mainlinePath.truncate(mainSan.length);
    }
    if (startingComments != null) {
      tree.comments = startingComments
          .map((s) => PgnComment.fromPgn(s))
          .toList();
    }
    return preserveEmptyMainline ? tree.exportPlayed() : tree.export();
  }
}

// Read modern native state for assertions written against old fixture shapes.
List<LegacyVariation> fixtureLines(NativeTree tree) =>
    tree.lines.map(LegacyVariation.fromLine).toList();
List<Map<String, dynamic>> fixtureJson(Map data) {
  if (data['tree'] case final Map tree) {
    var lines = fixtureLines(NativeTree.fromJson(tree))
        .where((line) => line.sanMoves.isNotEmpty)
        .toList();
    if (data['type'] == 'game') {
      lines = TreeFixture.annotationsForMainline(
        AnalysisSession.fromPgn(NativeTree.fromJson(tree).exportPlayed())
            .sanMoves,
        lines,
      );
    }
    return lines.map((v) => v.toJson()).toList();
  }
  return (data['variations'] as List? ?? [])
      .map((v) => Map<String, dynamic>.from(v as Map))
      .toList();
}
