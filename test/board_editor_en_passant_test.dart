import 'package:chessground/chessground.dart' as cg;
import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';

void main() {
  test('stale target cannot add a phantom Maia capture after a scan', () {
    const original = 'k7/8/8/3pP3/8/8/8/4K3 w - d6 17 42';
    const scanned = 'k7/8/8/4P3/8/8/8/4K3';
    final draft = BoardEditorDraft(original)..load(scanned);
    expect(
      draft.enPassant,
      'd6',
    ); // Like Lichess, keep the selection in the editable draft.
    // The direct Maia rules engine rejects a stale target even before handoff.
    final unsafe = dc.Chess.fromSetup(
      dc.Setup.parseFen('$scanned w - d6 17 42'),
    );
    expect(unsafe.parseSan('exd6'), isNull);
    expect(
      draft.fen,
      '$scanned w - d6 17 42',
    ); // Copy/Share preserve the raw editor metadata.
    expect(draft.validatedFen(), '$scanned w - - 17 42');
    expect(
      dc.Chess.fromSetup(dc.Setup.parseFen(draft.validatedFen()))
          .parseSan('exd6'),
      isNull,
    );
  });

  for (final fen in [
    'k7/8/8/3pP3/8/8/8/4K3 w - d6 17 42',
    '4k3/8/8/8/3pP3/8/8/4K3 b - e3 17 42',
  ]) {
    test('legal en passant survives placement edits: $fen', () {
      final draft = BoardEditorDraft(fen);
      const knight = dc.Piece(color: dc.Side.white, role: dc.Role.knight);
      final placement = cg.writeFen({...draft.pieces, dc.Square.a3: knight});
      draft.load(placement); // Placement-only scan or FEN load.
      expect(
        draft.validatedFen(),
        '$placement ${fen.split(' ').skip(1).join(' ')}',
      );
      draft.edit(dc.Square.a3, knight); // Toggle it back off.
      expect(draft.validatedFen(), fen);
      draft.move(null, dc.Square.a3, knight); // Palette drag.
      expect(
        draft.validatedFen(),
        '$placement ${fen.split(' ').skip(1).join(' ')}',
      );
    });
  }

  for (final fen in [
    'k7/8/8/3p4/8/8/8/4K3 w - d6 17 42', // No capturing pawn.
    'k3r3/8/8/3pP3/8/8/8/4K3 w - d6 17 42', // Capture would expose the king.
    'k7/8/8/3pP3/8/8/8/4K3 b - d6 17 42', // Wrong side/rank.
  ]) {
    test(
      'inapplicable en passant is omitted while the draft stays editable: $fen',
      () {
        final draft = BoardEditorDraft(fen);
        expect(draft.enPassant, 'd6');
        expect(draft.fen, fen);
        expect(draft.validatedFen().split(' ')[3], '-');
        expect(draft.fen.split(' ').skip(4), ['17', '42']);
      },
    );
  }

  test(
    'incomplete draft keeps raw metadata but cannot reach analysis or play',
    () {
      final draft = BoardEditorDraft('8/8/8/3pP3/8/8/8/4K3 w - d6 17 42');
      expect(draft.fen.split(' ')[3], 'd6');
      expect(draft.validatedFen, throwsA(anything));
    },
  );

  test('en passant options follow Lichess', () {
    expect(
      BoardEditorDraft('4k3/8/8/2PpP3/8/8/8/4K3 w - - 0 1').enPassantOptions,
      ['d6'],
    );
    // A piece on the origin or target square rules the capture out.
    expect(
      BoardEditorDraft('4k3/3n4/8/2PpP3/8/8/8/4K3 w - - 0 1').enPassantOptions,
      isEmpty,
    );
    expect(
      BoardEditorDraft('4k3/8/3n4/2PpP3/8/8/8/4K3 w - - 0 1').enPassantOptions,
      isEmpty,
    );
    expect(
      BoardEditorDraft('4k3/8/8/8/1pPp4/8/8/4K3 b - - 0 1').enPassantOptions,
      ['c3'],
    );
    expect(
      BoardEditorDraft('4k3/8/8/8/8/8/8/4K3 w - - 0 1').enPassantOptions,
      isEmpty,
    );
  });
}
