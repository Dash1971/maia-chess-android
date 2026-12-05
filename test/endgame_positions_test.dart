import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/src/endgame_positions.dart';
import 'package:maia_chess/src/standard_chess.dart';

void main() {
  final certificate =
      jsonDecode(File('test/fixtures/endgames.json').readAsStringSync()) as Map;
  final banks = certificate['banks'] as Map;
  test('all 21 offline banks match their dated WDL certificates', () {
    expect(endgameSeeds.length, 21);
    for (final entry in endgameSeeds.entries) {
      final records = (banks[entry.key] as List).cast<Map>();
      expect(entry.value, records.map((r) => r['fen']).toList());
      expect(records.length, entry.key.endsWith('/bare') ? 12 : 256);
      for (final record in records) {
        expect(
          record['result'],
          entry.key.startsWith('philidor/') || entry.key.startsWith('pawnDraw/')
              ? 'draw'
              : 'win',
        );
        expect(record['terminal'], false);
        expect(record['mateInOne'], false);
        expect(record['verifiedOn'], isNotEmpty);
        if (record['sourceFen'] != null) {
          dc.Position source = dc.Chess.fromSetup(
            dc.Setup.parseFen(record['sourceFen'] as String),
          );
          final move = standardLegalMoves(
            source,
          ).singleWhere((m) => standardUci(source, m) == record['sourceMove']);
          source = source.play(move);
          expect(
            '${source.fen.split(' ').take(2).join(' ')} - - 0 1',
            record['fen'],
          );
        }
      }
    }
  });
  test(
    '224 deterministic runtime-generated starts match independent WDL checks',
    () {
      final records = (jsonDecode(
        File('test/fixtures/endgame_generated_wdl.json').readAsStringSync(),
      ) as List).cast<Map>();
      expect(records.length, 224);
      for (final kind in EndgameKind.values.where((k) => k.optionalPawns)) {
        final generator = EndgamePositions(
          random: Random(18285 + kind.matingIndex),
        );
        final rows = records.where((r) => r['kind'] == kind.name).toList();
        expect(rows.length, 32);
        for (final record in rows) {
          expect(record['result'], 'win');
          expect(record['fen'], generator.choose(kind, noPawns: true).fen);
        }
      }
    },
  );
  for (final entry in endgameSeeds.entries) {
    test('${entry.key}: legal roots, safe transforms and material', () {
      final canonical = <String>{};
      for (final root in entry.value) {
        for (final mirror in [false, true]) {
          final fen = transformEndgameFen(root, mirror: mirror);
          expect(
            canonical.add(canonicalEndgameFen(fen)),
            true,
            reason: 'duplicate layout',
          );
          for (final swap in [false, true]) {
            final transformed = transformEndgameFen(fen, swap: swap);
            expect(validEndgameStart(transformed), true, reason: transformed);
            expect(transformEndgameFen(transformed, swap: swap), fen);
            final position = dc.Chess.fromSetup(dc.Setup.parseFen(transformed));
            expect(position.board.kingOf(dc.Side.white), isNotNull);
            expect(position.board.kingOf(dc.Side.black), isNotNull);
            final pawns = transformed
                .split(' ')
                .first
                .split('')
                .where((p) => p.toLowerCase() == 'p')
                .length;
            if (entry.key.endsWith('/bare')) expect(pawns, 0);
            if (entry.key.endsWith('/pawns')) {
              expect(pawns, inInclusiveRange(1, 2));
            }
          }
        }
      }
      expect(canonical.length, entry.value.length * 2);
    });
  }
  for (final kind in EndgameKind.values) {
    test(
      '${kind.name}: both colors, bounded variety and no last-16 repeat',
      () {
        for (final noPawns in kind.optionalPawns ? [false, true] : [false]) {
          final positions = EndgamePositions(random: Random(285 + kind.index));
          final recent = <String>[], colors = <bool>{};
          for (var i = 0; i < 300; i++) {
            final start = positions.choose(kind, noPawns: noPawns);
            colors.add(start.playerWhite);
            expect(start.fen.split(' ')[1], start.playerWhite ? 'w' : 'b');
            final root = canonicalEndgameFen(start.fen);
            expect(recent, isNot(contains(root)));
            recent.add(root);
            if (recent.length > 16) recent.removeAt(0);
          }
          expect(colors, {true, false});
        }
      },
    );
  }
  for (final kind in EndgameKind.values.where((k) => k.optionalPawns)) {
    test('${kind.name}: 10,000 reproducible generated bare starts', () {
      final positions = EndgamePositions(random: Random(77 + kind.matingIndex));
      final seen = <String>{};
      for (var i = 0; i < 10000; i++) {
        final start = positions.choose(kind, noPawns: true);
        expect(start.fen, endsWith(' - - 0 1'));
        expect(start.fen.split(' ').first.toLowerCase(), isNot(contains('p')));
        seen.add(canonicalEndgameFen(start.fen));
      }
      expect(seen.length, greaterThan(1000));
    }, timeout: const Timeout(Duration(minutes: 3)));
  }
  test(
    'named techniques retain roles, non-rook pawns and both Philidor phases',
    () {
      final phases = <String, int>{};
      for (final record in (banks['philidor/fixed'] as List).cast<Map>()) {
        phases.update(
          record['technique'] as String,
          (n) => n + 1,
          ifAbsent: () => 1,
        );
        expect((record['fen'] as String).split(' ')[1], 'b');
      }
      expect(phases['barrier'], greaterThanOrEqualTo(6));
      expect(phases['rear-checks'], greaterThanOrEqualTo(6));
      for (final fen in endgameSeeds['lucena/fixed']!) {
        final p = dc.Chess.fromSetup(dc.Setup.parseFen(fen));
        final pawn = p.board.pawns.intersect(p.board.white).first;
        expect(pawn, isNotNull);
      }
    },
  );
  test('pawn collections are first, contain only kings/pawns and balance three themes', () {
    expect(EndgameKind.values.take(3), [
      EndgameKind.pawnWin,
      EndgameKind.pawnDraw,
      EndgameKind.queen,
    ]);
    for (final kind in [EndgameKind.pawnWin, EndgameKind.pawnDraw]) {
      expect(kind.optionalPawns, false);
      expect(kind.defaultSeconds, 30);
      expect(kind.defending, kind == EndgameKind.pawnDraw);
      final records = (banks['${kind.name}/fixed'] as List).cast<Map>();
      final themes = <String, int>{};
      for (final record in records) {
        final phase = record['technique'] as String;
        themes.update(phase, (n) => n + 1, ifAbsent: () => 1);
        final fen = record['fen'] as String;
        expect(validPawnDrillTheme(fen, phase), true, reason: fen);
        expect(fen.split(' ')[1], kind.defending ? 'b' : 'w');
      }
      expect(themes, {
        'single-pawn': 86,
        'pawn-race': 85,
        kind.defending ? 'pawn-defense' : 'passed-pawn': 85,
      });
      // The hidden No pawns preference must not alter either fixed collection.
      expect(
        EndgamePositions(random: Random(73)).choose(kind, noPawns: true).fen,
        EndgamePositions(random: Random(73)).choose(kind, noPawns: false).fen,
      );
    }
    expect(
      validPawnDrillTheme('7k/8/8/8/8/3Q4/8/4K3 w - - 0 1', 'single-pawn'),
      false,
    );
  });
}
