import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';

import 'fixtures/saved_game.dart';
import 'fixtures/immediate_maia_preferences.dart';
import 'fixtures/launch_game.dart';

void main() {
  setUp(() async {
    setImmediateMaiaPreferences({});
    await ActiveSessionStore.clear();
  });
  for (final (fen, result) in [
    ('7k/8/8/8/8/3Q4/P7/4K3 w - - 150 80', '1/2-1/2'),
    ('8/8/8/8/8/6k1/8/4r1K1 w - - 150 76', '0-1'),
  ]) {
    testWidgets('terminal starting FEN concludes immediately: $result', (
      tester,
    ) async {
      final maia = ControlledMaia();
      await tester.pumpWidget(
        MaterialApp(
          home: GamePage(
            startingFen: fen,
            startingSide: PlayerSide.white,
            startingTimePreset: TimePreset.blitz,
            maiaEvaluator: maia.call,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('game-conclusion-dialog')),
        findsOneWidget,
      );
      final saved = (await loadActiveSession())!;
      expect(savedGamePgn(saved), contains('[Result "$result"]'));
      expect(saved['clockPaused'], isTrue);
      expect(savedGameMoves(saved), isEmpty);
      expect(maia.requests, isEmpty);
      await disposeGame(tester);
    });
  }
}
