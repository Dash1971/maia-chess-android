part of '../main.dart';

class SavedTreeConversionException implements Exception {
  const SavedTreeConversionException(this.cause, {this.recovered = false});
  final Object cause;
  final bool recovered;
  @override
  String toString() =>
      'Saved tree conversion failed (${cause.runtimeType}); checkpoint released=$recovered';
}

/// One upstream tree and the actual recorded path. A takeback can leave editable
/// children beyond that path without turning those children into played moves.
class NativeTree {
  static const maxNodes = pg.maxPgnNodes;
  NativeTree(this.root, this.headers, this.comments, this.playedPath);
  final nt.Root root;
  final Map<String, String> headers;
  List<dc.PgnComment> comments;
  UciPath playedPath;

  Iterable<nt.Node> get playedNodes => root.nodesOn(playedPath);
  Iterable<nt.Branch> get playedMoves => root.branchesOn(playedPath);

  /// Boundary UCI uses standard castling destinations, not native tree IDs.
  Iterable<String> get uciMoves sync* {
    var before = root.position;
    for (final node in playedMoves) {
      yield standardUci(before, node.sanMove.move);
      before = node.position;
    }
  }

  factory NativeTree.fromPgn(String source) =>
      NativeTree._fromParsedPgn(pg.readPgnGame(source).game);

  factory NativeTree._fromParsedPgn(dc.PgnGame<dc.PgnNodeData> game) {
    if (dc.Rule.fromPgn(game.headers['Variant']) != dc.Rule.chess) {
      throw const FormatException(
        'Only standard chess positions are supported.',
      );
    }
    AnalysisSession.validateFen(game.headers['FEN'] ?? dc.kInitialFEN);
    var count = 0, visited = 0;
    final pending = <dc.PgnNode<dc.PgnNodeData>>[game.moves];
    while (pending.isNotEmpty) {
      final node = pending.removeLast();
      count += node.children.length;
      if (count > maxNodes) {
        throw const FormatException('PGN has too many moves.');
      }
      pending.addAll(node.children);
    }
    final root = nt.Root.fromPgnGame(game, onVisitNode: (_, _, _) => visited++);
    if (count != visited) throw const FormatException('Illegal PGN move.');
    return NativeTree(
      root,
      {...game.headers, 'Result': game.headers['Result'] ?? '*'},
      game.comments.map(dc.PgnComment.fromPgn).toList(),
      root.mainlinePath,
    );
  }

  factory NativeTree.fromJson(Map value) {
    if (value['version'] != 2) {
      throw UnsupportedSessionFormatException('tree', value['version']);
    }
    final tree = NativeTree.fromPgn(value['pgn'] as String);
    tree.playedPath =
        tree.readPath(value['playedPath']) ??
        (throw const FormatException('Missing recorded path.'));
    return tree;
  }

  Map<String, Object> toJson() => {
    'version': 2,
    'pgn': export(),
    'playedPath': writePath(playedPath),
  };

  /// Wire paths use sibling ordinals, independent of native duplicate-ID codecs.
  /// Live copies keep their native IDs; all saved paths describe the PGN order.
  List<int> writePath(UciPath path) {
    final result = <int>[];
    nt.Node parent = root;
    for (final branch in root.branchesOn(path)) {
      result.add(parent.children.indexOf(branch));
      parent = branch;
    }
    if (path.value.length.isOdd || result.length != path.size) {
      throw const FormatException('Invalid recorded path.');
    }
    return List.unmodifiable(result);
  }

  UciPath? readPath(Object? value) {
    if (value == null) return null;
    if (value is UciPath) {
      if (value.value.length.isEven && root.nodeAtOrNull(value) != null) {
        return value;
      }
    } else if (value is List) {
      var path = UciPath.empty;
      nt.Node parent = root;
      for (final index in value) {
        if (index is! int || index < 0 || index >= parent.children.length) {
          throw const FormatException('Invalid selected path.');
        }
        final child = parent.children[index];
        path += child.id;
        parent = child;
      }
      return path;
    }
    throw const FormatException('Invalid selected path.');
  }

  NativeTree copy() {
    List<dc.PgnComment>? copyComments(List<dc.PgnComment>? values) => values
        ?.map(
          (comment) => dc.PgnComment(
            text: comment.text,
            shapes: [...comment.shapes],
            clock: comment.clock,
            emt: comment.emt,
            eval: comment.eval,
            commands: [...comment.commands],
          ),
        )
        .toList();
    final clone = NativeTree(
      nt.Root(position: root.position),
      {...headers},
      copyComments(comments)!,
      playedPath,
    );
    final pending = <(nt.Node, nt.Node)>[(root, clone.root)];
    while (pending.isNotEmpty) {
      final (from, to) = pending.removeLast();
      to.localClockCheckpoint = from.localClockCheckpoint;
      for (final branch in from.children) {
        final child = nt.Branch(
          position: branch.position,
          sanMove: branch.sanMove,
          id: branch.id,
          isComputerVariation: branch.isComputerVariation,
          isCollapsed: branch.isCollapsed,
          isUserAdded: branch.isUserAdded,
          lichessAnalysisComments: copyComments(branch.lichessAnalysisComments),
          startingComments: copyComments(branch.startingComments),
          comments: copyComments(branch.comments),
          nags: branch.nags?.toList(),
        );
        to.children.add(child);
        pending.add((branch, child));
      }
    }
    return clone;
  }

  String export() => root.makePgn(headers.lock, comments.toIList()).trim();
  void recordLine(List<String> sans, List<Map<String, dynamic>> notes) {
    var path = UciPath.empty;
    for (var i = 0; i < sans.length; i++) {
      final move = root.nodeAt(path).position.parseSan(sans[i]);
      if (move == null) throw const FormatException('Illegal recorded move.');
      final inserted = addMoveAt(path, move);
      path = inserted.$1!;
      if (i < notes.length) {
        applyNativeNote(root.branchAt(path)!, notes[i]);
      }
    }
    root.promoteAt(path, toMainline: true);
    playedPath = path;
  }

  /// Only the native tree owns author comments. This description belongs to the
  /// played-PGN export and must never be loaded back as a native root comment.
  String? _unplayedDescription({bool historical = false}) {
    final end = root.nodeAt(playedPath);
    if (end.children.isEmpty) return null;
    final tail = nt.Root(position: end.position)..children.addAll(end.children);
    final rendered = tail.makePgn(
      {
        'Result': '*',
        if (end.position.fen != dc.kInitialFEN) ...{
          'SetUp': '1',
          'FEN': end.position.fen,
        },
      }.lock,
    );
    final separator = rendered.indexOf('\n\n');
    if (separator < 0) {
      throw const FormatException('Missing generated PGN header block.');
    }
    final text = rendered
        .substring(separator + 2)
        .replaceAll('{', '(')
        .replaceAll('}', ')')
        .trim();
    final label = !historical
        ? 'Analysis after ply ${playedPath.size}'
        : playedPath.isEmpty
        ? 'Unplayed takeback line'
        : 'Unplayed takeback line after ply ${playedPath.size}';
    return '$label: $text';
  }

  /// PGN has no terminal RAV without a played sibling. The complete editable
  /// tree lives in native PGN; the source game's PGN keeps the played endpoint.
  String exportPlayed() => _withSavedOrder(playedPath, () {
    root.promoteAt(playedPath, toMainline: true);
    final generated = _unplayedDescription();
    if (generated != null) root.nodeAt(playedPath).children.clear();
    return root
        .makePgn(
          headers.lock,
          [
            ...comments,
            if (generated != null &&
                !comments.any((comment) => comment.makeComment() == generated))
              dc.PgnComment(text: generated),
          ].toIList(),
        )
        .trim();
  });

  // Native edits are synchronous. Preserve only affected child lists and the
  // played boundary, without cloning positions or rendering/parsing PGN.
  T _withSavedOrder<T>(UciPath path, T Function() action) {
    final order = {
      for (final node
          in root.nodesOn(path).followedBy(root.nodesOn(playedPath)))
        node: List<nt.Branch>.of(node.children),
    };
    final previous = playedPath;
    try {
      return action();
    } finally {
      playedPath = previous;
      for (final MapEntry(key: node, value: children) in order.entries) {
        node.children
          ..clear()
          ..addAll(children);
      }
    }
  }

  bool _withinDepth(nt.Node node, [int depth = 0]) {
    while (node.children.isNotEmpty) {
      for (final child in node.children.skip(1)) {
        if (depth == pg.maxPgnDepth || !_withinDepth(child, depth + 1)) {
          return false;
        }
      }
      node = node.children.first; // Long mainlines do not consume stack frames.
    }
    return true;
  }

  bool _exportsWithinDepth() {
    if (!_withinDepth(root)) return false;
    root.promoteAt(playedPath, toMainline: true);
    root.nodeAt(playedPath).children.clear();
    return _withinDepth(root);
  }

  bool canPromote(
    UciPath path, {
    required bool toMainline,
    required bool editable,
  }) => _withSavedOrder(path, () {
    promote(path, toMainline: toMainline, editable: editable);
    return _exportsWithinDepth();
  });

  /// Saved-game Review never puts a side line ahead of a played move (D64), so
  /// a promotion that would reorder the played line is not offered.
  bool promoteKeepsPlayedLine(UciPath path, {required bool toMainline}) =>
      _withSavedOrder(path, () {
        // Only the parents of played moves; lines after the game's end are
        // free to reorder.
        final parents = root.nodesOn(playedPath).toList()..removeLast();
        final played = [for (final node in parents) node.children.first];
        root.promoteAt(path, toMainline: toMainline);
        return parents.indexed.every(
          (entry) => identical(entry.$2.children.first, played[entry.$1]),
        );
      });

  /// Editable promotion adopts the affected line; game Review keeps its
  /// recorded endpoint even when its visible variations are reordered.
  void promote(
    UciPath path, {
    required bool toMainline,
    required bool editable,
  }) {
    final previous = playedPath;
    if (editable) root.promoteAt(previous, toMainline: true);
    final before = root.mainlinePath;
    root.promoteAt(path, toMainline: toMainline);
    if (editable &&
        (root.mainlinePath != before ||
            (toMainline && !previous.contains(path)))) {
      playedPath = root.mainlinePath;
    }
  }

  /// Follow an existing native child at capacity; admit no new unopenable node.
  bool canAddMoveAt(UciPath path, dc.Move move, {bool toMainline = false}) {
    final parent = root.nodeAt(path);
    final normalized = root.normalizeMove(parent.position, move);
    final id = UciCharPair.fromMove(normalized);
    final exists = parent.children.any((child) => child.id.basePair == id);
    if (exists && !toMainline) return true;
    if (!exists && nodeCount >= maxNodes) return false;
    return _withSavedOrder(path, () {
      final target = root.addMoveAt(path, move).$1!;
      if (toMainline) root.promoteAt(target, toMainline: true);
      return toMainline ? _withinDepth(root) : _exportsWithinDepth();
    });
  }

  int get nodeCount {
    var count = 0;
    final pending = <nt.Node>[root];
    while (pending.isNotEmpty) {
      final node = pending.removeLast();
      count += node.children.length;
      pending.addAll(node.children);
    }
    return count;
  }

  (UciPath?, bool) addMoveAt(
    UciPath path,
    dc.Move move, {
    bool toMainline = false,
  }) {
    if (!canAddMoveAt(path, move, toMainline: toMainline)) {
      throw const FormatException('PGN has too many moves.');
    }
    return root.addMoveAt(path, move);
  }

  ReviewLine line(UciPath base, UciPath end) => ReviewLine(this, base, end);
  ReviewLine get mainline => line(UciPath.empty, playedPath);

  /// The old fixed panes consume line spans, derived from native node paths.
  /// These views own no moves, annotations, children, persistence, or mutations.
  List<ReviewLine> get lines => [
    mainline,
    for (final child in root.children)
      if (playedPath.isEmpty || child.id != playedPath.head)
        line(
          UciPath.empty,
          UciPath.join(UciPath.fromId(child.id), child.mainlinePath),
        ),
  ];
}

void applyNativeNote(nt.Branch node, Map note) {
  node.comments = (note['comments'] as List?)
      ?.cast<String>()
      .map(dc.PgnComment.fromPgn)
      .toList();
  node.startingComments = (note['startingComments'] as List?)
      ?.cast<String>()
      .map(dc.PgnComment.fromPgn)
      .toList();
  node.nags = (note['nags'] as List?)?.cast<int>();
}

class ReviewLine {
  ReviewLine(this.tree, this.base, this.end);
  final NativeTree tree;
  final UciPath base, end;
  int get basePly => base.size;
  late final List<nt.Branch> branches = tree.root
      .branchesOn(end)
      .skip(base.size)
      .toList();
  late final List<String> sanMoves = branches
      .map((n) => n.sanMove.san)
      .toList();
  UciPath pathAt(int index) => end.truncate(base.size + index);
  List<ReviewLine> get children {
    final result = <ReviewLine>[];
    final line = branches;
    for (var index = 0; index < line.length; index++) {
      final next = index + 1 < line.length ? line[index + 1].id : null;
      for (final child in line[index].children) {
        if (child.id == next) continue;
        final path = pathAt(index + 1);
        var childEnd = path + child.id;
        childEnd = UciPath.join(childEnd, child.mainlinePath);
        result.add(tree.line(path, childEnd));
      }
    }
    return result;
  }

  @override
  bool operator ==(Object other) =>
      other is ReviewLine &&
      identical(tree, other.tree) &&
      base == other.base &&
      end == other.end;
  @override
  int get hashCode => Object.hash(identityHashCode(tree), base, end);
}

/// A saved game keeps one copy of its moves (#461). With a tree, the export
/// PGN and a drill's move lists can be rebuilt, so they are not kept beside it.
Map<String, dynamic> withoutMoveCopies(Map data) {
  final result = Map<String, dynamic>.from(data);
  if (result['tree'] is Map) {
    result
      ..remove('pgn')
      ..remove('positions')
      ..remove('uciMoves');
  }
  return result;
}

/// Owner-approved A (#77/#317, December 2, 2026): consume old descriptors once,
/// directly into native nodes. This is a reader, never an alternate tree model.
NativeTree readSessionTree(Map data, String? pgn) =>
    _recoverLegacyTree(data, switch (data['tree']) {
      final Map native => NativeTree.fromJson(native),
      _ => NativeTree.fromPgn(
        pgn ?? (throw const FormatException('Missing saved PGN.')),
      ),
    });

// Released JSON saves could contain repeated complete PGN lines. Normalize only
// that legacy boundary; new imports and native contexts retain their identity.
void _mergeLegacyPgnCopies(NativeTree tree) {
  List<String> metadata(List<dc.PgnComment>? comments) => [
    for (final c in comments ?? <dc.PgnComment>[])
      if (c.clock != null || c.emt != null || c.eval != null)
        dc.PgnComment(clock: c.clock, emt: c.emt, eval: c.eval).makeComment(),
  ];
  bool compatible(nt.Branch a, nt.Branch b) {
    final pending = [(a, b)];
    while (pending.isNotEmpty) {
      final (left, right) = pending.removeLast();
      if (left.sanMove.move != right.sanMove.move ||
          left.localClockCheckpoint != right.localClockCheckpoint ||
          left.children.length != right.children.length ||
          !listEquals(metadata(left.comments), metadata(right.comments)) ||
          !listEquals(
            metadata(left.startingComments),
            metadata(right.startingComments),
          ) ||
          !listEquals(
            metadata(left.lichessAnalysisComments),
            metadata(right.lichessAnalysisComments),
          )) {
        return false;
      }
      for (var i = 0; i < left.children.length; i++) {
        pending.add((left.children[i], right.children[i]));
      }
    }
    return true;
  }

  void mergeAnnotations(nt.Branch a, nt.Branch b) {
    final pending = [(a, b)];
    while (pending.isNotEmpty) {
      final (left, right) = pending.removeLast();
      for (var i = 0; i < left.children.length; i++) {
        pending.add((left.children[i], right.children[i]));
      }
      // Merge annotations only: native IDs deliberately distinguish contexts.
      right.children.clear();
      if (left.nags != null || right.nags != null) {
        right.nags = {...?left.nags, ...?right.nags}.toList();
      }
      left.merge(right);
    }
  }

  final nodes = <nt.Node>[tree.root];
  for (var i = 0; i < nodes.length; i++) {
    nodes.addAll(nodes[i].children);
  }
  for (final parent in nodes.reversed) {
    for (var i = 0; i < parent.children.length; i++) {
      var j = i + 1;
      while (j < parent.children.length) {
        if (compatible(parent.children[i], parent.children[j])) {
          mergeAnnotations(parent.children[i], parent.children.removeAt(j));
        } else {
          j++;
        }
      }
    }
  }
}

NativeTree _recoverLegacyTree(Map data, NativeTree tree) {
  if (data['tree'] is Map) return tree;
  if (data.containsKey('variations') ||
      (data['uciMoves'] is List && data['positions'] is List)) {
    _mergeLegacyPgnCopies(tree);
  }
  final pgnNodes = <nt.Node>{};
  tree.root.updateAll(pgnNodes.add);
  final descriptors = data['variations'] as List? ?? const [];
  var count = 0;
  void recover(Map descriptor, UciPath context, int depth) {
    if (depth > 64) throw const FormatException('Saved tree is too deep.');
    final ply = descriptor['basePly'] as int;
    final fen = descriptor['baseFen'] as String;
    AnalysisSession.validateFen(fen);
    // Resolve on the recorded/parent line. A top-level descriptor beyond its
    // endpoint needs one unique recovered parent; transpositions never guess.
    var base = context.truncate(ply);
    if (depth == 0 && ply > context.size) {
      final matches = <UciPath>[];
      final pending = <UciPath>[UciPath.empty];
      while (pending.isNotEmpty) {
        final candidate = pending.removeLast();
        final node = tree.root.nodeAt(candidate);
        if (candidate.size == ply) {
          if (sameChessPosition(node.position.fen, fen)) matches.add(candidate);
        } else {
          pending.addAll(node.children.map((child) => candidate + child.id));
        }
      }
      if (matches.length != 1) {
        throw const FormatException('Ambiguous saved variation parent.');
      }
      base = matches.single;
    }
    if (base.size != ply ||
        !sameChessPosition(tree.root.nodeAt(base).position.fen, fen)) {
      throw const FormatException('Ambiguous saved variation parent.');
    }
    var path = base;
    final sans = (descriptor['sanMoves'] as List).cast<String>();
    if (sans.length > 20000 - count) {
      throw const FormatException('Saved tree has too many moves.');
    }
    // The released PGN can already contain this complete JSON continuation
    // under a second same-move context (for example, without a mover clock).
    // Reuse that exact line instead of attaching it again to the first child.
    var represented = <UciPath>[base];
    for (final san in sans) {
      final next = <UciPath>[];
      for (final candidate in represented) {
        final parent = tree.root.nodeAt(candidate);
        final move = parent.position.parseSan(san);
        if (move == null) continue;
        final normalized = tree.root.normalizeMove(parent.position, move);
        next.addAll(
          parent.children
              .where((child) => child.sanMove.move == normalized)
              .map((child) => candidate + child.id),
        );
      }
      represented = next;
      if (represented.isEmpty) break;
    }
    if (represented.length > 1) {
      // Released takebacks can repeat a played prefix as an unclocked RAV.
      // Reuse only that unique copy, never a distinct timed or root context.
      final copies = [
        for (final candidate in represented)
          if (!context.contains(candidate)) candidate,
      ];
      if (represented.length != 2 ||
          copies.length != 1 ||
          (base.isEmpty && represented.contains(context)) ||
          tree.root
              .branchesOn(copies.single)
              .skip(base.size)
              .any((node) => node.clock != null)) {
        throw const FormatException('Ambiguous saved variation continuation.');
      }
      represented = copies;
    }
    final existing = represented.singleOrNull;
    final notes = descriptor['annotations'] as List? ?? const [];
    for (var i = 0; i < sans.length; i++) {
      if (++count > 20000) {
        throw const FormatException('Saved tree has too many moves.');
      }
      final parent = tree.root.nodeAt(path);
      final move = parent.position.parseSan(sans[i]);
      if (move == null) {
        throw const FormatException('Illegal saved variation move.');
      }
      path =
          existing?.truncate(base.size + i + 1) ??
          tree.addMoveAt(path, move).$1!;
      if (i < notes.length) {
        final node = tree.root.branchAt(path)!;
        final noteNode = nt.Branch(
          position: node.position,
          sanMove: node.sanMove,
        );
        applyNativeNote(noteNode, notes[i] as Map);
        if (pgnNodes.contains(node)) {
          // Recorded evals, quality grades and clocks supersede stale JSON.
          // Human prose, diagrams, unknown commands and general NAGs do not.
          dc.PgnComment human(dc.PgnComment comment) => dc.PgnComment(
            text: comment.text,
            shapes: comment.shapes,
            commands: comment.commands,
          );
          List<dc.PgnComment>? missing(
            List<dc.PgnComment>? notes,
            List<dc.PgnComment>? recorded,
          ) => notes
              ?.map(human)
              .where(
                (note) =>
                    note.makeComment().isNotEmpty &&
                    !(recorded ?? const <dc.PgnComment>[]).any(
                      (existing) =>
                          human(existing).makeComment() == note.makeComment(),
                    ),
              )
              .toList();
          noteNode.comments = missing(noteNode.comments, node.comments);
          noteNode.startingComments = missing(
            noteNode.startingComments,
            node.startingComments,
          );
          final nags = noteNode.nags
              ?.where((nag) => nag < 1 || nag > 6)
              .toList();
          noteNode.nags = nags?.isNotEmpty == true ? nags : null;
        }
        if (node.nags != null || noteNode.nags != null) {
          noteNode.nags = {...?node.nags, ...?noteNode.nags}.toList();
        }
        node.merge(noteNode);
      }
    }
    for (final child in descriptor['children'] as List? ?? const []) {
      recover(child as Map, path, depth + 1);
    }
  }

  for (final descriptor in descriptors) {
    recover(descriptor as Map, tree.playedPath, 0);
  }
  // Only remove the exact old exporter description after all JSON moves and
  // annotations have recovered. Prefix-like authored prose remains untouched.
  final generated = tree._unplayedDescription(historical: true);
  if (generated != null) {
    // The released exporter also stripped header-looking lines inside notes.
    // Compare its exact historical rendering only here, after JSON recovery.
    final forms = {
      generated,
      generated.replaceAll(RegExp(r'^\[.*\]\s*', multiLine: true), ''),
    };
    tree.comments.removeWhere(
      (comment) => forms.contains(comment.makeComment()),
    );
  }
  return NativeTree.fromJson(tree.toJson());
}

bool sameChessPosition(String left, String right) {
  if (left == right) return true;
  try {
    return dc.Chess.fromSetup(dc.Setup.parseFen(left)).fen ==
        dc.Chess.fromSetup(dc.Setup.parseFen(right)).fen;
  } on Exception {
    return false;
  }
}

/// Returns the original object when no legacy descriptors remain. The caller
/// commits a changed payload atomically only after every nested tree converts.
Map<String, dynamic> convertLegacySessionTrees(Map<String, dynamic> data) {
  validateSessionSchema(data);
  var result = data;
  for (final key in ['activeGame', 'game']) {
    if (data[key] case final Map activeGame) {
      final converted = convertLegacySessionTrees(
        Map<String, dynamic>.from(activeGame),
      );
      if (!identical(converted, activeGame) &&
          !mapEquals(converted, activeGame)) {
        result = {...result, key: converted};
      }
    }
  }
  if (['game', 'review'].contains(data['type']) &&
      data.containsKey('variations')) {
    final session = data['session'];
    final pgn = data['pgn'] ?? (session is Map ? session['pgn'] : null);
    if (pgn is! String) {
      throw const FormatException('Saved tree has no source PGN.');
    }
    // Source validation precedes the descriptor-only recovery boundary.
    final tree = switch (data['tree']) {
      final Map native => NativeTree.fromJson(native),
      _ => NativeTree.fromPgn(pgn),
    };
    try {
      _recoverLegacyTree(data, tree);
    } on UnsupportedCastlingSetupException {
      rethrow;
    } on UnsupportedSessionFormatException {
      rethrow;
    } catch (error) {
      throw SavedTreeConversionException(error);
    }
    result = withoutMoveCopies({...result, 'tree': tree.toJson()})
      ..remove('variations')
      ..remove('treeIsAuthoritative');
  }
  if (result['tree'] is Map ||
      (result['activeGame'] as Map?)?['schema'] == 2 ||
      (result['game'] as Map?)?['schema'] == 2) {
    result = {
      ...result,
      'schema': 2,
      if (result['type'] == 'endgame-drill') 'version': 3,
    };
  }
  return result;
}
