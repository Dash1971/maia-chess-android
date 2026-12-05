// Maia offline-core copy, adapted from Lichess Mobile d675ab8.
// GPL-3.0; adaptation inventory and upstream source: ../../UPSTREAM.md.

import 'package:collection/collection.dart';
import 'package:dartchess/dartchess.dart';
import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:maia_chess/src/lichess/model/common/chess.dart' show kingTakesRookCastles;
import 'package:maia_chess/src/lichess/model/common/san_move.dart';
import 'package:maia_chess/src/lichess/model/common/uci.dart';
import 'package:logging/logging.dart';

final _logger = Logger('Node');

/// A local historical reading, independent of imported PGN mover-clock comments.
/// Null on a node means absent; `(reading: null)` means explicitly unknown.
typedef LocalClockCheckpoint = ({
  ({int whiteMillis, int blackMillis})? reading,
});

/// A node in a game tree.
///
/// The tree is implemented with a linked list of nodes, using mutable [List] of
/// children.
///
/// It should not be directly used in a riverpod state, because it is mutable.
abstract class Node({required final Position position}) {
  final List<Branch> children = [];

  // Maia: paired/unknown Review history lives on its native node.
  LocalClockCheckpoint? localClockCheckpoint;

  /// Adds a child to this node, ensuring its [id] is unique among siblings.
  void addChild(Branch node) {
    if (children.any((c) => c.id == node.id)) {
      final baseId = node.id.basePair;
      var count = children.where((c) => c.id.basePair == baseId).length;
      // Maia: deletion can leave sparse live IDs; find an unused native ID.
      do {
        node.id = UciCharPair.disambiguated(baseId, count++);
      } while (children.any((c) => c.id == node.id));
    }
    children.add(node);
  }

  /// Prepends a child to this node, ensuring its [id] is unique among siblings.
  void prependChild(Branch node) {
    final baseId = node.id.basePair;
    final matching = children.where((c) => c.id.basePair == baseId).toList();
    if (matching.isNotEmpty) {
      node.id = baseId;
      for (int i = 0; i < matching.length; i++) {
        matching[i].id = UciCharPair.disambiguated(baseId, i + 1);
      }
    }
    children.insert(0, node);
  }

  /// Finds the child node with that id.
  Branch? childById(UciCharPair id) {
    return children.firstWhereOrNull((node) => node.id == id);
  }

  /// An iterable of all nodes on the mainline.
  Iterable<Branch> get mainline sync* {
    Node current = this;
    while (current.children.isNotEmpty) {
      final child = current.children.first;
      yield child;
      current = child;
    }
  }

  bool isOnMainline(UciPath path) {
    if (path.isEmpty) return true;
    final pathId = path.head;
    final child = children.firstOrNull;
    if (child != null && child.id == pathId) {
      return child.isOnMainline(path.tail);
    } else {
      return false;
    }
  }

  /// Selects all nodes on that path.
  Iterable<Node> nodesOn(UciPath path) sync* {
    UciPath currentPath = path;

    Branch? pickChild(Node node) {
      final id = currentPath.head;
      if (id == null) {
        return null;
      }
      return node.childById(id);
    }

    Node current = this;
    Node? child;

    yield current;

    while ((child = pickChild(current)) != null) {
      yield child!;
      current = child;
      currentPath = currentPath.tail;
    }
  }

  /// Selects all branches on that path.
  Iterable<Branch> branchesOn(UciPath path) sync* {
    UciPath currentPath = path;

    Branch? pickChild(Node node) {
      final id = currentPath.head;
      if (id == null) {
        return null;
      }
      return node.childById(id);
    }

    Node current = this;
    Branch? child;

    while ((child = pickChild(current)) != null) {
      yield child!;
      current = child;
      currentPath = currentPath.tail;
    }
  }

  /// Gets the path of the mainline.
  UciPath get mainlinePath => UciPath.fromNodeList(mainline);

  /// Updates the node at the given path.
  ///
  /// Returns the updated node, or null if the node was not found.
  Node? updateAt(UciPath path, void Function(Node node) update) {
    final node = nodeAtOrNull(path);
    if (node != null) {
      update(node);
      return node;
    }
    return null;
  }

  /// Recursively applies [update] to all nodes of the tree.
  void updateAll(void Function(Node node) update) {
    update(this);
    for (final child in children) {
      child.updateAll(update);
    }
  }

  void merge(Node other) {
    // Annotation-only merges cannot replace an existing local checkpoint,
    // including an explicit unknown, with imported/exported clock readings.
    localClockCheckpoint ??= other.localClockCheckpoint;
    for (final otherChild in other.children) {
      final child = childById(otherChild.id);
      if (child != null) {
        child.merge(otherChild);
      } else {
        addChild(otherChild);
      }
    }
  }

  /// Adds a new node at the given path and returns the new path.
  ///
  /// Returns a tuple of the new path and whether the node was added.
  /// Returns null if the node at path does not exist.
  ///
  /// If the node already exists, it is not added again.
  ///
  /// If [prepend] is true, the new node is added at the beginning of the children.
  /// If [replace] is true, the children of the existing node are replaced.
  (UciPath?, bool) addNodeAt(
    UciPath path,
    Branch newNode, {
    bool prepend = false,
    bool replace = false,
  }) {
    final node = nodeAtOrNull(path);
    if (node != null) {
      final existingChild = !prepend && !replace
          ? node.children.firstWhereOrNull((c) => c.id.basePair == newNode.id.basePair)
          : null;
      if (existingChild != null) {
        return (path + existingChild.id, false);
      }
      if (replace) {
        node.children.clear();
      }
      if (prepend) {
        node.prependChild(newNode);
      } else {
        node.addChild(newNode);
      }
      return (path + newNode.id, true);
    } else {
      return (null, false);
    }
  }

  /// Adds a list of nodes at the given path and returns the new path.
  UciPath? addNodesAt(UciPath path, Iterable<Branch> newNodes, {bool prepend = false}) {
    final node = newNodes.elementAtOrNull(0);
    if (node == null) return path;
    final (newPath, _) = addNodeAt(path, node, prepend: prepend);
    return newPath != null ? addNodesAt(newPath, newNodes.skip(1), prepend: prepend) : null;
  }

  /// Adds a new node with that [Move] at the given path.
  ///
  /// Returns a tuple of the new path and whether the node was added.
  /// Returns null if the node at path does not exist.
  ///
  /// If the node already exists, it is not added again.
  ///
  /// If [prepend] is true, the new node is added at the beginning of the children.
  /// If [replace] is true, the children of the existing node are replaced.
  /// If [isUserAdded] is true and the new node will be on the mainline, it is
  /// marked as user-added, which causes it to be displayed in italic in the move list.
  (UciPath?, bool) addMoveAt(
    UciPath path,
    Move move, {
    bool prepend = false,
    bool replace = false,
    Duration? clock,
    bool isUserAdded = false,
  }) {
    final parentNode = nodeAt(path);
    final normalizedMove = normalizeMove(parentNode.position, move);

    final (newPos, newSan) = parentNode.position.makeSan(normalizedMove);
    final willBeMainline =
        (prepend || replace || parentNode.children.isEmpty) && isOnMainline(path);
    final newNode = Branch(
      sanMove: SanMove(newSan, normalizedMove),
      position: newPos,
      comments: (clock != null) ? [PgnComment(clock: clock)] : null,
      isUserAdded: isUserAdded && willBeMainline,
    );
    return addNodeAt(path, newNode, prepend: prepend, replace: replace);
  }

  /// Adds a list of moves at the given path and returns the new path or null if the node at the path does not exist.
  UciPath? addMovesAt(UciPath path, Iterable<Move> moves, {bool prepend = false}) {
    final move = moves.elementAtOrNull(0);
    if (move == null) return path;
    final (newPath, _) = addMoveAt(path, move, prepend: prepend);
    return newPath != null ? addMovesAt(newPath, moves.skip(1), prepend: prepend) : null;
  }

  /// Normalizes the move to the king takes rook castling notation if it is an alternate castling move.
  Move normalizeMove(Position pos, Move move) {
    final potentialAltCastlingMove =
        move is NormalMove &&
        pos.board.roleAt(move.from) == Role.king &&
        pos.board.roleAt(move.to) != Role.rook;
    if (!potentialAltCastlingMove) return move;
    return kingTakesRookCastles[move.uci] != null
        ? NormalMove.fromUci(kingTakesRookCastles[move.uci]!)
        : move;
  }

  /// Deletes the node at the given path.
  void deleteAt(UciPath path) {
    parentAt(path).children.removeWhere((child) => child.id == path.last);
  }

  /// Promotes the node at the given path.
  void promoteAt(UciPath path, {required bool toMainline}) {
    final nodes = nodesOn(path).toList();
    for (int i = nodes.length - 2; i >= 0; i--) {
      final node = nodes[i + 1];
      final parent = nodes[i];
      if (node is Branch && parent.children[0].id != node.id) {
        parent.children.remove(node);
        parent.children.insert(0, node);
        if (!toMainline) break;
      }
    }
  }

  /// Gets the node at the given path.
  Node nodeAt(UciPath path) {
    if (path.isEmpty) return this;
    final child = childById(path.head!);
    if (child != null) {
      return child.nodeAt(path.tail);
    } else {
      return this;
    }
  }

  /// Gets the node at the given path, or null if it does not exist.
  Node? nodeAtOrNull(UciPath path) {
    if (path.isEmpty) return this;
    final child = childById(path.head!);
    if (child != null) {
      return child.nodeAtOrNull(path.tail);
    } else {
      return null;
    }
  }

  /// Gets the branch at the given path, or null if it does not exist.
  Branch? branchAt(UciPath path) {
    final node = nodeAtOrNull(path);
    if (node != null && node is Branch) {
      return node;
    } else {
      return null;
    }
  }

  /// Gets the parent node at the given path
  Node parentAt(UciPath path) {
    return nodeAt(path.penultimate);
  }

  /// Export the tree to a PGN string.
  ///
  /// Optionally, headers and initial game comments can be provided.
  String makePgn([IMap<String, String>? headers, IList<PgnComment>? rootComments]) {
    final pgnNode = PgnNode<PgnNodeData>();
    final List<({Node from, PgnNode<PgnNodeData> to})> stack = [(from: this, to: pgnNode)];

    while (stack.isNotEmpty) {
      final frame = stack.removeLast();
      for (int childIdx = 0; childIdx < frame.from.children.length; childIdx++) {
        final childFrom = frame.from.children[childIdx];
        final childTo = PgnChildNode(
          PgnNodeData(
            san: childFrom.sanMove.san,
            startingComments: childFrom.startingComments?.map((c) => c.makeComment()).toList(),
            comments: (childFrom.lichessAnalysisComments ?? childFrom.comments)
                ?.map((c) => c.makeComment())
                .toList(),
            nags: childFrom.nags,
          ),
        );
        frame.to.children.add(childTo);
        stack.add((from: childFrom, to: childTo));
      }
    }

    final pgnGame = PgnGame(
      headers: headers?.unlock ?? {},
      moves: pgnNode,
      comments: rootComments?.map((c) => c.makeComment()).toList() ?? [],
    );

    return pgnGame.makePgn();
  }
}

/// A branch node of a game tree
///
/// It has an associated [SanMove] and an id to identify it using an [UciPath].
class Branch({
  required super.position,

  /// The associated move.
  required final SanMove sanMove,

  UciCharPair? id,

  /// Whether this branch is from a variation generated by lichess computer analysis.
  final bool isComputerVariation = false,

  /// Whether the branch should be hidden in the tree view.
  var bool isCollapsed = false,

  /// Whether this branch was added by the user during analysis (not from the original PGN).
  final bool isUserAdded = false,

  /// Lichess analysis comments.
  ///
  /// These are standard PGN comments, but get a special treatment.
  var List<PgnComment>? lichessAnalysisComments,
  // below are fields from dartchess [PgnNodeData]
  /// PGN comments before the move.
  var List<PgnComment>? startingComments,

  /// PGN comments after the move.
  var List<PgnComment>? comments,

  /// Numeric Annotation Glyphs for the move.
  var List<int>? nags,
}) extends Node {
  UciCharPair? _id = id;

  /// The id of the branch, using a concise notation of associated move.
  UciCharPair get id => _id ?? UciCharPair.fromMove(sanMove.move);

  set id(UciCharPair value) => _id = value;

  /// Gets the branch at the given path
  @override
  Branch branchAt(UciPath path) => nodeAt(path) as Branch;

  @override
  void merge(Node other) {
    if (other is Branch) {
      other.lichessAnalysisComments?.forEach((c) {
        if (lichessAnalysisComments == null) {
          lichessAnalysisComments = [c];
        } else {
          final existing = lichessAnalysisComments?.firstWhereOrNull(
            (e) => e.makeComment() == c.makeComment(),
          ); // Maia: preserve metadata-only comments.
          if (existing == null) {
            lichessAnalysisComments?.add(c);
          }
        }
      });
      other.startingComments?.forEach((c) {
        if (startingComments == null) {
          startingComments = [c];
        } else {
          final existing = startingComments?.firstWhereOrNull(
            (e) => e.makeComment() == c.makeComment(),
          ); // Maia: preserve metadata-only comments.
          if (existing == null) {
            startingComments?.add(c);
          }
        }
      });
      other.comments?.forEach((c) {
        if (comments == null) {
          comments = [c];
        } else {
          final existing = comments?.firstWhereOrNull(
            (e) => e.makeComment() == c.makeComment(),
          ); // Maia: preserve metadata-only comments.
          if (existing == null) {
            comments?.add(c);
          }
        }
      });
      if (other.nags != null) {
        nags = other.nags;
      }
    }
    super.merge(other);
  }

  /// Gets the first available clock from the comments.
  Duration? get clock {
    final clockComment = (lichessAnalysisComments ?? comments)?.firstWhereOrNull(
      (c) => c.clock != null,
    );
    return clockComment?.clock;
  }

  @override
  String toString() {
    return 'Branch(id: $id, fen: ${position.fen}, sanMove: $sanMove, children: $children)';
  }
}

/// The root node of a game tree.
///
/// Represents the initial position, where no move has been played yet.
class Root({required super.position}) extends Node {
  /// Creates a flat game tree from a PGN string.
  ///
  /// Assumes that the PGN string is valid and that the moves are legal.
  factory fromPgnMoves(String pgn) {
    Position position = Chess.initial;
    final root = Root(position: position);
    Node current = root;
    final moves = pgn.split(' ');
    for (final san in moves) {
      final move = position.parseSan(san);
      position = position.playUnchecked(move!);
      final nextNode = Branch(sanMove: SanMove(san, move), position: position);
      current.addChild(nextNode);
      current = nextNode;
    }
    return root;
  }

  /// Creates a game tree from a PGN game.
  ///
  /// Any non legal move will be ignored.
  /// An optional callback can be provided to be called on each visited node.
  factory fromPgnGame(
    PgnGame game, {
    bool isLichessAnalysis = false,
    bool hideVariations = false,
    void Function(Root root, Branch branch, bool isMainline)? onVisitNode,
  }) {
    final root = Root(position: PgnGame.startingPosition(game.headers));

    final List<({PgnNode<PgnNodeData> from, Node to, int nesting})> stack = [
      (from: game.moves, to: root, nesting: 1),
    ];

    while (stack.isNotEmpty) {
      final frame = stack.removeLast();
      for (int childIdx = 0; childIdx < frame.from.children.length; childIdx++) {
        final childFrom = frame.from.children[childIdx];
        final move = frame.to.position.parseSan(childFrom.data.san);
        if (move != null) {
          final newPos = frame.to.position.playUnchecked(move);
          final isMainline = stack.isEmpty;
          final comments = childFrom.data.comments?.map(PgnComment.fromPgn).map((c) {
            if (c.eval == null && isLichessAnalysis && isMainline && newPos.isCheckmate) {
              return PgnComment(
                text: c.text,
                clock: c.clock,
                emt: c.emt,
                // lichess analysis does not provide eval for checkmate, and we want it to be displayed
                // in the eval bar
                eval: PgnEvaluation.mate(mate: newPos.turn == Side.white ? -1 : 1, depth: 1),
              );
            }
            return c;
          });

          final branch = Branch(
            sanMove: SanMove(childFrom.data.san, move),
            position: newPos,
            isCollapsed: frame.nesting > 2 || hideVariations && childIdx > 0,
            isComputerVariation: isLichessAnalysis && childIdx > 0,
            lichessAnalysisComments: isLichessAnalysis ? comments?.toList() : null,
            startingComments: isLichessAnalysis
                ? null
                : childFrom.data.startingComments?.map(PgnComment.fromPgn).toList(),
            comments: isLichessAnalysis ? null : comments?.toList(),
            nags: childFrom.data.nags,
          );

          frame.to.addChild(branch);
          stack.add((
            from: childFrom,
            to: branch,
            nesting:
                frame.from.children.length == 1 ||
                    // mainline continuation
                    (childIdx == 0 && frame.nesting == 1)
                ? frame.nesting
                : frame.nesting + 1,
          ));

          onVisitNode?.call(root, branch, isMainline);
        } else {
          _logger.warning('Invalid PGN move ignored.'); // Maia: no game content in diagnostics.
        }
      }
    }
    return root;
  }
}
