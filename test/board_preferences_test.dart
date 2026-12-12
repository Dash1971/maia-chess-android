import 'fixtures/view.dart';

// Inspect Chessground's real highlight notifier to verify selection survival.
// ignore_for_file: invalid_use_of_internal_member
import 'dart:async';
import 'dart:io';

import 'package:chessground/chessground.dart' as cg;
import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:maia_chess/src/lichess/widgets/settings.dart';
import 'package:maia_chess/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/widget_actions.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('legacy and malformed values preserve defaults field by field', () {
    for (final raw in [null, 7, '{', '[]', '{}', '{"dragTarget":"other"}']) {
      expect(
        BoardPreferences.decode(raw).encode(),
        const BoardPreferences().encode(),
      );
    }
    final mixed = BoardPreferences.decode(
      '{"coordinates":false,"animation":"no","legalMoves":0,"lastMove":null,"dragTarget":"square"}',
    );
    expect(mixed.coordinates, isFalse);
    expect(mixed.animation, isTrue);
    expect(mixed.legalMoves, isTrue);
    expect(mixed.lastMove, isTrue);
    expect(mixed.dragTarget, cg.DragTargetKind.square);
  });

  test('preferences round-trip through storage and reset', () async {
    Future<BoardPreferencesController> load() async =>
        BoardPreferencesController(
          stored: (await SharedPreferences.getInstance()).get(
            boardPreferenceKey,
          ),
        );
    final first = await load();
    final choice = const BoardPreferences(
      coordinates: false,
      legalMoves: false,
      lastMove: false,
      animation: false,
      magnify: false,
      dragTarget: cg.DragTargetKind.none,
    );
    await first.select(choice);
    first.dispose();
    final second = await load();
    expect(second.value.encode(), choice.encode());
    await second.select(const BoardPreferences());
    final third = await load();
    expect(third.value.encode(), const BoardPreferences().encode());
    second.dispose();
    third.dispose();
  });

  test('queued writes cannot override newer choices', () async {
    final gate = Completer<void>();
    final written = <String>[];
    final controller = BoardPreferencesController(
      write: (value) async {
        if (written.isEmpty) await gate.future;
        written.add(value);
      },
    );
    final first = controller.select(const BoardPreferences(coordinates: false));
    final second = controller.select(const BoardPreferences(lastMove: false));
    expect(controller.value.lastMove, isFalse);
    gate.complete();
    await Future.wait([first, second]);
    expect(BoardPreferences.decode(written.last).lastMove, isFalse);
    controller.dispose();
  });

  test('failed writes report a retryable error', () async {
    var fail = true;
    final controller = BoardPreferencesController(
      write: (_) async {
        if (fail) throw StateError('disk failure');
      },
    );
    await controller.select(const BoardPreferences(coordinates: false));
    expect(controller.persistenceFailed, isTrue);
    expect(controller.value.coordinates, isFalse);
    fail = false;
    await controller.select(controller.value);
    expect(controller.persistenceFailed, isFalse);
    controller.dispose();
  });

  test('six settings retain unrelated board input and highlight meanings', () {
    const defaults = BoardPreferences();
    expect(defaults.interactiveSettings, mobileMaiaInteractiveBoardSettings);
    final settings = defaults
        .copyWith(
          lastMove: false,
          legalMoves: false,
          animation: false,
          magnify: false,
          dragTarget: cg.DragTargetKind.square,
        )
        .interactiveSettings;
    expect(settings.showLastMove, isFalse);
    expect(settings.showValidMoves, isFalse);
    expect(settings.animationDuration, Duration.zero);
    expect(settings.dragFeedbackScale, 1);
    expect(settings.dragFeedbackOffset, const Offset(0, -1));
    expect(settings.dragTargetKind, cg.DragTargetKind.square);
    expect(settings.enablePremoves, isTrue);
    expect(settings.pieceShiftMethod, cg.PieceShiftMethod.either);
    expect(settings.drawShape, mobileMaiaInteractiveBoardSettings.drawShape);
    expect(
      settings.colorScheme.selected,
      mobileMaiaInteractiveBoardSettings.colorScheme.selected,
    );
  });

  testWidgets(
    'target picker applies a choice on tap, Cancel keeps it, and is accessible',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final controller = BoardPreferencesController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        BoardPreferencesScope(
          controller: controller,
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(
              body: SingleChildScrollView(child: BoardSettingsSection()),
            ),
          ),
        ),
      );
      final target = find.byKey(const ValueKey('board-drag-target'));
      Finder choice(String label) => find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(label),
      );
      await tester.ensureVisible(target);
      expect(
        tester.getSemantics(target),
        isSemantics(label: 'Dragged piece target: Circle', isButton: true),
      );

      // Cancel closes without changing the target.
      await tester.tapAndSettle(target);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.byType(RadioListTile<cg.DragTargetKind>), findsNWidgets(3));
      for (final (label, kind) in [
        ('Circle', cg.DragTargetKind.circle),
        ('Square', cg.DragTargetKind.square),
        ('None', cg.DragTargetKind.none),
      ]) {
        final tile = find.ancestor(
          of: choice(label),
          matching: find.byType(RadioListTile<cg.DragTargetKind>),
        );
        expect(
          tester.getSemantics(tile),
          isSemantics(
            label: label,
            isInMutuallyExclusiveGroup: true,
            hasCheckedState: true,
            isChecked: kind == cg.DragTargetKind.circle,
            isEnabled: true,
            hasTapAction: true,
          ),
        );
      }
      expect(find.text('Done'), findsNothing);
      await tester.tapAndSettle(find.text('Cancel'));
      expect(find.byType(AlertDialog), findsNothing);
      expect(controller.value.dragTarget, cg.DragTargetKind.circle);

      // Choosing a radio applies it at once and closes the picker.
      await tester.tapAndSettle(target);
      await tester.tapAndSettle(choice('None'));
      expect(find.byType(AlertDialog), findsNothing);
      expect(controller.value.dragTarget, cg.DragTargetKind.none);
      expect(controller.value.coordinates, isTrue);
      expect(
        tester.getSemantics(target),
        isSemantics(label: 'Dragged piece target: None', isButton: true),
      );
      semantics.dispose();
    },
  );

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets(
      '${locale.languageCode} controls fit narrow and landscape at 200% text',
      (tester) async {
        final controller = BoardPreferencesController();
        addTearDown(controller.dispose);
        for (final size in [const Size(320, 640), const Size(640, 320)]) {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = size;
          await tester.pumpWidgetAndSettle(
            BoardPreferencesScope(
              controller: controller,
              child: MaterialApp(
                locale: locale,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: const TextScaler.linear(2)),
                  child: child!,
                ),
                home: const Scaffold(
                  body: SingleChildScrollView(child: BoardSettingsSection()),
                ),
              ),
            ),
          );
          final last = find.byKey(const ValueKey('board-drag-target'));
          await tester.ensureVisible(last);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(SwitchSettingTile), findsNWidgets(5));
        }
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      },
    );
  }

  testWidgets(
    'Review preference rebuild retains controller, position, selection and annotations',
    (tester) async {
      setTestView(tester, const Size(576, 1280));
      final prefs = BoardPreferencesController();
      addTearDown(prefs.dispose);
      final session = AnalysisSession.fromPgn(
        File('test/fixtures/analysis-selection.pgn').readAsStringSync(),
      );
      await tester.pumpWidgetAndSettle(
        BoardPreferencesScope(
          controller: prefs,
          child: MaterialApp(
            home: ReviewPage(
              source: NativeTree.fromPgn(session.pgn),
              playerIsWhite: true,
              initialCurrentFen: session.positions[40],

              onHome: () => true,
              evaluator: (_) async => const StockfishReview(0, 'e5b8'),
              maiaEvaluator: (_, _) async => null,
            ),
          ),
        ),
      );
      final finder = find.byType(cg.Chessboard);
      final before = tester.widget<cg.Chessboard>(finder);
      final state = tester.state(finder);
      final square = before.size / 8;
      await tester.tapAt(
        tester.getTopLeft(finder) + Offset(4.5 * square, 3.5 * square),
      );
      await tester.pumpAndSettle();
      expect(before.controller.highlightNotifier.selected, dc.Square.e5);
      await prefs.select(
        prefs.value.copyWith(
          lastMove: false,
          legalMoves: false,
          animation: false,
        ),
      );
      await tester.pumpAndSettle();
      final after = tester.widget<cg.Chessboard>(finder);
      expect(identical(state, tester.state(finder)), isTrue);
      expect(identical(before.controller, after.controller), isTrue);
      expect(after.controller.game.fen, before.controller.game.fen);
      expect(after.controller.highlightNotifier.selected, dc.Square.e5);
      expect(after.controller.highlightNotifier.moveDests, isEmpty);
      expect(after.shapes, before.shapes);
      expect(after.annotations, before.annotations);
      expect(after.controller.animationDuration, Duration.zero);
      await tester.pumpWidgetAndSettle(const SizedBox.shrink());
    },
  );
}
