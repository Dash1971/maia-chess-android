import 'fixtures/view.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:chessground/chessground.dart' as cg;
import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:maia_chess/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'endgame_drill_controller_test.dart'
    show MemoryDrillStore, FixedPositions, policy, checkpoint, queenRoot;

void main() {
  late MemoryDrillStore store;
  late EndgameDrillController controller;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    store = MemoryDrillStore();
    controller = EndgameDrillController(
      responseDelay: (_) async {},
      store: store,
      positions: FixedPositions(),
      evaluator: (_, _) async => policy(),
    );
  });
  tearDown(() => controller.dispose());
  Future<void> mount(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double scale = 1,
    Locale locale = const Locale('en'),
    bool asRoute = false,
  }) async {
    setTestView(tester, size);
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
        home: asRoute
            ? Builder(
                builder: (context) => Scaffold(
                  body: TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            EndgameDrillsPage(controller: controller),
                      ),
                    ),
                    child: const Text('Open drills'),
                  ),
                ),
              )
            : EndgameDrillsPage(controller: controller),
      ),
    );
    await tester.pumpAndSettle();
    if (asRoute) {
      await tester.tap(find.text('Open drills'));
      await tester.pumpAndSettle();
    }
  }

  Future<void> start(WidgetTester tester) async {
    final button = find.byKey(const ValueKey('start-drill'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    // Error handling awaits the shared diagnostics queue. Finish it before a
    // test leaves the route instead of abandoning callbacks in its fake clock.
    for (var i = 0; controller.busy && i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(
      controller.busy,
      false,
      reason:
          'problem=${controller.problem} config=${controller.config?.kind} writes=${store.writes}',
    );
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  }

  Future<void> openPlayMenu(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('game-actions-menu')));
    await tester.pumpAndSettle();
  }

  void selectKind(WidgetTester tester, EndgameKind kind) => tester
      .widget<DropdownButtonFormField<EndgameKind>>(
        find.byType(DropdownButtonFormField<EndgameKind>),
      )
      .onChanged!(kind);

  testWidgets('menu explains the selected drill before its controls', (
    tester,
  ) async {
    await mount(tester);
    final s = AppLocalizations.of(
      tester.element(find.byType(EndgameDrillsPage)),
    )!;
    final picker = find.byType(DropdownButtonFormField<EndgameKind>);
    final technique = find.byKey(const ValueKey('drill-technique'));
    expect(
      tester.getRect(technique).top,
      greaterThan(tester.getRect(picker).bottom),
    );
    final rating = find.text(s.drillRatingValue('1500'));
    expect(rating, findsOneWidget);
    expect(find.text(s.playRatingValue('1500')), findsNothing);
    expect(
      tester.getRect(rating).top,
      greaterThan(tester.getRect(technique).bottom),
    );
    selectKind(tester, EndgameKind.philidor);
    await tester.pump();
    expect(
      find.descendant(of: technique, matching: find.text(s.drillDrawGoal)),
      findsOneWidget,
    );
    expect(find.text(EndgameKind.philidor.technique(s)), findsOneWidget);
    tester.widget<Slider>(find.byType(Slider)).onChanged!(2200);
    await tester.pump();
    expect(find.text(s.drillRatingValue('2200')), findsOneWidget);
    final time = find.byType(DropdownButtonFormField<String>);
    expect(find.text(s.drillClockSummary), findsOneWidget);
    tester.widget<DropdownButtonFormField<String>>(time).onChanged!('0');
    await tester.pump();
    expect(find.text(s.drillClockSummary), findsNothing);
    tester.widget<DropdownButtonFormField<String>>(time).onChanged!('custom');
    await tester.pump();
    expect(find.text(s.drillClockSummary), findsOneWidget);
    expect(find.text(s.drillInitialTimeSeconds), findsOneWidget);
    final start = find.byKey(const ValueKey('start-drill'));
    final before = tester.getRect(start);
    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, -400),
    );
    await tester.pumpAndSettle();
    expect(tester.getRect(start), before);
    expect(start.hitTestable(), findsOneWidget);
    expect(before.height, greaterThanOrEqualTo(48));
    await unmount(tester);
  });

  for (final include in [true, false]) {
    testWidgets(
      'Include pawns preserves legacy preference and saves its inverse: $include',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          'endgameDrillSettingsV1': jsonEncode({
            'kind': 'queen',
            'noPawns': !include,
          }),
        });
        await mount(tester);
        final toggle = find.byKey(const ValueKey('drill-include-pawns'));
        expect(tester.widget<SwitchListTile>(toggle).value, include);
        tester.widget<SwitchListTile>(toggle).onChanged!(!include);
        await tester.pump();
        await start(tester);
        expect(controller.config!.noPawns, include);
        final prefs = await SharedPreferences.getInstance();
        expect(
          (jsonDecode(prefs.getString('endgameDrillSettingsV1')!)
              as Map)['noPawns'],
          include,
        );
        await unmount(tester);
      },
    );
  }

  for (final locale in AppLocalizations.supportedLocales) {
    for (final size in [
      const Size(320, 640),
      const Size(844, 390),
      const Size(1024, 768),
      const Size(390, 260),
    ]) {
      testWidgets(
        'setup actions and custom controls remain reachable: $locale $size, 200%',
        (tester) async {
          store.data = checkpoint(
            const DrillConfig(kind: EndgameKind.queen),
            queenRoot,
          );
          await mount(tester, locale: locale, size: size, scale: 2);
          final s = AppLocalizations.of(
            tester.element(find.byType(EndgameDrillsPage)),
          )!;
          selectKind(tester, EndgameKind.queenPieces);
          await tester.pump();
          expect(find.byType(SwitchListTile), findsNothing);
          tester
              .widget<DropdownButtonFormField<String>>(
                find.byType(DropdownButtonFormField<String>),
              )
              .onChanged!('custom');
          await tester.pump();
          for (final field in find.byType(TextField).evaluate().toList()) {
            final finder = find.byWidget(field.widget);
            await tester.ensureVisible(finder);
            await tester.pumpAndSettle();
            expect(finder.hitTestable(), findsOneWidget);
          }
          final resume = find.widgetWithText(OutlinedButton, s.drillResume);
          final start = find.byKey(const ValueKey('start-drill'));
          for (final action in [resume, start]) {
            await tester.ensureVisible(action);
            await tester.pumpAndSettle();
            expect(action.hitTestable(), findsOneWidget);
            final rect = tester.getRect(action);
            expect(rect.height, greaterThanOrEqualTo(48));
            expect(rect.left, greaterThanOrEqualTo(0));
            expect(rect.right, lessThanOrEqualTo(size.width));
            expect(rect.bottom, lessThanOrEqualTo(size.height));
          }
          expect(tester.takeException(), isNull);
          // Resume still restores the original attempt despite setup edits.
          await tester.ensureVisible(resume);
          await tester.tap(resume);
          await tester.pumpAndSettle();
          expect(controller.config!.kind, EndgameKind.queen);
          expect(controller.start!.fen, queenRoot);
          await unmount(tester);
        },
      );
    }
  }

  testWidgets(
    'setup puts both pawn collections before the checkmate and technique drills',
    (tester) async {
      await mount(tester);
      final field = tester.widget<DropdownButtonFormField<EndgameKind>>(
        find.byType(DropdownButtonFormField<EndgameKind>),
      );
      expect(field.initialValue, EndgameKind.pawnWin);
      final items = tester
          .widget<DropdownButton<EndgameKind>>(
            find.byType(DropdownButton<EndgameKind>),
          )
          .items!;
      expect(items.map((item) => item.value).take(3), [
        EndgameKind.pawnWin,
        EndgameKind.pawnDraw,
        EndgameKind.queen,
      ]);
      expect(items.length, 16);
      expect(find.byKey(const ValueKey('drill-include-pawns')), findsNothing);
      selectKind(tester, EndgameKind.queen);
      await tester.pump();
      expect(
        tester
            .widget<SwitchListTile>(
              find.byKey(const ValueKey('drill-include-pawns')),
            )
            .value,
        true,
      );
      expect(find.text('White'), findsNothing);
      expect(find.text('Black'), findsNothing);
      expect(find.text('Random'), findsNothing);
      expect(find.byType(Slider), findsOneWidget);
      await unmount(tester);
    },
  );
  testWidgets(
    'pawn preference survives fixed-structure drills without removing required pawns',
    (tester) async {
      await mount(tester);
      selectKind(tester, EndgameKind.queen);
      await tester.pump();
      await tester.ensureVisible(
        find.byKey(const ValueKey('drill-include-pawns')),
      );
      await tester.tap(find.byKey(const ValueKey('drill-include-pawns')));
      await tester.pump();
      for (final kind in EndgameKind.values) {
        selectKind(tester, kind);
        await tester.pump();
        expect(
          find.byKey(const ValueKey('drill-include-pawns')),
          kind.optionalPawns ? findsOneWidget : findsNothing,
        );
      }
      selectKind(tester, EndgameKind.queen);
      await tester.pump();
      expect(
        tester
            .widget<SwitchListTile>(
              find.byKey(const ValueKey('drill-include-pawns')),
            )
            .value,
        false,
      );
      await unmount(tester);
    },
  );
  testWidgets('drill rating starts from Home and then remains independent', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({maiaPlayEloPreferenceKey: 2100});
    await mount(tester);
    expect(tester.widget<Slider>(find.byType(Slider)).value, 2100);
    tester.widget<Slider>(find.byType(Slider)).onChanged!(1800);
    await tester.pump();
    await start(tester);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt(maiaPlayEloPreferenceKey), 2100);
    expect(
      (jsonDecode(prefs.getString('endgameDrillSettingsV1')!) as Map)['elo'],
      1800,
    );
    await unmount(tester);
    controller.dispose();
    controller = EndgameDrillController(
      responseDelay: (_) async {},
      store: store,
      positions: FixedPositions(),
      evaluator: (_, _) async => policy(),
    );
    await prefs.setInt(maiaPlayEloPreferenceKey, 2400);
    await mount(tester);
    expect(tester.widget<Slider>(find.byType(Slider)).value, 1800);
    await unmount(tester);
  });
  for (final timing in [false, true]) {
    testWidgets('drills honor the saved Human move timing=$timing setting', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'humanTiming': timing});
      await mount(tester);
      await start(tester);
      expect(find.byKey(const ValueKey('white-clock')), findsOneWidget);
      expect(find.byKey(const ValueKey('black-clock')), findsOneWidget);
      expect(find.text('No clock'), findsNothing);
      expect(find.text('0:30'), findsOneWidget);
      expect(find.text('1:00'), findsOneWidget);
      await unmount(tester);
    });
  }
  testWidgets('custom seconds validation; no bossy confirmation', (
    tester,
  ) async {
    await mount(tester);
    tester
        .widget<DropdownButtonFormField<String>>(
          find.byType(DropdownButtonFormField<String>),
        )
        .onChanged!('custom');
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, '0');
    await tester.pump();
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('start-drill')))
          .onPressed,
      isNull,
    );
    await tester.enterText(find.byType(TextField).first, '90');
    await tester.enterText(find.byType(TextField).last, '2');
    await tester.pump();
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('start-drill')))
          .onPressed,
      isNotNull,
    );
    expect(find.byType(SwitchListTile), findsNothing);
    await start(tester);
    expect(controller.config!.seconds, 90);
    expect(controller.config!.increment, 2);
    await unmount(tester);
  });
  testWidgets(
    'timed setup explains the bonus and Unlimited keeps both clocks untimed',
    (tester) async {
      await mount(tester);
      expect(
        find.text(
          'Clocks start on your first move · Maia gets 30\u00a0s extra',
        ),
        findsOneWidget,
      );
      tester
          .widget<DropdownButtonFormField<String>>(
            find.byType(DropdownButtonFormField<String>),
          )
          .onChanged!('0');
      await tester.pump();
      expect(
        find.text(
          'Clocks start on your first move · Maia gets 30\u00a0s extra',
        ),
        findsNothing,
      );
      await start(tester);
      expect(controller.remainingMillis, 0);
      expect(controller.maiaRemainingMillis, 0);
      expect(controller.config!.seconds, 0);
      await unmount(tester);
    },
  );
  testWidgets(
    'New position and Retry are clear; Save is only an explicit menu action',
    (tester) async {
      await mount(tester);
      await start(tester);
      expect(find.text('New position'), findsNothing);
      expect(find.text('Next position'), findsNothing);
      expect(find.text('Save'), findsNothing);
      expect(store.archives, isEmpty);
      await tester.tap(find.byKey(const ValueKey('game-actions-menu')));
      await tester.pumpAndSettle();
      expect(find.text('Save'), findsOneWidget);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Saved to Recent games'), findsOneWidget);
      expect(store.archives.length, 1);
      await unmount(tester);
    },
  );
  testWidgets(
    'Back pauses and returns to setup; Resume preserves assigned color',
    (tester) async {
      await mount(tester);
      await start(tester);
      final root = controller.start!.fen, color = controller.playerWhite;
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Endgame drills'), findsOneWidget);
      expect(find.text('Resume'), findsOneWidget);
      await tester.ensureVisible(find.text('Resume'));
      await tester.tap(find.text('Resume'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(controller.start!.fen, root);
      expect(controller.playerWhite, color);
      expect(find.byType(cg.Chessboard), findsOneWidget);
      await unmount(tester);
    },
  );
  testWidgets(
    'storage errors allow Back and recovery without losing checkpoints',
    (tester) async {
      // Keep diagnostic failures in one fake-clock scope: their shared write queue
      // otherwise retains the completed Future's clock from an earlier test.
      void fresh() {
        controller.dispose();
        SharedPreferences.setMockInitialValues({});
        store = MemoryDrillStore();
        controller = EndgameDrillController(
          responseDelay: (_) async {},
          store: store,
          positions: FixedPositions(),
          evaluator: (_, _) async => policy(),
        );
      }

      for (final systemBack in [false, true]) {
        for (final failedSave in [false, true]) {
          fresh();
          if (!failedSave) store.data = {'version': 99};
          await mount(tester, asRoute: true);
          if (failedSave) {
            store.fail = true;
            await start(tester);
          }
          expect(controller.problem, DrillProblem.storage);
          expect(controller.hasAttempt, false);
          final saved = store.data == null ? null : Map.of(store.data!);
          if (systemBack) {
            await tester.binding.handlePopRoute();
          } else {
            await tester.tap(find.byKey(const ValueKey('drill-setup-home')));
          }
          await tester.pumpAndSettle();
          expect(
            find.byType(EndgameDrillsPage),
            findsNothing,
            reason: 'system=$systemBack, firstSave=$failedSave',
          );
          expect(find.text('Open drills'), findsOneWidget);
          expect(store.data, saved);
          await unmount(tester);
        }
      }
      for (final completed in [false, true]) {
        fresh();
        store.data = checkpoint(
          const DrillConfig(kind: EndgameKind.queen),
          completed ? '7k/5K2/6Q1/8/8/8/8/8 w - - 0 1' : queenRoot,
          moves: completed ? ['g6g7'] : [],
        );
        store.failLoad = true;
        await mount(tester);
        if (!completed) {
          expect(controller.hasAttempt, false);
          expect(controller.problem, DrillProblem.storage);
        }
        store.failLoad = false;
        await tester.ensureVisible(
          find.byKey(const ValueKey('drill-storage-retry')),
        );
        await tester.tap(find.byKey(const ValueKey('drill-storage-retry')));
        await tester.pumpAndSettle();
        if (completed) {
          expect(controller.finished, true);
          expect(controller.result, '1-0');
          expect(find.byType(cg.Chessboard), findsNothing);
          expect(find.byKey(const ValueKey('start-drill')), findsOneWidget);
          expect(find.text('Resume'), findsNothing);
        } else {
          expect(controller.problem, isNull);
          expect(controller.attemptId, 'drill-1-1');
          expect(find.text('Resume'), findsOneWidget);
        }
        // One-time native conversion, without a gameplay move.
        expect(store.writes, 1);
        expect(store.data!['version'], 3);
        await controller.restore();
        expect(store.writes, 1);
        await unmount(tester);
      }

      fresh();
      await mount(tester);
      store.fail = true;
      await start(tester);
      expect(controller.problem, DrillProblem.storage);
      store.fail = false;
      await tester.ensureVisible(
        find.byKey(const ValueKey('drill-storage-retry')),
      );
      await tester.tap(find.byKey(const ValueKey('drill-storage-retry')));
      await tester.pumpAndSettle();
      expect(controller.problem, isNull);
      await start(tester);
      expect(find.byType(cg.Chessboard), findsOneWidget);
      await unmount(tester);
    },
  );
  for (final retry in [false, true]) {
    testWidgets('menu cannot cancel pending preparation (retry=$retry)', (
      tester,
    ) async {
      final pending = Completer<Float32List?>();
      var calls = 0;
      controller.dispose();
      controller = EndgameDrillController(
        responseDelay: (_) async {},
        store: store,
        positions: FixedPositions(),
        evaluator: (_, _) =>
            ++calls == 1 ? Future.value(policy()) : pending.future,
      );
      await mount(tester);
      await start(tester);
      final originalId = controller.attemptId;
      final originalFen = controller.start!.fen;
      await openPlayMenu(tester);
      final action = find.text(retry ? 'Retry' : 'New position');
      await tester.ensureVisible(action);
      await tester.tap(action);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(controller.busy, true);
      await tester.tap(find.byKey(const ValueKey('game-actions-menu')));
      await tester.pump();
      pending.complete(policy());
      await tester.pumpAndSettle();
      expect(find.text('Save'), findsNothing);
      expect(controller.attemptId, isNot(originalId));
      expect(controller.waitingForFirstMove, true);
      if (retry) expect(controller.start!.fen, originalFen);
      await unmount(tester);
    });
  }
  testWidgets(
    'Back still cancels New position preparation and keeps the old attempt',
    (tester) async {
      final pending = Completer<Float32List?>();
      var calls = 0;
      controller.dispose();
      controller = EndgameDrillController(
        responseDelay: (_) async {},
        store: store,
        positions: FixedPositions(),
        evaluator: (_, _) =>
            ++calls == 1 ? Future.value(policy()) : pending.future,
      );
      await mount(tester);
      await start(tester);
      final id = controller.attemptId;
      await openPlayMenu(tester);
      await tester.ensureVisible(find.text('New position'));
      await tester.tap(find.text('New position'));
      await tester.pump();
      expect(controller.busy, true);
      await tester.binding.handlePopRoute();
      await tester.pump();
      pending.complete(policy());
      await tester.pumpAndSettle();
      expect(controller.busy, false);
      expect(controller.attemptId, id);
      expect(store.data!['attemptId'], id);
      expect(find.text('Resume'), findsOneWidget);
      await unmount(tester);
    },
  );
  testWidgets(
    'Resume and New position keep the attempt settings after setup edits',
    (tester) async {
      await mount(tester);
      await start(tester);
      final original = controller.config!;
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      selectKind(tester, EndgameKind.queen);
      await tester.pump();
      await tester.ensureVisible(
        find.byKey(const ValueKey('drill-include-pawns')),
      );
      await tester.tap(find.byKey(const ValueKey('drill-include-pawns')));
      await tester.pump();
      tester
          .widget<DropdownButtonFormField<String>>(
            find.byType(DropdownButtonFormField<String>),
          )
          .onChanged!('custom');
      await tester.pump();
      await tester.enterText(find.byType(TextField).first, '0');
      await tester.pump();
      await tester.ensureVisible(find.text('Resume'));
      await tester.tap(find.text('Resume'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(controller.config!.toJson(), original.toJson());
      final id = controller.attemptId;
      await openPlayMenu(tester);
      await tester.ensureVisible(find.text('New position'));
      await tester.tap(find.text('New position'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(controller.attemptId, isNot(id));
      expect(controller.config!.toJson(), original.toJson());
      expect(store.archives, isEmpty);
      await unmount(tester);
    },
  );
  testWidgets(
    'Move to start disappears only after a legal move and returns on Retry',
    (tester) async {
      await mount(tester);
      await start(tester);
      expect(find.text('Move to start'), findsOneWidget);
      expect(controller.waitingForFirstMove, true);
      tester.widget<cg.Chessboard>(find.byType(cg.Chessboard)).onMove!(
        dc.NormalMove.fromUci('e1e8'),
      );
      expect(controller.moves, isEmpty);
      await tester.pump();
      expect(find.text('Move to start'), findsOneWidget);
      tester.widget<cg.Chessboard>(find.byType(cg.Chessboard)).onMove!(
        dc.NormalMove.fromUci('e1d2'),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Move to start'), findsNothing);
      await openPlayMenu(tester);
      await tester.ensureVisible(find.text('Retry'));
      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Move to start'), findsOneWidget);
      await unmount(tester);
    },
  );
  for (final state in [AppLifecycleState.inactive, AppLifecycleState.paused]) {
    testWidgets('$state drill preparation respects the pause boundary', (
      tester,
    ) async {
      final pending = Completer<Float32List?>();
      controller.dispose();
      controller = EndgameDrillController(
        responseDelay: (_) async {},
        store: store,
        positions: FixedPositions(),
        evaluator: (_, _) => pending.future,
      );
      await mount(tester);
      await tester.tap(find.byKey(const ValueKey('start-drill')));
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(state);
      await tester.pump();
      pending.complete(policy());
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      final canceled = state == AppLifecycleState.paused;
      expect(find.byType(GamePage), canceled ? findsNothing : findsOneWidget);
      expect(controller.hasAttempt, !canceled);
      expect(controller.problem, isNull);
      if (canceled) {
        expect(find.byKey(const ValueKey('start-drill')), findsOneWidget);
      }
      await unmount(tester);
    });
  }

  testWidgets('preparing indicator waits 300ms and Cancel keeps setup', (
    tester,
  ) async {
    final pending = Completer<Float32List?>();
    controller.dispose();
    controller = EndgameDrillController(
      responseDelay: (_) async {},
      store: store,
      positions: FixedPositions(),
      evaluator: (_, _) => pending.future,
    );
    await mount(tester);
    await tester.tap(find.byKey(const ValueKey('start-drill')));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.pump(const Duration(milliseconds: 299));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.pump(const Duration(milliseconds: 2));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    expect(
      find.byWidgetPredicate((w) => w is PopScope && w.canPop),
      findsOneWidget,
    );
    pending.complete(policy());
    await tester.pumpAndSettle();
    expect(controller.hasAttempt, false);
    expect(store.data, isNull);
    await unmount(tester);
  });
  for (final size in [
    const Size(320, 640),
    const Size(844, 390),
    const Size(768, 1024),
    const Size(1024, 768),
  ]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
        'setup and fixed square board fit $size at text scale $scale',
        (tester) async {
          await mount(tester, size: size, scale: scale);
          selectKind(tester, EndgameKind.rookThreePawns);
          await tester.pump();
          expect(tester.takeException(), isNull);
          await start(tester);
          final grid = find.byType(cg.Chessboard);
          expect(grid, findsOneWidget);
          final rect = tester.getRect(grid);
          expect(rect.width, closeTo(rect.height, .1));
          expect(rect.left, greaterThanOrEqualTo(0));
          expect(rect.right, lessThanOrEqualTo(size.width));
          expect(rect.bottom, lessThanOrEqualTo(size.height));
          expect(tester.takeException(), isNull);
          await unmount(tester);
        },
      );
    }
  }
  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets(
      'drill setup and menu are localized for ${locale.languageCode}',
      (tester) async {
        await mount(tester, locale: locale);
        final s = AppLocalizations.of(
          tester.element(find.byType(EndgameDrillsPage)),
        )!;
        expect(find.text(s.endgameDrills), findsOneWidget);
        expect(find.text(s.drillPawnWin), findsOneWidget);
        selectKind(tester, EndgameKind.queen);
        await tester.pump();
        expect(find.text(s.drillIncludePawns), findsOneWidget);
        await start(tester);
        expect(find.text(s.drillMoveToStart), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('game-actions-menu')));
        await tester.pumpAndSettle();
        expect(find.text(s.drillSaveGame), findsOneWidget);
        expect(find.text(s.drillNewPosition), findsWidgets);
        expect(tester.takeException(), isNull);
        await unmount(tester);
      },
    );
  }
}
