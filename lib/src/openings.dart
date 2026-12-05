part of '../main.dart';

class OpeningNames {
  static final Map<String, ({String eco, String name})> _byEpd = {};

  static Future<void> load() async {
    if (_byEpd.isNotEmpty) return;
    final source = await rootBundle.loadString(
      'assets/openings/lichess_openings.tsv',
    );
    for (final line in const LineSplitter().convert(source).skip(1)) {
      final columns = line.split('\t');
      if (columns.length != 5) continue;
      _byEpd[columns[4]] = (eco: columns[0], name: columns[1]);
    }
  }

  static String? identifyPositions(Iterable<String> positions) {
    for (final fen in positions.toList(growable: false).reversed) {
      final ({String eco, String name})? opening;
      try {
        // Position.fen uses dartchess's legal EP mode; the copied Lichess
        // helper only removes counters from that already canonical notation.
        final position = dc.Chess.fromSetup(dc.Setup.parseFen(fen));
        opening = _byEpd[fenToEpd(position.fen)];
      } catch (_) {
        continue;
      }
      if (opening != null) return '${opening.eco} · ${opening.name}';
    }
    return null;
  }

  static String? identify(List<String> moves) {
    dc.Position game = dc.Chess.initial;
    final positions = <String>[game.fen];
    for (final uci in moves) {
      final move = dc.Move.parse(uci);
      if (move == null || !game.isLegal(move)) break;
      game = game.playUnchecked(move);
      positions.add(game.fen);
    }
    return identifyPositions(positions);
  }
}
