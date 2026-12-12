import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fixtures/saved_game.dart';
import 'fixtures/recent_export.dart';

void main() {
  late Directory directory;
  late SessionRepository store;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('maia-saved-sql-');
    store = SessionRepository(directory);
  });
  tearDown(() => directory.delete(recursive: true));

  String game(int i) => '[Event "Game $i"]\n[Result "*"]\n\n1. e4 *';
  Future<PgnCollection> games(int count) => PgnCollection.parse(
    [for (var i = 0; i < count; i++) game(i)].join('\n\n'),
  );

  test('a failed live-game write keeps the previous save whole', () async {
    await store.save({'type': 'game', 'pgn': '1. e4 *'});
    // A directory where the temporary file goes makes the next write fail,
    // as a full disk would.
    await Directory('${directory.path}/active.json.tmp').create();
    await expectLater(
      store.save({'type': 'game', 'pgn': '1. d4 *'}),
      throwsA(isA<FileSystemException>()),
    );
    final restarted = SessionRepository(directory);
    expect(savedGamePgn((await restarted.load())!), '1. e4 *');
  });

  test(
    'a version 1 database gains fingerprints and still finds duplicates',
    () async {
      final source = await Directory.systemTemp.createTemp(
        'maia-saved-sql-v2-',
      );
      addTearDown(() => source.delete(recursive: true));
      final first = SessionRepository(source);
      await first.importCollection(await games(3));
      final rows = await (await first.databaseForTesting).query(
        'game',
        columns: ['id', 'lastModified', 'data'],
      );

      // The same games in the 2.8.0-beta.2 table, without fingerprint columns.
      final v1 = await databaseFactory.openDatabase(
        '${directory.path}/games.db',
        options: OpenDatabaseOptions(
          version: 1,
          singleInstance: false,
          onCreate: (db, _) => db.execute(
            'CREATE TABLE game(id TEXT PRIMARY KEY NOT NULL, '
            'lastModified TEXT NOT NULL, data TEXT NOT NULL)',
          ),
        ),
      );
      for (final row in rows) {
        await v1.insert('game', row);
      }
      await v1.close();

      final result = await store.importCollection(await games(4));
      expect(result.imported, 1);
      expect(result.duplicates, 3);
      final db = await store.databaseForTesting;
      expect(await db.getVersion(), 3);
      expect(await db.query('game', where: 'fingerprint IS NULL'), isEmpty);
      expect(await db.query('game'), hasLength(4));
    },
  );

  test('a database an older build reopened still opens', () async {
    // An older build resets the version number but keeps the new columns.
    final reopened = await databaseFactory.openDatabase(
      '${directory.path}/games.db',
      options: OpenDatabaseOptions(
        version: 1,
        singleInstance: false,
        onCreate: (db, _) => db.execute(
          'CREATE TABLE game(id TEXT PRIMARY KEY NOT NULL, '
          'lastModified TEXT NOT NULL, data TEXT NOT NULL, '
          'fingerprint TEXT, importFingerprint TEXT)',
        ),
      ),
    );
    await reopened.close();
    expect((await store.importCollection(await games(2))).imported, 2);
    expect(await (await store.databaseForTesting).getVersion(), 3);
  });

  test('a saved game is checked again at the next import', () async {
    await store.save({
      'type': 'game',
      'pgn': game(1),
      'recentState': 'completed',
    });
    await store.startNew();
    final db = await store.databaseForTesting;
    expect(
      (await db.query('game', columns: ['fingerprint'])).single['fingerprint'],
      isNull,
    );
    final result = await store.importCollection(await games(2));
    expect(result.duplicates, 1);
    expect(result.imported, 1);
    expect(await db.query('game', where: 'fingerprint IS NULL'), isEmpty);
  });

  test('delete and export work past one statement\'s 500 games', () async {
    final result = await store.importCollection(await games(1200));
    expect(result.imported, 1200);
    final ids = [for (final game in await store.recent()) game.id];
    expect(ids, hasLength(1200));

    final convert = await store.exportReader(ids);
    expect(await Future.wait(ids.map(convert)), everyElement(isNotNull));

    await store.deleteMany(ids.take(1100));
    expect(await store.recent(), hasLength(100));
    await store.deleteMany(ids);
    expect(await store.recent(), isEmpty);
  });

  test('export reads only the page of games it has reached', () async {
    await store.importCollection(await games(250));
    final ids = [for (final game in await store.recent()) game.id];
    final convert = await store.exportReader(ids);
    expect(await convert(ids[0]), isNotNull);
    // Games past the first page of 100 are not read yet, so deleting them
    // now shows they were never held.
    await store.deleteMany(ids.skip(100));
    expect(await convert(ids[99]), isNotNull);
    expect(await convert(ids[100]), isNull);
    expect(await convert(ids[249]), isNull);
  });

  test('export reads large games about 1 MB at a time', () async {
    final comment = 'x' * 400000;
    // Imports have the same 5 MiB limit, so add the games five at a time.
    for (var batch = 0; batch < 3; batch++) {
      await store.importCollection(
        await PgnCollection.parse(
          [
            for (var i = batch * 5; i < batch * 5 + 5; i++)
              '[Event "Big $i"]\n[Result "*"]\n\n1. e4 { $comment } *',
          ].join('\n\n'),
        ),
      );
    }
    final ids = [for (final game in await store.recent()) game.id];
    final convert = await store.exportReader(ids);
    // About 1 MB is read at a time: deleting the rest after the first read
    // shows the next games were not held.
    expect(await convert(ids[0]), isNotNull);
    await store.deleteMany(ids.skip(3));
    expect(await convert(ids[2]), isNotNull);
    expect(await convert(ids[3]), isNull);
    await store.deleteMany(ids);
  });

  test('export of large games splits into files that import back', () async {
    final comment = 'x' * 400000;
    for (var batch = 0; batch < 3; batch++) {
      await store.importCollection(
        await PgnCollection.parse(
          [
            for (var i = batch * 5; i < batch * 5 + 5; i++)
              '[Event "Big $i"]\n[Result "*"]\n\n1. e4 { $comment } *',
          ].join('\n\n'),
        ),
      );
    }
    final ids = [for (final game in await store.recent()) game.id];
    final convert = await store.exportReader(ids);
    final files = await exportRecentFiles(ids, convert);
    expect(files.length, greaterThan(1));
    var games = 0;
    for (final file in files) {
      expect(
        utf8.encode(file).length,
        lessThanOrEqualTo(RecentGamesPgn.maxBytes),
      );
      games += (await PgnCollection.parse(file)).games.length;
    }
    expect(games, 15);
  });

  group('recovery from an interrupted open', () {
    test('is on for a new database and off once it is current', () async {
      await store.importCollection(await games(1));
      expect(store.recoveredOnOpenForTesting, isTrue);
      final reopened = SessionRepository(directory);
      await reopened.importCollection(await games(1));
      expect(reopened.recoveredOnOpenForTesting, isFalse);
    });

    test('is on while a version 1 database upgrades', () async {
      final v1 = await databaseFactory.openDatabase(
        '${directory.path}/games.db',
        options: OpenDatabaseOptions(
          version: 1,
          singleInstance: false,
          onCreate: (db, _) => db.execute(
            'CREATE TABLE game(id TEXT PRIMARY KEY NOT NULL, '
            'lastModified TEXT NOT NULL, data TEXT NOT NULL)',
          ),
        ),
      );
      await v1.close();
      expect(Directory('${directory.path}/games').existsSync(), isFalse);
      await store.importCollection(await games(1));
      expect(store.recoveredOnOpenForTesting, isTrue);
      expect(await (await store.databaseForTesting).getVersion(), 3);
      final reopened = SessionRepository(directory);
      await reopened.importCollection(await games(1));
      expect(reopened.recoveredOnOpenForTesting, isFalse);
    });
  });
}
