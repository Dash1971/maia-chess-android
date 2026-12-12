part of '../main.dart';

class AnalysisSession {
  static const maxPgnBytes = pg.maxPgnBytes;

  const AnalysisSession({
    required this.positions,
    required this.uciMoves,
    required this.sanMoves,
    required this.pgn,
  });

  final List<String> positions;
  final List<String> uciMoves;
  final List<String> sanMoves;
  final String pgn;

  Map<String, Object> toJson() => {
    'positions': positions,
    'uciMoves': uciMoves,
    'sanMoves': sanMoves,
    'pgn': pgn,
  };

  factory AnalysisSession.fromJson(Map<String, dynamic> json) =>
      AnalysisSession.fromPgn(json['pgn'] as String);

  factory AnalysisSession.fromTree(NativeTree tree, {String? pgn}) {
    return AnalysisSession(
      positions: List.unmodifiable(
        tree.playedNodes.map((node) => node.position.fen),
      ),
      sanMoves: List.unmodifiable(
        tree.playedMoves.map((node) => node.sanMove.san),
      ),
      uciMoves: List.unmodifiable(tree.uciMoves),
      pgn: pgn ?? tree.export(),
    );
  }

  static dc.Position validateFen(String fen) {
    try {
      // Native Stockfish terminates the process on unsupported FENs. Validate
      // before *any* engine call, including restored/imported positions.
      final value = fen.trim();
      final fields = value.split(' ');
      if (value.length > 200 ||
          fields.length != 6 ||
          RegExp(r'[\r\n\t]').hasMatch(value)) {
        throw const FormatException('Expected a single six-field FEN.');
      }
      final halfmoves = int.tryParse(fields[4]);
      final fullmoves = int.tryParse(fields[5]);
      if (halfmoves == null ||
          halfmoves < 0 ||
          halfmoves > 32767 ||
          fullmoves == null ||
          fullmoves < 1 ||
          fullmoves > 100000) {
        throw const FormatException('Move counters exceed engine limits.');
      }
      final setup = dc.Setup.parseFen(value);
      validateStandardCastling(setup.board, dc.Castles.fromSetup(setup));
      final position = dc.Chess.fromSetup(setup);
      for (final side in dc.Side.values) {
        final pieces = position.board.pieces.where(
          (entry) => entry.$2.color == side,
        );
        final counts = <dc.Role, int>{};
        for (final entry in pieces) {
          counts.update(entry.$2.role, (n) => n + 1, ifAbsent: () => 1);
        }
        final pawns = counts[dc.Role.pawn] ?? 0;
        final extra =
            max(0, (counts[dc.Role.queen] ?? 0) - 1) +
            max(0, (counts[dc.Role.rook] ?? 0) - 2) +
            max(0, (counts[dc.Role.bishop] ?? 0) - 2) +
            max(0, (counts[dc.Role.knight] ?? 0) - 2);
        if (pieces.length > 16 || pawns > 8 || extra > 8 - pawns) {
          throw const FormatException(
            'Impossible material for standard chess.',
          );
        }
      }
      if (!RegExp(r'^(?:K?Q?k?q?|-)$').hasMatch(fields[2])) {
        throw const FormatException('Expected standard castling rights.');
      }
      return position;
    } on UnsupportedCastlingSetupException {
      rethrow;
    } catch (error) {
      throw FormatException('Invalid chess position: $error');
    }
  }

  factory AnalysisSession.fromFen(String fen) {
    final position = validateFen(fen);
    return AnalysisSession(
      positions: [position.fen],
      uciMoves: const [],
      sanMoves: const [],
      pgn: dc.PgnGame(
        headers: {
          'Event': 'Mobile Maia Analysis',
          // Like Lichess, the standard start needs no setup tags.
          if (position.fen != dc.kInitialFEN) ...{
            'SetUp': '1',
            'FEN': fen.trim(),
          },
          'Result': '*',
        },
        moves: dc.PgnNode<dc.PgnNodeData>(),
        comments: const [],
      ).makePgn(),
    );
  }

  factory AnalysisSession.start() => AnalysisSession.fromFen(dc.kInitialFEN);

  factory AnalysisSession.fromPgn(String source, {bool importing = false}) {
    final game = pg.readPgnGame(source, importing: importing).game;
    final pgn = game.makePgn().trim();
    return AnalysisSession.fromTree(NativeTree._fromParsedPgn(game), pgn: pgn);
  }
}
