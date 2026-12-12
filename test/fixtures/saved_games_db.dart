import 'dart:convert';
import 'dart:io';

import 'package:maia_chess/main.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// The saved-game envelope stored for [id] in [directory]'s database.
Future<Map<String, dynamic>?> savedGameRow(
  Directory directory,
  String id,
) async {
  final database = await databaseFactory.openDatabase(
    '${directory.path}/games.db',
  );
  final rows = await database.query('game', where: 'id = ?', whereArgs: [id]);
  return rows.isEmpty
      ? null
      : jsonDecode(rows.single['data'] as String) as Map<String, dynamic>;
}

/// Every saved-game row in [directory]'s database, as `row:<id>` to its data,
/// so file snapshots can include the database's contents.
Future<Map<String, String>> savedGameRows(Directory directory) async {
  final path = '${directory.path}/games.db';
  if (!await File(path).exists()) return {};
  final database = await databaseFactory.openDatabase(path);
  return {
    for (final row in await database.query('game', orderBy: 'id'))
      'row:${row['id']}': row['data'] as String,
  };
}

/// Makes every saved-game row write fail, as a full or broken disk would.
Future<void> blockSavedGameWrites(SessionRepository repository) async =>
    (await repository.databaseForTesting).execute(
      'CREATE TRIGGER block_writes BEFORE INSERT ON game '
      "BEGIN SELECT RAISE(ABORT, 'blocked'); END",
    );

Future<void> allowSavedGameWrites(SessionRepository repository) async =>
    (await repository.databaseForTesting).execute('DROP TRIGGER block_writes');
