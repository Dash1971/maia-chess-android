import 'fixtures/view.dart';
import 'fixtures/pgn_annotations.dart' as pgn_fixture;

import 'dart:async';

import 'package:chessground/chessground.dart' as cg;
import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/widget_actions.dart';

const source =
    '[Event "Explanations"]\n[Result "*"]\n\n'
    '{Root 日本語} 1. e4 \$1 \$14 {White plan [%clk 0:05:00] [%eval 0.2]} '
    '({Branch introduction} 1. d4 \$10 {Queen pawn} d5 '
    '(1... Nf6 \$13 {Nested explanation})) '
    'e5 \$999 {Black reply} *';

Future<void> mount(
  WidgetTester tester,
  String pgn, {
  bool standalone = false,
  double scale = 1,
  NativeTree? initialTree,
}) async {
  final session = initialTree == null
      ? AnalysisSession.fromPgn(pgn)
      : AnalysisSession.fromTree(initialTree);
  final pending = Completer<StockfishReview>();
  await tester.pumpWidgetAndSettle(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: standalone
          ? AnalysisBoardPage(
              maiaElo: defaultMaiaPlayElo,
              initialSession: session,
              initialTree: initialTree,
              evaluator: (_) => pending.future,
              maiaEvaluator: (_, _) async => null,
            )
          : ReviewPage(
              source: initialTree ?? NativeTree.fromPgn(pgn),
              playerIsWhite: true,
              editableMainline: false,
              evaluator: (_) => pending.future,
              maiaEvaluator: (_, _) async => null,
              onHome: () => true,
            ),
    ),
  );
  await tester.tapAndSettle(
    find.byKey(const ValueKey('analysis-engine-toggle')),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ActiveSessionStore.clear();
  });
  tearDown(() async {
    await ActiveSessionStore.clear();
  });

  for (final standalone in [false, true]) {
    testWidgets(
      'comments and all contexts readable without engine: $standalone',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          await mount(tester, source, standalone: standalone);
          for (final text in [
            'Root 日本語',
            'White plan',
            'Branch introduction',
            'Queen pawn',
            'Nested explanation',
            'Black reply',
          ]) {
            expect(find.text(text), findsOneWidget);
          }
          expect(find.text('e4!⩲'), findsOneWidget);
          expect(find.text('d4='), findsOneWidget);
          expect(find.text('Nf6∞'), findsOneWidget);
          expect(find.text('e5'), findsOneWidget);
          expect(find.textContaining('[%clk'), findsNothing);
          expect(find.textContaining('[%eval'), findsNothing);
          expect(
            tester.getSemantics(find.text('Root 日本語')),
            matchesSemantics(
              label: 'Root 日本語',
              textDirection: TextDirection.ltr,
            ),
          );
          expect(
            tester.getTopLeft(find.text('White plan')).dy,
            lessThan(tester.getTopLeft(find.text('e5')).dy),
          );
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
        } finally {
          semantics.dispose();
        }
      },
    );
  }

  testWidgets('PGN round trip keeps readable prose and exact glyph data', (
    tester,
  ) async {
    final tree = NativeTree.fromPgn(source);
    final pgn = tree.export();
    final parsed = dc.PgnGame.parsePgn(pgn);
    expect(parsed.headers['Event'], 'Explanations');
    expect(parsed.moves.children.first.data.nags, [1, 14]);
    expect(parsed.moves.children.first.children.first.data.nags, [999]);
    expect(pgn, contains('[%clk 0:05:00]'));
    await tester.pumpWidget(const SizedBox.shrink());
    await mount(tester, pgn, standalone: true);
    expect(find.text('Root 日本語'), findsOneWidget);
    expect(find.text('Nested explanation'), findsOneWidget);
    expect(find.text('e4!⩲'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'reanalysis and analysis-free export preserve readable explanations',
    (tester) async {
      final session = AnalysisSession.fromPgn(source);
      final annotated = pgn_fixture.write(
        source,
        scores: [
          for (final _ in session.positions) const StockfishReview(42, ''),
        ],
        positions: session.positions,
        uciMoves: session.uciMoves,
        classifications: const [
          ClassifiedMove(ply: 1, classification: MoveClassification.blunder),
        ],
      );
      await mount(tester, annotated);
      expect(find.text('e4⩲??'), findsOneWidget);
      expect(find.text('White plan'), findsOneWidget);
      expect(find.text('Nested explanation'), findsOneWidget);
      final clean = PgnAnalysisAnnotations.withoutAnalysis(annotated);
      expect(clean, contains(r'$14'));
      expect(clean, contains(r'$999'));
      expect(clean, contains('White plan'));
      expect(clean, contains('Nested explanation'));
      expect(clean, contains('[%clk 0:05:00]'));
      expect(clean, isNot(contains('[%eval')));
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('hold back reveals the beginning of a long root introduction', (
    tester,
  ) async {
    final intro = List.filled(90, 'Opening introduction.').join(' ');
    await mount(tester, '{$intro} 1. e4 e5 *');
    await tester.ensureVisible(find.text('e5'));
    await tester.tapAndSettle(find.text('e5'));
    final viewport = find.descendant(
      of: find.byKey(const ValueKey('analysis-move-list')),
      matching: find.byType(SingleChildScrollView),
    );
    final scroll = tester.widget<SingleChildScrollView>(viewport).controller!;
    expect(scroll.offset, greaterThan(0));
    await tester.longPress(find.byKey(const ValueKey('previous-move-button')));
    await tester.pumpAndSettle();
    expect(scroll.offset, scroll.position.minScrollExtent);
    expect(find.text(intro), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('bounded paragraphs preserve every complex Unicode grapheme', (
    tester,
  ) async {
    final prose = List.filled(1200, '👩🏽‍🔬 é').join(' ');
    await mount(tester, '{$prose} 1. e4 *');
    final chunks = tester
        .widgetList<Text>(
          find.descendant(
            of: find.byKey(const ValueKey('analysis-move-list')),
            matching: find.byType(Text),
          ),
        )
        .map((widget) => widget.data ?? '')
        .where((text) => text.contains('👩'))
        .toList();
    expect(chunks.length, greaterThan(1));
    expect(chunks.join(), prose);
    expect(chunks.every((text) => text.characters.length <= 1024), isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('unplayed takeback tail keeps its explanation and navigation', (
    tester,
  ) async {
    const pgn = '1. e4 e5 \$14 {Unplayed explanation} *';
    final tree = NativeTree.fromPgn(pgn);
    tree.playedPath = tree.playedPath.truncate(1);
    await mount(tester, pgn, initialTree: tree);
    expect(find.text('Unplayed explanation'), findsOneWidget);
    await tester.ensureVisible(find.text('e5⩲'));
    await tester.pumpAndSettle();
    await tester.tapAndSettle(find.text('e5⩲'));
    expect(
      tester.widget<cg.Chessboard>(find.byType(cg.Chessboard)).controller.fen,
      'rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2',
    );
    await tester.longPress(find.byKey(const ValueKey('previous-move-button')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<cg.Chessboard>(find.byType(cg.Chessboard)).controller.fen,
      'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1',
    );
    expect(tree.playedPath.size, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('empty played line has a root anchor without an introduction', (
    tester,
  ) async {
    final note = List.filled(100, 'An editable continuation.').join(' ');
    final pgn = '1. e4 {$note} e5 *';
    final tree = NativeTree.fromPgn(pgn);
    tree.playedPath = tree.playedPath.truncate(0);
    expect(tree.comments, isEmpty);
    await mount(tester, pgn, initialTree: tree);
    await tester.ensureVisible(find.text('e5'));
    await tester.pumpAndSettle();
    await tester.tapAndSettle(find.text('e5'));
    final viewport = find.descendant(
      of: find.byKey(const ValueKey('analysis-move-list')),
      matching: find.byType(SingleChildScrollView),
    );
    final scroll = tester.widget<SingleChildScrollView>(viewport).controller!;
    expect(scroll.offset, greaterThan(0));
    await tester.longPress(find.byKey(const ValueKey('previous-move-button')));
    await tester.pumpAndSettle();
    expect(scroll.offset, scroll.position.minScrollExtent);
    expect(
      tester.widget<cg.Chessboard>(find.byType(cg.Chessboard)).controller.fen,
      dc.kInitialFEN,
    );
    expect(tree.playedPath.isEmpty, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets('long Unicode explanations wrap at 200%: $size', (
      tester,
    ) async {
      setTestView(tester, size);
      final text = List.filled(12, 'Strategic explanation 日本語 ♞ 👑').join(' ');
      await mount(tester, '{Intro} 1. e4 {$text} e5 *', scale: 2);
      expect(find.text(text), findsOneWidget);
      expect(
        find.byKey(const ValueKey('analysis-move-scroll')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
