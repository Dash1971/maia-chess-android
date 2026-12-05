import 'package:dartchess/dartchess.dart' as dc;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';

void main() {
  test(
    'legal moves and transitions agree with the independent chess corpus',
    () {
      final path =
          Platform.environment['MAIA_CHESS_CORPUS'] ??
          'test/fixtures/chess_oracle.json';
      final corpus = jsonDecode(File(path).readAsStringSync()) as Map;
      final vocabulary = (corpus['vocabulary'] as List).cast<String>();
      final mirrored = (corpus['mirroredVocabulary'] as List).cast<String>();
      expect(vocabulary, hasLength(4352));
      for (var i = 0; i < vocabulary.length; i++) {
        expect(MaiaEncoding.moveIndex(vocabulary[i], false), i);
        expect(MaiaEncoding.moveIndex(mirrored[i], true), i);
        expect(MaiaEncoding.mirrorMove(vocabulary[i]), mirrored[i]);
      }
      for (final row in (corpus['positions'] as List).cast<Map>()) {
        final fen = row['fen'] as String;
        AnalysisSession.validateFen(fen);
        final tokens = MaiaEncoding.tokenizeFen(fen);
        expect(tokens, hasLength(768));
        expect(tokens.every((value) => value == 0 || value == 1), isTrue);
        expect(
          [
            for (var i = 0; i < tokens.length; i++)
              if (tokens[i] == 1) i,
          ],
          row['tokenOnes'],
          reason: fen,
        );
        dc.Position game = dc.Chess.fromSetup(dc.Setup.parseFen(fen));
        final legal = standardLegalMoves(game);
        expect(
          legal.map((move) => standardUci(game, move)).toList()..sort(),
          row['legal'],
          reason: fen,
        );
        expect(game.isCheckmate, row['checkmate'], reason: fen);
        expect(game.isStalemate, row['stalemate'], reason: fen);
        if (row['move'] == null) continue;
        final move = legal.singleWhere(
          (move) => standardUci(game, move) == row['move'],
        );
        final before = game.fen;
        expect(game.isLegal(move), isTrue);
        final (after, san) = game.makeSan(move);
        expect(san, row['san'], reason: fen);
        game = after;
        expect(game.fen, row['afterLegalFen'], reason: fen);
        // Expected values come directly from python-chess. Passing an expected
        // FEN through dartchess would conceal an incorrect EP normalization.
        expect(
          game.epSquareOf(dc.EnPassantMode.always)?.name ?? '-',
          (row['after'] as String).split(' ')[3],
          reason: 'raw EP after $fen',
        );
        expect(
          game.epSquareOf(dc.EnPassantMode.legal)?.name ?? '-',
          (row['afterLegalFen'] as String).split(' ')[3],
          reason: 'legal EP after $fen',
        );
        final observed = ChessnutProtocol.pieceMapFromFen(game.fen);
        expect(
          ChessnutProtocol.inferLegalMove(
            dc.Chess.fromSetup(dc.Setup.parseFen(before)),
            observed,
          ),
          row['move'],
        );
        final imported = AnalysisSession.fromPgn(
          '[SetUp "1"]\n[FEN "$before"]\n\n${row['san']} *',
        );
        expect(imported.positions.last, game.fen);
        expect(
          AnalysisSession.fromPgn(imported.pgn).positions,
          imported.positions,
        );
      }
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
