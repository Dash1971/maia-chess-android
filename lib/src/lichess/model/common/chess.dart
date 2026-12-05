// Lichess Mobile helper excerpt, copied without changes from
// d675ab834b246d1fffdb8b4e7ee770738929533d, model/common/chess.dart.
// GPL-3.0; exact source range and dependency omissions: ../../UPSTREAM.md.
import 'package:dartchess/dartchess.dart';

/// Get alternate castling notations from king takes rook notation, e.g. e1c1 for O-O-O and e1g1 for O-O.
const altCastles = {'e1a1': 'e1c1', 'e1h1': 'e1g1', 'e8a8': 'e8c8', 'e8h8': 'e8g8'};

/// Get king takes rook castling notations from alternate notation, e.g. e1a1 for O-O-O and e1h1 for O-O.
const kingTakesRookCastles = {'e1c1': 'e1a1', 'e1g1': 'e1h1', 'e8c8': 'e8a8', 'e8g8': 'e8h8'};

/// Normalizes a UCI move string for comparison by converting alternate castling notations to
/// "king takes rook" notation (e.g. e1c1 → e1a1).
String normalizeUci(String uci) => kingTakesRookCastles[uci] ?? uci;

/// Returns `true` if the move is a pawn promotion move that is not yet promoted.
bool isPromotionPawnMove(Position position, NormalMove move) {
  return move.promotion == null &&
      position.board.roleAt(move.from) == Role.pawn &&
      ((move.to.rank == Rank.first && position.turn == Side.black) ||
          (move.to.rank == Rank.eighth && position.turn == Side.white));
}

String fenToEpd(String fen) {
  // EPD is FEN without the halfmove clock and fullmove number
  return fen.split(' ').take(4).join(' ');
}

// End of unchanged upstream helper excerpt.
