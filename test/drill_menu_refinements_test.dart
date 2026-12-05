import 'fixtures/view.dart';

import 'dart:math';

import 'package:chessground/chessground.dart' as cg;

import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/l10n/app_localizations.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'endgame_drill_controller_test.dart'
    show MemoryDrillStore, FixedPositions, policy, checkpoint, queenRoot;
import 'drill_board_interaction_test.dart' show DrillBoardFixture;
import 'drill_gamepage_parity_test.dart' show action;
import 'fixtures/immediate_maia_preferences.dart';
import 'fixtures/widget_actions.dart';

void main() {
  test('menu order and first-use time defaults', () {
    expect(EndgameKind.values.map((k) => k.name), [
      'pawnWin',
      'pawnDraw',
      'queen',
      'queenPieces',
      'twoQueens',
      'twoQueensPieces',
      'twoPawns',
      'queenRook',
      'twoRooks',
      'rook',
      'rookPawn',
      'rookThreePawns',
      'bishops',
      'bishopKnight',
      'lucena',
      'philidor',
    ]);
    expect(EndgameKind.values.map((k) => k.defaultSeconds), [
      30,
      30,
      10,
      10,
      10,
      10,
      30,
      10,
      10,
      10,
      30,
      30,
      60,
      60,
      60,
      60,
    ]);
  });

  for (final kind in [EndgameKind.queenPieces, EndgameKind.twoQueensPieces]) {
    for (final noPawns in [false, true]) {
      test(
        '${kind.name}: own spare material, both colors, safe fresh starts ignore legacy noPawns=$noPawns',
        () {
          final positions = EndgamePositions(random: Random(1729));
          final recent = <String>[];
          final colors = <bool>{}, seen = <String>{};
          for (var i = 0; i < 2500; i++) {
            final start = positions.choose(kind, noPawns: noPawns);
            expect(validEndgameStart(start.fen), true);
            colors.add(start.playerWhite);
            final canonical = canonicalEndgameFen(start.fen);
            expect(recent, isNot(contains(canonical)));
            recent.add(canonical);
            if (recent.length > 16) recent.removeAt(0);
            seen.add(canonical);
            final p = dc.Chess.fromSetup(dc.Setup.parseFen(start.fen));
            final own = start.playerWhite ? p.board.white : p.board.black;
            final opponent = start.playerWhite ? p.board.black : p.board.white;
            expect(opponent.size, 1); // Only Maia's king.
            expect(
              p.board.queens.intersect(own).size,
              kind == EndgameKind.queenPieces ? 1 : 2,
            );
            expect(p.board.bishops.intersect(own).size, 1);
            expect(p.board.knights.intersect(own).size, 1);
            expect(p.board.pawns.intersect(own).size, 2);
            expect(EndgamePositions.variant(kind, noPawns), 'pieces-pawns');
            final king = p.board.kingOf(
              start.playerWhite ? dc.Side.black : dc.Side.white,
            )!;
            for (final square in p.board.queens.squares) {
              expect(
                max(
                  (square.file - king.file).abs(),
                  (square.rank - king.rank).abs(),
                ),
                greaterThan(1),
              );
            }
            for (final pawn in p.board.pawns.squares) {
              expect(pawn.rank, inInclusiveRange(1, 6));
            }
          }
          expect(colors, {true, false});
          expect(seen.length, greaterThan(480));
        },
      );
    }
  }

  test(
    'with-pieces generation failure is bounded and retains recent starts',
    () {
      final random = BlockedRandom();
      final positions = EndgamePositions(random: random)
        ..recent.add('retained');
      expect(
        () => positions.choose(EndgameKind.queenPieces, noPawns: false),
        throwsStateError,
      );
      expect(random.calls, lessThanOrEqualTo(512));
      expect(positions.recent, ['retained']);
    },
  );

  Future<void> mount(
    WidgetTester tester,
    EndgameDrillController c, {
    Locale locale = const Locale('en'),
    double scale = 1,
  }) async {
    setTestView(tester, const Size(320, 640));
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => EndgameDrillsPage(controller: c),
                ),
              ),
              child: const Text('Open drills'),
            ),
          ),
        ),
      ),
    );
    await tester.tapAndSettle(find.text('Open drills'));
  }

  EndgameDrillController controller(MemoryDrillStore store) =>
      EndgameDrillController(
        store: store,
        positions: FixedPositions(),
        evaluator: (_, _) async => policy(),
      );

  for (final finished in [false, true]) {
    testWidgets('Home reentry opens menu, finished=$finished', (tester) async {
      setImmediateMaiaPreferences({});
      final store = MemoryDrillStore()
        ..data = finished
            ? checkpoint(
                const DrillConfig(kind: EndgameKind.queen),
                '7k/5K2/6Q1/8/8/8/8/8 w - - 0 1',
                moves: ['g6g7'],
              )
            : checkpoint(const DrillConfig(kind: EndgameKind.queen), queenRoot);
      final c = controller(store);
      await mount(tester, c);
      expect(c.finished, finished);
      final s = AppLocalizations.of(
        tester.element(find.byType(EndgameDrillsPage)),
      )!;
      for (var entry = 0; entry < 2; entry++) {
        expect(find.byType(GamePage), findsNothing);
        expect(find.byKey(const ValueKey('start-drill')), findsOneWidget);
        expect(
          find.text(s.drillResume),
          finished ? findsNothing : findsOneWidget,
        );
        expect(store.archives, isEmpty);
        if (entry == 0) {
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          await tester.tapAndSettle(find.text('Open drills'));
        }
      }
      if (!finished) {
        await tester.ensureVisible(find.text(s.drillResume));
        await tester.tapAndSettle(find.text(s.drillResume));
        expect(find.byType(GamePage), findsOneWidget);
        expect(c.start!.fen, queenRoot);
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      c.dispose();
    });
  }

  testWidgets('completed drill returns to menu without saving or replaying', (
    tester,
  ) async {
    setImmediateMaiaPreferences({});
    final f = DrillBoardFixture(white: true);
    await f.mount(tester, const Size(390, 844), asRoute: true);
    try {
      final s = AppLocalizations.of(tester.element(find.byType(GamePage)))!;
      await action(tester, s.resign);
      await tester.tapAndSettle(find.widgetWithText(FilledButton, s.resign));
      await tester.pump(const Duration(milliseconds: 1600));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('game-conclusion-dialog')),
        findsOneWidget,
      );
      expect(find.text(s.drillReturnToMenu), findsOneWidget);
      await tester.tapAndSettle(find.text(s.drillReturnToMenu));
      expect(find.byType(GamePage), findsNothing);
      expect(find.byKey(const ValueKey('start-drill')), findsOneWidget);
      expect(find.text(s.drillResume), findsNothing);
      expect(f.store.archives, isEmpty);
      expect(f.controller.finished, true);
      expect(find.byType(AlertDialog), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tapAndSettle(find.text('Open drills'));
      expect(find.byType(GamePage), findsNothing);
      expect(find.byKey(const ValueKey('start-drill')), findsOneWidget);
    } finally {
      await f.close(tester);
    }
  });

  testWidgets(
    'larger selector, no with-pieces pawn option, and saved custom times survive',
    (tester) async {
      setImmediateMaiaPreferences({
        'endgameDrillSettingsV1': '{"kind":"queen","noPawns":true,"withPiecesPawns":false,"times":{"queen":{"preset":"custom","seconds":17,"increment":2}}}',
      });
      final c = controller(MemoryDrillStore());
      await mount(tester, c);
      final finder = find.byType(DropdownButtonFormField<EndgameKind>);
      expect(tester.getSize(finder).height, greaterThanOrEqualTo(64));
      expect(
        tester
            .widget<DropdownButtonFormField<String>>(
              find.byType(DropdownButtonFormField<String>),
            )
            .initialValue,
        'custom',
      );
      for (final kind in [
        EndgameKind.queenPieces,
        EndgameKind.twoQueensPieces,
      ]) {
        tester.widget<DropdownButtonFormField<EndgameKind>>(finder).onChanged!(
          kind,
        );
        await tester.pump();
        expect(find.byType(SwitchListTile), findsNothing);
        expect(
          tester
              .widget<DropdownButtonFormField<String>>(
                find.byType(DropdownButtonFormField<String>),
              )
              .initialValue,
          '10',
        );
      }
      tester.widget<DropdownButtonFormField<EndgameKind>>(finder).onChanged!(
        EndgameKind.queen,
      );
      await tester.pump();
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        false,
      );
      expect(
        tester
            .widget<DropdownButtonFormField<String>>(
              find.byType(DropdownButtonFormField<String>),
            )
            .initialValue,
        'custom',
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      c.dispose();
    },
  );

  for (final kind in [EndgameKind.queenPieces, EndgameKind.twoQueensPieces]) {
    testWidgets(
      '${kind.name} uses GamePage and recovers its exact material and clocks',
      (tester) async {
        setImmediateMaiaPreferences({
          'endgameDrillSettingsV1':
              '{"kind":"queen","noPawns":true,"withPiecesPawns":false}',
        });
        final store = MemoryDrillStore();
        final c = EndgameDrillController(
          store: store,
          positions: EndgamePositions(random: Random(123)),
          evaluator: (_, _) async => policy(),
        );
        await mount(tester, c);
        tester
            .widget<DropdownButtonFormField<EndgameKind>>(
              find.byType(DropdownButtonFormField<EndgameKind>),
            )
            .onChanged!(kind);
        await tester.pump();
        final button = find.byKey(const ValueKey('start-drill'));
        await tester.ensureVisible(button);
        await tester.tapAndSettle(button);
        expect(find.byType(GamePage), findsOneWidget);
        expect(find.byType(cg.Chessboard), findsOneWidget);
        expect(c.config!.seconds, 10);
        expect(c.config!.noPawns, false);
        final start = dc.Chess.fromSetup(dc.Setup.parseFen(c.start!.fen));
        final own = c.playerWhite ? start.board.white : start.board.black;
        expect(start.board.pawns.intersect(own).size, 2);
        expect(find.byType(SwitchListTile), findsNothing);
        expect(c.maiaRemainingMillis, 40000);
        expect(c.remainingMillis, 10000);
        expect(c.waitingForFirstMove, true);
        final fen = c.start!.fen, color = c.playerWhite;
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        final s = AppLocalizations.of(
          tester.element(find.byType(EndgameDrillsPage)),
        )!;
        await tester.ensureVisible(find.text(s.drillResume));
        await tester.tapAndSettle(find.text(s.drillResume));
        expect(find.byType(GamePage), findsOneWidget);
        expect(c.start!.fen, fen);
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        c.dispose();
        final recovered = EndgameDrillController(store: store);
        await recovered.restore();
        expect(recovered.problem, isNull);
        expect(recovered.config!.kind, kind);
        expect(recovered.start!.fen, fen);
        expect(recovered.playerWhite, color);
        expect(recovered.maiaRemainingMillis, 40000);
        expect(recovered.remainingMillis, 10000);
        expect(store.archives, isEmpty);
        recovered.dispose();
      },
    );
  }

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets(
      'technique and practice tips fit ${locale.languageCode} at 200%',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final c = controller(MemoryDrillStore());
        await mount(tester, c, locale: locale, scale: 2);
        final s = AppLocalizations.of(
          tester.element(find.byType(EndgameDrillsPage)),
        )!;
        for (final kind in EndgameKind.values) {
          tester
              .widget<DropdownButtonFormField<EndgameKind>>(
                find.byType(DropdownButtonFormField<EndgameKind>),
              )
              .onChanged!(kind);
          await tester.pump();
          expect(find.text(kind.technique(s)), findsOneWidget);
          expect(find.byKey(const ValueKey('drill-technique')), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
        final selector = find.byType(DropdownButtonFormField<EndgameKind>);
        await tester.ensureVisible(selector);
        await tester.tapAndSettle(selector);
        final choice = find.text(s.drillTwoQueensPieces);
        final menuScroll = find.byType(Scrollable).last;
        // Variable-height native dropdowns may open at different offsets.
        // Begin at the top, then exercise a real scroll to the longer new name.
        tester.state<ScrollableState>(menuScroll).position.jumpTo(0);
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          choice,
          150,
          scrollable: menuScroll,
          maxScrolls: 30,
        );
        await tester.pumpAndSettle();
        await Scrollable.ensureVisible(tester.element(choice), alignment: 0.5);
        await tester.pumpAndSettle();
        expect(choice.hitTestable(), findsOneWidget);
        await tester.tapAndSettle(choice);
        expect(
          tester
              .widget<DropdownButtonFormField<EndgameKind>>(selector)
              .initialValue,
          EndgameKind.twoQueensPieces,
        );
        expect(tester.takeException(), isNull);
        await tester.tapAndSettle(
          find.byKey(const ValueKey('drill-practice-tips')),
        );
        expect(find.text(s.drillPracticeMaster), findsOneWidget);
        expect(find.text(s.drillPracticeRepetition), findsOneWidget);
        expect(find.text(s.drillPracticePremoves), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        c.dispose();
      },
    );
  }
}

// A source that never places the kings far enough apart to accept a root.
class BlockedRandom implements Random {
  int calls = 0;
  @override
  int nextInt(int max) {
    calls++;
    return 0;
  }

  @override
  bool nextBool() => false;
  @override
  double nextDouble() => 0;
}
