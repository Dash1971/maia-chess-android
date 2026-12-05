import 'dart:convert';

import 'package:chessground/chessground.dart' as cg;
import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/widget_actions.dart';
import 'fixtures/review_contract.dart';

const _pgn = '''
[Result "*"]

1. e4 {Root note} e5 {Played reply}
(1... c5 {Sicilian} 2. Nf3 {Parent move}
  (2. Nc3 \$1 {Nested move} Nc6 {Nested reply}
    (2... a6 \$6 {Separate alternative}) 3. f4 {Leaf note})
  d6 {Parent tail}) 2. Nf3 Nc6 *
''';

// Compare actual move paths and their notes, independent of line segmentation
// and sibling order. Promotion may reorder a tree but must not lose its nodes.
Map<String, Object> _nodes(String pgn) {
  final result = <String, Object>{};
  void walk(dc.PgnNode<dc.PgnNodeData> node, List<String> prefix) {
    for (final child in node.children) {
      final path = [...prefix, child.data.san];
      final key = path.join(' ');
      expect(result.containsKey(key), isFalse, reason: 'Duplicate path: $key');
      result[key] = {
        'comments': child.data.comments ?? const [],
        'startingComments': child.data.startingComments ?? const [],
        'nags': child.data.nags ?? const [],
      };
      walk(child, path);
    }
  }

  walk(dc.PgnGame.parsePgn(pgn).moves, []);
  return result;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'deleting an editable main-line move promotes the surviving sibling',
    (tester) async {
      var tree = NativeTree.fromPgn('1. e4 e5 2. Nf3 (2. Bc4 {Keep bishop}) *');
      await tester.pumpWidgetAndSettle(
        MaterialApp(
          home: ReviewPage(
            source: tree,
            playerIsWhite: true,
            onHome: () => true,
            evaluator: (_) async => const StockfishReview(0, ''),
            maiaEvaluator: (_, _) async => null,
            onContentSaved: (updated) async => tree = updated.copy(),
          ),
        ),
      );
      await tester.longPress(find.text('Nf3'));
      await tester.pumpAndSettle();
      await tester.tapAndSettle(find.text('Delete from here'));
      await flushReviewContent(tester);
      expect(tree.mainline.sanMoves, ['e4', 'e5', 'Bc4']);
      expect(AnalysisSession.fromPgn(tree.exportPlayed()).sanMoves, [
        'e4',
        'e5',
        'Bc4',
      ]);
      expect(NativeTree.fromJson(tree.toJson()).mainline.sanMoves, [
        'e4',
        'e5',
        'Bc4',
      ]);
      await tester.tapAndSettle(find.byKey(const ValueKey('next-move-button')));
      expect(
        tester.widget<cg.Chessboard>(find.byType(cg.Chessboard)).controller.fen,
        tree.root.nodeAt(tree.playedPath).position.fen,
      );
      expect(tree.exportPlayed(), contains('Keep bishop'));
    },
  );

  for (final action in ['Make main line', 'Promote variation']) {
    testWidgets(
      '$action on nested line preserves notes through editing and reopen',
      (tester) async {
        final original = AnalysisSession.fromPgn(_pgn);
        var tree = NativeTree.fromPgn(_pgn);
        var currentFen = dc.kInitialFEN;
        var revision = 0;

        Future<void> open() async {
          await tester.pumpWidgetAndSettle(
            MaterialApp(
              home: ReviewPage(
                key: ValueKey(revision++),
                source: tree,
                playerIsWhite: true,

                initialCurrentFen: currentFen,
                onHome: () => true,
                evaluator: (_) async => const StockfishReview(0, ''),
                maiaEvaluator: (_, _) async => null,
                onContentSaved: (variations) async {
                  tree = variations.copy();
                },
              ),
            ),
          );
        }

        Finder move(String san) => find.descendant(
          of: find.byKey(const ValueKey('analysis-move-list')),
          matching: find.text(san),
        );

        Future<void> edit(String san, String choice) async {
          await tester.ensureVisible(move(san));
          await tester.longPress(move(san));
          await tester.pumpAndSettle();
          await tester.tapAndSettle(find.text(choice));
          await flushReviewContent(tester);
          expect(tester.takeException(), isNull);
        }

        String export() => tree.export();

        await open();
        await edit('Nc3!', action);
        expect(_nodes(export()), _nodes(_pgn));
        final expectedMainline = action == 'Make main line'
            ? ['e4', 'c5', 'Nc3', 'Nc6', 'f4']
            : original.sanMoves;
        expect(AnalysisSession.fromPgn(export()).sanMoves, expectedMainline);
        expect(tree.mainline.sanMoves, expectedMainline);
        if (action == 'Promote variation') {
          await edit('Nc3!', action);
          expect(AnalysisSession.fromPgn(export()).sanMoves, [
            'e4',
            'c5',
            'Nc3',
            'Nc6',
            'f4',
          ]);
          expect(
            tree.mainline.sanMoves,
            AnalysisSession.fromPgn(export()).sanMoves,
          );
          expect(_nodes(export()), _nodes(_pgn));
        }

        await edit('a6?!', 'Delete from here');
        final expected = _nodes(_pgn)..remove('e4 c5 Nc3 a6');
        expect(_nodes(export()), expected);
        final selected = tester
            .widget<cg.Chessboard>(find.byType(cg.Chessboard))
            .controller
            .fen;
        currentFen = selected;
        expect(
          tester
              .widget<cg.Chessboard>(find.byType(cg.Chessboard))
              .controller
              .fen,
          selected,
        );
        final finalPgn = export();
        for (var reopen = 0; reopen < 4; reopen++) {
          tree = NativeTree.fromJson(
            Map<String, dynamic>.from(
              jsonDecode(jsonEncode(tree.toJson())) as Map,
            ),
          );
          await open();
          expect(export(), finalPgn);
          expect(
            tree.mainline.sanMoves,
            AnalysisSession.fromPgn(finalPgn).sanMoves,
          );
          expect(_nodes(export()), expected);
          expect(
            tester
                .widget<cg.Chessboard>(find.byType(cg.Chessboard))
                .controller
                .fen,
            selected,
          );
          expect(tester.takeException(), isNull);
        }
      },
    );
  }
}
