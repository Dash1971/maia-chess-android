import 'package:flutter/material.dart';
import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'stockfish_failure_test.dart' show FakeStockfish;

const _before =
    'rn1q1bkr/4p2p/b1ppP1p1/p2n3Q/1p1P1P2/3B4/PPPN2PP/R1B1K2R w KQ - 0 12';
const _after =
    'rn1q1bkr/4p2p/b1ppP1B1/p2n3Q/1p1P1P2/8/PPPN2PP/R1B1K2R b KQ - 0 12';

class _PipelineEngine extends FakeStockfish {
  _PipelineEngine(this.quality);
  final GameAnalysisQuality quality;
  final commands = <String>[];
  bool holdVerification = false;
  bool refuteVerification = true;
  bool verificationPending = false;
  bool white = true;
  @override
  set stdin(String command) {
    commands.add(command);

    if (command.startsWith('position fen ')) {
      final parts = command.substring('position fen '.length).split(' moves ');
      dc.Position position = dc.Chess.fromSetup(dc.Setup.parseFen(parts.first));
      if (parts.length > 1) {
        for (final uci in parts.last.split(' ')) {
          position = position.play(dc.NormalMove.fromUci(uci));
        }
      }
      white = position.turn == dc.Side.white;
    }
    if (command == 'stop' && verificationPending) {
      verificationPending = false;
      output.add('bestmove ${white ? 'd3g6' : 'h7g6'}');
      return;
    }
    if (command.startsWith('go ')) {
      final verifying = command == quality.annotationCommand;
      if (verifying && holdVerification) {
        verificationPending = true;
        return;
      }
      final primary = white ? 'd3g6' : 'h7g6';
      final second = white ? 'h5f3' : 'a5a4';
      final depth = verifying ? quality.depth + 2 : quality.depth;
      final currentCp = verifying && refuteVerification
          ? (white ? -900 : 900)
          : 0;
      final secondCp = verifying && refuteVerification
          ? (white ? -910 : 890)
          : (white ? -209 : -10);
      searchOutput = [
        'info depth ${depth - 1} multipv 1 score cp ${!white && !verifying ? 900 : currentCp} pv $primary',
        'info depth ${depth - 1} multipv 2 score cp ${!white && !verifying ? 890 : secondCp} pv $second',
        'info depth $depth multipv 1 score cp $currentCp pv $primary',
        'info depth $depth multipv 2 score cp $secondCp pv $second',
        'bestmove $primary',
      ];
    }
    super.stdin = command;
  }
}

Future<void> _wait(WidgetTester tester, bool Function() ready) async {
  for (var i = 0; i < 150; i++) {
    await tester.pump();
    if (ready()) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
  }
  fail('Production annotation pipeline did not reach expected state');
}

Future<void> _mount(
  WidgetTester tester,
  StockfishAnalyzer analyzer,
  GameAnalysisQuality quality,
) async {
  final source = NativeTree.fromPgn('[FEN "$_before"]\n\n12. Bxg6 *');
  expect(source.root.nodeAt(source.playedPath).position.fen, _after);
  await tester.pumpWidget(
    MaterialApp(
      navigatorObservers: [maiaRouteObserver],
      home: ReviewPage(
        source: source,
        playerIsWhite: true,

        onHome: () => true,
        stockfishAnalyzer: analyzer,
        maiaEvaluator: (_, _) async => null,
        gameAnalysisQuality: quality,
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Computer analysis'));
  await tester.pump();
  await tester.tap(find.byKey(const ValueKey('run-computer-analysis')));
}

void main() {
  setUpAll(OpeningNames.load);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  for (final quality in GameAnalysisQuality.values) {
    testWidgets(
      '${quality.name}: confirmed Exchange award reaches the real Review graph',
      (tester) async {
        final engine = _PipelineEngine(quality)..refuteVerification = false;
        final analyzer = StockfishAnalyzer.withFactory(engine.create);
        try {
          await _mount(tester, analyzer, quality);
          await _wait(
            tester,
            () =>
                find.byType(AnalysisGraph).evaluate().isNotEmpty &&
                tester
                    .widget<AnalysisGraph>(find.byType(AnalysisGraph))
                    .classifications
                    .any(
                      (m) => m.classification == MoveClassification.brilliant,
                    ),
          );
          final graph = tester.widget<AnalysisGraph>(
            find.byType(AnalysisGraph),
          );
          expect(graph.scores.map((s) => s.evaluation), [0, 0]);
          expect(
            graph.classifications.single.classification,
            MoveClassification.brilliant,
          );
          expect(
            engine.commands.where((c) => c == quality.annotationCommand),
            hasLength(2),
          );
          expect(tester.takeException(), isNull);
        } finally {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.runAsync(analyzer.close);
          await engine.output.close();
        }
      },
    );
    testWidgets(
      '${quality.name}: actual Review verifies Bxg6 and preserves graph scores',
      (tester) async {
        final engine = _PipelineEngine(quality);
        final analyzer = StockfishAnalyzer.withFactory(engine.create);
        try {
          await _mount(tester, analyzer, quality);

          await _wait(
            tester,
            () =>
                engine.commands
                        .where((c) => c == quality.annotationCommand)
                        .length ==
                    2 &&
                find
                    .byKey(const ValueKey('move-classification-summary'))
                    .evaluate()
                    .isNotEmpty,
          );
          final graph = tester.widget<AnalysisGraph>(
            find.byType(AnalysisGraph),
          );
          expect(graph.scores.map((score) => score.evaluation), [0, 0]);
          expect(
            graph.classifications.where(
              (m) => m.classification == MoveClassification.brilliant,
            ),
            isEmpty,
          );
          expect(
            engine.commands.where((c) => c == quality.stockfishCommand).length,
            greaterThanOrEqualTo(2),
          );
          expect(
            engine.commands.where((c) => c == quality.annotationCommand).length,
            2,
          );
          expect(graph.scores.first.annotationConfirmation, isNotNull);
          expect(
            graph.scores.first.annotationConfirmation!.before.evaluation,
            -900,
          );
          expect(find.textContaining('failed'), findsNothing);
          expect(tester.takeException(), isNull);
        } finally {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.runAsync(analyzer.close);
          await engine.output.close();
        }
      },
    );
    testWidgets(
      '${quality.name}: leaving Review during confirmation cancels without stale publication',
      (tester) async {
        final engine = _PipelineEngine(quality)..holdVerification = true;
        final analyzer = StockfishAnalyzer.withFactory(engine.create);
        try {
          await _mount(tester, analyzer, quality);
          await _wait(tester, () => engine.verificationPending);
          final graph = tester.widget<AnalysisGraph>(
            find.byType(AnalysisGraph),
          );
          expect(graph.scores.map((score) => score.evaluation), [0, 0]);
          expect(
            graph.classifications.where(
              (m) => m.classification == MoveClassification.brilliant,
            ),
            isEmpty,
          );
          // Route disposal executes the actual Review lifecycle cancellation.
          await tester.pumpWidget(
            const MaterialApp(home: Scaffold(body: Text('Away'))),
          );
          await _wait(tester, () => !engine.verificationPending);
          expect(find.byType(AnalysisGraph), findsNothing);
          expect(find.textContaining('failed'), findsNothing);
          expect(tester.takeException(), isNull);
          engine.holdVerification = false;
          StockfishReview? restarted;
          final restart = analyzer
              .evaluate(
                _before,
                gameAnalysisQuality: quality,
                analysisSession: Object(),
              )
              .then((score) => restarted = score);
          await _wait(tester, () => restarted != null);
          await restart;
          expect(restarted!.evaluation, 0);
          expect(engine.commands, contains('stop'));
        } finally {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.runAsync(analyzer.close);
          await engine.output.close();
        }
      },
    );
  }
}
