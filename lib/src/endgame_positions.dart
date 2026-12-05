import 'dart:math';

import 'standard_chess.dart';

import 'package:dartchess/dartchess.dart' as dc;

part 'endgame_seeds.dart';

enum EndgameKind {
  pawnWin,
  pawnDraw,
  queen,
  queenPieces,
  twoQueens,
  twoQueensPieces,
  twoPawns,
  queenRook,
  twoRooks,
  rook,
  rookPawn,
  rookThreePawns,
  bishops,
  bishopKnight,
  lucena,
  philidor;

  bool get withPieces => this == queenPieces || this == twoQueensPieces;
  bool get optionalPawns => matingIndex >= 0;
  // Keep the original generation seeds stable when the menu order changes.
  int get matingIndex => switch (this) {
    queen => 0,
    twoQueens => 1,
    queenRook => 2,
    twoRooks => 3,
    rook => 4,
    bishops => 5,
    bishopKnight => 6,
    _ => -1,
  };
  bool get defending => this == philidor || this == pawnDraw;
  int get defaultSeconds => switch (this) {
    pawnWin || pawnDraw || twoPawns || rookPawn || rookThreePawns => 30,
    bishops || bishopKnight || lucena || philidor => 60,
    _ => 10,
  };
}

/// Structural pattern labels for our tablebase-certified pawn collections.
/// A label describes the starting material, not a forced solution or grading.
bool validPawnDrillTheme(String fen, String theme) {
  final p = dc.Chess.fromSetup(dc.Setup.parseFen(fen));
  if (p.board.occupied.size > 7 ||
      p.board.occupied.size != p.board.pawns.size + 2) {
    return false;
  }
  final white = p.board.pawns.intersect(p.board.white).squares.toList();
  final black = p.board.pawns.intersect(p.board.black).squares.toList();
  bool passed(dc.Square pawn, List<dc.Square> opponents, bool white) =>
      !opponents.any(
        (other) =>
            (other.file - pawn.file).abs() <= 1 &&
            (white ? other.rank > pawn.rank : other.rank < pawn.rank),
      );
  return switch (theme) {
    'single-pawn' => white.length == 1 && black.isEmpty,
    'pawn-race' =>
      white.length == 1 &&
          black.length == 1 &&
          (white.single.file - black.single.file).abs() >= 2 &&
          passed(white.single, black, true) &&
          passed(black.single, white, false),
    'passed-pawn' =>
      (white.length == 2 || white.length == 3) &&
          black.length == white.length - 1 &&
          white.every((pawn) => !passed(pawn, black, true)),
    'pawn-defense' =>
      white.length == 2 &&
          black.length == 2 &&
          white.every((pawn) => !passed(pawn, black, true)) &&
          black.every((pawn) => !passed(pawn, white, false)),
    _ => false,
  };
}

/// Only chess-preserving transforms: file reflection, and a half-turn with
/// color swap. These also preserve pawn direction and the fifty-move result.
String transformEndgameFen(
  String fen, {
  bool mirror = false,
  bool swap = false,
}) {
  var cells = <String>[];
  for (final row in fen.split(' ').first.split('/')) {
    for (final token in row.split('')) {
      final n = int.tryParse(token);
      cells.addAll(n == null ? [token] : List.filled(n, ''));
    }
  }
  if (mirror) {
    cells = [
      for (var r = 0; r < 8; r++) ...cells.sublist(r * 8, r * 8 + 8).reversed,
    ];
  }
  if (swap) {
    cells = cells.reversed
        .map(
          (p) => p.isEmpty
              ? p
              : p == p.toUpperCase()
              ? p.toLowerCase()
              : p.toUpperCase(),
        )
        .toList();
  }
  final rows = <String>[];
  for (var r = 0; r < 8; r++) {
    var row = '', empty = 0;
    for (final p in cells.sublist(r * 8, r * 8 + 8)) {
      if (p.isEmpty) {
        empty++;
      } else {
        if (empty > 0) row += '$empty';
        empty = 0;
        row += p;
      }
    }
    rows.add(row + (empty == 0 ? '' : '$empty'));
  }
  final turn = fen.split(' ')[1];
  return '${rows.join('/')} ${swap ? (turn == 'w' ? 'b' : 'w') : turn} - - 0 1';
}

/// Color-equivalent roots count as one for the recent-position window.
String canonicalEndgameFen(String fen) {
  final swapped = transformEndgameFen(fen, swap: true);
  return fen.compareTo(swapped) < 0 ? fen : swapped;
}

bool validEndgameStart(String fen) {
  try {
    final pos = dc.Chess.fromSetup(dc.Setup.parseFen(fen));
    if (pos.isCheck || pos.isGameOver) return false;
    // Validate both kings, not just the king whose turn it is.
    if (pos.copyWith(turn: pos.turn.opposite).isCheck) return false;
    for (final move in standardLegalMoves(pos)) {
      if (pos.playUnchecked(move).isCheckmate) return false;
    }
    return true;
  } on Exception {
    return false;
  }
}

class EndgameStart {
  const EndgameStart(this.fen, this.seedId, this.playerWhite);
  final String fen, seedId;
  final bool playerWhite;
}

class EndgamePositions {
  EndgamePositions({Random? random}) : random = random ?? Random();
  final Random random;
  final List<String> recent = [];

  static String variant(EndgameKind kind, bool noPawns) => kind.withPieces
      ? 'pieces-pawns'
      : kind.optionalPawns
      ? (noPawns ? 'bare' : 'pawns')
      : 'fixed';

  EndgameStart choose(EndgameKind kind, {required bool noPawns}) {
    if (kind.withPieces || (kind.optionalPawns && noPawns)) {
      for (var attempt = 0; attempt < 128; attempt++) {
        final fen = _generateMating(kind, random);
        if (fen != null && !recent.contains(canonicalEndgameFen(fen))) {
          return _assign(fen, 'generated/${kind.name}');
        }
      }
    }
    if (kind.withPieces) throw StateError('No fresh drill position');
    final key = '${kind.name}/${variant(kind, noPawns)}';
    final seeds = endgameSeeds[key]!;
    final candidates = <(String, String)>[];
    for (var i = 0; i < seeds.length; i++) {
      for (final mirror in [false, true]) {
        final fen = transformEndgameFen(seeds[i], mirror: mirror);
        if (!recent.contains(canonicalEndgameFen(fen))) {
          candidates.add((fen, '$key/$i/${mirror ? 1 : 0}'));
        }
      }
    }
    if (candidates.isEmpty) throw StateError('No fresh drill position');
    final selected = candidates[random.nextInt(candidates.length)];
    return _assign(selected.$1, selected.$2);
  }

  EndgameStart _assign(String root, String seedId) {
    final white = random.nextBool();
    final fen = transformEndgameFen(
      root,
      swap: white != (root.split(' ')[1] == 'w'),
    );
    recent.add(canonicalEndgameFen(fen));
    if (recent.length > 16) recent.removeAt(0);
    return EndgameStart(fen, seedId, white);
  }

  /// Winning bare-material family: the attacking king protects both minor
  /// pieces. The defender is at least four king steps away. Major pieces are
  /// also kept outside the defending king's immediate capture ring. This
  /// excludes the material-loss exceptions to the standard mating endings.
  /// No positive evaluation or runtime tablebase request is used as proof.
  static String? generateBare(EndgameKind kind, Random random) {
    if (!kind.optionalPawns) return null;
    return _generateMating(kind, random);
  }

  // Spare pieces belong to the player and start under the king's protection.
  // The opposing king cannot capture the mating material on its first turn.
  static String? _generateMating(EndgameKind kind, Random random) {
    final attacker = (1 + random.nextInt(6)) * 8 + 1 + random.nextInt(6);
    final defender = random.nextInt(64);
    int distance(int a, int b) =>
        max((a ~/ 8 - b ~/ 8).abs(), (a % 8 - b % 8).abs());
    if (distance(attacker, defender) < 4) return null;
    final board = <int, String>{attacker: 'K', defender: 'k'};
    final material = kind.withPieces
        ? (kind == EndgameKind.queenPieces ? 'QBN' : 'QQBN')
        : const ['Q', 'QQ', 'QR', 'RR', 'R', 'BB', 'BN'][kind.matingIndex];
    for (final piece in material.split('')) {
      final pool = [
        for (var s = 0; s < 64; s++)
          if (!board.containsKey(s) &&
              distance(s, defender) > 1 &&
              ((piece != 'B' && piece != 'N') || distance(s, attacker) == 1))
            s,
      ];
      if (pool.isEmpty) return null;
      board[pool[random.nextInt(pool.length)]] = piece;
    }
    if (kind == EndgameKind.bishops) {
      final colors = board.entries
          .where((e) => e.value == 'B')
          .map((e) => (e.key ~/ 8 + e.key % 8) % 2)
          .toSet();
      if (colors.length != 2) return null;
    }
    if (kind.withPieces) {
      // Own pawns only, on ranks two/three and clear of immediate king capture.
      final pool = [
        for (var s = 40; s < 56; s++)
          if (!board.containsKey(s) && distance(s, defender) > 1) s,
      ]..shuffle(random);
      if (pool.length < 2) return null;
      for (final square in pool.take(2)) {
        board[square] = 'P';
      }
    }
    final rows = <String>[];
    for (var rank = 0; rank < 8; rank++) {
      var line = '', empty = 0;
      for (var file = 0; file < 8; file++) {
        final piece = board[rank * 8 + file];
        if (piece == null) {
          empty++;
        } else {
          if (empty > 0) line += '$empty';
          empty = 0;
          line += piece;
        }
      }
      rows.add(line + (empty == 0 ? '' : '$empty'));
    }
    final fen = '${rows.join('/')} w - - 0 1';
    return validEndgameStart(fen) ? fen : null;
  }
}
