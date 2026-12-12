import 'fixtures/view.dart';

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/widget_actions.dart';

// Exercise the real screens and save/open calls without filesystem timing
// or a native engine. SessionRepository's transactional storage has its own tests.
class _Archive extends SessionRepository {
  _Archive() : super(Directory('unused-recent-navigation-test'));

  final records = <String, Map<String, dynamic>>{
    for (var i = 0; i < 80; i++)
      'game-$i': {
        'schema': 1,
        'type': 'game',
        'recentState': i == 41 ? 'incomplete' : 'completed',
        'pgn': i == 41 ? '1. e4 e5 *' : '1. f3 e5 2. g4 Qh4# 0-1',
        'playerIsWhite': true,
        'timePreset': 'unlimited',
        'clockPaused': true,
      },
  };
  String? activeId;
  Map<String, dynamic>? active;
  bool failSave = false;
  var pageReads = 0;
  Completer<void>? heldSave;

  @override
  Future<void> prepareHome() async {}

  @override
  Future<bool> hasCheckpoint() async => true;

  @override
  Future<Map<String, dynamic>?> load() async => active;

  List<RecentSession> get _all => [
    for (final entry in records.entries)
      RecentSession(entry.key, DateTime.utc(2026), entry.value),
  ];

  // Pages in insertion order, as the real store pages in Recent's order, so
  // returning to row 40 needs the pages after the first.
  @override
  Future<RecentPage> recentPage({
    RecentCursor? after,
    RecentFilter filter = const RecentFilter(),
    int max = 20,
  }) async {
    pageReads++;
    final all = _all.where(filter.matches).toList();
    final start = after == null
        ? 0
        : all.indexWhere((game) => game.id == after.id) + 1;
    // At most 25 per call, as a filtered read stops early when few match.
    final page = all.skip(start).take(max < 25 ? max : 25).toList();
    return RecentPage(
      page,
      start + page.length >= all.length ? null : RecentCursor('', page.last.id),
    );
  }

  @override
  Future<List<String>> sortRecentIds(Iterable<String> ids) async {
    final wanted = ids.toSet();
    return [
      for (final game in _all)
        if (wanted.contains(game.id)) game.id,
    ];
  }

  @override
  Future<Map<String, dynamic>?> open(String id) async {
    activeId = id;
    return active = Map.of(records[id]!);
  }

  @override
  Future<void> save(Map<String, Object?> data) async {
    if (failSave) throw const FileSystemException('test save failure');
    active = Map<String, dynamic>.of(data);
    if (activeId != null) records[activeId!] = active!;
    // Hold acknowledgment after committing, preserving the real queue order.
    await heldSave?.future;
  }

  @override
  Future<void> startNew({DateTime? gameStartedAt}) async {
    activeId = null;
    active = null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Archive archive;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    archive = _Archive();
    ActiveSessionStore.setTestRepository(archive);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, (_) async => null);
  });
  tearDown(() {
    ActiveSessionStore.setTestRepository(null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, null);
  });

  Future<void> mount(WidgetTester tester, {bool largeText = false}) async {
    setTestView(tester, const Size(412, 915));
    if (largeText) {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    }
    await tester.pumpWidgetAndSettle(
      MaiaChessApp(preferences: await SharedPreferences.getInstance()),
    );
    await tester.ensureVisible(find.text('Recent games'));
    await tester.tapAndSettle(find.text('Recent games'));
  }

  Finder row(int id) => find.byKey(ValueKey('recent-game-game-$id'));
  ScrollPosition position(WidgetTester tester) => tester
      .state<ScrollableState>(
        find.descendant(
          of: find.byType(RecentGamesPage),
          matching: find.byType(Scrollable),
        ),
      )
      .position;

  Future<void> open(WidgetTester tester, int id) async {
    await tester.scrollUntilVisible(row(id), 600);
    await tester.pumpAndSettle();
    await tester.tapAndSettle(row(id));
  }

  Future<void> back(WidgetTester tester, {bool predictive = false}) async {
    if (predictive) {
      for (final method in ['startBackGesture', 'commitBackGesture']) {
        await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          'flutter/backgesture',
          const StandardMethodCodec().encodeMethodCall(
            MethodCall(
              method,
              method == 'startBackGesture'
                  ? <String, dynamic>{
                      'touchOffset': <double>[0, 300],
                      'progress': 0.0,
                      'swipeEdge': 0,
                    }
                  : null,
            ),
          ),
          (_) {},
        );
      }
    } else {
      await tester.binding.handlePopRoute();
    }
    await tester.pumpAndSettle();
  }

  for (final largeText in [false, true]) {
    for (final predictive in [false, true]) {
      testWidgets(
        'saved games retain list position: largeText=$largeText predictive=$predictive',
        (tester) async {
          await mount(tester, largeText: largeText);
          await tester.scrollUntilVisible(row(40), 600);
          await tester.pumpAndSettle();
          final offset = position(tester).pixels;
          final rowY = tester.getTopLeft(row(40)).dy;
          expect(offset, greaterThan(0));
          await tester.tapAndSettle(row(40));
          expect(
            find.byKey(const ValueKey('game-conclusion-dialog')),
            findsOneWidget,
          );
          await back(
            tester,
            predictive: predictive,
          ); // Dismiss the result first.
          expect(find.byType(RecentGamesPage), findsNothing);
          await back(tester, predictive: predictive);
          expect(find.byType(RecentGamesPage), findsOneWidget);
          expect(position(tester).pixels, closeTo(offset, 0.1));
          expect(tester.getTopLeft(row(40)).dy, closeTo(rowY, 0.1));
          expect(archive.activeId, 'game-40');
          expect(archive.active, archive.records['game-40']);
          expect(archive.records['game-40']!['recentState'], 'completed');

          await open(tester, 41);
          await back(tester, predictive: predictive);
          expect(find.text('Leave current game?'), findsOneWidget);
          await back(tester, predictive: predictive); // Cancel.
          expect(find.byType(RecentGamesPage), findsNothing);
          expect(archive.activeId, 'game-41');
          await back(tester, predictive: predictive);
          await tester.tapAndSettle(find.widgetWithText(TextButton, 'Yes'));
          expect(find.byType(RecentGamesPage), findsOneWidget);
          expect(archive.records['game-41']!['recentState'], 'incomplete');
          expect(archive.activeId, 'game-41');
          expect(archive.active, archive.records['game-41']);
          expect(archive.records, hasLength(80));
          await back(tester, predictive: predictive);
          expect(find.text('Play'), findsOneWidget);
        },
      );
    }
  }

  testWidgets(
    'finishing an incomplete saved game still returns to the same list position',
    (tester) async {
      await mount(tester);
      await tester.scrollUntilVisible(row(41), 600);
      await tester.pumpAndSettle();
      final offset = position(tester).pixels;
      final rowY = tester.getTopLeft(row(41)).dy;
      await tester.tapAndSettle(row(41));
      await tester.tapAndSettle(
        find.byKey(const ValueKey('quick-resign-button')),
      );
      await tester.tapAndSettle(find.widgetWithText(TextButton, 'Yes'));
      expect(
        find.byKey(const ValueKey('game-conclusion-dialog')),
        findsOneWidget,
      );
      await back(tester);
      expect(find.byType(RecentGamesPage), findsNothing);
      await back(tester);
      expect(find.text('Leave current game?'), findsNothing);
      expect(find.byType(RecentGamesPage), findsOneWidget);
      expect(position(tester).pixels, closeTo(offset, 0.1));
      expect(tester.getTopLeft(row(41)).dy, closeTo(rowY, 0.1));
      expect(archive.records['game-41']!['recentState'], 'completed');
      expect(archive.records['game-41']!['forcedResult'], '0-1');
      expect(archive.records, hasLength(80));
      expect(archive.activeId, 'game-41');
      expect(archive.active, archive.records['game-41']);
    },
  );

  testWidgets(
    'Back during completed-game restore retains its Recent destination',
    (tester) async {
      archive.records['game-40']!['pgn'] = '1. e4 e5 0-1';
      await mount(tester);
      await tester.scrollUntilVisible(row(40), 600);
      await tester.pumpAndSettle();
      final offset = position(tester).pixels;
      final rowY = tester.getTopLeft(row(40)).dy;
      archive.heldSave = Completer<void>();
      await tester.tapAndSettle(row(40));
      expect(find.byKey(const ValueKey('game-home-button')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('game-conclusion-dialog')),
        findsNothing,
      );

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byType(RecentGamesPage), findsOneWidget);
      expect(position(tester).pixels, closeTo(offset, 0.1));
      expect(tester.getTopLeft(row(40)).dy, closeTo(rowY, 0.1));
      expect(
        find.byKey(const ValueKey('game-conclusion-dialog')),
        findsNothing,
      );
      expect(archive.activeId, 'game-40');
      expect(archive.active, archive.records['game-40']);
      expect(archive.records['game-40']!['recentState'], 'completed');
      expect(archive.heldSave!.isCompleted, isFalse);
      archive.heldSave!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(RecentGamesPage), findsOneWidget);
      expect(
        find.byKey(const ValueKey('game-conclusion-dialog')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Back from a game shows the kept list without reading pages', (
    tester,
  ) async {
    await mount(tester);
    await tester.scrollUntilVisible(row(70), 600);
    await tester.pumpAndSettle();
    final offset = position(tester).pixels;
    final reads = archive.pageReads;
    await tester.tapAndSettle(row(70));
    await back(tester); // Dismiss the result first.
    await back(tester);
    expect(find.byType(RecentGamesPage), findsOneWidget);
    // Beta 6 read every shown game again here, which ran a 1.5 GB phone
    // out of memory at 6,000 games (D41).
    expect(archive.pageReads, reads);
    expect(position(tester).pixels, closeTo(offset, 0.1));
    expect(row(70), findsOneWidget);
  });

  testWidgets('after a new game, Back opens Recent at the top', (tester) async {
    await mount(tester);
    await open(tester, 40);
    await tester.tapAndSettle(find.widgetWithText(FilledButton, 'Rematch'));
    expect(find.byType(RecentGamesPage), findsNothing);
    await back(tester);
    expect(find.byType(RecentGamesPage), findsOneWidget);
    expect(position(tester).pixels, 0);
    expect(row(0), findsOneWidget);
  });

  testWidgets('Home from a saved game discards the return position', (
    tester,
  ) async {
    await mount(tester);
    await open(tester, 40);
    await back(tester); // Result dialog.
    await tester.tapAndSettle(find.byKey(const ValueKey('game-home-button')));
    expect(find.text('Play'), findsOneWidget);
    expect(find.byType(RecentGamesPage), findsNothing);
    await tester.tapAndSettle(find.text('Recent games'));
    expect(position(tester).pixels, 0);
  });

  for (final home in [false, true]) {
    testWidgets(
      'saved game analysis ${home ? 'Home' : 'Back'} keeps the correct destination',
      (tester) async {
        await mount(tester);
        await open(tester, 40);
        await tester.tapAndSettle(
          find.widgetWithText(TextButton, 'Analysis Board'),
        );
        expect(find.byType(ReviewPage), findsOneWidget);
        if (home) {
          await tester.tapAndSettle(find.byTooltip('Home'));
          expect(find.text('Play'), findsOneWidget);
          expect(find.byType(RecentGamesPage), findsNothing);
          await tester.tapAndSettle(find.text('Recent games'));
          expect(position(tester).pixels, 0);
        } else {
          await back(tester);
          expect(find.byType(ReviewPage), findsNothing);
          expect(
            find.byKey(const ValueKey('game-home-button')),
            findsOneWidget,
          );
          await back(tester);
          expect(find.byType(RecentGamesPage), findsOneWidget);
          expect(row(40).hitTestable(), findsOneWidget);
        }
      },
    );
  }

  testWidgets('failed save returns to Recent and keeps the last saved game', (
    tester,
  ) async {
    await mount(tester);
    await open(tester, 40);
    await back(tester);
    final lastGood = Map<String, dynamic>.of(archive.records['game-40']!);
    archive.failSave = true;
    await back(tester);
    expect(find.byType(RecentGamesPage), findsOneWidget);
    expect(row(40).hitTestable(), findsOneWidget);
    expect(find.byKey(const ValueKey('game-home-button')), findsNothing);
    expect(archive.activeId, 'game-40');
    expect(archive.active, lastGood);
    expect(archive.records['game-40'], lastGood);
    archive.failSave = false;
    await open(tester, 40);
    await back(tester); // Result dialog.
    await back(tester);
    expect(find.byType(RecentGamesPage), findsOneWidget);
    expect(row(40).hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Back can leave Recent while a save awaits acknowledgment', (
    tester,
  ) async {
    await mount(tester);
    await open(tester, 40);
    await back(tester);
    archive.heldSave = Completer<void>();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(RecentGamesPage), findsOneWidget);
    expect(archive.heldSave!.isCompleted, isFalse);
    expect(archive.activeId, 'game-40');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(RecentGamesPage), findsNothing);
    expect(find.text('Play'), findsOneWidget);
    archive.heldSave!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(RecentGamesPage), findsNothing);
    expect(find.text('Play'), findsOneWidget);
    await tester.tapAndSettle(find.text('Recent games'));
    expect(find.byType(RecentGamesPage), findsOneWidget);
    await back(tester);
    expect(find.byType(RecentGamesPage), findsNothing);
    expect(find.text('Play'), findsOneWidget);
  });

  testWidgets('the filter survives opening a game and clears on leaving', (
    tester,
  ) async {
    await mount(tester);
    final filter = find.byKey(const ValueKey('recent-games-filter'));
    // The tooltip names the button; the badge count is not read alone.
    expect(find.byTooltip('Filter games'), findsOneWidget);
    await tester.tapAndSettle(filter);
    await tester.tapAndSettle(find.text('Unfinished'));
    await tester.tapAndSettle(
      find.byKey(const ValueKey('recent-filter-apply')),
    );
    expect(row(41), findsOneWidget);
    expect(row(40), findsNothing);

    await tester.tapAndSettle(row(41));
    expect(find.byType(RecentGamesPage), findsNothing);
    await back(tester);
    await tester.tapAndSettle(find.widgetWithText(TextButton, 'Yes'));
    expect(find.byType(RecentGamesPage), findsOneWidget);
    expect(row(41), findsOneWidget);
    expect(row(40), findsNothing);
    expect(
      find.descendant(of: filter, matching: find.text('1')),
      findsOneWidget,
    );

    await back(tester);
    expect(find.text('Play'), findsOneWidget);
    await tester.tapAndSettle(find.text('Recent games'));
    expect(row(0), findsOneWidget);
    expect(find.descendant(of: filter, matching: find.text('1')), findsNothing);
  });
}
