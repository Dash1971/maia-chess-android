import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Saved games written by 2.7 and older: one JSON file per game.
Future<void> writeOldGame(
  Directory directory,
  String path,
  String id,
  String pgn,
) async {
  final file = File('${directory.path}/$path');
  await file.parent.create(recursive: true);
  await file.writeAsString(
    jsonEncode({
      'version': 1,
      'id': id,
      'updatedAt': '2026-11-01T00:00:00.000Z',
      'data': {
        'schema': 1,
        'type': 'game',
        'recentState': 'completed',
        'pgn': pgn,
      },
    }),
  );
}

void main() {
  late Directory directory;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('maia-update-');
  });
  tearDown(() => directory.delete(recursive: true));

  test(
    'old saved-game files move into the database, then are deleted',
    () async {
      await writeOldGame(directory, 'games/1-1.json', '1-1', '1. e4 *');
      // Only the backup copy survived an interrupted save.
      await writeOldGame(
        directory,
        'games/2-2.json.previous',
        '2-2',
        '1. d4 *',
      );
      await writeOldGame(
        directory,
        'games/import-3-3/import-3-3-00000001.json',
        'import-3-3-00000001',
        '1. c4 *',
      );
      await Directory('${directory.path}/.import-4-4.pending').create();

      final store = SessionRepository(directory);
      final games = await store.recent();

      expect(games.map((game) => game.data['pgn']).toSet(), {
        '1. e4 *',
        '1. d4 *',
        '1. c4 *',
      });
      expect(await Directory('${directory.path}/games').exists(), isFalse);
      expect(
        await Directory('${directory.path}/.import-4-4.pending').exists(),
        isFalse,
      );
      expect(store.takeUpdateFailedNotice(), isFalse);
      expect(await store.readPgnForExport('2-2'), '1. d4 *');
      expect((await store.open('1-1'))!['pgn'], '1. e4 *');
    },
  );

  test('a file that cannot be read is set aside and noted once; a moved game stays deleted', () async {
    await writeOldGame(directory, 'games/1-1.json', '1-1', '1. e4 *');
    final broken = File('${directory.path}/games/2-2.json');
    await broken.writeAsString('{broken');

    final store = SessionRepository(directory);
    expect((await store.recent()).single.data['pgn'], '1. e4 *');
    // Nothing is left to retry, so no "will be tried again" notice.
    expect(store.takeUpdateFailedNotice(), isFalse);
    // Noted once as "couldn't be updated", not as a newer-format item.
    expect(store.takeSetAsideNotice(), isTrue);
    expect(store.takeUnreadableNotice(), isFalse);
    expect(await Directory('${directory.path}/games').exists(), isFalse);
    expect(
      await File('${directory.path}/set-aside/2-2.json.unreadable')
          .readAsString(),
      '{broken',
    );

    // The user deletes the moved game before the next launch.
    await store.delete('1-1');

    // The next launch has nothing to move: no notice, no deleted game back.
    final relaunched = SessionRepository.forTesting(directory);
    expect(await relaunched.recent(), isEmpty);
    expect(relaunched.takeUpdateFailedNotice(), isFalse);
    expect(relaunched.takeUnreadableNotice(), isFalse);
    expect(relaunched.takeSetAsideNotice(), isFalse);
    expect(relaunched.recoveredOnOpenForTesting, isFalse);
  });

  test(
    'a saved game that cannot be read is skipped and left in place',
    () async {
      final store = SessionRepository(directory);
      await store.save({'type': 'game', 'pgn': '1. e4 *'});
      await store.startNew();
      await store.save({'type': 'game', 'pgn': '1. d4 *'});
      await store.startNew();
      final ids = (await store.recent()).map((game) => game.id).toList();
      final database = await databaseFactory.openDatabase(
        '${directory.path}/games.db',
      );
      await database.update(
        'game',
        {'data': '{broken'},
        where: 'id = ?',
        whereArgs: [ids.first],
      );

      final games = await store.recent();
      expect(games.single.id, ids.last);
      expect(store.takeUnreadableNotice(), isTrue);
      final rows = await database.query(
        'game',
        where: 'id = ?',
        whereArgs: [ids.first],
      );
      expect(rows.single['data'], '{broken');
    },
  );

  test(
    'an old file is kept while its stored row cannot be read (Codex review)',
    () async {
      await writeOldGame(directory, 'games/1-1.json', '1-1', '1. e4 *');
      final store = SessionRepository.forTesting(directory);
      expect((await store.recent()).single.id, '1-1');
      final database = await databaseFactory.openDatabase(
        '${directory.path}/games.db',
      );
      await database.update(
        'game',
        {'data': '{broken'},
        where: 'id = ?',
        whereArgs: ['1-1'],
      );
      // A retry finds the readable old file again.
      await writeOldGame(directory, 'games/1-1.json', '1-1', '1. e4 *');

      final relaunched = SessionRepository.forTesting(directory);
      await relaunched.recent();
      expect(await File('${directory.path}/games/1-1.json').exists(), isTrue);
      expect(relaunched.takeUpdateFailedNotice(), isTrue);
    },
  );

  test('a giant old game is set aside and the rest move', () async {
    final note = List.filled(100000, 'Long note ').join();
    await writeOldGame(directory, 'games/1-1.json', '1-1', '1. e4 {$note} *');
    await writeOldGame(directory, 'games/2-2.json', '2-2', '1. d4 *');
    final store = SessionRepository(directory);
    expect((await store.recent()).single.id, '2-2');
    expect(store.takeUpdateFailedNotice(), isFalse);
    expect(store.takeSetAsideNotice(), isTrue);
    expect(
      await File('${directory.path}/set-aside/1-1.json.too-large').exists(),
      isTrue,
    );
    expect(await Directory('${directory.path}/games').exists(), isFalse);
    // The next launch doesn't scan or recover again.
    final relaunched = SessionRepository.forTesting(directory);
    expect((await relaunched.recent()).single.id, '2-2');
    expect(relaunched.recoveredOnOpenForTesting, isFalse);
  });

  test('250 old files move in three batches', () async {
    for (var i = 0; i < 250; i++) {
      await writeOldGame(directory, 'games/b/$i-$i.json', '$i-$i', '1. e4 *');
    }
    final store = SessionRepository(directory);
    expect(await store.recent(), hasLength(250));
    expect(await Directory('${directory.path}/games').exists(), isFalse);
    expect(store.takeUpdateFailedNotice(), isFalse);
  });

  test('an imported game over 450 KB is skipped', () async {
    // Android reads at most about 2 MB per saved row.
    final note = List.filled(50000, 'Long note ').join();
    final store = SessionRepository(directory);
    final imported = await store.importCollection(
      await PgnCollection.parse('1. e4 {$note} *\n\n1. d4 *'),
    );
    expect(imported.imported, 1);
    expect(imported.duplicates, 0);
    expect((await store.recent()).single.data['pgn'], contains('1. d4'));
  });

  test('a live-game file that cannot be read is no live game', () async {
    final store = SessionRepository(directory);
    await store.save({'type': 'game', 'pgn': '1. e4 *'});
    final active = '${directory.path}/active.json';
    await Process.run('chmod', ['a-r', active]);
    addTearDown(() => Process.run('chmod', ['u+r', active]));
    expect(await SessionRepository(directory).load(), isNull);
  });
}
