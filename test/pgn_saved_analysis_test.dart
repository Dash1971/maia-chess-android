import 'fixtures/platform_plugins.dart';
import 'fixtures/saved_game.dart';
import 'fixtures/review_contract.dart';
import 'fixtures/widget_actions.dart';
import 'fixtures/view.dart';
import 'fixtures/pgn_annotations.dart' as pgn_fixture;
import 'fixtures/pump_io.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/l10n/app_localizations.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter/services.dart';

import 'fixtures/recent_export.dart';

const game =
    '[Event "Round trip"]\n[White "A"]\n[Black "B"]\n[Result "*"]\n\n'
    '{Opening note} 1. e4 {my note [%clk 0:05:00]} e5 \$14 (1... c5 {Sicilian}) 2. Nf3 Nc6 3. Bc4 Bc5 *';

final marks = [
  for (var i = 0; i < MoveClassification.values.length; i++)
    ClassifiedMove(ply: i + 1, classification: MoveClassification.values[i]),
];

List<StockfishReview> scores(AnalysisSession session) => [
  for (var i = 0; i < session.positions.length; i++)
    StockfishReview(i * 35 - 70, ''),
];

String annotate(String source) {
  final session = AnalysisSession.fromPgn(source);
  return pgn_fixture.write(
    source,
    scores: scores(session),
    positions: session.positions,
    uciMoves: session.uciMoves,
    classifications: marks
        .where((m) => m.ply <= session.uciMoves.length)
        .toList(),
  );
}

const imported =
    '1. e4 \$1 {[%eval 0.22,18] note [%clk 0:05:00]} '
    'e5 \$6 {[%eval -0.33,18]} *';

ReviewPage review(
  String pgn,
  Future<StockfishReview> Function(String) evaluate, {
  Key? key,
  String? initialCurrentFen,
  MoveClassificationRunner? classifier,
}) {
  return ReviewPage(
    key: key,
    initialCurrentFen: initialCurrentFen,
    source: NativeTree.fromPgn(pgn),
    playerIsWhite: true,

    onHome: () => true,
    evaluator: evaluate,
    maiaEvaluator: (_, _) async => null,
    classifier: classifier,
  );
}

void main() {
  setUpAll(OpeningNames.load);
  group('Core behavior', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    setUp(() => SharedPreferences.setMockInitialValues({}));
    tearDown(() {
      ActiveSessionStore.setTestRepository(null);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, null);
    });
    test(
      'evaluations and all six standard glyphs survive a PGN round trip',
      () {
        final output = annotate(game);
        final session = AnalysisSession.fromPgn(game);
        final restored = pgn_fixture.read(output);
        expect(
          restored.scores!.map((s) => s.evaluation),
          scores(session).map((s) => s.evaluation),
        );
        expect(
          restored.classifications.map((m) => m.classification),
          MoveClassification.values,
        );
        for (final text in [
          'Opening note',
          'my note',
          '[%clk 0:05:00]',
          'Sicilian',
          r'$14',
        ]) {
          expect(output, contains(text));
        }
        expect(AnalysisSession.fromPgn(output).uciMoves, session.uciMoves);
        expect(annotate(output), output);
      },
    );
    test('reanalyzing replaces scores and quality glyphs without accumulating tags', () {
      final first = annotate(game);
      final session = AnalysisSession.fromPgn(first);
      final second = pgn_fixture.write(
        first,
        scores: [
          for (final _ in session.positions) const StockfishReview(123, ''),
        ],
        positions: session.positions,
        uciMoves: session.uciMoves,
        classifications: const [
          ClassifiedMove(ply: 2, classification: MoveClassification.blunder),
        ],
      );
      final restored = pgn_fixture.read(second);
      expect(restored.scores!.every((s) => s.evaluation == 123), isTrue);
      expect(restored.classifications, hasLength(1));
      expect(restored.classifications.single.ply, 2);
      expect(
        RegExp(r'\[%eval').allMatches(second),
        hasLength(session.positions.length),
      );
      expect(second, contains(r'$14'));
    });
    test('analysis-free export retains prose, clocks, variations and positional glyphs', () {
      final output = PgnAnalysisAnnotations.withoutAnalysis(annotate(game));
      expect(output, isNot(contains('[%eval')));
      final pgn = dc.PgnGame.parsePgn(output);
      expect(pgn.moves.mainline().expand((m) => m.nags ?? <int>[]), [14]);
      for (final text in [
        'Opening note',
        'my note',
        '[%clk 0:05:00]',
        'Sicilian',
      ]) {
        expect(output, contains(text));
      }
      expect(
        AnalysisSession.fromPgn(output).uciMoves,
        AnalysisSession.fromPgn(game).uciMoves,
      );
    });
    test(
      'mate-in and terminal mate use White perspective including a Black win',
      () {
        const source = '1. f3 e5 2. g4 Qh4# 0-1';
        final session = AnalysisSession.fromPgn(source);
        final values = [
          const StockfishReview(15, ''),
          const StockfishReview(-50, ''),
          const StockfishReview(-10, ''),
          const StockfishReview(0, '', mate: -1),
          const StockfishReview(0, '', mate: -1),
        ];
        final output = pgn_fixture.write(
          source,
          scores: values,
          positions: session.positions,
          uciMoves: session.uciMoves,
          classifications: const [],
        );
        expect(output, contains('[%eval #-1]'));
        expect(output, contains('[%eval #0]'));
        final restored = pgn_fixture.read(output).scores!;
        expect(restored.last.mate, -1);
        expect(restored[3].mate, -1);
      },
    );
    test('black-to-move setup restores the correct mover for marks', () {
      final fen = dc.kInitialFEN.replaceFirst(' w ', ' b ');
      final source = '[SetUp "1"]\n[FEN "$fen"]\n\n1... e5 2. e4 *';
      final restored = pgn_fixture.read(annotate(source));
      expect(restored.classifications.first.whiteMoved, isFalse);
      expect(restored.classifications[1].whiteMoved, isTrue);
      expect(restored.scores, hasLength(3));
    });
    test(
      'missing or malformed evaluations do not prevent loading move symbols',
      () {
        final source = annotate(game)
            .replaceFirst('[%eval -0.70]', '[%eval bad]');
        final restored = pgn_fixture.read(source);
        expect(restored.scores, isNull);
        expect(restored.classifications, hasLength(6));
        expect(pgn_fixture.read('1. e4 e5 *').scores, isNull);
      },
    );
    test('common eval depths and decimal precision are accepted', () {
      const source = '{[%eval +0.25,18]} 1. e4 {[%eval -0.17,12]} *';
      expect(pgn_fixture.read(source).scores!.map((s) => s.evaluation), [
        25,
        -17,
      ]);
    });
    test('an unrelated line cannot receive or restore saved annotations', () {
      final other = AnalysisSession.fromPgn('1. d4 d5 *');
      expect(
        () => pgn_fixture.write(
          '1. e4 e5 *',
          scores: scores(other),
          positions: other.positions,
          uciMoves: other.uciMoves,
        ),
        throwsFormatException,
      );
      expect(
        pgn_fixture.read(annotate(game), uciMoves: other.uciMoves).scores,
        isNull,
      );
    });
    test(
      'a played prefix retains its graph beside an unplayed continuation',
      () {
        const source = '1. e4 e5 2. Nf3 Nc6 *';
        final prefix = AnalysisSession.fromPgn('1. e4 e5 *');
        final output = pgn_fixture.write(
          source,
          scores: scores(prefix),
          positions: prefix.positions,
          uciMoves: prefix.uciMoves,
          classifications: const [],
        );
        expect(
          pgn_fixture.read(output, uciMoves: prefix.uciMoves).scores,
          hasLength(3),
        );
        expect(pgn_fixture.read(output).scores, isNull);
      },
    );
    test('native annotation copy-back keeps exact contexts and is atomic on overflow', () {
      final tree = NativeTree.fromPgn(r"""
[Event "Atomic copy-back"]
[Site "Local"]
[Date "2020.01.02"]
[Round "1"]
[White "Original"]
[Black "Opponent"]
[Result "*"]

{Root note [%eval -0.99]}
1. e4 $6 $14 {Duplicate note [%clk 0:00:10] [%eval -0.10]}
(1. e4 $2 $15 {Selected note [%clk 0:00:07] [%eval -0.50]}
 c5 $6 $16 {Selected reply [%clk 0:00:06] [%eval -0.60]}
 2. Nc3 $5 $17 {Unplayed tail [%clk 0:00:05] [%eval 1.11]})
 e5 {Main reply} 2. Nf3 {Main tail} *
""");
      tree.playedPath = tree.readPath([1, 0])!;
      tree.root.children[1].startingComments = const [
        dc.PgnComment(text: 'Selected lead', clock: Duration(seconds: 8)),
      ];
      final clockPaths = <List<int>>[
        [],
        [0],
        [1],
        [1, 0],
        [1, 0, 0],
      ];
      const checkpoints = [
        (reading: (whiteMillis: 60001, blackMillis: 60002)),
        null,
        (reading: (whiteMillis: 45001, blackMillis: 38002)),
        (reading: null),
        (reading: (whiteMillis: 44001, blackMillis: 37002)),
      ];
      for (var i = 0; i < clockPaths.length; i++) {
        tree.root.nodeAt(tree.readPath(clockPaths[i])!).localClockCheckpoint =
            checkpoints[i];
      }
      final headers = Map<String, String>.from(tree.headers);
      final session = AnalysisSession.fromTree(tree);
      expect(session.uciMoves, ['e2e4', 'c7c5']);
      PgnAnalysisAnnotations.write(
        tree,
        scores: const [
          StockfishReview(10, ''),
          StockfishReview(25, ''),
          StockfishReview(-75, ''),
        ],
        positions: session.positions,
        uciMoves: session.uciMoves,
        classifications: const [
          ClassifiedMove(ply: 1, classification: MoveClassification.good),
          ClassifiedMove(ply: 2, classification: MoveClassification.blunder),
        ],
      );
      final expected = NativeTree.fromPgn(r"""
{Root note} {[%eval 0.10]}
1. e4 $6 $14 {Duplicate note [%clk 0:00:10] [%eval -0.10]}
({Selected lead [%clk 0:00:08]} 1. e4 $15 $1
 {Selected note [%clk 0:00:07]} {[%eval 0.25]}
 c5 $16 $4 {Selected reply [%clk 0:00:06]} {[%eval -0.75]}
 2. Nc3 $5 $17 {Unplayed tail [%clk 0:00:05] [%eval 1.11]})
 e5 {Main reply} 2. Nf3 {Main tail} *
""");
      expected.headers
        ..clear()
        ..addAll(headers);
      expected.playedPath = expected.readPath([1, 0])!;
      expect(tree.toJson(), expected.toJson());
      expect([
        for (final path in clockPaths)
          tree.root.nodeAt(tree.readPath(path)!).localClockCheckpoint,
      ], checkpoints);

      // The source is admissible; only the newly annotated candidate overflows.
      final padding =
          AnalysisSession.maxPgnBytes - utf8.encode(tree.export()).length - 1;
      tree.comments = [
        dc.PgnComment(text: 'Root note${'x' * padding}'),
        tree.comments.last,
      ];
      expect(
        utf8.encode(tree.export()).length,
        AnalysisSession.maxPgnBytes - 1,
      );
      final committed = tree.toJson();
      expect(
        () => PgnAnalysisAnnotations.write(
          tree,
          scores: const [
            StockfishReview(1000000, ''),
            StockfishReview(1000000, ''),
            StockfishReview(1000000, ''),
          ],
          positions: session.positions,
          uciMoves: session.uciMoves,
          classifications: const [],
        ),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'failure after detached candidate annotation',
            'Annotated PGN exceeds 5 MB.',
          ),
        ),
      );
      expect(tree.toJson(), committed);
      expect([
        for (final path in clockPaths)
          tree.root.nodeAt(tree.readPath(path)!).localClockCheckpoint,
      ], checkpoints);
    });
    test('collection export strips each game before applying the combined size limit', () async {
      final annotated = annotate(game);
      final before = Map<String, String>.from({'a': annotated, 'b': annotated});
      final out = await exportRecentPgn(
        ['a', 'b'],
        (id) async => before[id],
        includeAnalysis: false,
      );
      final parsed = await PgnCollection.parse(out);
      expect(parsed.games, hasLength(2));
      expect(out, isNot(contains('[%eval')));
      expect(out, contains('my note'));
      expect(before['a'], annotated);
    });
    for (final stop in [true, false]) {
      testWidgets('incomplete rerun retains the complete graph (Stop=$stop)', (
        tester,
      ) async {
        final pending = Completer<StockfishReview>();
        var hold = false;
        await reviewPump(
          tester,
          reviewContract(
            source: NativeTree.fromPgn(annotate(game)),
            evaluator: (_) => hold
                ? pending.future
                : Future.value(const StockfishReview(900, '')),
            maiaEvaluator: (_, _) async => null,
          ),
        );
        await reviewTap(tester, find.byTooltip('Computer analysis'));
        final before = tester
            .widget<AnalysisGraph>(find.byType(AnalysisGraph))
            .scores
            .map((s) => s.evaluation)
            .toList();
        hold = true;
        await tester.ensureVisible(find.text('Run computer analysis'));
        await reviewTap(tester, find.text('Run computer analysis'));
        expect(
          tester
              .widget<AnalysisGraph>(find.byType(AnalysisGraph))
              .scores
              .map((s) => s.evaluation),
          before,
        );
        final interrupt = find.byKey(
          ValueKey(
            stop ? 'cancel-computer-analysis' : 'analysis-engine-toggle',
          ),
        );
        await tester.ensureVisible(interrupt);
        await reviewTap(tester, interrupt);
        pending.complete(const StockfishReview(1234, ''));
        await tester.pumpAndSettle();
        if (!stop) {
          await reviewTap(
            tester,
            find.byKey(const ValueKey('analysis-engine-toggle')),
          );
          await reviewTap(tester, find.byTooltip('Computer analysis'));
        }
        expect(
          tester
              .widget<AnalysisGraph>(find.byType(AnalysisGraph))
              .scores
              .map((s) => s.evaluation),
          before,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
    testWidgets(
      'old move markings survive Classifying and Stop until a completed replacement',
      (tester) async {
        String? saved;
        final jobs = List.generate(3, (_) => Completer<List<ClassifiedMove>>());
        var runs = 0;
        await reviewPump(
          tester,
          reviewContract(
            source: NativeTree.fromPgn(annotate(game)),
            evaluator: (_) async => const StockfishReview(123, ''),
            maiaEvaluator: (_, _) async => null,
            classifier: ({
              required scores,
              required positions,
              required uciMoves,
            }) => jobs[runs++].future,
            onContentSaved: (tree) async => saved = tree.export(),
          ),
        );
        await reviewTap(tester, find.byTooltip('Computer analysis'));
        Future<void> start(int count) async {
          final run = find.text(
            l10n(tester.element(find.byType(ReviewPage))).runAnalysis,
          );
          await tester.ensureVisible(run);
          await tester.tap(run);
          await pumpUntil(tester, () => runs == count);
          await tester.pump();
        }

        await start(1);
        expect(
          tester
              .widget<AnalysisGraph>(find.byType(AnalysisGraph))
              .scores
              .first
              .evaluation,
          123,
        );
        expect(
          tester
              .widget<AnalysisGraph>(find.byType(AnalysisGraph))
              .classifications,
          isEmpty,
        );
        final stop = find.byKey(const ValueKey('cancel-computer-analysis'));
        await tester.ensureVisible(stop);
        await reviewTap(tester, stop);
        await flushReviewContent(tester);
        final stopped = saved;
        jobs[0].complete(const [
          ClassifiedMove(ply: 1, classification: MoveClassification.blunder),
        ]);
        await tester.pumpAndSettle();
        expect(saved, stopped);
        expect(pgn_fixture.read(saved!).classifications, hasLength(6));
        expect(
          tester
              .widget<AnalysisGraph>(find.byType(AnalysisGraph))
              .classifications,
          isEmpty,
        );
        await start(2);
        jobs[1].complete(const [
          ClassifiedMove(ply: 1, classification: MoveClassification.blunder),
        ]);
        await tester.pumpAndSettle();
        await flushReviewContent(tester);
        expect(pgn_fixture.read(saved!).classifications, isEmpty);
        expect(
          tester
              .widget<AnalysisGraph>(find.byType(AnalysisGraph))
              .classifications,
          isEmpty,
        );
        await start(3);
        jobs[2].complete(const []);
        await tester.pumpAndSettle();
        await flushReviewContent(tester);
        expect(pgn_fixture.read(saved!).classifications, isEmpty);
        expect(
          tester
              .widget<AnalysisGraph>(find.byType(AnalysisGraph))
              .classifications,
          isEmpty,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
    for (final imported in [false, true]) {
      testWidgets(
        'Review batches real content edits until ${imported ? "background" : "Back"} (imported=$imported)',
        (tester) async {
          final dir = (await tester.runAsync(
            () => Directory.systemTemp.createTemp('maia-annotated-storage-'),
          ))!;
          final repo = SessionRepository(dir);
          ActiveSessionStore.setTestRepository(repo);
          addTearDown(() async {
            ActiveSessionStore.setTestRepository(null);
            await dir.delete(recursive: true);
          });
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(maiaEngineChannel, (_) async => null);
          const original = '1. f3 e5 2. g4 Qh4# 0-1';
          if (imported) {
            await tester.runAsync(
              () async =>
                  repo.importCollection(await PgnCollection.parse(original)),
            );
          } else {
            await tester.runAsync(
              () => repo.save({
                'type': 'game',
                'pgn': original,
                'recentState': 'completed',
                'playerIsWhite': true,
                'timePreset': 'unlimited',
                'clockPaused': true,
              }),
            );
          }
          Future<Map<String, dynamic>> stored() async => imported
              ? (await repo.recent()).single.data
              : (await repo.load())!;
          await tester.pumpWidgetAndSettle(
            MaiaChessApp(preferences: await SharedPreferences.getInstance()),
          );
          await tester.openRecentGame();
          if (!imported) {
            await tester.tapAndSettle(
              find.widgetWithText(TextButton, 'Analysis Board'),
            );
          }
          final before = await pumpIo(tester, stored);
          await tester.longPress(
            find.byKey(const ValueKey('previous-move-button')),
          );
          await tester.pumpAndSettle();
          reviewBoard(tester).onMove!(dc.NormalMove.fromUci('d2d4'));
          await tester.pumpAndSettle();
          reviewBoard(tester).onMove!(dc.NormalMove.fromUci('d7d5'));
          await tester.pumpAndSettle();
          expect(await pumpIo(tester, stored), before);
          if (imported) {
            await flushReviewContent(tester);
            expect(
              savedGamePgn(await pumpIo(tester, stored)),
              contains('d4 d5'),
            );
            reviewBoard(tester).onMove!(dc.NormalMove.fromUci('g1f3'));
            await tester.pumpAndSettle();
            await tester.tapAndSettle(
              find.byKey(const ValueKey('analysis-actions-menu')),
            );
            await tester.tap(find.text('Board Editor'));
            await pumpUntil(
              tester,
              () => find.byType(BoardEditorPage).evaluate().isNotEmpty,
            );
            expect(savedGamePgn(await pumpIo(tester, stored)), contains('Nf3'));
            await tester.binding.handlePopRoute();
            await tester.pumpAndSettle();
          }
          await tester.binding.handlePopRoute();
          await pumpUntil(
            tester,
            () =>
                find.byType(ReviewPage).evaluate().isEmpty &&
                find.byType(CircularProgressIndicator).evaluate().isEmpty,
          );
          await tester.pumpAndSettle();
          final saved = await pumpIo(tester, stored);
          expect(saved['type'], 'game');
          expect(saved.containsKey('activeGame'), isFalse);
          expect(savedGamePgn(saved), contains('d4 d5'));
          await reviewPump(tester, const SizedBox.shrink());
          await pumpIo(tester, repo.startNew);
          final recent = (await pumpIo(tester, repo.recent)).single;
          final exported = (await pumpIo(
            tester,
            () => repo.readPgnForExport(recent.id),
          ))!;
          expect(exported, contains('d4 d5'));
          expect(exported, contains('Qh4#'));
        },
      );
    }
    for (final share in [false, true]) {
      for (final extend in [false, true]) {
        testWidgets(
          '${share ? 'Share' : 'Save'} honors the played line and Include analysis; extend=$extend',
          (tester) async {
            final pgn = annotate(game);
            final source = NativeTree.fromPgn(pgn);
            source.playedPath =
                source.playedPath.truncate(1) +
                source.root.children.first.children[1].id;
            String? sent;
            Object? name;
            PgnFiles.today = () => DateTime(2026, 12, 12);
            addTearDown(() => PgnFiles.today = DateTime.now);
            installPlatformActions((call) async {
              if (call.method == (share ? 'share' : 'saveFile')) {
                final arguments = call.arguments as Map;
                sent = arguments['pgn'] as String;
                name = share
                    ? (arguments['params'] as ShareParams).fileNameOverrides
                    : arguments['fileName'];
                return true;
              }
              return null;
            });
            await reviewPump(
              tester,
              reviewContract(
                source: source,
                initialPath: source.playedPath,
                evaluator: (_) async => const StockfishReview(0, ''),
                maiaEvaluator: (_, _) async => null,
              ),
            );
            if (extend) {
              reviewBoard(tester).onMove!(dc.NormalMove.fromUci('g1f3'));
              await tester.pumpAndSettle();
            }
            await reviewTap(tester, find.byType(PopupMenuButton<String>));
            await reviewTap(
              tester,
              find.byKey(const ValueKey('include-analysis-annotations')),
            );
            expect(find.text('Save PGN file'), findsOneWidget);
            expect(find.text('Share PGN'), findsOneWidget);
            await tester.tap(find.text(share ? 'Share PGN' : 'Save PGN file'));
            await pumpUntil(tester, () => sent != null);
            expect(
              AnalysisSession.fromPgn(sent!).sanMoves,
              extend ? ['e4', 'c5', 'Nf3'] : ['e4', 'c5'],
            );
            expect(
              sent,
              contains('Nc6'),
            ); // The former line survives as an unplayed RAV.
            expect(sent, isNot(contains('[%eval')));
            expect(sent, contains('my note'));
            expect(pgn, contains('[%eval'));
            // Named as Lichess names a game's PGN: date and both players.
            const expected = 'mobile-maia_pgn_2026.12.12_A_vs_B.pgn';
            expect(name, share ? [expected] : expected);
            await tester.pumpWidget(const SizedBox.shrink());
          },
        );
      }
    }
    for (final share in [false, true]) {
      for (final include in [false, true]) {
        testWidgets(
          'Recent games ${share ? 'Share' : 'Save'} exports both games with analysis=$include',
          (tester) async {
            final source = annotate(game);
            String? sent;
            installPlatformActions((call) async {
              if (call.method == (share ? 'share' : 'saveFile')) {
                sent = (call.arguments as Map)['pgn'] as String;
                return true;
              }
              return null;
            });
            await reviewPump(
              tester,
              MaterialApp(
                home: RecentGamesPage(
                  loadGames: () async => [
                    for (final id in ['a', 'b'])
                      RecentSession(id, DateTime.utc(2026, 11, 23), {
                        'type': 'game',
                        'pgn': source,
                      }),
                  ],
                  readPgnForExport: (_) async => source,
                ),
              ),
            );
            await tester.longPress(find.byKey(const ValueKey('recent-game-a')));
            await tester.pumpAndSettle();
            await reviewTap(
              tester,
              find.byKey(const ValueKey('recent-game-b')),
            );
            await reviewTap(
              tester,
              find.byKey(const ValueKey('export-selected-games')),
            );
            expect(
              tester
                  .widget<CheckboxListTile>(find.byType(CheckboxListTile))
                  .value,
              isTrue,
            );
            if (!include) {
              await reviewTap(
                tester,
                find.byKey(const ValueKey('include-analysis-annotations')),
              );
            }
            await tester.tap(find.text(share ? 'Share PGN' : 'Save PGN file'));
            await pumpUntil(tester, () => sent != null);
            final exported = dc.PgnGame.parseMultiGamePgn(sent!);
            expect(exported, hasLength(2));
            expect(sent!.contains('[%eval'), include);
            expect(sent, contains('my note'));
            expect(source, contains('[%eval'));
            await reviewPump(tester, const SizedBox.shrink());
          },
        );
      }
    }
    testWidgets(
      'failed persistence reports an error without preventing graph display',
      (tester) async {
        await reviewPump(
          tester,
          reviewContract(
            source: NativeTree.fromPgn(game),
            evaluator: (_) async => const StockfishReview(0, ''),
            maiaEvaluator: (_, _) async => null,
            classifier: ({
              required scores,
              required positions,
              required uciMoves,
            }) async => [],
            onContentSaved: (_) async =>
                throw const FileSystemException('test write failed'),
          ),
        );
        await reviewTap(tester, find.byTooltip('Computer analysis'));
        await tester.tap(find.byKey(const ValueKey('run-computer-analysis')));
        await pumpUntil(
          tester,
          () =>
              find.byType(AnalysisGraph).evaluate().isNotEmpty &&
              find
                  .byKey(const ValueKey('cancel-computer-analysis'))
                  .evaluate()
                  .isEmpty,
        );
        await flushReviewContent(tester);
        await pumpUntil(
          tester,
          () => find
              .text('Could not save analysis. The game is unchanged.')
              .evaluate()
              .isNotEmpty,
        );
        expect(find.byType(AnalysisGraph), findsOneWidget);
        expect(tester.takeException(), isNull);
        await reviewPump(tester, const SizedBox.shrink());
      },
    );
    for (final locale in AppLocalizations.supportedLocales) {
      testWidgets('export checkbox fits at 320px/200% ${locale.languageCode}', (
        tester,
      ) async {
        setTestView(tester, const Size(320, 720));
        final strings = await AppLocalizations.delegate.load(locale);
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(2)),
              child: child!,
            ),
            home: Scaffold(
              appBar: AppBar(
                actions: [
                  PopupMenuButton<bool>(
                    itemBuilder: (_) => [
                      PgnAnalysisExportOption<bool>(
                        initialValue: true,
                        onChanged: (_) {},
                      ),
                      PopupMenuItem(
                        value: false,
                        child: Text(strings.savePgnFile),
                      ),
                      PopupMenuItem(value: true, child: Text(strings.sharePgn)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
        await reviewTap(tester, find.byType(PopupMenuButton<bool>));
        expect(find.text(strings.includeAnalysisAnnotations), findsOneWidget);
        await reviewTap(
          tester,
          find.byKey(const ValueKey('include-analysis-annotations')),
        );
        expect(
          tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
          isFalse,
        );
        expect(tester.takeException(), isNull);
        await reviewPump(tester, const SizedBox.shrink());
      });
    }
  });
  group('Imported annotations', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    setUp(() => SharedPreferences.setMockInitialValues({}));
    tearDown(() {
      ActiveSessionStore.setTestRepository(null);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, null);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });
    test(
      'absent initial score retains all imported post-move scores and glyphs',
      () {
        final saved = pgn_fixture.read(imported);
        expect(saved.scores, isNull);
        expect(saved.moveScores!.map((s) => s.evaluation), [22, -33]);
        expect(saved.classifications.map((m) => m.classification), [
          MoveClassification.good,
          MoveClassification.dubious,
        ]);
      },
    );
    for (final source in [
      '1. e4 {[%eval 0.2]} e5 *',
      '1. e4 {[%eval bad]} e5 {[%eval 0.1]} *',
      '{[%eval bad]} $imported',
      '1. e4 e5 *',
      '*',
    ]) {
      test(
        'incomplete or explicitly malformed evaluations are not filled: $source',
        () {
          final saved = pgn_fixture.read(source);
          expect(saved.scores, isNull);
          expect(saved.moveScores, isNull);
        },
      );
    }
    for (final blackStart in [false, true]) {
      testWidgets(
        'only the initial position is evaluated; custom black start=$blackStart',
        (tester) async {
          final fen = dc.kInitialFEN.replaceFirst(' w ', ' b ');
          final pgn = blackStart
              ? '[SetUp "1"]\n[FEN "$fen"]\n\n1... e5 {[%eval -0.25]} 2. e4 {[%eval #3]} *'
              : imported;
          final requests = <String>[];
          await tester.pumpWidgetAndSettle(
            MaterialApp(
              home: review(
                pgn,
                (fen) async {
                  requests.add(fen);
                  return const StockfishReview(-74, '');
                },
                classifier:
                    ({
                      required scores,
                      required positions,
                      required uciMoves,
                    }) async {
                      fail('Restoring annotations must not run classification');
                    },
              ),
            ),
          );
          await tester.tapAndSettle(find.byTooltip('Computer analysis'));
          final graph = tester.widget<AnalysisGraph>(
            find.byType(AnalysisGraph),
          );
          expect(requests, [AnalysisSession.fromPgn(pgn).positions.first]);
          expect(graph.scores.first.evaluation, -74);
          expect(graph.scores[1].evaluation, blackStart ? -25 : 22);
          if (blackStart) {
            expect(graph.scores.last.mate, 3);
          } else {
            expect(graph.scores.last.evaluation, -33);
            expect(graph.classifications, isEmpty);
            expect(
              tester
                  .widget<MoveClassificationSummary>(
                    find.byType(MoveClassificationSummary),
                  )
                  .book
                  .lastPly,
              2,
            );
            expect(pgn_fixture.read(imported).classifications, hasLength(2));
          }
          await tester.pumpWidgetAndSettle(const SizedBox.shrink());
        },
      );
    }
    testWidgets(
      'canceled selected-root work falls back without replacing imported move scores',
      (tester) async {
        final session = AnalysisSession.fromPgn(imported);
        final selected = Completer<StockfishReview>();
        var roots = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: review(imported, (fen) {
              if (fen == session.positions.first) {
                roots++;
                return roots == 1
                    ? selected.future
                    : Future.value(const StockfishReview(53, ''));
              }
              return Future.value(const StockfishReview(999, ''));
            }, initialCurrentFen: session.positions.last),
          ),
        );
        await tester.pump();
        selected.completeError(const AnalysisCancelled());
        await tester.pumpAndSettle();
        await tester.tapAndSettle(find.byTooltip('Computer analysis'));
        final graph = tester.widget<AnalysisGraph>(find.byType(AnalysisGraph));
        expect(graph.scores.map((s) => s.evaluation), [53, 22, -33]);
        expect(roots, 2);
        expect(graph.classifications, isEmpty);
        expect(
          tester
              .widget<MoveClassificationSummary>(
                find.byType(MoveClassificationSummary),
              )
              .book
              .lastPly,
          2,
        );
        expect(pgn_fixture.read(imported).classifications, hasLength(2));
        await tester.pumpWidgetAndSettle(const SizedBox.shrink());
      },
    );
    testWidgets(
      'background completion is ignored and resume restores the imported graph',
      (tester) async {
        final selected = Completer<StockfishReview>();
        var calls = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: review(imported, (_) {
              calls++;
              return selected.future;
            }),
          ),
        );
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        selected.complete(const StockfishReview(53, ''));
        await tester.pumpAndSettle();
        expect(find.byType(AnalysisGraph), findsNothing);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();
        await tester.tapAndSettle(find.byTooltip('Computer analysis'));
        final graph = tester.widget<AnalysisGraph>(find.byType(AnalysisGraph));
        expect(graph.scores.map((s) => s.evaluation), [53, 22, -33]);
        expect(calls, 1);
        await tester.pumpWidgetAndSettle(const SizedBox.shrink());
      },
    );
    testWidgets(
      'late initial evaluation cannot overwrite an explicit full rerun',
      (tester) async {
        final root = Completer<StockfishReview>();
        final start = AnalysisSession.fromPgn(imported).positions.first;
        await tester.pumpWidget(
          MaterialApp(
            home: review(
              imported,
              (fen) => fen == start
                  ? root.future
                  : Future.value(const StockfishReview(777, '')),
              classifier: ({
                required scores,
                required positions,
                required uciMoves,
              }) async => [],
            ),
          ),
        );
        await tester.pump();
        await tester.tap(find.byTooltip('Computer analysis'));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('run-computer-analysis')));
        await tester.pump();
        root.complete(const StockfishReview(-10, ''));
        await pumpUntil(
          tester,
          () => find.byType(AnalysisGraph).evaluate().isNotEmpty,
        );
        await tester.pumpAndSettle();
        final graph = tester.widget<AnalysisGraph>(find.byType(AnalysisGraph));
        expect(graph.scores.map((s) => s.evaluation), [-10, 777, 777]);
        expect(graph.classifications, isEmpty);
        await tester.pumpWidgetAndSettle(const SizedBox.shrink());
      },
    );
    testWidgets('late completion after disposal cannot restore another game', (
      tester,
    ) async {
      final root = Completer<StockfishReview>();
      await tester.pumpWidget(
        MaterialApp(
          home: review(
            imported,
            (_) => root.future,
            key: const ValueKey('old'),
          ),
        ),
      );
      await tester.pump();
      await tester.pumpWidget(
        MaterialApp(
          home: review(
            '1. d4 d5 *',
            (_) async => const StockfishReview(100, ''),
            key: const ValueKey('new'),
          ),
        ),
      );
      root.complete(const StockfishReview(-10, ''));
      await tester.pumpAndSettle();
      await tester.tapAndSettle(find.byTooltip('Computer analysis'));
      expect(find.byType(AnalysisGraph), findsNothing);
      expect(
        find.byKey(const ValueKey('run-computer-analysis')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidgetAndSettle(const SizedBox.shrink());
    });
    testWidgets(
      'engine off ignores a late initial score; engine on restores it',
      (tester) async {
        final root = Completer<StockfishReview>();
        var calls = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: review(imported, (_) {
              calls++;
              return root.future;
            }),
          ),
        );
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('analysis-engine-toggle')));
        root.complete(const StockfishReview(14, ''));
        await tester.pumpAndSettle();
        expect(find.byType(AnalysisGraph), findsNothing);
        await tester.tapAndSettle(
          find.byKey(const ValueKey('analysis-engine-toggle')),
        );
        await tester.tapAndSettle(find.byTooltip('Computer analysis'));
        final graph = tester.widget<AnalysisGraph>(find.byType(AnalysisGraph));
        expect(graph.scores.map((s) => s.evaluation), [14, 22, -33]);
        expect(calls, 1);
        await tester.pumpWidgetAndSettle(const SizedBox.shrink());
      },
    );
    for (final surface in ['Review', 'Game']) {
      testWidgets(
        '$surface Copy PGN yields before large annotation stripping and preserves source',
        (tester) async {
          final dir = (await tester.runAsync(
            () => Directory.systemTemp.createTemp('maia-copy-worker-'),
          ))!;
          final repo = SessionRepository(dir);
          ActiveSessionStore.setTestRepository(repo);
          addTearDown(() async => dir.delete(recursive: true));
          final pgn = '{${'x' * (2 * 1024 * 1024)} [%eval 0.10]} $imported';
          String? copied;
          var armed = false, yielded = false;
          bool? yieldedBeforeCopy;
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(maiaEngineChannel, (_) async => null);
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, (call) async {
                if (call.method == 'Clipboard.setData') {
                  copied = (call.arguments as Map)['text'] as String;
                  yieldedBeforeCopy = yielded;
                }
                return null;
              });
          if (surface == 'Game') {
            await tester.runAsync(
              () => repo.save({
                'type': 'game',
                'pgn': pgn,
                'playerIsWhite': true,
                'timePreset': 'unlimited',
                'clockPaused': true,
              }),
            );
          }
          await tester.pumpWidgetAndSettle(
            MaterialApp(
              builder: (context, child) => Listener(
                onPointerUp: (_) {
                  if (armed) Timer.run(() => yielded = true);
                },
                child: child,
              ),
              home: surface == 'Review'
                  ? review(pgn, (_) async => const StockfishReview(0, ''))
                  : const GamePage(),
            ),
          );
          if (surface == 'Game') await tester.openRecentGame();
          final shareMenu = find.byKey(
            ValueKey(
              surface == 'Game' ? 'game-share-menu' : 'analysis-share-menu',
            ),
          );
          await pumpUntil(tester, () => shareMenu.evaluate().isNotEmpty);
          await tester.tapAndSettle(shareMenu);
          await tester.tapAndSettle(
            find.byKey(const ValueKey('include-analysis-annotations')),
          );
          armed = true;
          await tester.tap(find.text('Copy PGN'));
          // Advance zero-duration fake timers before waiting for a real isolate.
          // pump() alone only flushes microtasks and may leave Timer.run pending.
          await tester.pump(Duration.zero);
          await pumpUntil(tester, () => copied != null);
          expect(
            yieldedBeforeCopy,
            isTrue,
            reason: 'The UI must get a turn before background PGN stripping completes',
          );
          expect(copied, isNot(contains('[%eval')));
          expect(copied, isNot(contains(r'$1')));
          expect(copied, contains('[%clk 0:05:00]'));
          expect(copied, contains('note'));
          expect(copied!.length, greaterThan(2 * 1024 * 1024));
          if (surface == 'Game') {
            final stored = (await tester.runAsync(
              () => SessionRepository(dir).load(),
            ))!;
            expect(savedGamePgn(stored), contains('[%eval'));
          }
          expect(pgn, contains('[%eval'));
          await tester.pumpWidgetAndSettle(const SizedBox.shrink());
        },
      );
    }
  });
}
