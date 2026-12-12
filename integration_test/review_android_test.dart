import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:sound_effect/sound_effect.dart';

import '../test/fixtures/saved_game.dart';
import '../test/support/legacy_tree_fixture.dart';

import 'dart:typed_data';
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:chessground/chessground.dart' as cg;
import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:maia_chess/l10n/app_localizations.dart';
import 'package:maia_chess/main.dart';

import '../test/fixtures/variation_navigation_game.dart';
import '../test/fixtures/electronic_board.dart';
import '../test/fixtures/launch_game.dart';
import '../test/fixtures/home_board_setup.dart';
import '../test/fixtures/nested_takeback_game.dart';
import 'fixtures/maia3_reference.dart';

const bookGame = '1. e4 e5 2. Nf3 Nc6 3. Nc3 Nf6 4. Bc4 Nxe4 5. Nxe4 d5 *';

Future<void> waitForBook(WidgetTester tester, bool Function() ready) async {
  final until = DateTime.now().add(const Duration(minutes: 2));
  while (!ready() && DateTime.now().isBefore(until)) {
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
  }
  expect(ready(), isTrue, reason: 'Book Android acceptance timed out');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(WakelockPlus.enable);
  tearDownAll(WakelockPlus.disable);

  group('Native Book review', () {
    IntegrationTestWidgetsFlutterBinding.ensureInitialized();
    setUpAll(OpeningNames.load);
    for (final quality in GameAnalysisQuality.values) {
      testWidgets(
        '${quality.name}: offline native Book review, count navigation and PGN export',
        (tester) async {
          try {
            final source = NativeTree.fromPgn(bookGame);
            await tester.pumpWidget(
              MaterialApp(
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: ReviewPage(
                  source: source,
                  playerIsWhite: true,
                  onHome: () => true,
                  gameAnalysisQuality: quality,
                  // Maia is independent of Book; Stockfish and the classifier remain real.
                  maiaEvaluator: (_, _) async => null,
                ),
              ),
            );
            await tester.pumpAndSettle();
            await tester.tap(find.byTooltip('Computer analysis'));
            await tester.pumpAndSettle();
            await tester.ensureVisible(find.text('Run computer analysis'));
            await tester.tap(find.text('Run computer analysis'));
            await tester.pump();
            await waitForBook(
              tester,
              () =>
                  find
                      .byType(MoveClassificationSummary)
                      .evaluate()
                      .isNotEmpty &&
                  find
                      .byKey(const ValueKey('cancel-computer-analysis'))
                      .evaluate()
                      .isEmpty,
            );
            expect(
              tester
                  .widget<MoveClassificationSummary>(
                    find.byType(MoveClassificationSummary),
                  )
                  .book
                  .lastPly,
              10,
            );
            expect(
              tester
                  .widget<AnalysisGraph>(find.byType(AnalysisGraph))
                  .classifications,
              isEmpty,
            );
            final summary = tester.widget<MoveClassificationSummary>(
              find.byType(MoveClassificationSummary),
            );
            expect(summary.book.pliesFor(true), [1, 3, 5, 7, 9]);
            expect(summary.book.pliesFor(false), [2, 4, 6, 8, 10]);
            await tester.tap(find.byTooltip('Share and export'));
            await tester.pumpAndSettle();
            await tester.tap(find.text('Copy PGN'));
            await tester.pumpAndSettle();
            final copy = (await Clipboard.getData(Clipboard.kTextPlain))!.text!;
            final imported = NativeTree.fromPgn(copy);
            expect(
              PgnAnalysisAnnotations.read(imported).classifications,
              isEmpty,
            );
            expect(copy, isNot(contains('Book')));
            expect(
              BookReview.fromPositions(
                imported.playedNodes.map((n) => n.position.fen).toList(),
              ).lastPly,
              10,
            );
            final row = find.byKey(const ValueKey('classification-row-book'));
            final whiteCount = find
                .descendant(of: row, matching: find.byType(InkWell))
                .first;
            await tester.ensureVisible(whiteCount);
            await tester.tap(whiteCount);
            await tester.pumpAndSettle();
            await tester.tap(find.byTooltip('Move list'));
            await tester.pumpAndSettle();
            expect(find.byType(BookReviewIcon), findsWidgets);
            expect(tester.takeException(), isNull);
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pumpAndSettle();
          } finally {
            await StockfishAnalyzer.instance.close();
          }
        },
        timeout: const Timeout(Duration(minutes: 4)),
      );
    }
  });

  testWidgets(
    'real sound bridge loads, plays, releases and reloads all clips',
    (tester) async {
      final sound = SoundEffect();
      for (var cycle = 0; cycle < 8; cycle++) {
        await sound.initialize(maxStreams: 2);
        await Future.wait(
          GameFeedbackSound.values.map(
            (id) =>
                sound.load(id.name, 'assets/sounds/standard/${id.name}.mp3'),
          ),
        ).timeout(const Duration(seconds: 5));
        // Exercise every clip over successive cycles without intentionally
        // overflowing the two-stream SoundPool while streams are starting.
        final id =
            GameFeedbackSound.values[cycle % GameFeedbackSound.values.length];
        await sound.play(id.name, volume: 0);
        await sound.release();
      }
    },
  );
  testWidgets('missing sound fails promptly and permits recovery', (
    tester,
  ) async {
    final sound = SoundEffect();
    await sound.initialize();
    await expectLater(
      sound
          .load('missing', 'assets/sounds/missing.mp3')
          .timeout(const Duration(seconds: 5)),
      throwsA(
        isA<PlatformException>().having(
          (error) => error.code,
          "code",
          "Failed to load sound",
        ),
      ),
    );
    await sound
        .load('move', 'assets/sounds/standard/move.mp3')
        .timeout(const Duration(seconds: 5));
    await sound.play('move', volume: 0);
    await sound.release();
  });

  final useDevModel = appFlavor == 'dev';
  testWidgets(
    useDevModel
        ? 'real Maia bridge returns a typed 5M policy vector'
        : 'real Maia bridge matches official Maia-3 79M references',
    (tester) async {
      // Fail closed for unknown flavors: release qualification must never
      // accidentally run only the cheaper Dev smoke check.
      expect(appFlavor, anyOf(isNull, '', 'stable'));
      final references = useDevModel
          ? maia3ReferenceCases.take(1)
          : maia3ReferenceCases;
      for (final reference in references) {
        final response = await MaiaInferenceQueue.predict({
          'tokens': MaiaEncoding.historicalTokens([reference.fen]),
          'selfElo': reference.selfElo,
          'opponentElo': reference.opponentElo,
        }, timeout: const Duration(minutes: 3));

        expect(response, isA<Float32List>(), reason: reference.name);
        expect(response, hasLength(4352), reason: reference.name);
        expect(
          response!.every((value) => value.isFinite),
          isTrue,
          reason: reference.name,
        );
        // Dev deliberately ships a different model. Validate its native bridge,
        // but reserve the 79M numerical reference comparison for Preview.
        if (useDevModel) continue;
        final game = dc.Chess.fromSetup(dc.Setup.parseFen(reference.fen));
        final blackToMove = game.turn == dc.Side.black;
        for (final expected in reference.legalMoveLogits.entries) {
          final index = MaiaEncoding.moveIndex(expected.key, blackToMove);
          expect(
            response[index],
            closeTo(expected.value, 0.002),
            reason: '${reference.name} ${expected.key}',
          );
        }
        final actualTopMove = reference.legalMoveLogits.keys.reduce((
          best,
          move,
        ) {
          final bestLogit = response[MaiaEncoding.moveIndex(best, blackToMove)];
          final moveLogit = response[MaiaEncoding.moveIndex(move, blackToMove)];
          return moveLogit > bestLogit ? move : best;
        });
        expect(actualTopMove, reference.topMove, reason: reference.name);
      }
    },
  );

  Future<void> waitForRealEvaluation(WidgetTester tester) async {
    for (var i = 0; i < 240; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      final panel = find.byKey(const ValueKey('analysis-engine-lines'));
      final analyzing = find.descendant(
        of: panel,
        matching: find.text('Analyzing…'),
      );
      if (panel.evaluate().isNotEmpty && analyzing.evaluate().isEmpty) {
        expect(find.textContaining('Stockfish failed:'), findsNothing);
        return;
      }
    }
    fail('real Stockfish evaluation did not finish within 24 seconds');
  }

  testWidgets('move 16 returns to the main line with real engines on Android', (
    tester,
  ) async {
    final session = AnalysisSession.fromPgn(variationNavigationPgn);
    final root = TreeFixture.parseTree(session.pgn).single;
    final branch = root.children.singleWhere((v) => v.basePly == 30);
    dc.Position position = dc.Chess.fromSetup(
      dc.Setup.parseFen(branch.baseFen),
    );
    for (final san in branch.sanMoves) {
      expect(position.isLegal(position.parseSan(san)!), isTrue);
      position = position.play(position.parseSan(san)!);
    }
    await tester.pumpWidget(
      MaterialApp(
        home: AnalysisBoardPage(
          initialSession: session,
          initialCurrentFen: position.fen,
          maiaElo: 1600,
        ),
      ),
    );
    await tester.pump();
    await waitForRealEvaluation(tester);
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byKey(const ValueKey('previous-move-button')));
      await tester.pump();
    }
    await waitForRealEvaluation(tester);
    final selected = find.byKey(const ValueKey('mainline-move-29'));
    expect(tester.widget<Material>(selected).color, isNot(Colors.transparent));
    final board = tester.widget<cg.Chessboard>(find.byType(cg.Chessboard));
    expect(
      board.controller.fen,
      dc.Chess.fromSetup(dc.Setup.parseFen(session.positions[30])).fen,
    );
    expect(board.controller.lastMove?.uci, session.uciMoves[29]);
    await tester.tap(find.byKey(const ValueKey('next-move-button')));
    await tester.pump();
    await waitForRealEvaluation(tester);
    expect(
      tester
          .widget<Material>(find.byKey(const ValueKey('mainline-move-30')))
          .color,
      isNot(Colors.transparent),
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('pasted PGN crosses the isolate boundary on Android', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AnalysisBoardPage(
          initialSession: AnalysisSession.start(),
          maiaElo: 1600,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('analysis-actions-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Import PGN'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), variationNavigationPgn);
    await tester.tap(find.widgetWithText(FilledButton, 'Load'));
    final currentReview = find.byElementPredicate(
      (element) =>
          element.widget is ReviewPage &&
          ModalRoute.of(element)?.isCurrent == true,
    );
    for (var attempt = 0; attempt < 100; attempt++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (currentReview.evaluate().length != 1) continue;
      final review = tester.widget<ReviewPage>(currentReview);
      if (review.source.mainline.sanMoves.lastOrNull == 'Ra4#') break;
    }
    expect(
      tester.widget<ReviewPage>(currentReview).source.mainline.sanMoves.last,
      'Ra4#',
    );
    expect(find.text('Qc3'), findsOneWidget);
    await waitForRealEvaluation(tester);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('real Stockfish survives navigation and graph taps on Android', (
    tester,
  ) async {
    const positions = [
      'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
      'rnbqkbnr/pppppppp/8/8/8/5P2/PPPPP1PP/RNBQKBNR b KQkq - 0 1',
      'rnbqkbnr/pppp1ppp/8/4p3/8/5P2/PPPPP1PP/RNBQKBNR w KQkq - 0 2',
      'rnbqkbnr/pppp1ppp/8/4p3/6P1/5P2/PPPPP2P/RNBQKBNR b KQkq g3 0 2',
      'rnb1kbnr/pppp1ppp/8/4p3/6Pq/5P2/PPPPP2P/RNBQKBNR w KQkq - 1 3',
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: ReviewPage(
          source: NativeTree.fromPgn('1. f3 e5 2. g4 Qh4#'),
          playerIsWhite: true,

          onHome: () => true,
          maiaEvaluator: (_, _) async => null,
        ),
      ),
    );

    await waitForRealEvaluation(tester);
    for (var ply = 1; ply < positions.length; ply++) {
      await tester.tap(find.byKey(const ValueKey('next-move-button')));
      await tester.pump();
      await waitForRealEvaluation(tester);
      expect(tester.takeException(), isNull, reason: 'real engine ply $ply');
    }

    // Recreate the page so graph analysis cannot reuse the evaluations above.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(
      MaterialApp(
        home: ReviewPage(
          source: NativeTree.fromPgn('1. f3 e5 2. g4 Qh4#'),
          playerIsWhite: true,

          onHome: () => true,
          maiaEvaluator: (_, _) async => null,
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('graph-tab')));
    await tester.pump();
    final runAnalysis = find.byKey(const ValueKey('run-computer-analysis'));
    // The graph panel scrolls independently of the fixed bottom toolbar.
    // A laid-out button may still be clipped on a phone-sized viewport.
    await Scrollable.ensureVisible(tester.element(runAnalysis), alignment: 0.5);
    await tester.pump();
    expect(runAnalysis.hitTestable(), findsOneWidget);
    await tester.tap(runAnalysis);
    for (var i = 0; i < 600; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (find.byType(AnalysisGraph).evaluate().isNotEmpty) break;
    }
    expect(find.textContaining('Stockfish failed:'), findsNothing);
    expect(find.byType(AnalysisGraph), findsOneWidget);
    for (final alignment in const [-0.9, 0.0, 0.9]) {
      // The plot can extend below the clipped panel on compact screens.
      // Scroll it into view so the tap cannot hit the toolbar underneath it.
      final plot = find.descendant(
        of: find.byType(AnalysisGraph),
        matching: find.byType(GestureDetector),
      );
      await Scrollable.ensureVisible(tester.element(plot), alignment: 0.5);
      await tester.pump();
      final rect = tester.getRect(plot);
      await tester.tapAt(
        Offset(rect.center.dx + alignment * rect.width / 2, rect.center.dy),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(
        tester.widget<AnalysisGraph>(find.byType(AnalysisGraph)).selectedPly,
        ((alignment + 1) / 2 * (positions.length - 1)).round(),
      );
    }
  });

  testWidgets('reported game review survives every Next move on Android', (
    tester,
  ) async {
    const pgn = '''
[Result "1/2-1/2"]

1. b4 e5 2. Bb2 Nc6 3. b5 Nd4 4. e3 Nxb5 5. Bxb5 c6 6. Be2 d6
7. Nf3 Nf6 8. c4 Be7 9. Nc3 O-O 10. O-O h6 11. a4 Nh7 12. d4 exd4
13. exd4 f5 14. d5 c5 15. Re1 f4 16. Bd3 Ng5 17. Nxg5 Bxg5 18. Ne4 f3
19. Nxg5 Qxg5 20. g3 Qh5 21. h4 Qg4 22. Be4 Bf5 23. Bxf3 Qh3
24. Qe2 Rae8 25. Qf1 Rxe1 26. Rxe1 Qxf1+ 27. Kxf1 Bd3+ 28. Be2 Bc2
29. a5 b6 30. axb6 axb6 31. Rc1 Be4 32. Ke1 Re8 33. Kd2 Bf5
34. Re1 Rf8 35. Bd3 Bg4 36. Re7 Rxf2+ 37. Kc3 Rf3 38. Rb7 Bf5
39. Rxb6 Rxd3+ 40. Kc2 Rxg3+ 41. Kc1 Rg1+ 42. Kd2 Rg2+
43. Kc1 Rg1+ 44. Kd2 Rg2+ 45. Kc1 Rg1+ 1/2-1/2
''';
    final parsed = dc.PgnGame.parsePgn(pgn);
    dc.Position replay = dc.PgnGame.startingPosition(parsed.headers);
    final positions = <String>[replay.fen];
    final uciMoves = <String>[];
    final sanMoves = <String>[];
    for (final node in parsed.moves.mainline()) {
      final move = replay.parseSan(node.san);
      expect(move, isNotNull, reason: node.san);
      uciMoves.add(standardUci(replay, move!));
      sanMoves.add(node.san);
      replay = replay.play(move);
      positions.add(replay.fen);
    }

    await tester.pumpWidget(
      MaterialApp(
        home: ReviewPage(
          source: NativeTree.fromPgn(pgn),
          playerIsWhite: true,

          onHome: () => true,
          evaluator: (_) async => const StockfishReview(0, 'e2e4'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (var ply = 1; ply < positions.length; ply++) {
      await tester.tap(find.byKey(const ValueKey('next-move-button')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'failed at ply $ply');
    }

    await tester.tap(find.byKey(const ValueKey('graph-tab')));
    await tester.pump();
    final runAnalysis = find.byKey(const ValueKey('run-computer-analysis'));
    // The graph panel scrolls independently of the fixed bottom toolbar.
    // A laid-out button may still be clipped on a phone-sized viewport.
    await Scrollable.ensureVisible(tester.element(runAnalysis), alignment: 0.5);
    await tester.pump();
    expect(runAnalysis.hitTestable(), findsOneWidget);
    await tester.tap(runAnalysis);
    await tester.pumpAndSettle();
    expect(find.byType(AnalysisGraph), findsOneWidget);
    await tester.tapAt(tester.getCenter(find.byType(AnalysisGraph)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('checkmate evaluation rebuild survives on Android', (
    tester,
  ) async {
    const checkmate =
        'rnb1kbnr/pppp1ppp/8/4p3/6Pq/5P2/PPPPP2P/RNBQKBNR w KQkq - 1 3';

    await tester.pumpWidget(
      MaterialApp(
        home: ReviewPage(
          source: NativeTree.fromPgn('1. f3 e5 2. g4 Qh4#'),
          playerIsWhite: true,

          onHome: () => true,
          evaluator: (fen) async => fen == checkmate
              ? const StockfishReview(0, '(none)', mate: -1)
              : const StockfishReview(0, 'e2e4'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (var ply = 0; ply < 4; ply++) {
      await tester.tap(find.byKey(const ValueKey('next-move-button')));
      await tester.pumpAndSettle();
    }
    expect(find.text('#-1'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
  Future<void> waitFor(WidgetTester tester, bool Function() condition) async {
    for (var i = 0; i < 300; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (condition()) return;
    }
    fail('Android screen or engine did not finish within 30 seconds');
  }

  String? fixtureEvent(RecentSession game) =>
      savedGameTree(game.data).headers['Event'];

  Future<RecentSession> recentFixture(String event) async =>
      (await ActiveSessionStore.recent()).singleWhere(
        (game) => fixtureEvent(game) == event,
      );

  Future<void> openRecent(WidgetTester tester, String id) async {
    final recent = find.byKey(const ValueKey('home-recent-games'));
    await waitFor(
      tester,
      () =>
          recent.evaluate().isNotEmpty &&
          tester.widget<ButtonStyleButton>(recent).onPressed != null,
    );
    await tester.ensureVisible(recent);
    await tester.tap(recent);
    final tile = find.byKey(ValueKey('recent-game-$id'));
    await waitFor(tester, () => tile.evaluate().isNotEmpty);
    await tester.ensureVisible(tile);
    await tester.tap(tile);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'completed Chessnut game in Android Recent games keeps board mode off',
    (tester) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await ActiveSessionStore.clear();
      final store = await ActiveSessionStore.repository;
      await store.deleteMany((await store.recent()).map((game) => game.id));
      await ActiveSessionStore.save({
        'type': 'game',
        'recentState': 'completed',
        'pgn': '[Event "Chessnut completed regression"]\n[Result "0-1"]\n1. f3 e5 2. g4 Qh4# 0-1',
        'electronicBoard': 'chessnut-go',
        'pendingPhysicalMaiaMove': 'd8h4',
      });
      await ActiveSessionStore.clear();
      final board = SimulatedElectronicBoard();
      await tester.pumpWidget(
        MaterialApp(home: GamePage(electronicBoardTransport: board)),
      );
      await waitFor(
        tester,
        () => find.text('Recent games').evaluate().isNotEmpty,
      );
      await openRecent(
        tester,
        (await recentFixture('Chessnut completed regression')).id,
      );
      await waitFor(
        tester,
        () => find.text('Black is victorious').evaluate().isNotEmpty,
      );
      expect(
        find.byKey(const ValueKey('chessnut-status-banner')),
        findsNothing,
      );
      expect(board.connects, 0);
      await tester.tapAt(const Offset(10, 100));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('game-home-button')));
      await waitFor(
        tester,
        () => find.text('Recent games').evaluate().isNotEmpty,
      );
      await openHomeBoardSetup(tester);
      expect(find.byKey(const ValueKey('chessnut-setup-status')), findsNothing);
      expect(
        find.byKey(const ValueKey('home-board-play-in-app')),
        findsNothing,
      );
      expect(
        find.widgetWithText(OutlinedButton, 'Connect board'),
        findsOneWidget,
      );
      expect(board.connects, 0);
      await closeHomeBoardSetup(tester);
      // Selecting another completed record must not inherit the old result-dialog flag.
      await openRecent(
        tester,
        (await recentFixture('Chessnut completed regression')).id,
      );
      await waitFor(
        tester,
        () => find.text('Black is victorious').evaluate().isNotEmpty,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await board.close();
    },
  );

  testWidgets(
    'Android Recent game switches to phone with real Maia and retains its archive identity',
    (tester) async {
      await ActiveSessionStore.clear();
      await ActiveSessionStore.save({
        'type': 'game',
        'recentState': 'incomplete',
        'pgn': '[Event "Chessnut phone regression"]\n1. e4 e5 *',
        'electronicBoard': 'chessnut-go',
        'clockPaused': true,
        'playerIsWhite': true,
        'timePreset': 'unlimited',
      });
      await ActiveSessionStore.clear();
      final before = await recentFixture('Chessnut phone regression');
      final board = SimulatedElectronicBoard();
      await tester.pumpWidget(
        MaterialApp(home: GamePage(electronicBoardTransport: board)),
      );
      await waitFor(
        tester,
        () => find.text('Recent games').evaluate().isNotEmpty,
      );
      await openRecent(tester, before.id);
      await waitFor(
        tester,
        () => find.text('Play in app').evaluate().isNotEmpty,
      );
      await tester.tap(find.text('Play in app'));
      await tester.pumpAndSettle();
      await waitFor(
        tester,
        () => tester
            .widget<cg.Chessboard>(find.byType(cg.Chessboard))
            .controller
            .interactive,
      );
      final screenBoard = tester.widget<cg.Chessboard>(
        find.byType(cg.Chessboard),
      );
      expect(screenBoard.controller.interactive, isTrue);
      screenBoard.onMove!(dc.NormalMove.fromUci('g1f3'));
      await waitFor(
        tester,
        () =>
            tester
                .widget<cg.Chessboard>(find.byType(cg.Chessboard))
                .controller
                .game
                .sideToMove ==
            dc.Side.white,
      );
      for (var i = 0; i < 100; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        final checkpoint = await loadActiveSession();
        if (checkpoint != null && savedGameMoves(checkpoint).length == 4) {
          break;
        }
      }
      final saved = (await loadActiveSession())!;
      expect(savedGameMoves(saved), hasLength(4));
      expect(savedGameMoves(saved).take(3), ['e2e4', 'e7e5', 'g1f3']);
      expect(saved['electronicBoard'], isNull);
      await tester.tap(find.byKey(const ValueKey('game-home-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
      await waitFor(
        tester,
        () => find.text('Recent games').evaluate().isNotEmpty,
      );
      final after = (await ActiveSessionStore.recent()).singleWhere(
        (game) => game.id == before.id,
      );
      expect(after.id, before.id);
      expect(after.data['electronicBoard'], isNull);
      await openRecent(tester, before.id);
      await waitFor(
        tester,
        () =>
            find.byType(cg.Chessboard).evaluate().isNotEmpty &&
            tester
                .widget<cg.Chessboard>(find.byType(cg.Chessboard))
                .controller
                .interactive,
      );
      expect(
        find.byKey(const ValueKey('chessnut-status-banner')),
        findsNothing,
      );
      expect(
        tester
            .widget<cg.Chessboard>(find.byType(cg.Chessboard))
            .controller
            .interactive,
        isTrue,
      );
      expect(board.connects, 0);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await board.close();
    },
  );
  testWidgets('Android opens and exports legacy pawn-position variations', (
    tester,
  ) async {
    await ActiveSessionStore.clear();
    final session = AnalysisSession.fromPgn(
      '[Event "Android legacy variations"]\n1. e4 e5 1-0',
    );
    await ActiveSessionStore.save({
      ...gameRecord(pgn: session.pgn, result: '1-0'),
      'variations': [
        LegacyVariation(
          basePly: 1,
          baseFen: dc.Chess.fromSetup(dc.Setup.parseFen(session.positions[1]))
              .fen,
          sanMoves: const ['c5', 'Nf3'],
          annotations: const [
            {
              'comments': ['Android legacy note'],
            },
          ],
        ).toJson(),
      ],
    });
    await tester.pumpWidget(const MaterialApp(home: GamePage()));
    await openRecent(
      tester,
      (await recentFixture('Android legacy variations')).id,
    );
    await waitFor(tester, () => find.byType(AlertDialog).evaluate().isNotEmpty);
    Navigator.of(tester.element(find.byType(AlertDialog))).pop();
    await tester.pumpAndSettle();
    final saved = (await loadActiveSession())!;
    expect(savedGamePgn(saved), contains('Android legacy note'));
    final root = TreeFixture.parseTree(savedGamePgn(saved)).single;
    expect(root.sanMoves, ['e4', 'e5']);
    expect(root.children.single.sanMoves, ['c5', 'Nf3']);
    await tester.tap(find.byKey(const ValueKey('game-share-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copy PGN'));
    await tester.pumpAndSettle();
    final clipboard = await Clipboard.getData(Clipboard.kTextPlain);
    expect(clipboard!.text, savedGamePgn(saved));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets(
    'Android nested takebacks stay unique through analysis, clipboard and reopen',
    (tester) async {
      await ActiveSessionStore.clear();
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool('humanTiming', false);
      final maia = ControlledMaia();
      await ActiveSessionStore.save(
        gameRecord(
          pgn: '[Event "Nested takeback regression"]\n$nestedTakebackGame',
          playerWhite: false,
          preset: 'unlimited',
        ),
      );
      Future<void> open() async {
        await tester.pumpWidget(
          MaterialApp(home: GamePage(maiaEvaluator: maia.call)),
        );
        await openRecent(
          tester,
          (await recentFixture('Nested takeback regression')).id,
        );
        await waitFor(
          tester,
          () => find.byType(cg.Chessboard).evaluate().isNotEmpty,
        );
      }

      Future<void> action(String label) async {
        await tester.tap(find.byKey(const ValueKey('game-actions-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }

      void checkLine(String pgn) {
        var parent = dc.PgnGame.parsePgn(pgn).moves;
        for (var ply = 0; ply < 23; ply++) {
          parent = parent.children.first;
        }
        // Native children share the replayed Qxe7 prefix. The actual
        // divergence is the new Kg2 versus the retained Qe2 continuation.
        expect(parent.children, hasLength(1));
        expect(parent.children.single.data.san, 'Qxe7');
        parent = parent.children.single;
        expect(parent.children, hasLength(2));
        expect(parent.children.first.data.san, 'Kg2');
        final branch = parent.children[1];
        expect(
          [branch.data.san, ...branch.mainline().map((n) => n.san)],
          ['Qe2', 'Qd7', 'Qe3'],
        );
        expect(RegExp('Queen note').allMatches(pgn), hasLength(1));
        expect(RegExp('Reply note').allMatches(pgn), hasLength(1));
      }

      await open();
      await action('Takeback');
      await action('Takeback');
      expect(savedGameMoves((await loadActiveSession())!), hasLength(23));
      boardOf(tester).onMove!(dc.NormalMove.fromUci('d8e7'));
      await waitFor(tester, () => maia.requests.isNotEmpty);
      maia.reply('g1g2');
      await tester.pumpAndSettle();
      final before = (await loadActiveSession())!;
      checkLine(savedGamePgn(before));
      for (var visit = 0; visit < 3; visit++) {
        await action('Analysis Board');
        await waitForRealEvaluation(tester);
        Navigator.of(tester.element(find.byType(ReviewPage))).pop();
        await tester.pumpAndSettle();
        final saved = (await loadActiveSession())!;
        checkLine(savedGamePgn(saved));
        expect(savedGamePgn(saved), savedGamePgn(before));
        expect(savedGameMoves(saved), savedGameMoves(before));
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await open();
      }
      await tester.tap(find.byKey(const ValueKey('game-share-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy PGN'));
      await tester.pumpAndSettle();
      final clipboard = await Clipboard.getData(Clipboard.kTextPlain);
      expect(clipboard?.text, savedGamePgn(before));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Android new-game flow preserves all completed result types in Recent Games',
    (tester) async {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool('multiplePremoves', false);
      await preferences.setBool('premovePenalty', false);
      for (final (name, movetext, result) in [
        ('checkmate', '1. f3 e5 2. g4 Qh4# 0-1', '0-1'),
        (
          'stalemate',
          '[FEN "7k/5Q2/6K1/8/8/8/8/8 b - - 0 1"]\n[SetUp "1"]\n1/2-1/2',
          '1/2-1/2',
        ),
        ('resignation', '1. e4 {Keep this note} (1. d4 d5) e5 0-1', '0-1'),
        ('agreed draw', '1. e4 e5 1/2-1/2', '1/2-1/2'),
        ('timeout', '1. e4 e5 1-0', '1-0'),
      ]) {
        await ActiveSessionStore.clear();
        final pgn = '[Event "Launch $name"]\n[Result "$result"]\n$movetext';
        final session = AnalysisSession.fromPgn(pgn);
        final history = List.generate(
          session.positions.length,
          (ply) => [60000 - ply * 137, 60000 - ply * 213],
        );
        await ActiveSessionStore.save(
          gameRecord(
            pgn: pgn,
            result: result,
            preset: 'bullet',
            history: history,
            white: 55000,
            black: name == 'timeout' ? 0 : 56000,
          ),
        );
        await tester.pumpWidget(
          MaterialApp(home: GamePage(clockFactory: () => TestClock(0))),
        );
        await openRecent(tester, (await recentFixture('Launch $name')).id);
        await waitFor(
          tester,
          () => find.byType(AlertDialog).evaluate().isNotEmpty,
        );
        Navigator.of(tester.element(find.byType(AlertDialog))).pop();
        await tester.pumpAndSettle();
        // Persist once through the real app before comparing the archived record.
        await tester.tap(find.byKey(const ValueKey('game-home-button')));
        await waitFor(
          tester,
          () => find.text('Recent games').evaluate().isNotEmpty,
        );
        final before = await recentFixture('Launch $name');
        await openRecent(tester, before.id);
        await waitFor(
          tester,
          () => find.byType(AlertDialog).evaluate().isNotEmpty,
        );
        Navigator.of(tester.element(find.byType(AlertDialog))).pop();
        await tester.pumpAndSettle();
        await tester.longPress(
          find.byKey(const ValueKey('game-previous-move-button')),
        );
        await tester.pumpAndSettle();
        if (session.uciMoves.isNotEmpty) {
          expect(
            tester
                .widget<Text>(
                  find.descendant(
                    of: find.byKey(const ValueKey('white-clock')),
                    matching: find.byType(Text),
                  ),
                )
                .textSpan!
                .toPlainText(),
            '1:00',
          );
          expect(
            tester
                .widget<Text>(
                  find.descendant(
                    of: find.byKey(const ValueKey('black-clock')),
                    matching: find.byType(Text),
                  ),
                )
                .textSpan!
                .toPlainText(),
            '1:00',
          );
        }
        await tester.longPress(
          find.byKey(const ValueKey('game-next-move-button')),
        );
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<Text>(
                find.descendant(
                  of: find.byKey(const ValueKey('black-clock')),
                  matching: find.byType(Text),
                ),
              )
              .textSpan!
              .toPlainText(),
          name == 'timeout' ? '0:00.00' : '0:56',
        );
        await tester.tap(find.byKey(const ValueKey('game-share-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Copy PGN'));
        await tester.pumpAndSettle();
        final clipboard = await Clipboard.getData(Clipboard.kTextPlain);
        expect(clipboard!.text, savedGamePgn(before.data));
        await tester.tap(find.byTooltip('New game'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('New game'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'New game'));
        await waitFor(
          tester,
          () => find.byTooltip('Reset').evaluate().isNotEmpty,
        );
        final after = (await ActiveSessionStore.recent()).singleWhere(
          (record) => record.id == before.id,
        );
        for (final field in [
          'pgn',
          'forcedResult',
          'whiteMillis',
          'blackMillis',
          'clockHistory',
          'variations',
        ]) {
          expect(after.data[field], before.data[field], reason: '$name $field');
        }
        expect(savedGameMoves((await loadActiveSession())!), isEmpty);
        await disposeGame(tester);
      }
    },
  );

  testWidgets(
    'Android unfinished reset discards only the selected incomplete game',
    (tester) async {
      await ActiveSessionStore.clear();
      await ActiveSessionStore.save({
        ...gameRecord(pgn: '[Event "Launch unfinished reset"]\n1. e4 e5 *'),
        'recentState': 'incomplete',
      });
      await ActiveSessionStore.clear();
      final old = await recentFixture('Launch unfinished reset');
      await tester.pumpWidget(
        MaterialApp(home: GamePage(clockFactory: () => TestClock(0))),
      );
      await waitFor(
        tester,
        () => find.text('Recent games').evaluate().isNotEmpty,
      );
      await openRecent(tester, old.id);
      await tester.tap(find.byTooltip('Reset'));
      await tester.pumpAndSettle();
      expect(
        find.text('This game will be permanently erased.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(
        (await ActiveSessionStore.recent()).any((game) => game.id == old.id),
        true,
      );
      await tester.tap(find.byTooltip('Reset'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Reset'));
      await waitFor(
        tester,
        () => boardOf(tester).controller.fen == dc.kInitialFEN,
      );
      expect(
        (await ActiveSessionStore.recent()).any((game) => game.id == old.id),
        false,
      );
      expect(
        (await ActiveSessionStore.recent())
            .where((game) => fixtureEvent(game)?.startsWith('Launch ') == true)
            .length,
        5,
      );
      await disposeGame(tester);
    },
  );

  testWidgets(
    'Android board queues premoves against real Maia and saves precise clocks',
    (tester) async {
      await ActiveSessionStore.clear();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('multiplePremoves', true);
      await prefs.setBool('premovePenalty', true);
      await prefs.setBool('humanTiming', false);
      final releaseReply = Completer<void>();
      var nextTurnRequested = false;
      await ActiveSessionStore.save(
        gameRecord(
          playerWhite: false,
          pgn: '[Event "Launch real premoves"]\n*',
          history: [
            [5000, 5000],
          ],
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: GamePage(
            clockFactory: () => TestClock(17),
            maiaEvaluator: (positions, elo) async {
              // Focus restoration can restart the same initial request. Hold
              // the next turn by position, not by invocation count.
              if (positions.length > 1) {
                nextTurnRequested = true;
                return Completer<Float32List>().future;
              }
              final policy = await MaiaInferenceQueue.predict({
                'tokens': MaiaEncoding.historicalTokens(positions),
                'selfElo': elo,
                'opponentElo': elo,
              });
              await releaseReply.future;
              return policy!;
            },
          ),
        ),
      );
      await openRecent(
        tester,
        (await recentFixture('Launch real premoves')).id,
      );
      await waitFor(
        tester,
        () => find.byType(cg.Chessboard).evaluate().isNotEmpty,
      );
      await waitFor(tester, () => boardOf(tester).controller.interactive);
      await queueMove(tester, 'g8f6');
      await queueMove(tester, 'f6g4');
      expect(find.byKey(const ValueKey('premove-queue')), findsOneWidget);
      releaseReply.complete();
      await waitFor(tester, () => nextTurnRequested);
      Map<String, dynamic>? saved;
      for (var i = 0; i < 100; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        saved = await loadActiveSession();
        if (saved != null && savedGameMoves(saved).length == 2) break;
      }
      expect(savedGameMoves(saved!).last, 'g8f6');
      // Normal play's first move is free and earns no increment; the human
      // premove still pays the approved 100 ms charge and earns its increment.
      expect((saved['clockHistory'] as List).last, [5000, 6900]);
      final pgn = dc.PgnGame.parsePgn(savedGamePgn(saved));
      expect(pgn.headers['TimeControl'], '180+2');
      expect(
        dc.PgnComment.fromPgn(pgn.moves.mainline().last.comments!.single).clock,
        const Duration(milliseconds: 6900),
      );
      await tester.tap(find.byKey(const ValueKey('cancel-premoves')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('premove-queue')), findsNothing);
      await disposeGame(tester);
      await prefs.setBool('multiplePremoves', false);
      await prefs.setBool('premovePenalty', false);
    },
  );
  testWidgets(
    'Android Recent games recovers from a failed switch without mixing save IDs',
    (tester) async {
      final dataDirectory = await maiaEngineChannel.invokeMethod<String>(
        'dataDirectory',
      );
      final directory = await Directory(dataDirectory!)
          .createTemp('recent-regression-');
      addTearDown(() => directory.delete(recursive: true));
      final store = SessionRepository(directory);
      Map<String, Object?> record(String event, String moves) => {
        'type': 'game',
        'recentState': 'incomplete',
        'pgn': '[Event "$event"]\n[Result "*"]\n\n$moves *',
      };
      final first = record('First saved game', '1. e4');
      final second = record('Second saved game', '1. d4');
      await store.save(first);
      final firstId = (await store.recent()).single.id;
      await store.startNew();
      await store.save(second);
      final secondId = (await store.recent()).first.id;
      await store.open(firstId);
      // A folder in place of the live-game file makes the next save fail.
      await File('${directory.path}/active.json').delete();
      final obstruction = Directory('${directory.path}/active.json');
      await obstruction.create();
      Map<String, dynamic>? selected;
      var attempts = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return TextButton(
                  onPressed: () async {
                    selected = await Navigator.push<Map<String, dynamic>>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => RecentGamesPage(
                          loadGames: store.recent,
                          openGame: (id) {
                            attempts++;
                            return store.open(id);
                          },
                        ),
                      ),
                    );
                  },
                  child: const Text('Open recent'),
                );
              },
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open recent'));
      await waitFor(
        tester,
        () =>
            find.byKey(ValueKey('recent-game-$secondId')).evaluate().isNotEmpty,
      );
      expect(
        find.widgetWithText(ListTile, 'vs Maia 1600'),
        findsNWidgets(2),
      );
      await tester.tap(find.byKey(ValueKey('recent-game-$secondId')));
      await waitFor(
        tester,
        () => find
            .text('Could not open saved game. Please try again.')
            .evaluate()
            .isNotEmpty,
      );
      expect(tester.takeException(), isNull);
      await obstruction.delete();
      final resumed = record('First saved game', '1. e4 e5');
      await store.save(resumed);
      final games = await store.recent();
      expect(games.singleWhere((game) => game.id == firstId).data, resumed);
      expect(games.singleWhere((game) => game.id == secondId).data, second);
      await tester.tap(find.byKey(ValueKey('recent-game-$secondId')));
      await waitFor(tester, () => selected != null);
      expect(attempts, 2);
      expect(selected, second);
      expect(await store.load(), second);
      expect(
        (await store.recent()).singleWhere((game) => game.id == firstId).data,
        resumed,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );
}
