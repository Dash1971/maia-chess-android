import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'opening lookup accepts both equivalent en-passant FEN formats',
    () async {
      await OpeningNames.load();
      for (final (move, eco) in [('e4', 'B00'), ('d4', 'A40')]) {
        final game = playSan(dc.Chess.initial, move);
        final canonical = game.fen;
        final fields = canonical.split(' ');
        fields[3] = move == 'e4' ? 'e3' : 'd3';
        final rawEp = fields.join(' ');
        expect(rawEp, isNot(canonical));
        final expected = OpeningNames.identifyPositions([canonical]);
        expect(expected, startsWith(eco));
        expect(OpeningNames.identifyPositions([rawEp]), expected);
        expect(
          OpeningNames.identify([move == 'e4' ? 'e2e4' : 'd2d4']),
          expected,
        );
      }
    },
  );
}
