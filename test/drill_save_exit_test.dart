import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';

import 'drill_board_interaction_test.dart' show DrillBoardFixture;
import 'drill_gamepage_parity_test.dart'
    show action, resignDrill, saveFromResult;
import 'drill_review_boundary_test.dart' show failedMove, strings, size;
import 'endgame_drill_controller_test.dart' show MemoryDrillStore;
import 'fixtures/immediate_maia_preferences.dart';
import 'fixtures/widget_actions.dart';

class ArchiveFailingStore extends MemoryDrillStore {
  bool failArchive = false;
  @override
  Future<void> archive(String id, Map<String, Object?> data) async {
    if (failArchive) throw const FileSystemException('archive full');
    await super.archive(id, data);
  }
}

class SummaryCapture extends SamplingCapture {
  final summaries = <Map<String, Object?>>[];
  @override
  bool get hasStorage => true;
  @override
  void updateGame(String gameId, Map<String, Object?> summary) =>
      summaries.add(Map.of(summary));
}

void main() {
  for (final checkpoint in [false, true]) {
    for (final setup in [false, true]) {
      testWidgets(
        'Save retry completes Recent games write: checkpoint=$checkpoint setup=$setup',
        (tester) async {
          setImmediateMaiaPreferences({});
          final store = ArchiveFailingStore();
          final f = DrillBoardFixture(white: true, storage: store);
          await f.mount(tester, size);
          try {
            await f.move(tester, 'd3d4');
            await f.reply(tester, 'a7a6');
            final s = strings(tester);
            await resignDrill(tester);
            store.fail = checkpoint;
            store.failArchive = !checkpoint;
            await saveFromResult(tester);
            expect(store.archives, isEmpty);
            if (setup) {
              await tester.binding.handlePopRoute();
              await tester.pumpAndSettle();
            }
            // A failed retry must leave the requested archive pending.
            await tester.tapAndSettle(
              setup
                  ? find.byKey(const ValueKey('drill-storage-retry'))
                  : find.text(s.retry),
            );
            expect(store.archives, isEmpty);
            expect(f.controller.problem, DrillProblem.storage);
            store.fail = false;
            store.failArchive = false;
            await tester.tapAndSettle(
              setup
                  ? find.byKey(const ValueKey('drill-storage-retry'))
                  : find.text(s.retry),
            );
            expect(store.archives, hasLength(1));
            expect(store.archives.values.single['pgn'], contains('Qd4'));
            expect(store.archives.values.single['pgn'], contains('a6'));
            expect(f.controller.problem, isNull);
            expect(find.text(s.drillSaved), findsOneWidget);
          } finally {
            await f.close(tester);
          }
        },
      );
    }
  }

  for (final appBar in [false, true]) {
    for (final recovered in [false, true]) {
      testWidgets(
        'second Back protects unsaved moves, recovered=$recovered appBar=$appBar',
        (tester) async {
          setImmediateMaiaPreferences({});
          final f = DrillBoardFixture(white: true);
          await f.mount(tester, size, asRoute: true);
          try {
            await failedMove(tester, f);
            final s = strings(tester);
            final moves = List.of(f.controller.moves);
            await tester.binding.handlePopRoute();
            await tester.pumpAndSettle();
            expect(find.byType(GamePage), findsNothing);
            f.store.fail = !recovered;
            Future<void> leaveSetup() async {
              if (appBar) {
                await tester.tap(
                  find.byKey(const ValueKey('drill-setup-home')),
                );
              } else {
                await tester.binding.handlePopRoute();
              }
            }

            await leaveSetup();
            await tester.pumpAndSettle();
            if (!recovered) {
              expect(find.text(s.drillLeaveUnsaved), findsOneWidget);
              await tester.tapAndSettle(find.text(s.cancel));
              expect(find.byType(EndgameDrillsPage), findsOneWidget);
              expect(f.controller.moves, moves);
              await leaveSetup();
              await tester.pumpAndSettle();
              await tester.tapAndSettle(find.text(s.continueAction));
            } else {
              expect((f.store.data!['game'] as Map)['uciMoves'], moves);
              expect(find.text(s.drillLeaveUnsaved), findsNothing);
            }
            expect(find.byType(EndgameDrillsPage), findsNothing);
            expect(find.text('Open drills'), findsOneWidget);
          } finally {
            await f.close(tester);
          }
        },
      );
    }
  }

  testWidgets('archive-only failure does not warn about losing saved moves', (
    tester,
  ) async {
    setImmediateMaiaPreferences({});
    final store = ArchiveFailingStore();
    final f = DrillBoardFixture(white: true, storage: store);
    await f.mount(tester, size, asRoute: true);
    try {
      await f.move(tester, 'd3d4');
      await f.reply(tester, 'a7a6');
      final s = strings(tester);
      await resignDrill(tester);
      store.failArchive = true;
      await saveFromResult(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text(s.drillLeaveUnsaved), findsNothing);
      expect(find.byType(EndgameDrillsPage), findsNothing);
      expect((store.data!['game'] as Map)['uciMoves'], ['d3d4', 'a7a6']);
      expect(store.archives, isEmpty);
    } finally {
      await f.close(tester);
    }
  });

  testWidgets(
    'Analysis Home respects cancellation after a failed completed-drill write',
    (tester) async {
      setImmediateMaiaPreferences({});
      final f = DrillBoardFixture(white: true);
      await f.mount(tester, size, asRoute: true);
      try {
        final s = strings(tester);
        await action(tester, s.resign);
        f.store.fail = true;
        await tester.tapAndSettle(find.widgetWithText(TextButton, s.yes));
        await tester.pump(const Duration(milliseconds: 1600));
        await tester.pumpAndSettle();
        await tester.tapAndSettle(find.text(s.analysisBoard));
        expect(find.byType(ReviewPage), findsOneWidget);
        await tester.tapAndSettle(find.byTooltip(s.home));
        expect(find.text(s.drillLeaveUnsaved), findsOneWidget);
        await tester.tapAndSettle(find.text(s.cancel));
        expect(find.byType(ReviewPage), findsOneWidget);
        expect(
          find.byType(EndgameDrillsPage, skipOffstage: false),
          findsOneWidget,
        );
        await tester.tapAndSettle(find.byTooltip(s.home));
        await tester.tapAndSettle(find.text(s.continueAction));
        expect(find.byType(ReviewPage), findsNothing);
        expect(find.text('Open drills'), findsOneWidget);
      } finally {
        await f.close(tester);
      }
    },
  );

  for (final (seconds, increment, expected) in [
    (30, 0, '0.5+0'),
    (90, 1, '1.5+1'),
    (120, 0, '2+0'),
    (0, 0, '-'),
  ]) {
    testWidgets(
      'sampling summary retains exact drill time $seconds+$increment',
      (tester) async {
        setImmediateMaiaPreferences({});
        final previous = SamplingCapture.instance;
        final capture = SummaryCapture();
        SamplingCapture.instance = capture;
        final f = DrillBoardFixture(
          white: true,
          seconds: seconds,
          increment: increment,
        );
        try {
          await f.mount(tester, size);
          await f.move(tester, 'd3d4');
          await f.reply(tester, 'a7a6');
          expect(capture.summaries.last['timeControl'], expected);
          expect(
            capture.summaries.last['maiaInitialSeconds'],
            seconds == 0 ? 0 : seconds + 30,
          );
        } finally {
          await f.close(tester);
          SamplingCapture.instance = previous;
          capture.dispose();
        }
      },
    );
  }
}
