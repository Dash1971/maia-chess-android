import 'package:flutter/material.dart';
import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'stockfish_failure_test.dart' show FakeStockfish;

import 'dart:async';

import 'fixtures/widget_actions.dart';

import 'dart:io';

import 'package:flutter/services.dart';

import 'fixtures/immediate_maia_preferences.dart';

const _before =
    'rn1q1bkr/4p2p/b1ppP1p1/p2n3Q/1p1P1P2/3B4/PPPN2PP/R1B1K2R w KQ - 0 12';

const _after =
    'rn1q1bkr/4p2p/b1ppP1B1/p2n3Q/1p1P1P2/8/PPPN2PP/R1B1K2R b KQ - 0 12';

class _PipelineEngine extends FakeStockfish {
  _PipelineEngine(this.quality);
  final GameAnalysisQuality quality;
  final commands = <String>[];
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
    if (command.startsWith('go ')) {
      final primary = white ? 'd3g6' : 'h7g6';
      final second = white ? 'h5f3' : 'a5a4';
      final depth = quality.depth;
      const currentCp = 0;
      final secondCp = white ? -209 : -10;
      searchOutput = [
        'info depth ${depth - 1} multipv 1 score cp ${!white ? 900 : currentCp} pv $primary',
        'info depth ${depth - 1} multipv 2 score cp ${!white ? 890 : secondCp} pv $second',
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
  group('Core behavior', () {
    setUpAll(OpeningNames.load);
    setUp(() => SharedPreferences.setMockInitialValues({}));
    for (final quality in GameAnalysisQuality.values) {
      testWidgets(
        '${quality.name}: one classification pass publishes the Exchange award',
        (tester) async {
          final engine = _PipelineEngine(quality);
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
              engine.commands.where((c) => c == quality.stockfishCommand),
              hasLength(2),
            );
            expect(
              engine.commands.where(
                (c) =>
                    c ==
                    'go depth ${quality.depth + 2} movetime ${quality.moveTimeMs}',
              ),
              isEmpty,
            );
            expect(tester.takeException(), isNull);
          } finally {
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.runAsync(analyzer.close);
            await engine.output.close();
          }
        },
      );
    }
  });
  group('Position boundaries', () {
    testWidgets(
      'audit: full analysis stops scheduling work while backgrounded',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        await tester.pumpWidgetAndSettle(
          MaiaChessApp(preferences: await SharedPreferences.getInstance()),
        );
        final session = AnalysisSession.fromPgn('[Result "*"]\n\n1. e4 e5 *');
        final gate = Completer<StockfishReview>();
        final evaluated = <String>[];
        unawaited(
          Navigator.of(tester.element(find.byType(GamePage))).push(
            MaterialPageRoute<void>(
              builder: (_) => ReviewPage(
                source: NativeTree.fromPgn(session.pgn),
                playerIsWhite: true,

                onHome: () => true,
                evaluator: (fen) {
                  evaluated.add(fen);
                  if (evaluated.length == 2) return gate.future;
                  return Future.value(const StockfishReview(0, 'e2e4'));
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tapAndSettle(find.byKey(const ValueKey('graph-tab')));
        await tester.tap(find.byKey(const ValueKey('run-computer-analysis')));
        await tester.pump();
        expect(evaluated, hasLength(2));
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        gate.complete(const StockfishReview(0, 'e7e5'));
        await tester.pump();
        await tester.pump();
        final countWhilePaused = evaluated.length;
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(countWhilePaused, 2);
      },
    );
  });
  group('Lifecycle and recovery', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    setUpAll(() async {
      final directory = Platform.environment['MAIA_FONT_DIR'];
      if (directory == null) return;
      for (final (family, path) in [
        ('Roboto', '$directory/Roboto-Regular.ttf'),
        ('MaterialIcons', '$directory/MaterialIcons-Regular.otf'),
        ('LichessIcons', 'assets/fonts/LichessIcons.ttf'),
      ]) {
        final loader = FontLoader(family)
          ..addFont(File(path).readAsBytes().then(ByteData.sublistView));
        await loader.load();
      }
    });
    setUp(() {
      setImmediateMaiaPreferences({});
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, (_) async => null);
    });
    tearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, null),
    );
    testWidgets(
      'covered review resumes its analysis only when the app is visible',
      (tester) async {
        final session = AnalysisSession.fromPgn('1. e4 e5 *');
        final gate = Completer<StockfishReview>();
        var calls = 0;
        await tester.pumpWidgetAndSettle(
          MaterialApp(
            navigatorObservers: [maiaRouteObserver],
            home: ReviewPage(
              source: NativeTree.fromPgn(session.pgn),
              playerIsWhite: true,

              onHome: () => true,
              classifier: ({
                required scores,
                required positions,
                required uciMoves,
              }) async => [],
              evaluator: (_) {
                if (++calls == 2) return gate.future;
                return Future.value(StockfishReview(calls, 'e2e4'));
              },
            ),
          ),
        );
        await tester.tapAndSettle(find.byKey(const ValueKey('graph-tab')));
        await tester.tap(find.byKey(const ValueKey('run-computer-analysis')));
        await tester.pump();
        expect(calls, 2);
        final navigator = Navigator.of(tester.element(find.byType(ReviewPage)));
        unawaited(
          navigator.push(
            MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('Editor')),
            ),
          ),
        );
        await tester.pumpAndSettle();
        gate.complete(const StockfishReview(0, 'e7e5'));
        await tester.pumpAndSettle();
        expect(calls, 2);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        navigator.pop();
        await tester.pumpAndSettle();
        expect(calls, 2);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
        await tester.pumpAndSettle();
        final graph = tester.widget<AnalysisGraph>(find.byType(AnalysisGraph));
        expect(graph.scores.map((s) => s.evaluation), [1, 3, 4]);
      },
    );
  });
}
