import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:maia_chess/l10n/app_localizations.dart';

import 'drill_board_interaction_test.dart'
    show DrillBoardFixture, DelayedDrillStore;
import 'drill_gamepage_parity_test.dart' show action;
import 'endgame_drill_controller_test.dart'
    show MemoryDrillStore, FixedPositions, policy;
import 'fixtures/immediate_maia_preferences.dart';

const size = Size(390, 844);
AppLocalizations strings(WidgetTester tester) =>
    AppLocalizations.of(tester.element(find.byType(EndgameDrillsPage)))!;

Future<void> failedMove(WidgetTester tester, DrillBoardFixture f) async {
  await f.move(tester, 'd3d4');
  await f.reply(tester, 'a7a6');
  f.store.fail = true;
  await f.move(tester, 'd4d5');
  expect(f.controller.problem, DrillProblem.storage);
}

void main() {
  for (final restored in [false, true]) {
    testWidgets(
      'opening variety never overrides drill sampling, restored=$restored',
      (tester) async {
        setImmediateMaiaPreferences({
          'maxOpeningVarietyV1': true,
          'temperatureV2': 0.4,
          'topPV2': 0.6,
        });
        final f = DrillBoardFixture(white: true);
        await f.mount(tester, size);
        try {
          if (restored) {
            final c = f.controller;
            await tester.binding.handlePopRoute();
            await tester.pumpAndSettle();
            await c.persistGame({
              ...c.gameRecord,
              'maiaSampling': const MaiaPlaySettings(
                temperature: 0.4,
                topP: 0.6,
                maxOpeningVariety: true,
              ).toJson(),
            }, c.attemptId!);
            await tester.tap(find.text(strings(tester).drillResume));
            await tester.pumpAndSettle();
          }
          await f.move(tester, 'd3d4');
          final value = f.controller.gameRecord['maiaSampling'] as Map;
          final settings = MaiaPlaySettings.restore(
            value,
            fallbackTemperature: 1,
            fallbackTopP: 1,
          );
          final profile = settings.forFen(f.controller.fen);
          expect(profile.temperature, 0.4);
          expect(profile.topP, 0.6);
          expect(profile.opening, false);
        } finally {
          await f.close(tester);
        }
      },
    );
  }

  for (final exit in ['back', 'home', 'save', 'new']) {
    testWidgets('successful save recovers the storage flag before $exit', (
      tester,
    ) async {
      setImmediateMaiaPreferences({});
      final f = DrillBoardFixture(white: true);
      await f.mount(tester, size);
      try {
        await failedMove(tester, f);
        f.store.fail = false;
        if (exit == 'back') {
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(find.byType(GamePage), findsNothing);
        } else if (exit == 'home') {
          await tester.tap(find.byKey(const ValueKey('game-home-button')));
          await tester.pumpAndSettle();
          expect(find.byType(GamePage), findsNothing);
        } else if (exit == 'save') {
          await action(tester, strings(tester).drillSaveGame);
          expect(f.store.archives.length, 1);
        } else {
          await tester.tap(find.byKey(const ValueKey('new-game-button')));
          await tester.pumpAndSettle();
          expect(f.controller.busy, true);
          f.maia.requests.last.$2.complete(policy());
          await tester.pumpAndSettle();
          expect(f.controller.moves, isEmpty);
        }
        expect(f.controller.problem, isNull);
      } finally {
        await f.close(tester);
      }
    });
  }

  testWidgets(
    'Back during persistent write failure retains the unsaved attempt in setup',
    (tester) async {
      setImmediateMaiaPreferences({});
      final f = DrillBoardFixture(white: true);
      await f.mount(tester, size);
      try {
        await failedMove(tester, f);
        final moves = List.of(f.controller.moves);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(GamePage), findsNothing);
        expect(f.controller.moves, moves);
        expect(
          find.byKey(const ValueKey('drill-storage-retry')),
          findsOneWidget,
        );
        f.store.fail = false;
        await tester.tap(find.byKey(const ValueKey('drill-storage-retry')));
        await tester.pumpAndSettle();
        expect((f.store.data!['game'] as Map)['uciMoves'], moves);
      } finally {
        await f.close(tester);
      }
    },
  );

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets(
      'Home warns only on actual save failure and permits cancel or leave in ${locale.languageCode}',
      (tester) async {
        setImmediateMaiaPreferences({});
        final f = DrillBoardFixture(white: true);
        await f.mount(tester, size, locale: locale);
        try {
          await failedMove(tester, f);
          final s = strings(tester);
          await tester.tap(find.byKey(const ValueKey('game-home-button')));
          await tester.pumpAndSettle();
          expect(find.text(s.drillLeaveUnsaved), findsOneWidget);
          await tester.tap(find.text(s.cancel));
          await tester.pumpAndSettle();
          expect(find.byType(GamePage), findsOneWidget);
          expect(f.controller.moves, ['d3d4', 'a7a6', 'd4d5']);
          await tester.tap(find.byKey(const ValueKey('game-home-button')));
          await tester.pumpAndSettle();
          await tester.tap(find.text(s.continueAction));
          await tester.pumpAndSettle();
          expect(find.byType(GamePage), findsNothing);
        } finally {
          await f.close(tester);
        }
      },
    );
  }

  for (final home in [false, true]) {
    testWidgets('Back cancels reset during its initial write, Home=$home', (
      tester,
    ) async {
      setImmediateMaiaPreferences({});
      final store = DelayedDrillStore();
      final f = DrillBoardFixture(white: true, storage: store);
      await f.mount(tester, size);
      try {
        await f.move(tester, 'd3d4');
        await f.reply(tester, 'a7a6');
        final id = f.controller.attemptId;
        final moves = List.of(f.controller.moves);
        final requests = f.maia.requests.length;
        final clocks = f.watches.length;
        final homeAction = tester
            .widget<IconButton>(find.byKey(const ValueKey('game-home-button')))
            .onPressed!;
        store.gate = Completer<void>();
        tester
            .widget<IconButton>(find.byKey(const ValueKey('new-game-button')))
            .onPressed!();
        await tester.pump();
        if (home) {
          // Simulate an already queued Home tap before the disabled UI paints.
          homeAction();
        } else {
          await tester.binding.handlePopRoute();
        }
        await tester.pump();
        store.gate!.complete();
        await tester.pumpAndSettle();
        expect(find.byType(GamePage), findsNothing);
        expect(f.controller.busy, false);
        expect(f.controller.attemptId, id);
        expect(f.controller.moves, moves);
        expect(store.data!['attemptId'], id);
        expect(f.maia.requests.length, requests);
        expect(f.watches.length, clocks);
      } finally {
        if (store.gate != null && !store.gate!.isCompleted) {
          store.gate!.complete();
        }
        await f.close(tester);
      }
    });
  }

  testWidgets('two reset taps cannot resume the old game during preparation', (
    tester,
  ) async {
    setImmediateMaiaPreferences({});
    final store = DelayedDrillStore();
    final f = DrillBoardFixture(white: true, storage: store);
    await f.mount(tester, size);
    try {
      await f.move(tester, 'd3d4');
      await f.reply(tester, 'a7a6');
      final watchCount = f.watches.length;
      store.gate = Completer<void>();
      final reset = tester
          .widget<IconButton>(find.byKey(const ValueKey('new-game-button')))
          .onPressed!;
      reset();
      reset();
      await tester.pump();
      store.gate!.complete();
      await tester.pumpAndSettle();
      expect(f.controller.busy, true);
      expect(
        tester
            .widget<IconButton>(find.byKey(const ValueKey('new-game-button')))
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<IconButton>(find.byKey(const ValueKey('game-actions-menu')))
            .onPressed,
        isNull,
      );
      expect(
        f.watches.length,
        watchCount,
        reason: 'Old clock must not restart',
      );
      f.maia.requests.last.$2.complete(policy());
      await tester.pumpAndSettle();
      expect(f.controller.moves, isEmpty);
    } finally {
      if (store.gate != null && !store.gate!.isCompleted) {
        store.gate!.complete();
      }
      if (f.maia.requests.isNotEmpty && !f.maia.requests.last.$2.isCompleted) {
        f.maia.requests.last.$2.complete(policy());
        await tester.pumpAndSettle();
      }
      await f.close(tester);
    }
  });

  for (final bad in ['variations', 'timePreset', 'elo']) {
    testWidgets(
      'failed GamePage restore of $bad never shows Home or writes a blank game',
      (tester) async {
        setImmediateMaiaPreferences({});
        final store = MemoryDrillStore();
        final prepare = EndgameDrillController(
          store: store,
          positions: FixedPositions(),
          evaluator: (_, _) async => policy(),
        );
        await prepare.newPosition(const DrillConfig(kind: EndgameKind.queen));
        prepare.dispose();
        final game = store.data!['game'] as Map;
        game[bad] = bad == 'variations' ? ['not-a-map'] : 'invalid';
        final original = jsonEncode(store.data), writes = store.writes;
        final c = EndgameDrillController(
          store: store,
          positions: FixedPositions(),
          evaluator: (_, _) async => policy(),
        );
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: EndgameDrillsPage(controller: c),
          ),
        );
        try {
          await tester.pumpAndSettle();
          await tester.tap(find.text(strings(tester).drillResume));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('home-analysis-board')),
            findsNothing,
          );
          expect(find.byType(GamePage), findsNothing);
          expect(
            find.byKey(const ValueKey('drill-storage-retry')),
            findsOneWidget,
          );
          await tester.tap(find.byKey(const ValueKey('drill-storage-retry')));
          await tester.pumpAndSettle();
          expect(jsonEncode(store.data), original);
          expect(store.writes, writes);
          if (find.text(strings(tester).drillResume).evaluate().isNotEmpty) {
            await tester.tap(find.text(strings(tester).drillResume));
            await tester.pumpAndSettle();
            expect(
              find.byKey(const ValueKey('home-analysis-board')),
              findsNothing,
            );
          }
        } finally {
          await tester.pumpWidget(const SizedBox());
          await tester.pump();
          c.dispose();
        }
      },
    );
  }

  for (final key in ['startedAt', 'seedId', 'recent']) {
    test(
      'corrupt $key never partially initializes a drill or wedges a new start',
      () async {
        setImmediateMaiaPreferences({});
        final store = MemoryDrillStore();
        final prepare = EndgameDrillController(
          store: store,
          positions: FixedPositions(),
          evaluator: (_, _) async => policy(),
        );
        await prepare.newPosition(const DrillConfig(kind: EndgameKind.queen));
        prepare.dispose();
        store.data![key] = key == 'startedAt' ? 'invalid' : 123;
        final c = EndgameDrillController(
          store: store,
          positions: FixedPositions(),
          evaluator: (_, _) async => policy(),
        );
        addTearDown(c.dispose);
        await c.restore();
        expect(c.hasAttempt, false);
        expect(c.attemptId, isNull);
        expect(
          await c.newPosition(const DrillConfig(kind: EndgameKind.queen)),
          true,
        );
        expect(c.busy, false);
      },
    );
  }

  test(
    'snapshot failure releases preparation and preserves the stored attempt',
    () async {
      setImmediateMaiaPreferences({});
      final store = MemoryDrillStore();
      final c = EndgameDrillController(
        store: store,
        positions: FixedPositions(),
        evaluator: (_, _) async => policy(),
      );
      addTearDown(c.dispose);
      await c.newPosition(const DrillConfig(kind: EndgameKind.queen));
      final original = jsonEncode(store.data);
      final date = c.startedAt;
      // Simulate the partial envelope that the previous restore implementation
      // could leave behind; preparation must still release its busy guard.
      c.startedAt = null;
      expect(
        await c.newPosition(const DrillConfig(kind: EndgameKind.queen)),
        false,
      );
      expect(c.busy, false);
      expect(c.problem, DrillProblem.storage);
      expect(jsonEncode(store.data), original);
      c.startedAt = date;
      expect(
        await c.newPosition(const DrillConfig(kind: EndgameKind.queen)),
        true,
      );
      expect(c.busy, false);
    },
  );
}
