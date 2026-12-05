import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/l10n/app_localizations.dart';
import 'package:maia_chess/main.dart';

import 'drill_board_interaction_test.dart' show DrillBoardFixture, rotated;
import 'endgame_drill_controller_test.dart' show policy;
import 'fixtures/immediate_maia_preferences.dart';
import 'fixtures/widget_actions.dart';

const mateRoot = '7k/8/8/4K1Q1/8/8/8/8 w - - 0 1';

Future<void> finish(WidgetTester tester, DrillBoardFixture f) async {
  await f.move(tester, 'e5f6');
  await f.reply(tester, 'h8h7');
  f.board(tester).onMove!(dc.NormalMove.fromUci(rotated('g5g7', f.white)));
  // Process result persistence and the post-frame dialog without advancing time.
  for (var i = 0; i < 10; i++) {
    await tester.pump();
    if (find
        .byKey(const ValueKey('game-conclusion-dialog'))
        .evaluate()
        .isNotEmpty) {
      break;
    }
  }
  expect(find.byKey(const ValueKey('game-conclusion-dialog')), findsOneWidget);
  expect(f.controller.finished, true);
}

AppLocalizations strings(WidgetTester tester) =>
    AppLocalizations.of(tester.element(find.byType(EndgameDrillsPage)))!;
Finder dialogAction(String label) => find.descendant(
  of: find.byKey(const ValueKey('game-conclusion-dialog')),
  matching: find.text(label),
);

void main() {
  for (final white in [true, false]) {
    testWidgets(
      'actions appear at 1.5s and ignore rapid/held board taps; white=$white',
      (tester) async {
        setImmediateMaiaPreferences({});
        final f = DrillBoardFixture(white: white, rootFen: mateRoot);
        await f.mount(tester, const Size(390, 844));
        final semantics = tester.ensureSemantics();
        try {
          await finish(tester, f);
          final s = strings(tester), owner = f.controller.attemptId;
          expect(find.textContaining(s.drillMoveCount(2)), findsOneWidget);
          expect(find.byIcon(Icons.emoji_events_outlined), findsOneWidget);
          final menu = dialogAction(s.drillReturnToMenu);
          for (var i = 0; i < 7; i++) {
            expect(menu.hitTestable(), findsNothing);
            expect(
              dialogAction(s.drillNewPosition).hitTestable(),
              findsNothing,
            );
            await tester.tapAt(tester.getCenter(menu));
            await tester.pump(const Duration(milliseconds: 200));
            expect(
              find.byKey(const ValueKey('game-conclusion-dialog')),
              findsOneWidget,
            );
            expect(f.controller.attemptId, owner);
            expect(f.store.archives, isEmpty);
          }
          await tester.pump(const Duration(milliseconds: 99));
          expect(menu.hitTestable(), findsNothing);
          final pointer = await tester.startGesture(tester.getCenter(menu));
          await tester.pump(const Duration(milliseconds: 1));
          await tester.pump();
          expect(menu.hitTestable(), findsOneWidget);
          await pointer.up();
          await tester.pump();
          expect(f.controller.attemptId, owner);
          expect(find.byType(GamePage), findsOneWidget);
          expect(f.controller.finished, true);
          // A fresh, deliberate tap now works.
          await tester.tapAndSettle(menu);
          expect(find.byType(GamePage), findsNothing);
          expect(find.byKey(const ValueKey('start-drill')), findsOneWidget);
          expect(find.byType(AlertDialog), findsNothing);
        } finally {
          semantics.dispose();
          await f.close(tester);
        }
      },
    );
    for (final afterReveal in [false, true]) {
      testWidgets(
        'outside tap reveals final board without acting; white=$white, revealed=$afterReveal',
        (tester) async {
          setImmediateMaiaPreferences({});
          final f = DrillBoardFixture(white: white, rootFen: mateRoot);
          await f.mount(tester, const Size(390, 844));
          try {
            await finish(tester, f);
            final owner = f.controller.attemptId;
            final fen = f.controller.fen;
            final moves = List<String>.of(f.controller.moves);
            if (afterReveal) {
              await tester.pump(const Duration(milliseconds: 1500));
            }
            // Finish only the route animation, keeping early dismissal before
            // the reveal timer. The barrier lies outside the result card.
            await tester.pump(const Duration(milliseconds: 300));
            await tester.tapAt(const Offset(1, 1));
            await tester.pumpAndSettle();
            expect(find.byType(AlertDialog), findsNothing);
            expect(find.byType(GamePage), findsOneWidget);
            expect(find.byKey(const ValueKey('game-board')), findsOneWidget);
            expect(f.controller.attemptId, owner);
            expect(f.controller.fen, fen);
            expect(f.controller.moves, moves);
            expect(f.controller.finished, true);
            expect(f.store.archives, isEmpty);
            // Dismissing early cancels the reveal; no late callback reopens it.
            await tester.pump(const Duration(seconds: 2));
            expect(find.byType(AlertDialog), findsNothing);
            expect(tester.takeException(), isNull);
          } finally {
            await f.close(tester);
          }
        },
      );
    }
  }

  for (final choice in ['retry', 'new', 'analysis', 'save', 'menu']) {
    testWidgets('grouped result action $choice uses existing drill flow', (
      tester,
    ) async {
      setImmediateMaiaPreferences({});
      final f = DrillBoardFixture(white: true, rootFen: mateRoot);
      await f.mount(tester, const Size(390, 844));
      try {
        await finish(tester, f);
        final s = strings(tester), previous = f.controller.attemptId;
        await tester.pump(const Duration(milliseconds: 1500));
        await tester.pumpAndSettle();
        final label = switch (choice) {
          'retry' => s.retry,
          'new' => s.drillNewPosition,
          'analysis' => s.analysisBoard,
          'save' => s.drillSaveGame,
          _ => s.drillReturnToMenu,
        };
        await tester.ensureVisible(dialogAction(label));
        await tester.tapAndSettle(dialogAction(label));
        if (choice == 'retry' || choice == 'new') {
          for (final request in f.maia.requests) {
            if (!request.$2.isCompleted) request.$2.complete(policy());
          }
          await tester.pumpAndSettle();
          expect(f.controller.attemptId, isNot(previous));
          expect(f.controller.finished, false);
          expect(f.controller.waitingForFirstMove, true);
          expect(f.controller.remainingMillis, 30000);
          expect(f.store.archives, isEmpty);
        } else if (choice == 'analysis') {
          expect(find.byType(ReviewPage), findsOneWidget);
        } else if (choice == 'save') {
          expect(f.store.archives, hasLength(1));
          expect(f.controller.finished, true);
        } else {
          expect(find.byType(GamePage), findsNothing);
          expect(find.byType(AlertDialog), findsNothing);
        }
      } finally {
        await f.close(tester);
      }
    });
  }

  testWidgets(
    'leaving during the pause cannot reveal actions on a later screen',
    (tester) async {
      setImmediateMaiaPreferences({});
      final f = DrillBoardFixture(white: true, rootFen: mateRoot);
      await f.mount(tester, const Size(390, 844), asRoute: true);
      await finish(tester, f);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(GamePage), findsNothing);
      await f.close(tester);
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
    },
  );

  for (final home in [true, false]) {
    testWidgets(
      'setup Home returns to root; Android Back returns one route: home=$home',
      (tester) async {
        setImmediateMaiaPreferences({});
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (context) => Scaffold(
                        body: TextButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const EndgameDrillsPage(),
                            ),
                          ),
                          child: const Text('Open drills'),
                        ),
                      ),
                    ),
                  ),
                  child: const Text('Home root'),
                ),
              ),
            ),
          ),
        );
        await tester.tapAndSettle(find.text('Home root'));
        await tester.tapAndSettle(find.text('Open drills'));
        expect(find.byType(BackButton), findsNothing);
        final button = find.byKey(const ValueKey('drill-setup-home'));
        expect(
          find.descendant(
            of: button,
            matching: find.byIcon(Icons.home_outlined),
          ),
          findsOneWidget,
        );
        if (home) {
          await tester.tap(button);
        } else {
          await tester.binding.handlePopRoute();
        }
        await tester.pumpAndSettle();
        expect(find.text(home ? 'Home root' : 'Open drills'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
      },
    );
  }

  for (final locale in AppLocalizations.supportedLocales) {
    for (final size in [
      const Size(320, 640),
      const Size(844, 390),
      const Size(1024, 768),
    ]) {
      testWidgets(
        'result layout fits $locale $size at 200% with accessible actions',
        (tester) async {
          setImmediateMaiaPreferences({});
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final f = DrillBoardFixture(white: true, rootFen: mateRoot);
          await f.mount(tester, size, locale: locale);
          try {
            await finish(tester, f);
            final s = strings(tester);
            await tester.pump(const Duration(milliseconds: 1500));
            await tester.pumpAndSettle();
            final dialog = tester.getRect(
              find.byKey(const ValueKey('game-conclusion-dialog')),
            );
            expect(dialog.left, greaterThanOrEqualTo(0));
            expect(dialog.right, lessThanOrEqualTo(size.width));
            expect(dialog.bottom, lessThanOrEqualTo(size.height));
            for (final label in [
              s.retry,
              s.drillNewPosition,
              s.analysisBoard,
              s.drillSaveGame,
              s.drillReturnToMenu,
            ]) {
              await tester.ensureVisible(dialogAction(label));
              await tester.pumpAndSettle();
              expect(dialogAction(label).hitTestable(), findsOneWidget);
              expect(tester.takeException(), isNull);
            }
          } finally {
            await f.close(tester);
          }
        },
      );
    }
  }
}
