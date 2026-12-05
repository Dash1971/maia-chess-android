import 'dart:io';

import 'package:chessground/chessground.dart' as cg;
import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ActiveSessionStore.save({'type': 'game', 'pgn': '1. d4 d5 *'});
  });

  Future<List<int>> checkpointBytes() async {
    final repository = await ActiveSessionStore.repository;
    return File('${repository.directory.path}/active.json').readAsBytes();
  }

  Future<void> openEditor(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('analysis-actions-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Board Editor'));
    await tester.pumpAndSettle();
  }

  for (final flipped in [false, true]) {
    for (final back in ['system', 'toolbar']) {
      testWidgets(
        'editor analysis retains the draft and source tree ($flipped/$back)',
        (tester) async {
          final session = AnalysisSession.fromPgn(
            '1. e4 e5 (1... c5 {Keep this note} 2. Nf3) 2. Nf3 Nc6 *',
          );
          await tester.pumpWidget(
            MaterialApp(
              navigatorObservers: [maiaRouteObserver],
              home: AnalysisBoardPage(
                initialSession: session,
                initialCurrentFen: session.positions[1],
                initialFlipped: flipped,
                maiaElo: 1600,
                secondMaiaElo: 2200,
                useMoveHistory: true,
                gameAnalysisQuality: GameAnalysisQuality.fast,
                evaluator: (_) async => const StockfishReview(0, ''),
                maiaEvaluator: (_, _) async => null,
              ),
            ),
          );
          await tester.pumpAndSettle();
          tester.widget<cg.Chessboard>(find.byType(cg.Chessboard)).onMove!(
            dc.NormalMove.fromUci('c7c5'),
          );
          await tester.pumpAndSettle();
          final sourceState = tester.state(find.byType(ReviewPage));
          final before = await checkpointBytes();

          await openEditor(tester);
          var editor = tester.widget<cg.ChessboardEditor>(
            find.byType(cg.ChessboardEditor),
          );
          expect(editor.orientation, flipped ? dc.Side.black : dc.Side.white);
          await tester.tap(find.byKey(const ValueKey('board-editor-flip')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('editor-knight-white')));
          await tester.pumpAndSettle();
          editor = tester.widget<cg.ChessboardEditor>(
            find.byType(cg.ChessboardEditor),
          );
          // Edit by the real board's square gesture, retaining the selected tool.
          final white = editor.orientation == dc.Side.white;
          for (final square in [dc.Square.b1, dc.Square.a3]) {
            await tester.tapAt(
              tester.getTopLeft(find.byType(cg.ChessboardEditor)) +
                  Offset(
                    (white ? square.file + .5 : 7.5 - square.file) *
                        editor.size /
                        8,
                    (white ? 7.5 - square.rank : square.rank + .5) *
                        editor.size /
                        8,
                  ),
            );
            await tester.pumpAndSettle();
          }
          await tester.pumpAndSettle();
          editor = tester.widget<cg.ChessboardEditor>(
            find.byType(cg.ChessboardEditor),
          );
          final draft = cg.writeFen(editor.pieces);
          final editorState = tester.state(find.byType(BoardEditorPage));
          await tester.tap(find.byKey(const ValueKey('editor-analyze')));
          await tester.pumpAndSettle();
          final child = tester.widget<AnalysisBoardPage>(
            find.byType(AnalysisBoardPage),
          );
          expect(child.initialSession.positions.single.split(' ').first, draft);
          expect(child.initialFlipped, !flipped);
          expect(child.maiaElo, 1600);
          expect(child.secondMaiaElo, 2200);
          expect(child.useMoveHistory, isTrue);
          tester.widget<cg.Chessboard>(find.byType(cg.Chessboard)).onMove!(
            dc.NormalMove.fromUci('g1f3'),
          );
          await tester.pumpAndSettle();
          expect(await checkpointBytes(), before);
          expect(
            find.byType(BoardEditorPage, skipOffstage: false),
            findsOneWidget,
          );
          expect(
            find.byType(AnalysisBoardPage, skipOffstage: false),
            findsNWidgets(2),
          );
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.inactive,
          );
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          );
          await tester.pumpAndSettle();
          if (back == 'system') {
            await tester.binding.handlePopRoute();
          } else {
            await tester.tap(find.byTooltip('Back'));
          }
          await tester.pumpAndSettle();
          expect(tester.state(find.byType(BoardEditorPage)), same(editorState));
          editor = tester.widget<cg.ChessboardEditor>(
            find.byType(cg.ChessboardEditor),
          );
          expect(cg.writeFen(editor.pieces), draft);
          expect(editor.orientation, flipped ? dc.Side.white : dc.Side.black);
          expect(await checkpointBytes(), before);
          // The same draft can be analyzed repeatedly without replacing its source.
          await tester.tap(find.byKey(const ValueKey('editor-analyze')));
          await tester.pumpAndSettle();
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(tester.state(find.byType(ReviewPage)), same(sourceState));
          expect(await checkpointBytes(), before);
          expect(
            tester
                .widget<cg.Chessboard>(find.byType(cg.Chessboard))
                .orientation,
            flipped ? dc.Side.black : dc.Side.white,
          );
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpAndSettle();
        },
      );
    }
  }

  for (final system in [false, true]) {
    testWidgets('root Analysis exits without touching the game ($system)', (
      tester,
    ) async {
      final before = await checkpointBytes();
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (_) => AnalysisBoardPage(
                    initialSession: AnalysisSession.fromPgn('1. e4 *'),
                    maiaElo: 1600,
                    evaluator: (_) async => const StockfishReview(0, ''),
                    maiaEvaluator: (_, _) async => null,
                  ),
                ),
              ),
              child: const Text('Open analysis'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open analysis'));
      await tester.pumpAndSettle();
      if (system) {
        await tester.binding.handlePopRoute();
      } else {
        await tester.tap(find.byTooltip('Home'));
      }
      await tester.pumpAndSettle();
      expect(find.text('Open analysis'), findsOneWidget);
      expect(await checkpointBytes(), before);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
