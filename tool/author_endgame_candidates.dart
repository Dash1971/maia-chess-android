import 'package:maia_chess/src/standard_chess.dart';
import 'package:dartchess/dartchess.dart' as dc;

// Host-only candidate authoring; no model or Android build involved.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:maia_chess/src/endgame_positions.dart';

String encode(Map<int, String> board, String turn) {
  final rows = <String>[];
  for (var r = 0; r < 8; r++) {
    var row = '', empty = 0;
    for (var f = 0; f < 8; f++) {
      final p = board[r * 8 + f];
      if (p == null) {
        empty++;
      } else {
        if (empty != 0) row += '$empty';
        empty = 0;
        row += p;
      }
    }
    rows.add(row + (empty == 0 ? '' : '$empty'));
  }
  return '${rows.join('/')} $turn - - 0 1';
}

void main(List<String> args) {
  final rng = Random(285);
  if (args.contains('--pawn-collections')) {
    stdout.write(jsonEncode(authorPawnCollections(Random(286))));
    return;
  }
  final source = jsonDecode(
    File(
      args.isEmpty
          ? 'test/fixtures/endgame_authoring_examples.json'
          : args.first,
    ).readAsStringSync(),
  ) as Map;
  const ids = {
    'two-queens': 'twoQueens',
    'queen-rook-mate': 'queenRook',
    'rooks-mate': 'twoRooks',
    'bishop-knight-mate': 'bishopKnight',
    'two-pawns': 'twoPawns',
    'rook-pawn': 'rookPawn',
    'rook-three-pawns': 'rookThreePawns',
  };
  final output = <String, List<Map<String, String>>>{};
  for (final entry in source.entries) {
    final id = ids[entry.key] ?? entry.key;
    for (final variant in (entry.value as Map).entries) {
      final baseFen = variant.value['fen'] as String;
      final base = <int, String>{};
      var square = 0;
      for (final p in baseFen.split(' ').first.replaceAll('/', '').split('')) {
        final n = int.tryParse(p);
        if (n == null) {
          base[square++] = p;
        } else {
          square += n;
        }
      }
      final seen = <String>{}, rows = <Map<String, String>>[];
      var attempts = 0;
      final target = variant.key == 'bare' ? 150 : 1800;
      while (rows.length < target && attempts++ < 300000) {
        final board = Map<int, String>.of(base);
        var technique = 'mate';
        if (id == 'lucena') {
          // Non-rook pawn on seventh, king on promotion square; rook cuts
          // off the nearby defending king by one file. Defender rook on first.
          final f = 1 + rng.nextInt(5), direction = f <= 3 ? 1 : -1;
          final cut = f + direction,
              king = f + (2 + rng.nextInt(2)) * direction;
          if (king < 0 || king > 7) continue;
          board
            ..clear()
            ..[f] = 'K'
            ..[8 + f] = 'P'
            ..[rng.nextInt(3) * 8 + king] = 'k'
            ..[(2 + rng.nextInt(5)) * 8 + cut] = 'R'
            ..[56 + rng.nextInt(8)] = 'r';
          technique = 'bridge';
        } else if (id == 'philidor') {
          final rear = rows.length.isOdd;
          final f = 2 + rng.nextInt(4);
          board
            ..clear()
            ..[rng.nextInt(2) * 8 + f] = 'k'
            ..[(rear ? 16 : (rng.nextBool() ? 32 : 40)) + f] = 'P'
            ..[24 + (rear ? f - 1 : f)] = 'K'
            ..[(rear ? 56 : 16) + [0, 1, 6, 7][rng.nextInt(4)]] = 'r'
            ..[rng.nextInt(64)] = 'R';
          technique = rear ? 'rear-checks' : 'barrier';
        } else {
          // Perturb 1–2 non-pawn pieces. Connected pawn formations stay intact.
          final pieces = board.keys
              .where((s) => board[s]!.toLowerCase() != 'p')
              .toList();
          for (var n = 0; n < 1 + rng.nextInt(2); n++) {
            final from = pieces[rng.nextInt(pieces.length)],
                to = rng.nextInt(64);
            if (board.containsKey(from) && !board.containsKey(to)) {
              board[to] = board.remove(from)!;
            }
          }
        }
        if (variant.key == 'pawns') {
          board.removeWhere((_, piece) => piece.toLowerCase() == 'p');
          for (var n = 0; n < 1 + rng.nextInt(2); n++) {
            final squares = [
              for (var s = 8; s < 56; s++)
                if (!board.containsKey(s)) s,
            ];
            board[squares[rng.nextInt(squares.length)]] = rng.nextBool()
                ? 'P'
                : 'p';
          }
        }
        final fen = encode(board, baseFen.split(' ')[1]);
        final material =
            board.values
                .where((p) => variant.key != 'pawns' || p.toLowerCase() != 'p')
                .toList()
              ..sort();
        final expected =
            base.values
                .where((p) => variant.key != 'pawns' || p.toLowerCase() != 'p')
                .toList()
              ..sort();
        if (material.join() != expected.join()) continue;
        final bishops = board.entries
            .where((e) => e.value == 'B')
            .map((e) => (e.key ~/ 8 + e.key % 8) % 2)
            .toSet();
        if (id == 'bishops' && bishops.length != 2) continue;
        final canonical = [
          fen,
          transformEndgameFen(fen, mirror: true),
        ].reduce((a, b) => a.compareTo(b) < 0 ? a : b);
        if (!seen.add(canonical) || !validEndgameStart(fen)) continue;
        if (id != 'philidor') {
          final defender = dc.Chess.fromSetup(
            dc.Setup.parseFen(fen.replaceFirst(' w ', ' b ')),
          );
          if (standardLegalMoves(defender).any(
            (m) =>
                capturedRole(defender, m) != null &&
                capturedRole(defender, m) != dc.Role.pawn,
          )) {
            continue;
          }
        }
        rows.add({'fen': fen, 'technique': technique});
      }
      output['$id/${variant.key}'] = rows;
      stderr.writeln('$id/${variant.key}: ${rows.length} legal candidates');
    }
  }
  stdout.write(jsonEncode(output));
}

Map<String, List<Map<String, String>>> authorPawnCollections(Random rng) {
  final output = <String, List<Map<String, String>>>{};
  for (final defending in [false, true]) {
    final rows = <Map<String, String>>[], seen = <String>{};
    final themes = [
      'single-pawn',
      'pawn-race',
      defending ? 'pawn-defense' : 'passed-pawn',
    ];
    for (final theme in themes) {
      var accepted = 0;
      for (var attempts = 0; accepted < 600 && attempts < 100000; attempts++) {
        final board = <int, String>{};
        // FEN row zero is rank eight; use chess ranks below for clarity.
        void put(int file, int rank, String piece) =>
            board[(7 - rank) * 8 + file] = piece;
        final f = rng.nextInt(8), rank = 2 + rng.nextInt(4);
        put(f, rank, 'P');
        if (theme == 'pawn-race') {
          final other = rng.nextInt(8);
          if ((other - f).abs() < 2) continue;
          put(other, 2 + rng.nextInt(4), 'p');
        } else if (theme == 'passed-pawn' || theme == 'pawn-defense') {
          if (f == 7 || rank > 4) continue;
          put(f + 1, rank, 'P');
          put(f + rng.nextInt(2), rank + 1 + rng.nextInt(2), 'p');
          if (theme == 'pawn-defense') {
            board.removeWhere((_, p) => p == 'p');
            put(f, rank + 1, 'p');
            put(f + 1, rank + 1, 'p');
          }
        }
        // Both kings close enough to influence the pawn play, with legality
        // checked independently below. Outcomes come from tablebases, not this.
        final kingFile = (f - 2 + rng.nextInt(5)).clamp(0, 7),
            kingRank = (rank - 2 + rng.nextInt(5)).clamp(0, 7),
            defenderFile = rng.nextInt(8),
            defenderRank = (rank - 1 + rng.nextInt(5)).clamp(0, 7);
        if (board.containsKey((7 - kingRank) * 8 + kingFile) ||
            board.containsKey((7 - defenderRank) * 8 + defenderFile) ||
            (kingFile == defenderFile && kingRank == defenderRank)) {
          continue;
        }
        put(kingFile, kingRank, 'K');
        put(defenderFile, defenderRank, 'k');
        final fen = encode(board, defending ? 'b' : 'w');
        final canonical = [
          fen,
          transformEndgameFen(fen, mirror: true),
        ].reduce((a, b) => a.compareTo(b) < 0 ? a : b);
        if (!validEndgameStart(fen) ||
            !validPawnDrillTheme(fen, theme) ||
            !seen.add(canonical)) {
          continue;
        }
        rows.add({'fen': fen, 'technique': theme});
        accepted++;
      }
      if (accepted != 600) {
        throw StateError('Insufficient pawn candidates: $theme');
      }
    }
    output['${defending ? 'pawnDraw' : 'pawnWin'}/fixed'] = rows;
  }
  return output;
}
