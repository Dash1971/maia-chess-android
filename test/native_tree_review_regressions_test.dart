import 'package:flutter/material.dart';
import 'package:chessground/chessground.dart' as cg;
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/widget_actions.dart';
import 'fixtures/review_contract.dart' show flushReviewContent;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  for (final editable in [false, true]) {
    for (final action in ['Promote variation', 'Make main line']) {
      testWidgets(
        '$action follows editable line or retains actual game, editable=$editable',
        (tester) async {
          final tree = NativeTree.fromPgn('1. e4 (1. d4 d5) e5 2. Nf3 *');
          tree.playedPath = tree.playedPath.truncate(1);
          NativeTree? saved;
          await tester.pumpWidgetAndSettle(
            MaterialApp(
              home: ReviewPage(
                source: tree,
                playerIsWhite: true,
                editableMainline: editable,
                onHome: () => true,
                evaluator: (_) async => const StockfishReview(0, 'a2a3'),
                onContentSaved: (value) async {
                  saved = value.copy();
                },
              ),
            ),
          );
          await tester.ensureVisible(find.text('d4'));
          await tester.longPress(find.text('d4').hitTestable());
          await tester.pumpAndSettle();
          await tester.tapAndSettle(find.text(action));
          await flushReviewContent(tester);
          expect(saved, isNotNull);
          expect(saved!.playedPath.size, editable ? 2 : 1);
          expect(saved!.mainline.sanMoves, editable ? ['d4', 'd5'] : ['e4']);
          final reopened = NativeTree.fromJson(saved!.toJson());
          expect(reopened.mainline.sanMoves, saved!.mainline.sanMoves);
          expect(reopened.export(), contains('Nf3'));
          await tester.longPress(
            find.byKey(const ValueKey('next-move-button')),
          );
          await tester.pumpAndSettle();
          expect(saved!.playedPath.size, editable ? 2 : 1);
          expect(
            tester
                .widget<cg.Chessboard>(find.byType(cg.Chessboard))
                .controller
                .fen,
            saved!.root.nodeAt(saved!.playedPath).position.fen,
          );
          await tester.pumpWidgetAndSettle(const SizedBox.shrink());
        },
      );
    }
  }
}
