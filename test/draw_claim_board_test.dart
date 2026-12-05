import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';

import 'fixtures/saved_game.dart';
import 'fixtures/pump_io.dart';
import 'fixtures/electronic_board.dart';
import 'fixtures/immediate_maia_preferences.dart';
import 'fixtures/launch_game.dart';
import 'fixtures/widget_actions.dart';

Future<void> _mountBoard(
  WidgetTester tester,
  SimulatedElectronicBoard board,
  ControlledMaia maia,
) async {
  await tester.pumpWidgetAndSettle(
    MaterialApp(
      home: GamePage(electronicBoardTransport: board, maiaEvaluator: maia.call),
    ),
  );
  await tester.openRecentGame();
  await pumpUntil(
    tester,
    () => find.byKey(const ValueKey('game-board')).evaluate().isNotEmpty,
    reason: 'The saved physical game did not finish restoring',
  );
}

void main() {
  for (final accept in [false, true]) {
    testWidgets('physical Maia claim waits for confirmation; accept=$accept', (
      tester,
    ) async {
      setImmediateMaiaPreferences({});
      await ActiveSessionStore.clear();
      const fen = '7k/8/8/8/8/3Q4/P7/4K3 b - - 99 50';
      final board = SimulatedElectronicBoard()..connectFen = fen;
      final maia = ControlledMaia();
      await ActiveSessionStore.save({
        ...gameRecord(
          pgn: AnalysisSession.fromFen(fen).pgn,
          preset: 'unlimited',
        ),
        'electronicBoard': 'chessnut-go',
      });
      await _mountBoard(tester, board, maia);
      await board.connect();
      await tester.pumpAndSettle();
      expect(maia.requests.length, 1);
      maia.reply('h8g8');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('draw-claim-dialog')), findsNothing);
      expect(
        (await loadActiveSession())!['pendingPhysicalMaiaMove'],
        'h8g8',
      );
      final after = dc.Chess.fromSetup(dc.Setup.parseFen(fen))
          .play(dc.NormalMove.fromUci('h8g8'));
      board.position(after.fen);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('draw-claim-dialog')), findsOneWidget);
      await tester.tapAndSettle(
        find.widgetWithText(
          accept ? FilledButton : TextButton,
          accept ? 'Claim a draw' : 'Continue',
        ),
      );
      var saved = (await loadActiveSession())!;
      expect(saved['pendingPhysicalMaiaMove'], isNull);
      expect(saved['forcedResult'], accept ? '1/2-1/2' : null);
      expect(savedGameMoves(saved), ['h8g8']);
      expect(maia.requests.length, 1);
      if (!accept) {
        board.position(after.play(dc.NormalMove.fromUci('a2a3')).fen);
        await tester.pumpAndSettle();
        saved = (await loadActiveSession())!;
        expect(savedGameMoves(saved), ['h8g8', 'a2a3']);
        expect(maia.requests.length, 2);
      }
      await disposeGame(tester);
      await board.close();
    });
  }
  testWidgets(
    'stale claim menu waits for pending physical move, claim remains available',
    (tester) async {
      setImmediateMaiaPreferences({});
      await ActiveSessionStore.clear();
      const fen = '7k/8/8/8/8/3Q4/P7/4K3 b - - 100 50';
      final board = SimulatedElectronicBoard()..connectFen = fen;
      final maia = ControlledMaia();
      await ActiveSessionStore.save({
        ...gameRecord(
          pgn: AnalysisSession.fromFen(fen).pgn,
          preset: 'unlimited',
        ),
        'electronicBoard': 'chessnut-go',
      });
      await _mountBoard(tester, board, maia);
      expect(maia.requests, isEmpty);
      await board.connect();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('draw-claim-dialog')), findsOneWidget);
      expect(maia.requests, isEmpty);
      await tester.tapAndSettle(find.widgetWithText(TextButton, 'Continue'));
      expect(maia.requests.length, 1);
      await tester.tapAndSettle(
        find.byKey(const ValueKey('game-actions-menu')),
      );
      expect(find.widgetWithText(ListTile, 'Claim a draw'), findsOneWidget);
      maia.reply('h8g8');
      await tester.pumpAndSettle();
      await tester.tapAndSettle(find.widgetWithText(ListTile, 'Claim a draw'));
      expect(find.byKey(const ValueKey('draw-claim-dialog')), findsNothing);
      var saved = (await loadActiveSession())!;
      expect(saved['pendingPhysicalMaiaMove'], 'h8g8');
      expect(saved['clockPaused'], isFalse);
      final after = dc.Chess.fromSetup(dc.Setup.parseFen(fen))
          .play(dc.NormalMove.fromUci('h8g8'));
      board.position(after.fen);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('draw-claim-dialog')), findsNothing);
      await tester.tapAndSettle(
        find.byKey(const ValueKey('game-actions-menu')),
      );
      await tester.tapAndSettle(find.widgetWithText(ListTile, 'Claim a draw'));
      await tester.tapAndSettle(
        find.widgetWithText(FilledButton, 'Claim a draw'),
      );
      saved = (await loadActiveSession())!;
      expect(saved['forcedResult'], '1/2-1/2');
      expect(saved['pendingPhysicalMaiaMove'], isNull);
      expect(maia.requests.length, 1);
      await disposeGame(tester);
      await board.close();
    },
  );
}
