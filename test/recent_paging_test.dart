import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/l10n/app_localizations.dart';
import 'package:maia_chess/main.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fixtures/view.dart';
import 'fixtures/widget_actions.dart';

/// Recent's order before paging (2.8.0-beta.5): newest day first, then a
/// known start time before an unknown one, newest first, then by id.
int oldOrder(RecentSession a, RecentSession b) {
  final day = (b.history.playedOn ?? '').compareTo(a.history.playedOn ?? '');
  if (day != 0) return day;
  final aStart = a.history.startedAt;
  final bStart = b.history.startedAt;
  if (aStart != null && bStart == null) return -1;
  if (aStart == null && bStart != null) return 1;
  final time = aStart == null ? 0 : bStart!.compareTo(aStart);
  return time != 0 ? time : b.id.compareTo(a.id);
}

void main() {
  late Directory directory;
  late SessionRepository store;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('maia-recent-paging-');
    store = SessionRepository.forTesting(directory);
  });
  tearDown(() => directory.delete(recursive: true));

  String imported(int i, {String? date, String moves = '1. e4 e5 1-0'}) =>
      '[Event "Game $i"]\n[White "W$i"]\n[Black "B$i"]\n'
      '${date == null ? '' : '[Date "$date"]\n'}[Result "1-0"]\n\n$moves';

  /// Imports on several days and with no day, and played games with start
  /// times, two of them on a day that also has imports.
  Future<void> mixedLibrary() async {
    await store.importCollection(
      await PgnCollection.parse(
        [
          for (var i = 0; i < 25; i++)
            imported(
              i,
              date: i % 5 == 0 ? null : '2026.0${1 + i % 4}.1${i % 3}',
            ),
        ].join('\n\n'),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await store.startNew(
        gameStartedAt: DateTime.utc(2026, i < 2 ? 2 : 6, 10, 9 + i),
      );
      await store.save({
        'type': 'game',
        'pgn': '1. e4 e5 *',
        'recentState': 'completed',
        'playerIsWhite': i.isEven,
      });
    }
    await store.startNew();
  }

  Future<List<RecentSession>> pages(
    SessionRepository store, {
    int max = 7,
    RecentFilter filter = const RecentFilter(),
  }) async {
    final games = <RecentSession>[];
    RecentCursor? after;
    do {
      final page = await store.recentPage(
        after: after,
        filter: filter,
        max: max,
      );
      expect(page.games.length, lessThanOrEqualTo(max + 1));
      games.addAll(page.games);
      after = page.next;
    } while (after != null);
    return games;
  }

  Future<List<String>> savedIds(SessionRepository store) async => [
    for (final row in await (await store.databaseForTesting).query(
      'game',
      columns: ['id'],
    ))
      row['id'] as String,
  ];

  test('pages keep the order Recent had before paging', () async {
    await mixedLibrary();
    final games = await pages(store);
    expect(
      games.map((game) => game.id).toSet(),
      (await savedIds(store)).toSet(),
    );
    expect(games.map((game) => game.id), hasLength(31));
    expect(
      games.map((game) => game.id),
      ([...games]..sort(oldOrder)).map((game) => game.id),
    );
    expect(
      (await store.recent()).map((game) => game.id),
      games.map((game) => game.id),
    );
  });

  test('a filtered page reads on until it has a full page', () async {
    await mixedLibrary();
    // Imports never match a side, so 3 of 31 games are White.
    const white = RecentFilter(white: true);
    final first = await store.recentPage(filter: white, max: 2);
    expect(first.games, hasLength(2));
    expect(first.hasMore, isTrue);
    final rest = await store.recentPage(
      after: first.next,
      filter: white,
      max: 2,
    );
    expect(rest.games, hasLength(1));
    final all = [...first.games, ...rest.games];
    expect(all.every(white.matches), isTrue);
    expect((await pages(store, filter: white)).length, 3);
    expect(await store.recentIds(filter: white), [
      for (final game in all) game.id,
    ]);
  });

  test('a filter few games match reads a bounded part per page', () async {
    // 400 imports, then one game played as White, the oldest.
    await store.startNew(gameStartedAt: DateTime.utc(2020, 1, 1, 9));
    await store.save({
      'type': 'game',
      'pgn': '1. e4 e5 *',
      'recentState': 'completed',
      'playerIsWhite': true,
    });
    await store.startNew();
    await store.importCollection(
      await PgnCollection.parse(
        [for (var i = 0; i < 400; i++) imported(i, date: '2026.03.01')]
            .join('\n\n'),
      ),
    );
    const white = RecentFilter(white: true);
    final first = await store.recentPage(filter: white);
    expect(first.games, isEmpty);
    expect(first.hasMore, isTrue);
    expect(await pages(store, filter: white), hasLength(1));
    expect(await store.recentIds(filter: white), hasLength(1));
  });

  test('ids without a filter come from the index, in order', () async {
    await mixedLibrary();
    final listed = [for (final game in await pages(store)) game.id];
    expect(await store.open(listed[5]), isNotNull);
    expect(await store.recentIds(), listed);
  });

  test('a game that can\'t be read is left out, not fatal', () async {
    await mixedLibrary();
    final listed = [for (final game in await pages(store)) game.id];
    final db = await store.databaseForTesting;
    await db.update(
      'game',
      {'data': '{broken', 'recentOrder': null},
      where: 'id = ?',
      whereArgs: [listed[3]],
    );
    // The notice is ready after the first page, not only the last.
    await store.recentPage();
    expect(store.takeUnreadableNotice(), isTrue);
    final after = [for (final game in await pages(store)) game.id];
    expect(after, [...listed]..removeAt(3));
    expect(await store.recentIds(), after);
  });

  test('a game opened from Recent is listed once, in its place', () async {
    await mixedLibrary();
    final before = [for (final game in await pages(store)) game.id];
    // Opening a game makes it the live game, outside the table's order.
    expect(await store.open(before[9]), isNotNull);
    expect([for (final game in await pages(store, max: 4)) game.id], before);
    expect(await store.sortRecentIds([before[20], before[9], before[3]]), [
      before[3],
      before[9],
      before[20],
    ]);
  });

  test('large games are read a few at a time and all arrive', () async {
    // About 120 KB each, so one 1 MB read holds 8 of them.
    final moves = '{${'x' * 120000}} 1. e4 e5 1-0';
    await store.importCollection(
      await PgnCollection.parse(
        [
          for (var i = 0; i < 30; i++)
            imported(
              i,
              date: '2026.01.${(i + 1).toString().padLeft(2, '0')}',
              moves: moves,
            ),
        ].join('\n\n'),
      ),
    );
    final page = await store.recentPage();
    expect(page.games, hasLength(20));
    expect(page.games.first.title, 'W29 — B29');
    expect((await pages(store, max: 20)).length, 30);
  });

  test('a 2.8.0-beta.5 database is put in order when it opens', () async {
    final source = await Directory.systemTemp.createTemp('maia-recent-v2-');
    addTearDown(() => source.delete(recursive: true));
    final first = SessionRepository.forTesting(source);
    store = first;
    await mixedLibrary();
    final expected = [for (final game in await pages(first)) game.id];
    final rows = await (await first.databaseForTesting).query(
      'game',
      columns: [
        'id',
        'lastModified',
        'data',
        'fingerprint',
        'importFingerprint',
      ],
    );

    // The beta.5 table: no recentOrder column, version 2.
    final v2 = await databaseFactory.openDatabase(
      '${directory.path}/games.db',
      options: OpenDatabaseOptions(
        version: 2,
        singleInstance: false,
        onCreate: (db, _) => db.execute(
          'CREATE TABLE game(id TEXT PRIMARY KEY NOT NULL, '
          'lastModified TEXT NOT NULL, data TEXT NOT NULL, '
          'fingerprint TEXT, importFingerprint TEXT)',
        ),
      ),
    );
    for (final row in rows) {
      await v2.insert('game', row);
    }
    await v2.close();

    final upgraded = SessionRepository.forTesting(directory);
    expect([for (final game in await pages(upgraded)) game.id], expected);
    final db = await upgraded.databaseForTesting;
    expect(await db.getVersion(), 3);
    expect(await db.query('game', where: 'recentOrder IS NULL'), isEmpty);
    expect(await db.query('game', where: "recentOrder = ''"), isEmpty);
    expect(upgraded.recoveredOnOpenForTesting, isTrue);
  });

  test('a database an older build wrote to is put in order again', () async {
    await mixedLibrary();
    final expected = [for (final game in await pages(store)) game.id];
    final db = await store.databaseForTesting;
    // An older build resets the version, and each game it saves gets NULL.
    await db.update('game', {'recentOrder': null});
    await db.setVersion(2);
    await db.close();
    final reopened = SessionRepository.forTesting(directory);
    expect([for (final game in await pages(reopened)) game.id], expected);
  });

  group('Recent screen', () {
    late _Library library;
    setUp(() {
      library = _Library(80);
      ActiveSessionStore.setTestRepository(library);
    });
    tearDown(() => ActiveSessionStore.setTestRepository(null));

    Future<void> mount(WidgetTester tester) async {
      setTestView(tester, const Size(412, 915));
      await tester.pumpWidgetAndSettle(
        const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: RecentGamesPage(),
        ),
      );
    }

    testWidgets('loads 20 games, then more as the list scrolls', (
      tester,
    ) async {
      await mount(tester);
      expect(library.requests, [(null, 20)]);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('recent-game-game-79')),
        600,
      );
      await tester.pumpAndSettle();
      expect(library.requests.length, 4);
      expect(library.requests.skip(1).every((r) => r.$2 == 20), isTrue);
    });

    testWidgets('empty pages with more to read keep loading', (tester) async {
      library.emptyPages = 3;
      await mount(tester);
      expect(library.requests, hasLength(4));
      expect(find.text('No games found'), findsNothing);
      expect(find.byKey(const ValueKey('recent-game-game-0')), findsOneWidget);
    });

    testWidgets('Select all and Delete all cover games not loaded yet', (
      tester,
    ) async {
      await mount(tester);
      await tester.longPress(find.byKey(const ValueKey('recent-game-game-0')));
      await tester.pumpAndSettle();
      await tester.tapAndSettle(find.byKey(const ValueKey('select-all-games')));
      expect(find.text('80 selected'), findsOneWidget);
      // All are selected, so the button now clears the selection.
      await tester.tapAndSettle(find.byKey(const ValueKey('select-all-games')));
      expect(find.text('0 selected'), findsOneWidget);
      await tester.tapAndSettle(find.byTooltip('Cancel'));

      await tester.tapAndSettle(
        find.byKey(const ValueKey('recent-games-menu')),
      );
      await tester.tapAndSettle(find.text('Delete all games'));
      expect(find.text('Delete 80 games?'), findsOneWidget);
      await tester.tapAndSettle(find.text('Delete'));
      expect(library.deleted, hasLength(80));
    });
  });
}

/// Pages an in-memory library as the store does, recording each request.
class _Library extends SessionRepository {
  _Library(int count)
    : games = [
        for (var i = 0; i < count; i++)
          RecentSession('game-$i', DateTime.utc(2026), {
            'schema': 1,
            'type': 'game',
            'recentState': 'completed',
            'pgn': '1. f3 e5 2. g4 Qh4# 0-1',
            'playerIsWhite': true,
          }),
      ],
      super(Directory('unused-recent-paging-test'));

  final List<RecentSession> games;
  final requests = <(String?, int)>[];
  final deleted = <String>[];

  /// Pages that come back empty but with more to read, as a filter few
  /// games match does.
  int emptyPages = 0;

  @override
  Future<RecentPage> recentPage({
    RecentCursor? after,
    RecentFilter filter = const RecentFilter(),
    int max = 20,
  }) async {
    requests.add((after?.id, max));
    if (emptyPages > 0) {
      emptyPages--;
      return const RecentPage([], RecentCursor('', 'none'));
    }
    final all = [
      for (final game in games)
        if (!deleted.contains(game.id) && filter.matches(game)) game,
    ];
    final start = after == null
        ? 0
        : all.indexWhere((game) => game.id == after.id) + 1;
    final page = all.skip(start).take(max).toList();
    return RecentPage(
      page,
      start + page.length >= all.length ? null : RecentCursor('', page.last.id),
    );
  }

  @override
  Future<List<String>> sortRecentIds(Iterable<String> ids) async {
    final wanted = ids.toSet();
    return [
      for (final game in games)
        if (wanted.contains(game.id) && !deleted.contains(game.id)) game.id,
    ];
  }

  @override
  Future<List<String>> recentIds({
    RecentFilter filter = const RecentFilter(),
  }) async => [
    for (final game in games)
      if (!deleted.contains(game.id) && filter.matches(game)) game.id,
  ];

  @override
  Future<void> deleteMany(Iterable<String> ids) async => deleted.addAll(ids);
}
