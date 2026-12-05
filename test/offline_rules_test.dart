import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/src/standard_chess.dart';
import 'package:maia_chess/src/offline_rules.dart';

void main() {
  dc.Position position(String fen) =>
      dc.Chess.fromSetup(dc.Setup.parseFen(fen));

  test('claim thresholds are independent of mandatory draw thresholds', () {
    for (final halfmoves in [99, 100, 149, 150]) {
      final p = position('7k/8/8/8/8/3Q4/P7/4K3 w - - $halfmoves 80');
      expect(canClaimDraw(p, [p]), halfmoves >= 100 && halfmoves < 150);
      expect(naturalGameResult(p), halfmoves >= 150 ? '1/2-1/2' : null);
    }
  });

  test('threefold claims and fivefold automatic draws use the actual path', () {
    var p = dc.Chess.initial as dc.Position;
    final path = [p];
    for (var cycle = 1; cycle <= 4; cycle++) {
      for (final san in ['Nf3', 'Nf6', 'Ng1', 'Ng8']) {
        p = playSan(p, san);
        path.add(p);
      }
      expect(repetitionCount(p, path), cycle + 1);
      expect(canClaimDraw(p, path), cycle >= 2 && cycle < 4);
      expect(
        naturalGameResult(p, positions: path),
        cycle == 4 ? '1/2-1/2' : null,
      );
    }
    expect(
      repetitionCount(p, [p]),
      1,
      reason: 'A standalone FEN invents no history',
    );
  });

  test(
    'repetition identity includes turn, castling and legal EP, not counters',
    () {
      const board = 'r3k2r/8/8/8/8/8/8/R3K2R';
      final p = position('$board w KQkq - 0 1');
      expect(
        repetitionKey(p),
        repetitionKey(position('$board w KQkq - 17 22')),
      );
      expect(
        repetitionKey(p),
        isNot(repetitionKey(position('$board b KQkq - 0 1'))),
      );
      expect(
        repetitionKey(p),
        isNot(repetitionKey(position('$board w Qkq - 0 1'))),
      );
      final ep = position('7k/8/8/3pP3/8/8/8/K7 w - d6 0 1');
      expect(
        repetitionKey(ep),
        isNot(repetitionKey(position('7k/8/8/3pP3/8/8/8/K7 w - - 0 1'))),
      );
      final pinnedEp = position('k3r3/8/8/3pP3/8/8/8/4K3 w - d6 0 1');
      expect(
        repetitionKey(pinnedEp),
        repetitionKey(position('k3r3/8/8/3pP3/8/8/8/4K3 w - - 0 1')),
      );
    },
  );

  test('raw imported EP metadata cannot split a legal repetition identity', () {
    final raw = position('7k/8/8/3p4/8/8/P7/K7 w - d6 0 1');
    final plain = position('7k/8/8/3p4/8/8/P7/K7 w - - 12 7');
    expect(raw.epSquareOf(dc.EnPassantMode.always), dc.Square.d6);
    expect(raw.epSquareOf(dc.EnPassantMode.legal), isNull);
    expect(
      raw.zobristHash(mode: dc.EnPassantMode.always),
      isNot(plain.zobristHash(mode: dc.EnPassantMode.always)),
    );
    expect(repetitionCount(plain, [raw, plain, raw]), 3);
    expect(canClaimDraw(plain, [raw, plain, raw]), isTrue);
  });

  test('mate on halfmove 150 takes precedence; timeout material remains side specific', () {
    final before = position('8/8/8/8/8/6k1/4r3/4R1K1 b - - 149 75');
    final mate = playSan(before, 'Rxe1#');
    expect(naturalGameResult(mate, positions: List.filled(5, mate)), '0-1');
    expect(canClaimDraw(mate, List.filled(5, mate)), isFalse);
    expect(
      timeoutGameResult(position('7k/8/8/8/8/8/R7/K7 w - - 0 1')),
      '1/2-1/2',
    );
    expect(timeoutGameResult(position('7k/8/8/8/8/8/R7/K7 b - - 0 1')), '1-0');
  });
}
