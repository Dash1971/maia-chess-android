import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:chess/chess.dart' as chess;
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';

const _openings = '''
[
  {
    "id": "italian-game",
    "name": "Italian Game",
    "description": "ignored",
    "pgn": "1. e4 e5 2. Nf3 Nc6 3. Bc4",
    "fen": "ignored",
    "variations": [
      {"id": "giuoco-piano", "name": "Giuoco Piano", "pgn": "1. e4 e5 2. Nf3 Nc6 3. Bc4 Bc5", "fen": "ignored"}
    ]
  }
]
''';

const _endgames = '''
{
  "Rook Endgames": {
    "RvR": {
      "no_pawns": ["4k3/8/8/8/8/8/r7/R3K3 w Q - 256"],
      "philidor": ["8/8/8/8/8/5pk1/5r2/2R3K1 w - - 3"],
      "unknown_trait": ["8/8/8/8/8/8/8/K6k w - - 0 1"]
    }
  },
  "King-Pawn Endgames": {
    "pawn_only_subtype__flank_majority": ["4k3/p7/8/8/8/8/PP6/4K3 w - - 8"]
  }
}
''';

void main() {
  group('catalog', () {
    test('parses openings, variations and endgame motifs', () {
      final catalog = DrillCatalog.parse(_openings, _endgames);
      expect(catalog.openings, hasLength(1));
      final opening = catalog.openings.single;
      expect(opening.lines.map((line) => line.id), [
        'italian-game',
        'giuoco-piano',
      ]);
      expect(opening.mainLine.variationName, isNull);
      expect(catalog.openingLine('giuoco-piano')?.variationName, 'Giuoco Piano');

      expect(catalog.endgames.map((category) => category.id), [
        'rook-endgames',
        'king-pawn-endgames',
      ]);
      final rook = catalog.endgameCategory('rook-endgames')!;
      expect(rook.motif('RvR')!.traits, [
        EndgameTrait.noPawns,
        EndgameTrait.philidor,
      ]);
      final pawns = catalog.endgameCategory('king-pawn-endgames')!;
      expect(pawns.motifs.single.traits, [EndgameTrait.multiPawnsEach]);
      expect(
        rook.positionsFor(null, [EndgameTrait.philidor]).single.trait,
        EndgameTrait.philidor,
      );
    });

    test('every bundled opening line replays to a playable position', () {
      final catalog = DrillCatalog.parse(
        File(drillOpeningsAsset).readAsStringSync(),
        File(drillEndgamesAsset).readAsStringSync(),
      );
      expect(catalog.openings, isNotEmpty);
      for (final opening in catalog.openings) {
        for (final line in opening.lines) {
          final session = AnalysisSession.fromPgn(line.pgn);
          expect(session.uciMoves, isNotEmpty, reason: line.id);
          expect(
            chess.Chess.fromFEN(session.positions.last).game_over,
            isFalse,
            reason: line.id,
          );
        }
      }
      expect(catalog.endgames, hasLength(5));
    });

    test('most bundled endgame positions are playable', () {
      final catalog = DrillCatalog.parse(
        File(drillOpeningsAsset).readAsStringSync(),
        File(drillEndgamesAsset).readAsStringSync(),
      );
      var total = 0;
      var playable = 0;
      for (final category in catalog.endgames) {
        for (final position in category.positionsFor(
          null,
          EndgameTrait.values,
        )) {
          total++;
          if (normalizeDrillEndgameFen(position.fen) != null) playable++;
        }
      }
      expect(total, greaterThan(10000));
      expect(total - playable, lessThan(20));
    });
  });

  group('labels', () {
    test('material and pawn motifs are language neutral or parsed', () {
      expect(drillMaterialLabel('BRvQ'), '♗♖ – ♛');
      expect(drillMaterialLabel('QvK'), '♕ – ♚');
      expect(drillMaterialLabel('pawn_only_subtype__flank_majority'), isNull);
      final pawns = drillPawnMotif('pawn_only_subtype__noflank_minority')!;
      expect(pawns.flank, isFalse);
      expect(pawns.balance, 'minority');
      expect(drillPawnMotif('BRvQ'), isNull);
      expect(drillSlug('King-Pawn Endgames'), 'king-pawn-endgames');
    });
  });

  group('endgame positions', () {
    test('reset clocks, castling and en passant', () {
      expect(
        normalizeDrillEndgameFen('4k3/8/8/8/8/8/r7/R3K3 w Q - 256'),
        '4k3/8/8/8/8/8/r7/R3K3 w - - 0 1',
      );
      expect(
        normalizeDrillEndgameFen('4k3/p7/8/8/8/8/PP6/4K3 b - - 8'),
        '4k3/p7/8/8/8/8/PP6/4K3 b - - 0 1',
      );
    });

    test('reject impossible or finished positions', () {
      expect(normalizeDrillEndgameFen('not a fen'), isNull);
      expect(
        normalizeDrillEndgameFen('k7/pppppppp/8/PpPPpPPP/PpppPppp/8/PPPPPPPP/K7 w'),
        isNull,
      );
      // Bare kings are a draw by insufficient material before any move.
      expect(normalizeDrillEndgameFen('8/8/8/8/8/8/8/K6k w - - 0 1'), isNull);
    });
  });

  group('selections', () {
    const opening = DrillSelection(
      kind: DrillKind.opening,
      elo: 1600,
      side: PlayerSide.black,
      targetMoves: 8,
      lineId: 'giuoco-piano',
      openingName: 'Italian Game',
      variationName: 'Giuoco Piano',
      pgn: '1. e4 e5 2. Nf3 Nc6 3. Bc4 Bc5',
    );
    const endgame = DrillSelection(
      kind: DrillKind.endgame,
      elo: 1100,
      targetMoves: null,
      endgameCategory: 'rook-endgames',
      endgameMotif: 'RvR',
      endgameTraits: [EndgameTrait.noPawns, EndgameTrait.philidor],
      positionCount: 2,
    );

    test('round trip through JSON', () {
      for (final selection in [opening, endgame]) {
        final decoded = DrillSelection.fromJson(
          jsonDecode(jsonEncode(selection.toJson())),
        );
        expect(decoded, selection);
        expect(decoded!.targetMoves, selection.targetMoves);
      }
    });

    test('reject malformed stored values', () {
      Map<String, Object?> edited(String key, Object? value) =>
          {...opening.toJson(), key: value};
      expect(DrillSelection.fromJson('nope'), isNull);
      expect(DrillSelection.fromJson(edited('version', 2)), isNull);
      expect(DrillSelection.fromJson(edited('elo', 3000)), isNull);
      expect(DrillSelection.fromJson(edited('targetMoves', 0)), isNull);
      expect(DrillSelection.fromJson(edited('pgn', '')), isNull);
      expect(DrillSelection.fromJson(edited('kind', 'puzzle')), isNull);
      expect(
        DrillSelection.fromJson({
          ...endgame.toJson(),
          'endgameTraits': ['unknown'],
        }),
        isNull,
      );
    });

    test('copyWith can clear the move target', () {
      final edited = opening.copyWith(elo: 1900, targetMoves: () => null);
      expect(edited.elo, 1900);
      expect(edited.targetMoves, isNull);
      expect(edited.lineId, opening.lineId);
    });

    test('defaults keep an explicit unlimited target', () {
      final defaults = DrillDefaults.fromJson(
        jsonDecode(
          jsonEncode(
            const DrillDefaults(side: PlayerSide.random, targetMoves: null)
                .toJson(),
          ),
        ),
      );
      expect(defaults.side, PlayerSide.random);
      expect(defaults.targetMoves, isNull);
      expect(DrillDefaults.fromJson(null).targetMoves, drillDefaultTargetMoves);
    });

    test('expand resolves sides and samples endgame positions', () {
      final catalog = DrillCatalog.parse(_openings, _endgames);
      final instances = expandDrillSelections(
        [
          opening,
          endgame,
          opening.copyWith(side: PlayerSide.random),
        ],
        catalog,
        random: Random(3),
      );
      expect(instances, hasLength(4));
      expect(instances.first.playerIsWhite, isFalse);
      expect(instances.first.start.uciMoves, hasLength(6));
      final endgames = instances.sublist(1, 3);
      for (final instance in endgames) {
        expect(instance.start.uciMoves, isEmpty);
        expect(instance.start.positions.single, endsWith(' - - 0 1'));
        expect(
          instance.playerIsWhite,
          instance.start.positions.single.split(' ')[1] == 'w',
        );
        expect(instance.endgameMotif, 'RvR');
      }
      expect(
        endgames.map((instance) => instance.endgameTrait).toSet(),
        {EndgameTrait.noPawns, EndgameTrait.philidor},
      );
    });
  });

  group('drill game', () {
    DrillInstance instance({
      String pgn = '1. e4 e5',
      bool playerIsWhite = true,
      int? target = 2,
    }) => DrillInstance(
      selection: DrillSelection(
        kind: DrillKind.custom,
        elo: 1500,
        targetMoves: target,
        pgn: pgn,
      ),
      start: AnalysisSession.fromPgn(pgn),
      playerIsWhite: playerIsWhite,
    );

    test('counts player moves and stops at the target', () {
      final game = DrillGame(instance());
      expect(game.startPly, 2);
      expect(game.playerToMove, isTrue);
      expect(game.play('e7e5'), isNull, reason: 'illegal for White');
      expect(game.play('g1f3'), isNotNull);
      expect(game.playerMoves, 1);
      expect(game.playerToMove, isFalse);
      expect(game.play('b8c6'), isNotNull);
      expect(game.playerMoves, 1);
      expect(game.play('f1b5'), isNotNull);
      expect(game.endReason, DrillEndReason.target);
      expect(game.play('a7a6'), isNull);
      expect(game.sanMoves, ['e4', 'e5', 'Nf3', 'Nc6', 'Bb5']);
      expect(game.positions, hasLength(6));

      expect(game.extend(2), isTrue);
      expect(game.finished, isFalse);
      expect(game.targetMoves, 4);
      expect(game.play('a7a6'), isNotNull);
    });

    test('detects checkmate and normalizes castling', () {
      final mate = DrillGame(
        instance(pgn: '1. f3 e5 2. g4', playerIsWhite: false, target: null),
      );
      expect(mate.play('d8h4'), isNotNull);
      expect(mate.endReason, DrillEndReason.checkmate);

      final castle = DrillGame(
        instance(pgn: '1. e4 e5 2. Nf3 Nc6 3. Bc4 Bc5', target: null),
      );
      expect(castle.play('e1h1'), isNotNull);
      expect(castle.uciMoves.last, 'e1g1');
      expect(castle.sanMoves.last, 'O-O');
    });

    test('manual end and PGN export', () {
      final game = DrillGame(instance(playerIsWhite: false));
      expect(game.playerToMove, isFalse);
      game.play('g1f3');
      game.endManually();
      expect(game.endReason, DrillEndReason.manual);
      final session = AnalysisSession.fromPgn(
        game.pgn(event: 'Test', elo: 1500),
      );
      expect(session.sanMoves, ['e4', 'e5', 'Nf3']);
      expect(session.pgn, contains('Maia 1500'));
    });
  });

  group('rating estimate', () {
    test('picks the highest mean log-probability', () {
      final estimate = estimateDrillRating({
        1100: [0.1, 0.2],
        1500: [0.4, 0.5],
        1900: [0.6, 0.0],
      })!;
      expect(estimate.rating, 1500);
      expect(estimate.sampleSize, 2);
      // The zero probability is floored at 0.001 rather than -infinity.
      expect(estimate.meanLogLikelihood[1900], closeTo((log(0.6) + log(0.001)) / 2, 1e-9));
    });

    test('ties prefer the lower rating and empty input has no estimate', () {
      expect(estimateDrillRating({1700: [0.5], 1200: [0.5]})!.rating, 1200);
      expect(estimateDrillRating({1500: []}), isNull);
      expect(estimateDrillRating({}), isNull);
    });

    test('covers every Maia rating step', () {
      expect(drillRatingEstimateRatings.first, maiaMinimumRating);
      expect(drillRatingEstimateRatings.last, maiaMaximumRating);
      expect(drillRatingEstimateRatings, hasLength(21));
    });
  });
}
