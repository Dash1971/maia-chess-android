import 'package:dartchess/dartchess.dart' as dc;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';

void verifyCorpus(String file) {
  final corpus =
      jsonDecode(File(file).readAsStringSync()) as Map<String, dynamic>;
  for (final (index, dynamic item) in (corpus['runs'] as List).indexed) {
    final game = item as Map<String, dynamic>;
    test(
      'reference $index ${game['name']} ${game['quality']}: every move, material and completed PV',
      () {
        final positions = (game['positions'] as List).cast<String>();
        final scores = <StockfishReview>[];
        final productionScores = <StockfishReview>[];
        final watch = Stopwatch()..start();
        for (var i = 0; i < positions.length; i++) {
          final board = dc.Chess.fromSetup(dc.Setup.parseFen(positions[i]));
          final expected = game['scores'][i] as Map<String, dynamic>;
          final parser = StockfishSearchSnapshots(
            legalMoves: standardLegalMoves(board)
                .map((move) => standardUci(board, move))
                .toSet(),
          );
          for (final text in expected['raw'] as List) {
            parser.add(text as String);
          }
          final completed = parser.completed;
          final lines =
              completed?.lines
                  .map((line) => line.forWhite(board.turn == dc.Side.black))
                  .toList() ??
              <StockfishLine>[];
          final result = StockfishReview(
            lines.isEmpty ? expected['cp'] as int : lines.first.evaluation,
            lines.isEmpty ? '(none)' : lines.first.moves.first,
            mate: lines.isEmpty ? expected['mate'] as int? : lines.first.mate,
            lines: lines,
          );
          expect(result.evaluation, expected['cp'], reason: 'ply $i');
          expect(result.mate, expected['mate'], reason: 'ply $i');
          expect(
            result.lines.map(
              (line) => [line.evaluation, line.mate, line.moves],
            ),
            (expected['lines'] as List).map(
              (dynamic line) => [line['cp'], line['mate'], line['moves']],
            ),
            reason: 'ply $i',
          );
          scores.add(result);
          productionScores.add(
            StockfishReview(
              result.evaluation,
              result.bestMove,
              mate: result.mate,
              lines: result.lines,
              evidence: completed == null
                  ? null
                  : StockfishSearchEvidence(
                      depth: completed.depth,
                      nodes: completed.nodes,
                      timeMs: completed.timeMs,
                      complete: true,
                      reset: false,
                      quality: GameAnalysisQuality.fromStoredName(
                        game['quality'] as String?,
                      ),
                    ),
            ),
          );
          if (!board.isGameOver) {
            expect(
              MoveClassifier.materialEvaluation(positions[i]),
              game['material'][i],
              reason: 'Rust material at ply $i: ${positions[i]}',
            );
          }
        }
        final traces = <Map<String, Object?>>[];
        final labels = MoveClassifier.classify(
          scores: scores,
          positions: positions,
          uciMoves: (game['moves'] as List).cast<String>(),
          trace: traces.add,
        );
        const symbols = {
          MoveClassification.brilliant: '!!',
          MoveClassification.good: '!',
          MoveClassification.interesting: '!?',
          MoveClassification.dubious: '?!',
          MoveClassification.mistake: '?',
          MoveClassification.blunder: '??',
        };
        final actual = List.filled(positions.length - 1, '');
        for (final label in labels) {
          actual[label.ply - 1] = symbols[label.classification]!;
        }
        expect(actual, game['annotations'], reason: jsonEncode(traces));
        // Production evidence uses exactly the same EC rules as the oracle.
        final production = MoveClassifier.classify(
          scores: productionScores,
          positions: positions,
          uciMoves: (game['moves'] as List).cast<String>(),
        );
        expect(
          production.map((m) => [m.ply, m.classification]),
          labels.map((m) => [m.ply, m.classification]),
        );
        if (game['name'] == 'byrne-fischer-1956' && game['quality'] == 'fast') {
          expect(
            actual[22],
            isNot('!!'),
            reason: '12.Qa3 must not be Brilliant',
          );
          expect(
            [
              for (var i = 1; i < actual.length; i += 2)
                if (actual[i] == '!!') i + 1,
            ],
            [22, 34, 38],
          );
          expect([
            for (var i = 0; i < actual.length; i += 2)
              if (actual[i] == '!!') i + 1,
          ], isEmpty);
        }
        // Informational host timing, no fragile shared-runner performance assertion.
        // ignore: avoid_print
        print(
          'CLASSIFICATION ${game['name']} ${positions.length} positions: ${watch.elapsedMilliseconds} ms',
        );
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );
  }
}

void main() {
  group('Core behavior', () {
    final override = Platform.environment['MAIA_CLASSIFICATION_CORPUS'];
    for (final file
        in override == null
            ? [
                'test/fixtures/classification/stockfish18-fast.json',
                'test/fixtures/classification/stockfish18-balanced-thorough.json',
                'test/fixtures/classification/stockfish-light-fast.json',
                'test/fixtures/classification/stockfish-light-balanced-thorough.json',
              ]
            : [override]) {
      group(file, () => verifyCorpus(file));
    }
  });
  group('Position boundaries', () {
    test('audit: classify the first Black move from its actual side', () {
      const fen = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR b KQkq - 0 17';
      final game = playSan(dc.Chess.fromSetup(dc.Setup.parseFen(fen)), 'e5');
      final result = MoveClassifier.classify(
        scores: const [
          StockfishReview(0, 'e7e5'),
          StockfishReview(500, 'e2e4'),
        ],
        positions: [fen, game.fen],
        uciMoves: ['e7e5'],
      );
      expect(result, hasLength(1));
      expect(result.single.classification, MoveClassification.blunder);
      expect(result.single.whiteMoved, isFalse);
    });
  });
}
