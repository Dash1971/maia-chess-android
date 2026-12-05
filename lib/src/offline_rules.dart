// Mobile Maia's owner-approved standard-chess adjudication (D47).
// This app-owned policy uses dartchess directly; no Lichess source is copied.
import 'package:dartchess/dartchess.dart' as dc;

/// Board, turn, castling and legal EP; move counters do not identify repetition.
int repetitionKey(dc.Position position) => position.zobristHash();

/// [positions] is the surviving actual played path. Hashing uses legal EP by
/// default, including for positions parsed from raw imported FENs.
/// A standalone FEN and Maia's neural history prefix add no invented occurrences.
int repetitionCount(dc.Position position, Iterable<dc.Position> positions) {
  final key = repetitionKey(position);
  return positions.where((played) => played.zobristHash() == key).length;
}

bool canClaimDraw(dc.Position position, Iterable<dc.Position> positions) =>
    naturalGameResult(position, positions: positions) == null &&
    (position.halfmoves >= 100 || repetitionCount(position, positions) >= 3);

/// Intrinsic outcomes precede mandatory fivefold/75-move endings (mate wins).
/// Threefold/50-move claims never automatically terminate play.
String? naturalGameResult(
  dc.Position position, {
  Iterable<dc.Position> positions = const [],
}) {
  final outcome = position.outcome;
  if (outcome != null) {
    return outcome.winner == null
        ? '1/2-1/2'
        : outcome.winner == dc.Side.white
        ? '1-0'
        : '0-1';
  }
  return position.halfmoves >= 150 || repetitionCount(position, positions) >= 5
      ? '1/2-1/2'
      : null;
}

/// Preserve Maia's side-specific FIDE6.9 material test rather than a blanket loss.
String timeoutGameResult(dc.Position position) =>
    position.hasInsufficientMaterial(position.turn.opposite)
    ? '1/2-1/2'
    : position.turn == dc.Side.white
    ? '0-1'
    : '1-0';
