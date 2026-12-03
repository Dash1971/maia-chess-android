import 'dart:async';

import 'package:chessground/chessground.dart' as cg;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';

cg.Chessboard reviewBoard(WidgetTester tester) =>
    tester.widget<cg.Chessboard>(find.byType(cg.Chessboard));

List<ReviewAgreementArrow> agreementArrows(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byKey(const ValueKey('review-board-overlay')))
    .expand(
      (paint) => (paint.painter! as ReviewBoardOverlayPainter).agreementArrows,
    )
    .toList();

ReviewAgreementArrow agreement(
  String uci,
  List<Color> tail,
  List<Color> head,
) => ReviewAgreementArrow(uci: uci, tailColors: tail, headColors: head);

Future<void> mount(
  WidgetTester tester,
  List<String> stockfish,
  Future<String?> primary,
  String? secondary, {
  String pgn = '*',
}) async {
  final session = AnalysisSession.fromPgn(pgn);
  await tester.pumpWidget(
    MaterialApp(
      home: ReviewPage(
        positions: session.positions,
        uciMoves: session.uciMoves,
        sanMoves: session.sanMoves,
        pgn: session.pgn,
        playerIsWhite: true,
        onHome: () {},
        maiaElo: 1600,
        secondMaiaElo: secondary == null ? null : 2400,
        evaluator: (_) async => StockfishReview(
          20,
          stockfish.first,
          lines: [
            for (var i = 0; i < stockfish.length; i++)
              StockfishLine(evaluation: 20 - i * 10, moves: [stockfish[i]]),
          ],
        ),
        maiaEvaluator: (_, elo) =>
            elo == 1600 ? primary : Future.value(secondary),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  setUpAll(OpeningNames.load);
  const blue = Color(0xff3d9be9), lightBlue = Color(0xff8ac8f5);
  const orange = Color(0xffe89b3c), red = Color(0xffe85d68);
  for (final (name, sf, primary, secondary, singles, agreements) in [
    (
      'primary Maia agrees with Stockfish',
      ['e2e4'],
      'e2e4',
      null,
      <(String, Color)>{},
      [
        agreement('e2e4', [blue], [orange]),
      ],
    ),
    (
      'both Maias agree away from Stockfish',
      ['e2e4'],
      'd2d4',
      'd2d4',
      {('e2e4', blue)},
      [
        agreement('d2d4', [orange, red], [orange, red]),
      ],
    ),
    (
      'three distinct source moves',
      ['e2e4'],
      'd2d4',
      'c2c4',
      {('e2e4', blue), ('d2d4', orange), ('c2c4', red)},
      <ReviewAgreementArrow>[],
    ),
    (
      'both Maias agree with Stockfish',
      ['e2e4'],
      'e2e4',
      'e2e4',
      <(String, Color)>{},
      [
        agreement('e2e4', [blue], [orange, red]),
      ],
    ),
    (
      'primary Maia agrees with second Stockfish choice',
      ['e2e4', 'd2d4'],
      'd2d4',
      null,
      {('e2e4', blue)},
      [
        agreement('d2d4', [lightBlue], [orange]),
      ],
    ),
  ]) {
    testWidgets(name, (tester) async {
      final pending = Completer<String?>();
      await mount(tester, sf, pending.future, secondary);
      final panel = find.byKey(const ValueKey('analysis-engine-lines'));
      final stable = name == 'primary Maia agrees with Stockfish';
      final before = stable ? tester.getSize(panel) : null;
      if (stable) {
        expect(find.byKey(const ValueKey('maia-engine-line')), findsOneWidget);
        expect(find.text('Analyzing…'), findsWidgets);
      }
      pending.complete(primary);
      await tester.pumpAndSettle();
      expect(
        reviewBoard(tester).shapes
            .whereType<cg.Arrow>()
            .map(
              (arrow) => ('${arrow.orig.name}${arrow.dest.name}', arrow.color),
            )
            .toSet(),
        singles,
      );
      expect(agreementArrows(tester), agreements);
      if (stable) {
        expect(tester.getSize(panel), before);
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('maia-engine-line')),
            matching: find.text('e4'),
          ),
          findsOneWidget,
        );
        expect(find.textContaining('Matches Stockfish'), findsNothing);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('different promotion kinds do not show agreement', (
    tester,
  ) async {
    await mount(
      tester,
      ['b7b8q'],
      Future.value('b7b8n'),
      null,
      pgn: '[SetUp "1"]\n[FEN "7k/1P6/8/8/8/8/8/4K3 w - - 0 1"]\n\n*',
    );
    await tester.pumpAndSettle();
    expect(agreementArrows(tester), isEmpty);
    expect(
      reviewBoard(tester).shapes
          .whereType<cg.Arrow>()
          .map((arrow) => arrow.color)
          .toSet(),
      {blue, orange},
    );
    expect(find.textContaining('b8=Q'), findsWidgets);
    expect(find.textContaining('b8=N'), findsWidgets);
  });
}
