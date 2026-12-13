part of '../main.dart';

Object? _sessionPgn(Map? data) {
  final session = data?['session'];
  final tree = data?['tree'];
  final pgn =
      data?['pgn'] ??
      (session is Map ? session['pgn'] : null) ??
      (tree is Map ? tree['pgn'] : null);
  return pgn;
}

/// A saved game keeps one copy of its moves (#461): its tree, or the original
/// PGN when it has none. Export builds the PGN the way Review does.
String? _savedGamePgn(Map? data) {
  if (data?['tree'] case final Map tree) {
    return NativeTree.fromJson(tree).exportPlayed();
  }
  final pgn = _sessionPgn(data);
  return pgn is String ? pgn : null;
}

class RecentSession {
  RecentSession(this.id, this.updatedAt, this.data, {GameHistory? history})
    : history = history ?? GameHistory.fromLegacy(data),
      _hasPgn = _sessionPgn(data) != null,
      _headerTags = _readHeaderTags(data);

  RecentSession._light(RecentSession game)
    : id = game.id,
      updatedAt = game.updatedAt,
      history = game.history,
      data = {
        for (final key in _rowKeys)
          if (game.data.containsKey(key)) key: game.data[key],
      },
      _hasPgn = game._hasPgn,
      _headerTags = game._headerTags
          ?.where((tag) => tag.$1 == 'Result' || tag.$1 == 'Opening')
          .toList();

  /// What Recent's list keeps: only what its rows and filters read, not the
  /// whole game, as Lichess's game list keeps `ExportedGame.data` (a
  /// `LightExportedGame`, game_history.dart). A row stays a few hundred
  /// bytes however long the game or its analysis.
  RecentSession get light => RecentSession._light(this);

  static const _rowKeys = [
    'importedPgn',
    'importedWhite',
    'importedBlack',
    'importedResult',
    'elo',
    'playerIsWhite',
    'recentState',
    'forcedResult',
    'drillAttemptId',
    // The time control, for the row's speed icon.
    'timePreset',
    'customMinutes',
    'customIncrement',
  ];

  final GameHistory history;
  final String id;
  final DateTime updatedAt;
  final Map<String, dynamic> data;
  final bool _hasPgn;
  bool get isIncomplete => resultLabel == 'Incomplete';
  bool get isDrill => data['drillAttemptId'] is String;

  /// Read only the header block, never Result-like text in comments/variations.
  /// Null means ambiguous/malformed; '*' means no completed result is known.
  String? get _pgnResult {
    if (!_hasPgn) return '*';
    final tags = _headerTags;
    if (tags == null) return null;
    String? result;
    for (final (name, value) in tags) {
      if (name == 'Result') {
        if (result != null) {
          return null; // Duplicate tags are not authoritative.
        }
        result = value;
      }
    }
    return result == null || result == '*' || _isFinalResult(result)
        ? result ?? '*'
        : null;
  }

  /// The PGN's header tags in order; null when there is no PGN text or its
  /// header block is malformed or truncated.
  final List<(String, String)>? _headerTags;
  static List<(String, String)>? _readHeaderTags(Map data) {
    final source = _sessionPgn(data);
    if (source is! String) return null;
    final headers = source.substring(0, min(source.length, 8192));
    final tag = RegExp(r'\s*\[([A-Za-z0-9_]+)\s+"((?:[^"\\]|\\.)*)"\s*\]');
    var offset = headers.startsWith('\uFEFF') ? 1 : 0;
    final tags = <(String, String)>[];
    while (true) {
      final match = tag.matchAsPrefix(headers, offset);
      if (match == null) break;
      offset = match.end;
      tags.add((match[1]!, match[2]!));
    }
    final remainder = headers.substring(offset).trimLeft();
    if (remainder.startsWith('[') ||
        (remainder.isEmpty && source.length > headers.length)) {
      return null; // Malformed or truncated header block.
    }
    return tags;
  }

  /// The PGN's Opening tag, shown under the title as Lichess's game list does.
  /// Drills start from set positions and have none.
  String? get openingName {
    if (isDrill) return null;
    final tags = _headerTags;
    if (tags == null) return null;
    for (final (name, value) in tags) {
      if (name == 'Opening' && value.trim().isNotEmpty) {
        return value.replaceAll(r'\"', '"').replaceAll(r'\\', '\\').trim();
      }
    }
    return null;
  }

  String get title {
    if (data['importedPgn'] == true) {
      return '${data['importedWhite'] ?? 'White'} — ${data['importedBlack'] ?? 'Black'}';
    }
    final maia = 'Maia ${data['elo'] ?? 1600}';
    final playerIsWhite = data['playerIsWhite'];
    return playerIsWhite is! bool || playerIsWhite
        ? 'Player — $maia'
        : '$maia — Player';
  }

  String localizedTitle(BuildContext context) {
    final strings = l10n(context);
    if (data['importedPgn'] == true) {
      return '${data['importedWhite'] ?? strings.white} — ${data['importedBlack'] ?? strings.black}';
    }
    final rating = data['elo'];
    final displayRating = NumberFormat(
      '0',
      strings.localeName,
    ).format(rating is num ? rating : 1600);
    return strings.recentVsMaia(displayRating);
  }

  String localizedResult(BuildContext context) {
    final result = resultLabel;
    return result == 'Incomplete'
        ? l10n(context).recentIncomplete
        : result == 'Completed'
        ? l10n(context).recentCompleted
        : result;
  }

  String get resultLabel {
    if (data['recentState'] == 'incomplete') return 'Incomplete';
    final forcedResult = data['forcedResult'];
    // Resignation/timeouts can override an unfinished PGN. Invalid forced data
    // must not silently fall back to a different historical result.
    if (forcedResult != null) {
      return forcedResult is String && _isFinalResult(forcedResult)
          ? forcedResult
          : 'Completed';
    }
    final importedResult = data['importedResult'];
    if (data['importedPgn'] == true &&
        importedResult is String &&
        _isFinalResult(importedResult)) {
      return importedResult;
    }
    final result = _pgnResult;
    if (result != null && _isFinalResult(result)) return result;
    return data['recentState'] == null && result == '*'
        ? 'Incomplete'
        : 'Completed';
  }

  RecentGameOutcome get outcome => data['importedPgn'] == true
      ? RecentGameOutcome.unknown
      : switch (resultLabel) {
          'Incomplete' => RecentGameOutcome.incomplete,
          '1/2-1/2' => RecentGameOutcome.draw,
          '1-0' => switch (data['playerIsWhite']) {
            true => RecentGameOutcome.win,
            false => RecentGameOutcome.loss,
            _ => RecentGameOutcome.unknown,
          },
          '0-1' => switch (data['playerIsWhite']) {
            false => RecentGameOutcome.win,
            true => RecentGameOutcome.loss,
            _ => RecentGameOutcome.unknown,
          },
          _ => RecentGameOutcome.unknown,
        };

  static bool _isFinalResult(String result) =>
      result == '1-0' || result == '0-1' || result == '1/2-1/2';
}

/// Where a page of Recent ends: the last game read, by its place in
/// Recent's order (`recentOrder`, then id), newest first.
class RecentCursor implements Comparable<RecentCursor> {
  const RecentCursor(this.order, this.id);
  final String order;
  final String id;

  @override
  int compareTo(RecentCursor other) {
    final byOrder = order.compareTo(other.order);
    return byOrder != 0 ? byOrder : id.compareTo(other.id);
  }
}

/// One page of Recent; [next] is null after the last one.
class RecentPage {
  const RecentPage(this.games, this.next);
  final List<RecentSession> games;
  final RecentCursor? next;
  bool get hasMore => next != null;
}

/// Presentation only: no mutation of saved games or persisted statistics.
enum RecentGameOutcome {
  win,
  loss,
  draw,
  incomplete,
  unknown;

  Color? colorFor(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    return switch (this) {
      // Lichess styles/lichess_colors.dart: one green and one red in both
      // themes.
      win => const Color(0xff629924),
      loss => const Color(0xffcc3333),
      draw => Color(dark ? 0xffbdbdbd : 0xff616161),
      incomplete => Color(dark ? 0xff8cbbd9 : 0xff326480),
      unknown => null,
    };
  }
}

/// Bundled date names; loading them is synchronous despite the Future.
final _dateSymbols = initializeDateFormatting();

String _recentGameDate(BuildContext context, DateTime? date) {
  if (date == null) return l10n(context).dateUnknown;
  unawaited(_dateSymbols);
  return DateFormat.yMMMd(l10n(context).localeName).format(date);
}

/// One PGN import, sent to the worker isolate.
class _ImportJob {
  const _ImportJob(
    this.collection,
    this.live,
    this.batch,
    this.now,
    this.progress,
    this.total,
    this.done,
  );

  final PgnCollection collection;
  final String? live;
  final String batch;
  final DateTime now;
  final SendPort progress;
  final int total;

  /// Steps done before the worker starts: saved rows filled in.
  final int done;
}

class _ImportProgress {
  _ImportProgress(this.job, {this.completed = 0}) {
    _report(force: true);
  }

  final _ImportJob job;
  int completed;
  final _timer = Stopwatch()..start();

  void step() {
    completed++;
    _report();
  }

  void done() => job.progress.send(<int>[job.total, job.total]);

  void _report({bool force = false}) {
    if (force || _timer.elapsedMilliseconds >= 40) {
      job.progress.send(<int>[completed, job.total]);
      _timer.reset();
    }
  }
}

typedef _OldFiles = ({
  bool hasOldGames,
  List<File> activeCopies,
  List<Directory> staging,
});

/// Saved games are rows in one SQLite `game` table, in the shape of Lichess's
/// `game_storage.dart` plus two duplicate-check columns (D78). The live game is one plain JSON file, like Lichess's
/// `offline_computer_game_storage.dart`.
class SessionRepository {
  SessionRepository(this.directory)
    : _inline = false,
      _inMemory = false,
      _liveGameOnly = false;

  /// Tests decode on the calling isolate. [inMemory] keeps the database in
  /// memory for widget tests whose files live in a memory file system.
  @visibleForTesting
  SessionRepository.forTesting(this.directory, {this._inMemory = false})
    : _inline = true,
      _liveGameOnly = false;

  /// Only the live game, in one file, as Lichess's
  /// `offline_computer_game_storage.dart`: no saved-games database is opened,
  /// so the live game never depends on one. Used for the drill checkpoint.
  SessionRepository.liveGameOnly(this.directory, {this._inline = false})
    : _inMemory = false,
      _liveGameOnly = true;

  final Directory directory;
  final bool _inline;
  final bool _inMemory;
  final bool _liveGameOnly;
  Future<void>? _tail;
  sql.Database? _database;
  Future<sql.Database>? _opening;
  String? _activeId;
  Map<String, dynamic>? _activeEnvelope;
  bool _activeLoaded = false;
  bool _unreadableNotice = false;
  bool _updateFailedNotice = false;
  bool _setAsideNotice = false;
  final _noticedUnreadable = <String>{};

  static const _table = 'game';
  static final _memoryDatabases = <String, sql.Database>{};

  /// Forget in-memory test databases between widget tests.
  @visibleForTesting
  static void resetTestDatabases() => _memoryDatabases.clear();

  /// The saved-games database, for tests that make a write fail.
  @visibleForTesting
  Future<sql.Database> get databaseForTesting => _db;

  /// Whether the last open rolled back a transaction left by an ended engine.
  @visibleForTesting
  bool get recoveredOnOpenForTesting => _recoverOnOpen;
  bool _recoverOnOpen = false;

  /// True while the one-time move of old saved-game files has taken over a
  /// second. Home shows a short "Updating your saved games…" line meanwhile.
  static final updatingSavedGames = ValueNotifier<bool>(false);

  /// True while the database opens, which includes any schema upgrade and the
  /// one-time move. Home ignores Back meanwhile: Back would end the app's
  /// Flutter side mid-transaction and leave that transaction open (D77).
  static final movingSavedGames = ValueNotifier<bool>(false);

  /// The notice shows once per item per app run.
  void _noteUnreadable(Iterable<String> keys) {
    for (final key in keys) {
      if (_noticedUnreadable.add(key)) _unreadableNotice = true;
    }
  }

  bool takeUnreadableNotice() {
    final pending = _unreadableNotice;
    _unreadableNotice = false;
    return pending;
  }

  bool takeUpdateFailedNotice() {
    final pending = _updateFailedNotice;
    _updateFailedNotice = false;
    return pending;
  }

  /// Old 2.7 game files that couldn't be moved and were set aside (kept, not
  /// retried); shown once.
  bool takeSetAsideNotice() {
    final pending = _setAsideNotice;
    _setAsideNotice = false;
    return pending;
  }

  void _rememberActive(Map<String, dynamic>? envelope) {
    // Freeze legacy history from the original payload before exposing any data
    // to a screen or replacing it with an edited autosave snapshot.
    _activeEnvelope =
        envelope != null && GameHistory.gameData(envelope['data']) != null
        ? _withHistory(envelope)
        : envelope;
    _activeLoaded = true;
    _activeId =
        envelope != null &&
            (envelope['data'] != null || envelope.containsKey('gameHistory'))
        ? envelope['id'] as String
        : null;
  }

  Future<Map<String, dynamic>?> _current() async {
    if (!_activeLoaded) _rememberActive(await _readActive());
    return _activeEnvelope;
  }

  static Map<String, dynamic> _withHistory(Map<String, dynamic> envelope) {
    if (GameHistory.gameData(envelope['data']) == null) {
      return {...envelope}..remove('gameHistory');
    }
    // Presence, including an explicitly unknown date, is authoritative.
    if (envelope.containsKey('gameHistory')) return envelope;
    return {
      ...envelope,
      'gameHistory': GameHistory.fromLegacy(envelope['data']).toJson(),
    };
  }

  /// One operation at a time. The first one opens the database, which also
  /// moves any old saved-game files into it.
  Future<T> _serial<T>(Future<T> Function() action) {
    final result = Completer<T>();
    late final Future<void> pending;
    pending = (_tail ?? Future<void>.value()).then((_) async {
      try {
        if (!_liveGameOnly) await _db;
        result.complete(await action());
      } catch (error, stack) {
        result.completeError(error, stack);
      } finally {
        if (identical(_tail, pending)) _tail = null;
      }
    });
    _tail = pending;
    return result.future;
  }

  // Keep the opened database, not a pending result, so later calls never wait
  // on an earlier zone. A failed open (for example, a full disk) is retried.
  Future<sql.Database> get _db async {
    if (_liveGameOnly) throw StateError('A live-game-only store has no games.');
    if (_database case final db?) return db;
    final opening = _opening ??= _openDatabase();
    try {
      return _database = await opening;
    } finally {
      if (identical(_opening, opening)) _opening = null;
    }
  }

  Future<sql.Database> _openDatabase() async {
    movingSavedGames.value = true;
    try {
      return await _openAndMove();
    } finally {
      movingSavedGames.value = false;
    }
  }

  static const _schemaVersion = 3;

  String get _databasePath => '${directory.path}/games.db';

  Future<sql.Database> _openAndMove() async {
    final old = await _findOldFiles();
    _recoverOnOpen = !_inMemory && (old != null || await _schemaWorkPending());
    final options = sql.OpenDatabaseOptions(
      version: _schemaVersion,
      singleInstance: !_inMemory,
      // Back, or Android closing the screen, during the one-time work at open
      // (creating or upgrading the table, moving old files) can end the app's
      // Flutter side while the process lives on, leaving that transaction open
      // in sqflite. On reopen, roll the dead transaction back so the work can
      // run again; otherwise every query waits behind it and Home stays
      // disabled. Only while that work is pending: no other isolate opens this
      // database, and Lichess keeps sqflite's release default (off). See
      // docs/LICHESS_DIFFERENCES.md.
      rollbackActiveTransactionOnOpen: _recoverOnOpen,
      onCreate: (db, _) async {
        await db.execute(
          'CREATE TABLE $_table('
          'id TEXT PRIMARY KEY NOT NULL, '
          'lastModified TEXT NOT NULL, '
          'data TEXT NOT NULL, '
          'fingerprint TEXT, '
          'importFingerprint TEXT, '
          'recentOrder TEXT)',
        );
        await _createFingerprintIndexes(db);
        await _createRecentOrderIndex(db);
      },
      onUpgrade: (db, from, _) async {
        if (from < 2) {
          // Instant: existing rows get NULL, filled in by the next import. An
          // older build reopening this file resets only the version number,
          // so the columns may already be there.
          final columns = {
            for (final column in await db.rawQuery(
              'PRAGMA table_info($_table)',
            ))
              column['name'],
          };
          for (final column in ['fingerprint', 'importFingerprint']) {
            if (!columns.contains(column)) {
              await db.execute('ALTER TABLE $_table ADD COLUMN $column TEXT');
            }
          }
          await _createFingerprintIndexes(db);
        }
        if (from < 3) {
          // Recent reads 20 games at a time in this order, as Lichess's game
          // history does. Instant: existing rows get NULL and Recent fills
          // them in before it reads (_fillRecentOrder), outside this
          // transaction, so a game that can't be read never stops the app
          // opening. Rows an older build writes get NULL again.
          final columns = {
            for (final column in await db.rawQuery(
              'PRAGMA table_info($_table)',
            ))
              column['name'],
          };
          if (!columns.contains('recentOrder')) {
            await db.execute('ALTER TABLE $_table ADD COLUMN recentOrder TEXT');
          }
          await _createRecentOrderIndex(db);
        }
      },
    );
    final sql.Database db;
    if (_inMemory) {
      db = _memoryDatabases[directory.path] ??= await sql.databaseFactory
          .openDatabase(sql.inMemoryDatabasePath, options: options);
    } else {
      await directory.create(recursive: true);
      db = await sql.databaseFactory.openDatabase(
        _databasePath,
        options: options,
      );
    }
    await _moveOldFiles(db, old);
    return db;
  }

  /// True when opening will create or upgrade the table. SQLite keeps the
  /// version number at byte 60 of the file. A version still in the journal
  /// reads as older here, which only turns recovery on once more.
  Future<bool> _schemaWorkPending() async {
    try {
      final file = await File(_databasePath).open();
      try {
        final header = await file.read(64);
        return header.length < 64 ||
            ByteData.sublistView(header).getUint32(60) < _schemaVersion;
      } finally {
        await file.close();
      }
    } on FileSystemException {
      return true; // No database yet: this open creates it.
    }
  }

  // -- Envelopes -------------------------------------------------------------

  /// Null when the value is not a saved game this version can read.
  static Map<String, dynamic>? _envelope(Object? decoded) {
    if (decoded is Map &&
        decoded.containsKey('version') &&
        decoded['version'] != 1) {
      throw UnsupportedSessionFormatException('envelope', decoded['version']);
    }
    if (decoded is! Map ||
        decoded['version'] != 1 ||
        decoded['id'] is! String ||
        !RegExp(r'^[0-9a-z-]+$').hasMatch(decoded['id'] as String) ||
        (decoded['updatedAt'] != null && decoded['updatedAt'] is! String) ||
        (decoded['data'] != null && decoded['data'] is! Map)) {
      return null;
    }
    if (decoded.containsKey('gameHistory')) {
      GameHistory.fromJson(decoded['gameHistory']);
    }
    final data = decoded['data'];
    // Every format generation must be understood before restore or any write.
    validateSessionSchema(data, checkSetup: false);
    if (data is Map && data['pgn'] != null && data['pgn'] is! String) {
      return null;
    }
    return Map<String, dynamic>.from(decoded);
  }

  /// Decodes [source]. The flag is true when it uses a newer, unsupported
  /// format; malformed text is simply null.
  static (Map<String, dynamic>?, bool) _tryDecode(String source) {
    try {
      return (_envelope(jsonDecode(source)), false);
    } on UnsupportedSessionFormatException {
      return (null, true);
    } on FormatException {
      return (null, false);
    }
  }

  Future<String> _encode(Map<String, Object?> envelope) =>
      _inline ? Future.value(jsonEncode(envelope)) : _encodeOffMain(envelope);

  // Isolate work lives in static functions, so no repository state is sent.
  static Future<String> _encodeOffMain(Map<String, Object?> envelope) =>
      Isolate.run(() => jsonEncode(envelope));

  static Set<String> _readableIds(List<(String, String)> rows) => {
    for (final (id, data) in rows)
      if (_tryDecode(data).$1 != null) id,
  };
  static Future<Set<String>> _readableIdsOffMain(List<(String, String)> rows) =>
      Isolate.run(() => _readableIds(rows));

  static Future<(Map<String, dynamic>?, bool)> _decodeOffMain(String source) =>
      Isolate.run(() => _tryDecode(source));

  static Future<(List<RecentSession>, List<String>)> _recentOffMain(
    List<(String, String)> rows,
  ) => Isolate.run(() => _recentFrom(rows));

  static Future<(List<String>, List<String?>)> _fingerprintImportOffMain(
    _ImportJob job,
  ) => Isolate.run(() => _fingerprintImport(job));

  static Future<List<(String, String, String)>> _fillFingerprintsOffMain(
    List<(String, String)> rows,
  ) => Isolate.run(() => _fillFingerprints(rows));

  static Future<List<({String name, Map<String, Object?>? row, bool tooLarge})>>
  _decodeOldGamesOffMain(List<(String, String?, String?)> sources) =>
      Isolate.run(() => _decodeOldGames(sources));

  static Future<List<Map<String, Object?>>> _importRowsOffMain(
    _ImportJob job,
    List<int> selected,
    List<String?> incoming,
  ) => Isolate.run(() => _importRows(job, selected, incoming));

  // -- Live game (one plain file) ---------------------------------------------

  File get _active => File('${directory.path}/active.json');

  Future<Map<String, dynamic>?> _readActive() => _readFile(_active);

  /// Like Lichess's offline game storage: null when the file is missing or
  /// can't be read as a saved game.
  Future<Map<String, dynamic>?> _readFile(File file) async {
    final String source;
    try {
      source = await file.readAsString();
    } on Exception {
      return null; // As in Lichess, a file that can't be read is no save.
    }
    final (envelope, unsupported) = _inline
        ? _tryDecode(source)
        : await _decodeOffMain(source);
    if (unsupported) _noteUnreadable([file.path]);
    return envelope;
  }

  Future<void> _writeActive(
    Map<String, Object?> envelope, {
    bool checkSetup = true,
  }) async {
    envelope = _storedOnce(envelope);
    validateSessionSchema(envelope['data'], checkSetup: checkSetup);
    final encoded = await _encode(envelope);
    await directory.create(recursive: true);
    await _replaceActive(encoded);
    _rememberActive(Map<String, dynamic>.from(envelope));
  }

  /// Unlike Lichess, which overwrites its offline game file in place, write a
  /// temporary file and rename it over the live game. A full disk or a kill
  /// mid-write then leaves the previous save whole: the live game here is the
  /// player's only copy of an unfinished game. See docs/LICHESS_DIFFERENCES.md.
  Future<void> _replaceActive(String encoded) async {
    final temporary = File('${_active.path}.tmp');
    try {
      await temporary.writeAsString(encoded, flush: true);
      await temporary.rename(_active.path);
    } catch (_) {
      try {
        if (await temporary.exists()) await temporary.delete();
      } on FileSystemException {
        // Best effort; the next write replaces it.
      }
      rethrow;
    }
  }

  // -- Saved games (database rows) --------------------------------------------

  static const _maxGameBytes = 450000;
  static const _maxOldGameBytes = 900000;

  static void _checkId(String id) {
    if (!RegExp(r'^[0-9a-z-]+$').hasMatch(id)) {
      throw const FormatException('Invalid session identifier');
    }
  }

  Future<Map<String, dynamic>?> _readRow(String id) async {
    _checkId(id);
    final rows = await (await _db).query(
      _table,
      columns: ['data'],
      where: 'id = ?',
      whereArgs: [id],
    );
    final source = rows.firstOrNull?['data'] as String?;
    if (source == null) return null;
    final envelope = _tryDecode(source).$1;
    // A row that can't be read is left in place, with the existing notice.
    if (envelope == null) _noteUnreadable(['game:$id']);
    return envelope?['id'] == id ? envelope : null;
  }

  Future<void> _writeRow(
    Map<String, Object?> envelope, {
    bool checkSetup = true,
  }) async {
    envelope = _storedOnce(envelope);
    final id = envelope['id'] as String;
    _checkId(id);
    validateSessionSchema(envelope['data'], checkSetup: checkSetup);
    await (await _db).insert(
      _table,
      _row(
        id,
        envelope['updatedAt'] as String?,
        await _encode(envelope),
        _recentOrderOfEnvelope(envelope),
      ),
      conflictAlgorithm: sql.ConflictAlgorithm.replace,
    );
  }

  /// Also for the game nested in a Review or drill checkpoint.
  static Map<String, Object?> _storedOnce(Map<String, Object?> envelope) {
    final data = envelope['data'];
    if (data is! Map) return envelope;
    return {
      ...envelope,
      'data': withoutMoveCopies({
        ...data,
        for (final key in const ['activeGame', 'game'])
          if (data[key] case final Map nested) key: withoutMoveCopies(nested),
      }),
    };
  }

  static Map<String, Object?> _row(
    String id,
    String? updatedAt,
    String data,
    String recentOrder,
  ) => {
    'id': id,
    'lastModified':
        updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0).toIso8601String(),
    'data': data,
    'recentOrder': recentOrder,
  };

  /// Recent's order, newest first: the day played, then the start time, with
  /// an unknown day or time after a known one; ties go by id. Kept as text in
  /// the `recentOrder` column so SQLite can sort and page it.
  static String _recentOrderOf(GameHistory history) {
    // Before 1970 only in damaged data; keep the key sortable.
    final started = switch (history.startedAt?.microsecondsSinceEpoch) {
      final micros? => micros < 0 ? 0 : micros,
      null => null,
    };
    return '${history.playedOn ?? ''} '
        '${started == null ? '' : started.toString().padLeft(20, '0')}';
  }

  /// Empty for a row Recent doesn't list; those are skipped when read.
  static String _recentOrderOfEnvelope(Map<String, Object?> envelope) {
    try {
      final game = _recentSession(Map<String, dynamic>.from(envelope));
      return game == null ? '' : _recentOrderOf(game.history);
    } on Object {
      return '';
    }
  }

  static Future<void> _createRecentOrderIndex(sql.DatabaseExecutor db) =>
      db.execute(
        'CREATE INDEX IF NOT EXISTS game_recent ON $_table(recentOrder, id)',
      );

  /// Android passes a query's whole result in one buffer, so the games' data
  /// is read a page at a time, in Export's pages: up to [_exportPageGames] games and about
  /// [_exportPageBytes] (a larger game is read alone). The sizes come from
  /// SQLite without loading the games. Rows come back in [ids] order.
  static Stream<List<(String, String)>> _readPages(
    sql.DatabaseExecutor db,
    List<String> ids,
  ) async* {
    for (var at = 0; at < ids.length;) {
      final next = ids.sublist(at, min(at + _exportPageGames, ids.length));
      final sizes = {
        for (final row in await db.query(
          _table,
          columns: ['id', 'length(CAST(data AS BLOB)) AS size'],
          where: _idList(next.length),
          whereArgs: next,
        ))
          row['id'] as String: row['size'] as int,
      };
      var taken = 0, bytes = 0;
      for (final id in next) {
        final size = sizes[id] ?? 0;
        if (taken > 0 && bytes + size > _exportPageBytes) break;
        taken++;
        bytes += size;
      }
      final chunk = next.sublist(0, taken);
      final data = {
        for (final row in await db.query(
          _table,
          columns: ['id', 'data'],
          where: _idList(chunk.length),
          whereArgs: chunk,
        ))
          row['id'] as String: row['data'] as String,
      };
      yield [
        for (final id in chunk)
          if (data[id] case final source?) (id, source),
      ];
      at += taken;
    }
  }

  /// Fills in `recentOrder` where it is NULL: every game after the upgrade
  /// to schema 3, and any game an older build saved since. A page that
  /// can't be read is retried a game at a time. A game that still can't be
  /// read stays NULL, so it is tried again next launch, and a game that
  /// can't be decoded gets ''; either way Recent leaves it out and shows the
  /// unreadable notice.
  Future<void> _fillRecentOrder() async {
    final db = await _db;
    while (true) {
      final ids = [
        for (final row in await db.query(
          _table,
          columns: ['id'],
          where: 'recentOrder IS NULL',
          limit: _exportPageGames + _fillSkipped.length,
        ))
          if (!_fillSkipped.contains(row['id'])) row['id'] as String,
      ];
      if (ids.isEmpty) return;
      try {
        await for (final rows in _readPages(db, ids)) {
          await _writeRecentOrders(db, rows);
        }
      } catch (error, stack) {
        unawaited(AppDiagnostics.record('recent-order-fill', error, stack));
        for (final id in ids) {
          try {
            await for (final rows in _readPages(db, [id])) {
              await _writeRecentOrders(db, rows);
            }
          } catch (_) {
            _noteUnreadable(['game:$id']);
          }
        }
      }
      // Rows still NULL here couldn't be read, or are gone.
      _fillSkipped.addAll(ids);
    }
  }

  /// Games whose order couldn't be filled in this launch.
  final _fillSkipped = <String>{};

  Future<void> _writeRecentOrders(
    sql.DatabaseExecutor db,
    List<(String, String)> rows,
  ) async {
    final (orders, bad) = _inline
        ? _recentOrders(rows)
        : await _recentOrdersOffMain(rows);
    _noteUnreadable([for (final id in bad) 'game:$id']);
    final writes = db.batch();
    for (final (id, order) in orders) {
      writes.update(
        _table,
        {'recentOrder': order},
        where: 'id = ?',
        whereArgs: [id],
      );
    }
    await writes.commit(noResult: true);
  }

  static Future<(List<(String, String)>, List<String>)> _recentOrdersOffMain(
    List<(String, String)> rows,
  ) => Isolate.run(() => _recentOrders(rows));

  /// Each row's order, and the ids of rows that can't be decoded.
  static (List<(String, String)>, List<String>) _recentOrders(
    List<(String, String)> rows,
  ) {
    final orders = <(String, String)>[];
    final bad = <String>[];
    for (final (id, source) in rows) {
      final envelope = _tryDecode(source).$1;
      if (envelope == null) bad.add(id);
      orders.add((
        id,
        envelope == null ? '' : _recentOrderOfEnvelope(envelope),
      ));
    }
    return (orders, bad);
  }

  /// Android 7's SQLite allows at most 999 values in one statement.
  static const _idsPerStatement = 500;

  static Iterable<List<String>> _idChunks(Iterable<String> ids) sync* {
    final all = ids.toList();
    for (var i = 0; i < all.length; i += _idsPerStatement) {
      yield all.sublist(i, min(i + _idsPerStatement, all.length));
    }
  }

  static String _idList(int count) =>
      'id IN (${List.filled(count, '?').join(', ')})';

  /// A few `DELETE … WHERE id IN (…)` statements sent as one batch, so even
  /// Delete all on a large library is a single short transaction.
  Future<void> _deleteRows(Iterable<String> ids) async {
    final db = await _db;
    final writes = db.batch();
    for (final chunk in _idChunks(ids)) {
      writes.delete(_table, where: _idList(chunk.length), whereArgs: chunk);
    }
    await writes.commit(noResult: true);
  }

  /// Deletes the saved-games database an earlier 2.8 build opened beside the
  /// drill checkpoint, when it holds no games; one with games is kept.
  Future<void> removeUnusedDatabase() async {
    final path = '${directory.path}/games.db';
    try {
      if (!await File(path).exists()) return;
      final db = await sql.databaseFactory.openDatabase(
        path,
        options: sql.OpenDatabaseOptions(readOnly: true, singleInstance: false),
      );
      final int games;
      try {
        games =
            sql.Sqflite.firstIntValue(
              await db.rawQuery('SELECT COUNT(*) FROM $_table'),
            ) ??
            0;
      } finally {
        await db.close();
      }
      if (games > 0) return;
      for (final suffix in ['', '-journal', '-wal', '-shm']) {
        final file = File('$path$suffix');
        if (await file.exists()) await file.delete();
      }
    } on Object catch (error, stack) {
      // Kept; it is tried again at the next launch.
      unawaited(AppDiagnostics.record('drill-database-cleanup', error, stack));
    }
  }

  // -- One-time move from the old files ---------------------------------------

  Directory get _oldGames => Directory('${directory.path}/games');

  /// The old files still waiting to move, or null when there are none.
  Future<_OldFiles?> _findOldFiles() async {
    final activeCopies = [
      File('${_active.path}.previous'),
      File('${_active.path}.pending'),
    ];
    final hasOldGames = await _oldGames.exists();
    var hasActiveCopies = false;
    for (final file in activeCopies) {
      if (await file.exists()) hasActiveCopies = true;
    }
    final staging = <Directory>[
      if (await directory.exists())
        await for (final entry in directory.list(followLinks: false))
          if (entry is Directory &&
              RegExp(r'^\.import-[0-9]+-[0-9]+\.pending$')
                  .hasMatch(entry.path.split('/').last))
            entry,
    ];
    if (!hasOldGames && !hasActiveCopies && staging.isEmpty) return null;
    return (
      hasOldGames: hasOldGames,
      activeCopies: activeCopies,
      staging: staging,
    );
  }

  /// Copies every old saved-game file into the database. Each game's old files
  /// are deleted once its id is in the table; a failed write leaves them, and
  /// the next launch tries again. Ids already in the database are skipped, so
  /// an interrupted move is safe to rerun. A file that can't be read, or is
  /// too large, is set aside so it isn't rescanned at every launch.
  Future<void> _moveOldFiles(sql.Database db, _OldFiles? old) async {
    if (old == null) return;
    final (:hasOldGames, :activeCopies, :staging) = old;

    final slow = Timer(
      const Duration(seconds: 1),
      () => updatingSavedGames.value = true,
    );
    try {
      // The live game stays in its file. Older versions kept a backup copy
      // beside it; use that copy only if the main file can't be read.
      if (await _readActive() == null) {
        final previous = await _readFile(activeCopies.first);
        if (previous != null) {
          await _replaceActive(jsonEncode(previous));
        }
      }

      // Every old game file, with its backup copy as the fallback.
      final names = <String>{};
      if (hasOldGames) {
        await for (final entry in _oldGames.list(
          recursive: true,
          followLinks: false,
        )) {
          if (entry is File &&
              (entry.path.endsWith('.json') ||
                  entry.path.endsWith('.json.previous'))) {
            names.add(entry.path.replaceFirst(RegExp(r'\.previous$'), ''));
          }
        }
      }
      // In batches: one background decode and one write per batch, each
      // committed on its own, so a move that is stopped keeps what it did.
      var complete = true;
      final pending = names.toList()..sort();
      for (var i = 0; i < pending.length;) {
        // Up to 100 games or about 1 MiB, as export and import read.
        final sources = <(String, String?, String?)>[];
        var bytes = 0;
        while (i < pending.length &&
            sources.length < _oldGamesPerBatch &&
            (sources.isEmpty || bytes < _exportPageBytes)) {
          final name = pending[i++];
          final main = await _readText(File(name));
          final previous = await _readText(File('$name.previous'));
          bytes += (main?.length ?? 0) + (previous?.length ?? 0);
          sources.add((name, main, previous));
        }
        final decoded = _inline
            ? _decodeOldGames(sources)
            : await _decodeOldGamesOffMain(sources);
        final rows = [for (final game in decoded) ?game.row];
        if (rows.isNotEmpty) {
          await db.transaction((txn) async {
            final writes = txn.batch();
            for (final row in rows) {
              writes.insert(
                _table,
                row,
                conflictAlgorithm: sql.ConflictAlgorithm.ignore,
              );
            }
            await writes.commit(noResult: true);
          });
        }
        // The check: a game's old files go once its row reads back, so a
        // game deleted later can't come back on a retry, and a row that
        // can't be read never costs the readable old copy.
        final readBack = <(String, String)>[];
        for (final chunk in _idChunks([
          for (final row in rows) row['id'] as String,
        ])) {
          for (final row in await db.query(
            _table,
            columns: ['id', 'data'],
            where: _idList(chunk.length),
            whereArgs: chunk,
          )) {
            readBack.add((row['id'] as String, row['data'] as String));
          }
        }
        final stored = _inline
            ? _readableIds(readBack)
            : await _readableIdsOffMain(readBack);
        for (final game in decoded) {
          if (game.row case final row?) {
            if (!stored.contains(row['id'])) {
              complete = false; // Tried again next launch.
              continue;
            }
            for (final file in [
              File(game.name),
              File('${game.name}.previous'),
            ]) {
              if (await file.exists()) await file.delete();
            }
          } else {
            // Unreadable, or too large for Android to read back as a row: keep
            // it out of the scan, so it is noted once rather than every launch.
            await _setAside(
              game.name,
              game.tooLarge ? 'too-large' : 'unreadable',
            );
            _setAsideNotice = true;
          }
        }
      }
      if (!complete) {
        _updateFailedNotice = true;
        return;
      }
      if (hasOldGames) await _oldGames.delete(recursive: true);
      for (final file in activeCopies) {
        if (await file.exists()) await file.delete();
      }
      // Half-finished imports from older versions were never shown.
      for (final folder in staging) {
        await folder.delete(recursive: true);
      }
    } catch (error, stack) {
      // Keep the remaining old files; the next launch tries again.
      _updateFailedNotice = true;
      unawaited(AppDiagnostics.record('saved-games-update', error, stack));
    } finally {
      slow.cancel();
      updatingSavedGames.value = false;
    }
  }

  static const _oldGamesPerBatch = 100;

  Directory get _setAsideFolder => Directory('${directory.path}/set-aside');

  /// Moves an old game file (and its backup copy) out of the folder the move
  /// scans, keeping it on disk.
  Future<void> _setAside(String name, String reason) async {
    await _setAsideFolder.create(recursive: true);
    final relative = name
        .substring(_oldGames.path.length + 1)
        .replaceAll('/', '_');
    for (final (from, suffix) in [
      (name, ''),
      ('$name.previous', '.previous'),
    ]) {
      final file = File(from);
      if (await file.exists()) {
        await file.rename('${_setAsideFolder.path}/$relative$suffix.$reason');
      }
    }
  }

  static Future<String?> _readText(File file) async {
    try {
      return await file.readAsString();
    } on Exception {
      return null; // Missing or unreadable as text.
    }
  }

  /// A row for each old game that can be read, else whether it was too large.
  static List<({String name, Map<String, Object?>? row, bool tooLarge})>
  _decodeOldGames(List<(String, String?, String?)> sources) => [
    for (final (name, main, previous) in sources)
      () {
        final envelope =
            (main == null ? null : _tryDecode(main).$1) ??
            (previous == null ? null : _tryDecode(previous).$1);
        if (envelope == null) return (name: name, row: null, tooLarge: false);
        final data = jsonEncode(envelope);
        // A re-save can double a row, and Android reads at most about 2 MB
        // per row, so a giant old game is set aside, out of Recent.
        if (utf8.encode(data).length > _maxOldGameBytes) {
          return (name: name, row: null, tooLarge: true);
        }
        return (
          name: name,
          row: _row(
            envelope['id'] as String,
            envelope['updatedAt'] as String?,
            data,
            _recentOrderOfEnvelope(envelope),
          ),
          tooLarge: false,
        );
      }(),
  ];

  // -- Import -----------------------------------------------------------------

  static String? _storedPgn(Map<String, dynamic>? envelope) {
    final data = envelope == null
        ? null
        : _recentGameData(envelope['data'], includeLive: true);
    try {
      return _savedGamePgn(data);
    } catch (_) {
      return null; // One unreadable game must not block every import.
    }
  }

  /// Use the exporter's formatting, without replaying every saved game. Raw
  /// fallback protects metadata or annotations the serializer would discard.
  static String _pgnFingerprint(String pgn) {
    final text = pgn.replaceAll('\r\n', '\n').replaceAll('\r', '\n').trim();
    var identity = 'raw:$text';
    try {
      if (text.length <= AnalysisSession.maxPgnBytes) {
        final parsed = pg.readPgnGame(text);
        if (parsed.lossless) identity = 'pgn:${parsed.game.makePgn().trim()}';
      }
    } on FormatException {
      // Malformed legacy records must not become a valid-looking duplicate.
    } on ArgumentError {
      // Includes malformed legacy setup headers rejected by makePgn().
    }
    return crypto.sha256.convert(utf8.encode(identity)).toString();
  }

  static Future<void> _createFingerprintIndexes(sql.DatabaseExecutor db) async {
    await db.execute(
      'CREATE INDEX IF NOT EXISTS game_fingerprint ON $_table(fingerprint)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS game_import_fingerprint '
      'ON $_table(importFingerprint)',
    );
  }

  /// A saved game's two duplicate-check keys: its exported PGN and, for an
  /// imported game, the PGN it was imported from. Empty when it has none.
  /// A game or finished drill this app exported, recognized by the headers it
  /// writes: `Site "Mobile Maia"`, its Event, and "Player" against Maia.
  /// Anything else, including a hand-edited result on a drill, is an import.
  static ({bool playerIsWhite, int elo, bool drill})? _ownGame(
    Map<String, String> headers,
  ) {
    if (headers['Site'] != 'Mobile Maia') return null;
    final drill = switch (headers['Event']) {
      'Mobile Maia Game' => false,
      'Mobile Maia Endgame Drill'
          when (headers['XMobileMaiaDrill'] ?? '').isNotEmpty &&
              const ['1-0', '0-1', '1/2-1/2'].contains(headers['Result']) =>
        true,
      _ => null,
    };
    if (drill == null) return null;
    final maiaName = drill
        ? RegExp(r'^Maia ([0-9]{3,4})$')
        : RegExp(r'^Maia-3 79M \(([0-9]{3,4})\)$');
    final white = headers['White'] ?? '', black = headers['Black'] ?? '';
    final playerIsWhite = white == 'Player';
    if (playerIsWhite == (black == 'Player')) return null;
    final maia = maiaName.firstMatch(playerIsWhite ? black : white);
    final elo = maia == null ? null : _decodeMaiaRating(int.tryParse(maia[1]!));
    if (elo == null) return null;
    return (playerIsWhite: playerIsWhite, elo: elo, drill: drill);
  }

  static (String, String) _rowFingerprints(String source) {
    final entry = _tryDecode(source).$1;
    final pgn = _storedPgn(entry);
    if (pgn == null) return ('', '');
    final data = _recentGameData(entry!['data'], includeLive: true);
    return (
      _pgnFingerprint(pgn),
      switch (data?['importFingerprint']) {
        final String fingerprint => fingerprint,
        _ => '',
      },
    );
  }

  /// Duplicates are found with the indexed fingerprint columns. Saving a game
  /// clears its fingerprints (the row is replaced), so each import first fills
  /// in only the rows changed since the last one, a page at a time, each page
  /// written on its own: a canceled or stopped import keeps what it filled in.
  /// [isCanceled] is checked until the new games start to be written
  /// ([onWriting]); then it throws [PgnImportCanceled]. All new games from one
  /// file are written in a single transaction, so an interrupted import leaves
  /// all or none of them.
  Future<PgnImportResult> importCollection(
    PgnCollection collection, {
    void Function(PgnImportProgress)? onProgress,
    bool Function()? isCanceled,
    VoidCallback? onWriting,
  }) => _serial(() async {
    void checkCanceled() {
      if (isCanceled?.call() ?? false) throw const PgnImportCanceled();
    }

    final db = await _db;
    final now = DateTime.now().toUtc();
    final batch =
        'import-${now.microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 30)}';
    final stale = [
      for (final row in await db.query(
        _table,
        columns: ['id'],
        where: 'fingerprint IS NULL OR importFingerprint IS NULL',
      ))
        row['id'] as String,
    ];
    final live = switch (await _readActive()) {
      final active? => jsonEncode(active),
      null => null,
    };
    final total =
        stale.length + (live == null ? 0 : 1) + 2 * collection.games.length;
    onProgress?.call(PgnImportProgress(0, total));
    var done = 0;
    await for (final rows in _readPages(db, stale)) {
      checkCanceled();
      final filled = _inline
          ? _fillFingerprints(rows)
          : await _fillFingerprintsOffMain(rows);
      final writes = db.batch();
      for (final (id, fingerprint, importFingerprint) in filled) {
        writes.update(
          _table,
          {'fingerprint': fingerprint, 'importFingerprint': importFingerprint},
          where: 'id = ?',
          whereArgs: [id],
        );
      }
      await writes.commit(noResult: true);
      done += rows.length;
      onProgress?.call(PgnImportProgress(done, total));
    }
    done = stale.length;
    checkCanceled();
    final port = ReceivePort();
    final updates = port.listen((message) {
      if (message is List<int>) {
        onProgress?.call(PgnImportProgress(message[0], message[1]));
      }
    });
    final sender = port.sendPort;
    try {
      final job = _ImportJob(collection, live, batch, now, sender, total, done);
      final (liveKeys, incoming) = _inline
          ? _fingerprintImport(job)
          : await _fingerprintImportOffMain(job);
      checkCanceled();

      // Look up only this file's fingerprints, with the indexes.
      final seen = {...liveKeys}..remove('');
      final wanted = incoming.whereType<String>().toSet().toList();
      for (var i = 0; i < wanted.length; i += _idsPerStatement ~/ 2) {
        final chunk = wanted.sublist(
          i,
          min(i + _idsPerStatement ~/ 2, wanted.length),
        );
        final marks = List.filled(chunk.length, '?').join(', ');
        for (final row in await db.query(
          _table,
          columns: ['fingerprint', 'importFingerprint'],
          where: 'fingerprint IN ($marks) OR importFingerprint IN ($marks)',
          whereArgs: [...chunk, ...chunk],
        )) {
          seen
            ..add(row['fingerprint'] as String? ?? '')
            ..add(row['importFingerprint'] as String? ?? '');
        }
      }
      final selected = <int>[];
      for (var i = 0; i < incoming.length; i++) {
        if (incoming[i] case final fingerprint? when seen.add(fingerprint)) {
          selected.add(i);
        }
      }
      checkCanceled();
      onWriting?.call();
      final tooLarge = incoming.where((key) => key == null).length;
      final duplicates = collection.games.length - selected.length - tooLarge;
      final rows = _inline
          ? _importRows(job, selected, incoming)
          : await _importRowsOffMain(job, selected, incoming);
      if (rows.isNotEmpty) {
        await db.transaction((txn) async {
          final writes = txn.batch();
          for (final row in rows) {
            writes.insert(
              _table,
              row,
              conflictAlgorithm: sql.ConflictAlgorithm.replace,
            );
          }
          await writes.commit(noResult: true);
        });
      }
      onProgress?.call(const PgnImportProgress(1, 1));
      return PgnImportResult(
        selected.length,
        duplicates,
        collection.skipped + tooLarge,
      );
    } finally {
      port.close();
      await updates.cancel();
    }
  });

  /// The keys of saved rows (id, data) changed since the last import.
  static List<(String, String, String)> _fillFingerprints(
    List<(String, String)> rows,
  ) => [
    for (final (id, source) in rows)
      switch (_rowFingerprints(source)) {
        (final fingerprint, final importFingerprint) => (
          id,
          fingerprint,
          importFingerprint,
        ),
      },
  ];

  /// Off the main isolate: the keys of the live game and of each new game
  /// (null when too large).
  static (List<String>, List<String?>) _fingerprintImport(_ImportJob job) {
    final progress = _ImportProgress(job, completed: job.done);
    final liveKeys = <String>[];
    if (job.live case final live?) {
      final (fingerprint, importFingerprint) = _rowFingerprints(live);
      liveKeys.addAll([fingerprint, importFingerprint]);
      progress.step();
    }
    final incoming = <String?>[];
    for (final pgn in job.collection.games) {
      // Android reads at most about 2 MB per saved row. Escaped quotes can double
      // the PGN, and a re-save stores it twice, so skip games over 450 KB.
      incoming.add(
        utf8.encode(pgn).length > _maxGameBytes ? null : _pgnFingerprint(pgn),
      );
      progress.step();
    }
    return (liveKeys, incoming);
  }

  static List<Map<String, Object?>> _importRows(
    _ImportJob job,
    List<int> selected,
    List<String?> incoming,
  ) {
    final collection = job.collection;
    final progress = _ImportProgress(
      job,
      completed: job.total - selected.length,
    );
    final rows = <Map<String, Object?>>[];
    final maiaName = RegExp(r'^Maia-3 79M \(([0-9]{3,4})\)$');
    for (final i in selected) {
      final pgn = collection.games[i];
      final fingerprint = incoming[i]!;
      final headers = collection.headers[i];
      final result = headers['Result'] ?? '*';
      final whiteMaia = maiaName.firstMatch(headers['White'] ?? '');
      final blackMaia = maiaName.firstMatch(headers['Black'] ?? '');
      final maia = whiteMaia ?? blackMaia;
      final maiaRating = maia == null
          ? null
          : _decodeMaiaRating(int.tryParse(maia[1]!));
      final own = _ownGame(headers);
      final data = <String, Object?>{
        'schema': 1,
        'type': 'game',
        'pgn': pgn,
        'recentState': result == '*' ? 'incomplete' : 'completed',
        'clockPaused': true,
        if (own != null) ...{
          // A game this app exported comes back as the game it was.
          'playerIsWhite': own.playerIsWhite,
          'elo': own.elo,
          'importFingerprint': fingerprint,
          if (own.drill)
            'drillAttemptId': 'drill-${job.now.microsecondsSinceEpoch}-$i',
        } else ...{
          'importedPgn': true,
          // Reuse the import parser's result; keep the original PGN untouched.
          'importedResult': result,
          'importFingerprint': fingerprint,
          'importedWhite': ?headers['White'],
          'importedBlack': ?headers['Black'],
          if (maiaRating != null &&
              (whiteMaia == null || blackMaia == null)) ...{
            'playerIsWhite': blackMaia != null,
            'elo': maiaRating,
          },
        },
      };
      validateSessionSchema(data);
      final id =
          '${job.batch}-${(collection.games.length - i).toString().padLeft(8, '0')}';
      final envelope = _withHistory({
        'version': 1,
        'id': id,
        'updatedAt': job.now.toIso8601String(),
        'data': data,
      });
      rows.add({
        ..._row(
          id,
          job.now.toIso8601String(),
          jsonEncode(envelope),
          _recentOrderOfEnvelope(envelope),
        ),
        // The stored PGN is the imported one, so both keys are the same.
        'fingerprint': fingerprint,
        'importFingerprint': fingerprint,
      });
      progress.step();
    }
    progress.done();
    return rows;
  }

  // -- Live game operations ---------------------------------------------------

  Future<Map<String, dynamic>?> _convertSelected(
    Map<String, dynamic>? envelope,
    Future<void> Function(Map<String, dynamic>) write,
  ) async {
    final original =
        envelope != null && GameHistory.gameData(envelope['data']) != null
        ? _withHistory(envelope)
        : envelope;
    if (envelope?['data'] case final Map data) {
      Map<String, dynamic> converted;
      try {
        converted = convertLegacySessionTrees(Map<String, dynamic>.from(data));
      } catch (error, stack) {
        unawaited(AppDiagnostics.record('saved-tree-conversion', error, stack));
        rethrow;
      }
      if (!mapEquals(converted, data)) {
        final upgraded = {...original!, 'data': converted};
        await write(upgraded);
        return upgraded;
      }
    }
    return original;
  }

  Future<Map<String, dynamic>?> _loadActive() async {
    try {
      return await _convertSelected(await _readActive(), _writeActive);
    } on UnsupportedCastlingSetupException {
      final envelope = await _readActive();
      _validateRecoveryShape(envelope?['data']);
      _rememberActive(envelope);
      // Preserve the ordinary source through the existing Recent transition;
      // only unusable standalone Analysis/drill checkpoint progress is lost.
      await _archive(checkSetup: false);
      await _writeActive({
        'version': 1,
        'id': 'none',
        'data': null,
      }, checkSetup: false);
      throw const UnsupportedCastlingSetupException(recovered: true);
    } on SavedTreeConversionException catch (error) {
      final envelope = await _readActive();
      _validateRecoveryShape(envelope?['data']);
      _rememberActive(envelope);
      await _archive();
      await _writeActive({'version': 1, 'id': 'none', 'data': null});
      throw SavedTreeConversionException(error.cause, recovered: true);
    }
  }

  Future<bool> hasCheckpoint() =>
      _serial(() async => await _readActive() != null);

  Future<void> prepareHome() => _serial(() async {
    final envelope = await _readActive();
    if (envelope?['data'] case {'type': 'game' || 'review' || 'analysis'}) {
      await _startNew(checkSetup: false);
    }
  });

  Future<Map<String, dynamic>?> load() => _serial(() async {
    final envelope = await _loadActive();
    _rememberActive(envelope);
    return envelope?['data'] == null
        ? null
        : Map<String, dynamic>.from(_detach(envelope!['data']) as Map);
  });

  static Object? _detach(Object? value) => switch (value) {
    Map() => value.map((key, item) => MapEntry(key, _detach(item))),
    List() => value.map(_detach).toList(),
    _ => value,
  };

  Future<void> save(Map<String, Object?> data) {
    final snapshot = Map<String, Object?>.from(_detach(data) as Map);
    return _serial(() async {
      final previous = await _convertSelected(await _current(), _writeActive);
      _rememberActive(previous);
      final now = DateTime.now();
      final id =
          _activeId ??
          '${now.microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 30)}';
      await _writeActive(
        _withHistory({
          if (previous?['id'] == id) ...previous!,
          'version': 1,
          'id': id,
          'updatedAt': now.toUtc().toIso8601String(),
          'data': snapshot,
        }),
      );
    });
  }

  /// Preserve the source identity/date through a confirmed game continuation.
  Future<Future<void> Function()> preserveCheckpoint() async {
    final source = await _serial(() async {
      final envelope = await _readActive();
      return envelope == null
          ? null
          : Map<String, dynamic>.unmodifiable(envelope);
    });
    return () => _serial(() async {
      if ((await _current())?['id'] != source?['id']) await _archive();
      await _writeActive(source ?? {'version': 1, 'id': 'none', 'data': null});
    });
  }

  /// Explicit practice save: one saved-game row, ordinary checkpoint untouched.
  Future<void> saveDrill(String id, Map<String, Object?> data) {
    if (!RegExp(r'^drill-[0-9]+-[0-9]+$').hasMatch(id)) {
      throw const FormatException('Invalid drill attempt identifier');
    }
    final snapshot = {
      ...Map<String, Object?>.from(_detach(data) as Map),
      'drillAttemptId': id,
    };
    return _serial(() async {
      // Only a finished drill is saved, and a finished drill can't be resumed,
      // so saving again only repeats the same save.
      final previous = await _readRow(id);
      // A drill id carries its start time, so it sorts among that day's games.
      final started = DateTime.fromMicrosecondsSinceEpoch(
        int.parse(id.split('-')[1]),
      );
      await _writeRow(
        _withHistory({
          'gameHistory': GameHistory.started(started).toJson(),
          ...?previous,
          'version': 1,
          'id': id,
          'updatedAt': DateTime.now().toUtc().toIso8601String(),
          'data': snapshot,
        }),
      );
    });
  }

  static Map<String, dynamic>? _recentGameData(
    Object? value, {
    bool includeLive = true,
  }) {
    if (value is! Map) return null;
    final data = Map<String, dynamic>.from(value);
    if (data['type'] == 'review') {
      return _recentGameData(data['activeGame'], includeLive: includeLive);
    }
    if (data['type'] != 'game') return null;
    final state = data['recentState'];
    // Freeze the last saved clock when a live game becomes a manual recovery.
    if (state == 'active') {
      if (!includeLive) return null;
      return {...data, 'recentState': 'incomplete', 'clockPaused': true};
    }
    // Older saves have no recentState and derive their label from the PGN.
    if (state == null || state == 'incomplete' || state == 'completed') {
      return data;
    }
    return null;
  }

  Future<void> _archive({bool checkSetup = true}) async {
    final envelope = await _readActive();
    validateSessionSchema(envelope?['data'], checkSetup: checkSetup);
    final data = _recentGameData(envelope?['data']);
    if (!checkSetup &&
        GameHistory.gameData(envelope?['data']) != null &&
        data == null) {
      throw const FormatException('Saved game has an invalid archive state.');
    }
    if (envelope != null && data != null) {
      await _writeRow(
        _withHistory({...envelope, 'data': data}),
        checkSetup: false,
      );
    }
  }

  Future<void> startNew({DateTime? gameStartedAt}) =>
      _serial(() => _startNew(gameStartedAt: gameStartedAt));

  Future<void> _startNew({
    DateTime? gameStartedAt,
    bool checkSetup = true,
  }) async {
    await _archive(checkSetup: checkSetup);
    await _writeActive({
      'version': 1,
      'id': gameStartedAt == null
          ? _activeId ?? 'none'
          : '${gameStartedAt.microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 30)}',
      'data': null,
      if (gameStartedAt != null)
        'gameHistory': GameHistory.started(gameStartedAt).toJson(),
    }, checkSetup: checkSetup);
    if (gameStartedAt == null) _activeId = null;
  }

  Future<void> discardActive({bool keepArchive = false}) => _serial(() async {
    final envelope = await _readActive();
    final id = envelope?['id'] as String? ?? _activeId ?? 'none';
    // Write the empty live game first so a process death can never restore
    // the discarded game as active.
    await _writeActive({'version': 1, 'id': id, 'data': null});
    _activeId = null;
    if (!keepArchive) await _deleteRows([id]);
  });

  /// Recent lists 20 games at a time, as Lichess's game history pages its
  /// stored games (`game_storage.dart` `page`): newest first, each page
  /// starting after the last game of the one before. Lichess filters each
  /// page of 20 after reading it, so a filtered page can come back short or
  /// empty; here a page reads on until [max] games match [filter], but at
  /// most [_scanGames] more games per call, so a filter few games match
  /// never holds up saves while it reads the whole library. A short page
  /// still has a [RecentPage.next]; Recent loads on until its screen is
  /// full. The live game, when Recent lists it, takes its place in order.
  Future<RecentPage> recentPage({
    RecentCursor? after,
    RecentFilter filter = const RecentFilter(),
    int max = 20,
  }) => _serial(() async {
    await _fillRecentOrder();
    final db = await _db;
    final active = _recentSession(await _readActive());
    final games = <RecentSession>[];
    final unreadable = <String>[];
    var cursor = after;
    var end = false;
    var scanned = 0;
    while (games.length < max && scanned < max + _scanGames) {
      final limit = filter.count == 0 ? max - games.length : _exportPageGames;
      final where = [
        // '' marks a saved row Recent doesn't list; NULL one not read yet.
        "recentOrder != ''",
        if (active != null) 'id != ?',
        // Android 7's SQLite has no row values, so no (a, b) < (?, ?).
        if (cursor != null) '(recentOrder < ? OR (recentOrder = ? AND id < ?))',
      ];
      final keys = await db.query(
        _table,
        columns: ['id', 'recentOrder'],
        where: where.join(' AND '),
        whereArgs: [
          if (active != null) active.id,
          if (cursor case final cursor?) ...[
            cursor.order,
            cursor.order,
            cursor.id,
          ],
        ],
        orderBy: 'recentOrder DESC, id DESC',
        limit: limit,
      );
      final ids = [for (final row in keys) row['id'] as String];
      final order = {
        for (final row in keys)
          row['id'] as String: row['recentOrder'] as String,
      };
      await for (final rows in _readPages(db, ids)) {
        final (decoded, bad) = _inline
            ? _recentFrom(rows)
            : await _recentOffMain(rows);
        unreadable.addAll(bad);
        final byId = {for (final game in decoded) game.id: game};
        for (final (id, _) in rows) {
          cursor = RecentCursor(order[id]!, id);
          scanned++;
          if (byId[id] case final game? when filter.matches(game)) {
            games.add(game);
            if (games.length == max) break;
          }
        }
        if (games.length == max) break;
      }
      if (games.length < max && keys.length < limit) {
        end = true;
      }
      if (keys.isEmpty) end = true;
      if (end) break;
    }
    _noteUnreadable([for (final id in unreadable) 'game:$id']);
    if (active != null && filter.matches(active)) {
      final key = RecentCursor(_recentOrderOf(active.history), active.id);
      if ((after == null || key.compareTo(after) < 0) &&
          (end || cursor == null || key.compareTo(cursor) > 0)) {
        games.add(active);
      }
    }
    games.sort(
      (a, b) => RecentCursor(
        _recentOrderOf(b.history),
        b.id,
      ).compareTo(RecentCursor(_recentOrderOf(a.history), a.id)),
    );
    return RecentPage(games, end ? null : cursor);
  });

  /// How many games a filtered page reads beyond the games it returns.
  static const _scanGames = 200;

  /// Every game Recent lists, read a page at a time.
  Future<List<RecentSession>> recent() async => [
    await for (final page in _recentPages(const RecentFilter())) ...page,
  ];

  /// The ids of every game matching [filter], in Recent's order, for Select
  /// all and Delete all. Without a filter only the ids are read; with one,
  /// every game is read a page at a time and only the ids are kept.
  Future<List<String>> recentIds({
    RecentFilter filter = const RecentFilter(),
  }) async {
    if (filter.count > 0) {
      return [
        await for (final page in _recentPages(filter))
          for (final game in page) game.id,
      ];
    }
    return _serial(() async {
      await _fillRecentOrder();
      final db = await _db;
      final active = _recentSession(await _readActive());
      final keys = [
        for (final row in await db.query(
          _table,
          columns: ['id', 'recentOrder'],
          // '' marks a saved row Recent doesn't list.
          where: "recentOrder != ''${active == null ? '' : ' AND id != ?'}",
          whereArgs: [?active?.id],
        ))
          RecentCursor(row['recentOrder'] as String, row['id'] as String),
        if (active != null)
          RecentCursor(_recentOrderOf(active.history), active.id),
      ]..sort((a, b) => b.compareTo(a));
      return [for (final key in keys) key.id];
    });
  }

  Stream<List<RecentSession>> _recentPages(RecentFilter filter) async* {
    RecentCursor? after;
    do {
      final page = await recentPage(after: after, filter: filter, max: 200);
      yield page.games;
      after = page.next;
    } while (after != null);
  }

  /// [ids] in Recent's order, leaving out any no longer saved, without
  /// reading the games.
  Future<List<String>> sortRecentIds(Iterable<String> ids) => _serial(() async {
    await _fillRecentOrder();
    final db = await _db;
    final wanted = ids.toSet();
    final keys = <RecentCursor>[];
    if (_recentSession(await _readActive()) case final active?
        when wanted.remove(active.id)) {
      keys.add(RecentCursor(_recentOrderOf(active.history), active.id));
    }
    for (final chunk in _idChunks(wanted)) {
      for (final row in await db.query(
        _table,
        columns: ['id', 'recentOrder'],
        where: _idList(chunk.length),
        whereArgs: chunk,
      )) {
        keys.add(
          RecentCursor(row['recentOrder'] as String, row['id'] as String),
        );
      }
    }
    keys.sort((a, b) => b.compareTo(a));
    return [for (final key in keys) key.id];
  });

  /// A row that can't be read is skipped and left in place, with the notice.
  static (List<RecentSession>, List<String>) _recentFrom(
    List<(String, String)> rows,
  ) {
    final games = <RecentSession>[];
    final unreadable = <String>[];
    for (final (id, source) in rows) {
      final envelope = _tryDecode(source).$1;
      if (envelope == null) unreadable.add(id);
      try {
        if (_recentSession(envelope) case final game?) games.add(game);
      } on FormatException {
        unreadable.add(id);
      } on UnsupportedSessionFormatException {
        unreadable.add(id);
      }
    }
    return (games, unreadable);
  }

  static RecentSession? _recentSession(Map<String, dynamic>? envelope) {
    if (envelope == null) return null;
    final data = _recentGameData(envelope['data'], includeLive: false);
    if (data == null) return null;
    final id = envelope['id'] as String;
    return RecentSession(
      id,
      DateTime.tryParse(envelope['updatedAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      data,
      history: envelope.containsKey('gameHistory')
          ? GameHistory.fromJson(envelope['gameHistory'])
          : GameHistory.fromLegacy(data),
    );
  }

  Future<Map<String, dynamic>?> open(String id) => _serial(() async {
    _checkId(id); // Validate the id before any writes.
    final active = await _readActive();
    final archived = await _readRow(id);
    final selected = active?['id'] == id ? active : archived;
    final imported = selected == null
        ? null
        : _recentGameData(selected['data']);
    if (imported?['importedPgn'] == true) {
      // Imported games are documents, not resumable Maia sessions. Validation
      // and Review opening must not rotate records or adjudicate their result.
      readSessionTree(imported!, imported['pgn'] as String?);
      return {
        ...Map<String, dynamic>.from(_detach(imported) as Map),
        'importedSessionId': id,
      };
    }
    final selectedActive =
        active?['id'] == id && _recentGameData(active?['data']) != null;
    final entry = selectedActive
        ? await _convertSelected(active, _writeActive)
        : await _convertSelected(archived, _writeRow);
    if (entry == null) return null;
    final data = _recentGameData(entry['data']);
    if (data == null) return null;
    // Refuse an unreadable selected tree before copying it into the active slot.
    // Repeated Recent attempts leave both the saved game and active game alone.
    readSessionTree(data, _sessionPgn(data) as String?);
    await _archive();
    // Commit the cached identity only when the replacement file is written.
    await _writeActive(_withHistory({...entry, 'data': data}));
    return Map<String, dynamic>.from(_detach(data) as Map);
  });

  /// Only an explicit completed annotation write updates an imported document.
  /// Opening, selecting positions, flipping and interactive evaluation are reads.
  Future<void> saveImportedAnnotations(String id, NativeTree tree) {
    final serializedTree = tree.toJson();
    final pgn = serializedTree['pgn'] as String;
    AnalysisSession.fromPgn(pgn);
    return _serial(() async {
      final entry = await _readRow(id);
      final data = entry == null ? null : _recentGameData(entry['data']);
      if (data?['importedPgn'] != true) return;
      final stored = switch (data!['tree']) {
        final Map tree => tree['pgn'],
        _ => NativeTree.fromPgn(data['pgn'] as String).export(),
      };
      if (stored == pgn) return;
      await _writeRow({
        ...entry!,
        'data': {
          ...data,
          'schema': 2,
          'tree': serializedTree,
          'importFingerprint':
              data['importFingerprint'] ??
              _pgnFingerprint(_savedGamePgn(data)!),
        },
      });
    });
  }

  /// One game's Recent entry, to name it in a message; null when it is
  /// missing or can't be read.
  Future<RecentSession?> recentGame(String id) => _serial(() async {
    _checkId(id);
    try {
      final active = _recentSession(await _readActive());
      if (active?.id == id) return active;
      final rows = await (await _db).query(
        _table,
        columns: ['data'],
        where: 'id = ?',
        whereArgs: [id],
      );
      final source = rows.firstOrNull?['data'] as String?;
      return source == null ? null : _recentSession(_tryDecode(source).$1);
    } on Object {
      return null;
    }
  });

  /// Export must never call open(), which archives/replaces the active session.
  Future<String?> readPgnForExport(String id) async =>
      (await exportReader([id]))(id);

  static const _exportPageGames = 100;
  static const _exportPageBytes = 1 << 20;

  /// Reads the games in [ids] as the export reaches them, a page at a time:
  /// up to [_exportPageGames] games and about [_exportPageBytes] (a larger
  /// game is read alone), and converts one game to PGN per call (null when it
  /// is missing or unreadable). Only one page is held, so memory stays bounded
  /// and reading stops when the export does, for example at its size limit.
  Future<Future<String?> Function(String id)> exportReader(List<String> ids) =>
      _serial(() async {
        ids.forEach(_checkId);
        final active = await _readActive();
        final activeId = switch (active?['id']) {
          final String id
              when ids.contains(id) &&
                  _recentGameData(active?['data']) != null =>
            id,
          _ => null,
        };
        final stored = [
          for (final id in ids)
            if (id != activeId) id,
        ];
        final position = {for (final (i, id) in stored.indexed) id: i};
        var page = <String, String>{};
        var pageStart = 0, pageEnd = 0;
        Future<String?> read(String id) async {
          if (id == activeId) return _exportPgn(active!);
          final at = position[id];
          if (at == null) return null;
          if (at < pageStart || at >= pageEnd) {
            page = {};
            final rows = await _serial(() async {
              final db = await _db;
              final next = stored.sublist(
                at,
                min(at + _exportPageGames, stored.length),
              );
              // Sizes come from SQLite without loading the games.
              final sizes = {
                for (final row in await db.query(
                  _table,
                  columns: ['id', 'length(CAST(data AS BLOB)) AS size'],
                  where: _idList(next.length),
                  whereArgs: next,
                ))
                  row['id'] as String: row['size'] as int,
              };
              var taken = 0, bytes = 0;
              for (final id in next) {
                final size = sizes[id] ?? 0;
                if (taken > 0 && bytes + size > _exportPageBytes) break;
                taken++;
                bytes += size;
              }
              pageStart = at;
              pageEnd = at + taken;
              final chunk = next.sublist(0, taken);
              return db.query(
                _table,
                columns: ['id', 'data'],
                where: _idList(chunk.length),
                whereArgs: chunk,
              );
            });
            for (final row in rows) {
              page[row['id'] as String] = row['data'] as String;
            }
          }
          final source = page.remove(id);
          if (source == null) return null;
          final envelope = _tryDecode(source).$1;
          if (envelope == null) _noteUnreadable(['game:$id']);
          return envelope?['id'] == id ? _exportPgn(envelope!) : null;
        }

        // One call at a time, so overlapping calls never refetch a page.
        var previous = Future<void>.value();
        return (id) {
          final result = previous.then((_) => read(id));
          previous = result.then<void>((_) {}, onError: (_) {});
          return result;
        };
      });

  static String? _exportPgn(Map<String, dynamic> entry) {
    final originalData = _recentGameData(entry['data']);
    var data = originalData;
    var failedConversion = false;
    try {
      if (data != null) data = convertLegacySessionTrees(data);
    } on SavedTreeConversionException {
      failedConversion = true; // JSON-only tails are not part of portable PGN.
    }
    if (!failedConversion) return _savedGamePgn(data);
    final pgn = _sessionPgn(data);
    if (pgn is String) AnalysisSession.fromPgn(pgn);
    return pgn is String ? pgn : null;
  }

  Future<void> delete(String id) async => deleteMany([id]);

  Future<void> deleteMany(Iterable<String> ids) {
    final targets = ids.toSet();
    targets.forEach(_checkId);
    return _serial(() async {
      // Empty the live game first, so a process death can never restore a
      // deleted game as the active game on next launch.
      final activeId = (await _readActive())?['id'] as String?;
      if (activeId != null && targets.contains(activeId)) {
        await _writeActive({'version': 1, 'id': activeId, 'data': null});
        _activeId = null;
      }
      await _deleteRows(targets);
    });
  }
}

/// Saved drills get a small Endgame drills icon, like Lichess marks the kind
/// of game at the start of each history row.
Widget _recentGameIcon(BuildContext context, RecentSession game) {
  final strings = l10n(context);
  // Lichess perfIconColor, at the list's default 24 dp icon size as in
  // Lichess's game_list_tile.dart.
  final color = Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6);
  if (game.data['importedPgn'] != true && game.isDrill) {
    return Semantics(
      label: strings.endgameDrills,
      child: CustomPaint(
        key: const ValueKey('recent-drill-icon'),
        size: const Size.square(24),
        painter: _TargetIconPainter(color),
      ),
    );
  }
  if (game.data['importedPgn'] == true) {
    return Icon(
      Icons.upload,
      color: color,
      semanticLabel: strings.recentImported,
    );
  }
  return Icon(_recentSpeed(game.data).icon, color: color);
}

/// The game's speed as Lichess's offline computer games give it: no clock
/// counts as classical, otherwise Lichess's estimated-duration rule.
Speed _recentSpeed(Map<String, dynamic> data) {
  final preset = TimePreset.values.asNameMap()[data['timePreset']];
  final (minutes, increment) = preset == TimePreset.custom
      ? (
          data['customMinutes'] as int? ?? 0,
          data['customIncrement'] as int? ?? 0,
        )
      : (preset?.minutes ?? 0, preset?.increment ?? 0);
  return minutes == 0 && increment == 0
      ? Speed.classical
      : Speed.fromTimeIncrement(minutes * 60, increment);
}

/// An outline bullseye for drills: three rings, as in the approved mockup.
class _TargetIconPainter extends CustomPainter {
  const _TargetIconPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / 24;
    final center = size.center(Offset.zero);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 * unit;
    for (final radius in [1.0, 5.0, 9.0]) {
      canvas.drawCircle(center, radius * unit, paint);
    }
  }

  @override
  bool shouldRepaint(_TargetIconPainter old) => old.color != color;
}

String _recentGameSubtitle(BuildContext context, RecentSession game) {
  if (game.data['importedPgn'] == true) {
    final date = _recentGameDate(context, game.history.playedDate);
    return '${l10n(context).recentImported} · $date';
  }
  // Lichess game_list_detail_tile.dart: the day and the time the game began.
  if (game.history.startedAt case final started?) {
    unawaited(_dateSymbols);
    final local = started.toLocal();
    return '${DateFormat.yMMMd(l10n(context).localeName).format(local)} '
        '${_formatTimeOfDay(context, local)}';
  }
  return _recentGameDate(context, game.history.playedDate);
}

/// Lichess utils/l10n.dart formatTimeOfDay: follows the phone's 24-hour
/// setting.
String _formatTimeOfDay(BuildContext context, DateTime date) =>
    MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(date),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );

/// The date, then the opening when the game's PGN names one, as in Lichess's
/// game_list_detail_tile.dart (small and gray). The opening keeps to one line
/// and every row keeps its line, so all rows are the same height.
Widget _recentGameSubtitleLines(BuildContext context, RecentSession game) =>
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _recentGameSubtitle(context, game),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        Text(
          game.openingName ?? '',
          key: const ValueKey('recent-opening'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12),
        ),
      ],
    );

/// The result on the right, as in Lichess; an unfinished game says so.
Widget? _recentGameResult(BuildContext context, RecentSession game) {
  final strings = l10n(context);
  final label = game.resultLabel;
  if (label == 'Completed' ||
      (label == 'Incomplete' && game.data['importedPgn'] == true)) {
    return null;
  }
  final text = label == 'Incomplete'
      ? strings.recentIncomplete
      : label == '1/2-1/2'
      ? '½-½'
      : label;
  final result = game.localizedResult(context);
  final semantics = switch (game.outcome) {
    RecentGameOutcome.win => strings.recentWinResult(result),
    RecentGameOutcome.loss => strings.recentLossResult(result),
    RecentGameOutcome.draw => strings.recentDrawResult(result),
    _ => result,
  };
  final style = Theme.of(context).textTheme.bodySmall!
      .copyWith(fontWeight: label == 'Incomplete' ? null : FontWeight.w600);
  final scaler = MediaQuery.textScalerOf(context);
  if (game.data['importedPgn'] == true) {
    // No side to show; centered in the same width so results line up.
    return SizedBox(
      width: scaler.scale(44),
      child: Text(
        text,
        textAlign: TextAlign.center,
        maxLines: 1,
        semanticsLabel: semantics,
        style: style,
      ),
    );
  }
  // A same-size box in the color you played (#465); a pause icon marks an
  // unfinished game.
  final white = game.data['playerIsWhite'] != false;
  final onBox = white ? Brightness.light : Brightness.dark;
  final spoken = '${white ? strings.white : strings.black}, $semantics';
  final ink = game.isIncomplete
      ? RecentGameOutcome.draw.colorFor(onBox)
      : game.outcome.colorFor(onBox);
  return SizedBox(
    key: ValueKey(white ? 'recent-side-white' : 'recent-side-black'),
    width: scaler.scale(44),
    height: scaler.scale(24),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: white ? Colors.white : const Color(0xff2c2c2a),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.3),
        ),
      ),
      child: Center(
        child: game.isIncomplete
            ? Icon(
                Icons.pause,
                size: scaler.scale(16),
                color: ink,
                semanticLabel: spoken,
              )
            : Text(
                text,
                maxLines: 1,
                semanticsLabel: spoken,
                style: style.copyWith(color: ink, height: 1),
              ),
      ),
    ),
  );
}

/// The kinds of game the Recent filter tells apart (#466).
enum RecentGameType { unfinished, finished, drill, imported }

/// The Recent games filter, like Lichess's GameFilterState: one side, any
/// results and any types (#466). Imported games have no side or result of
/// yours, so those groups leave them out.
@immutable
class RecentFilter {
  const RecentFilter({
    this.white,
    this.results = const {},
    this.types = const {},
  });

  /// The side you played: true for White, false for Black, null for either.
  final bool? white;
  final Set<RecentGameOutcome> results;
  final Set<RecentGameType> types;

  /// Groups in use, shown on the filter button's badge as in Lichess.
  int get count => [
    white != null,
    results.isNotEmpty,
    types.isNotEmpty,
  ].where((b) => b).length;

  static RecentGameType typeOf(RecentSession game) =>
      game.data['importedPgn'] == true
      ? RecentGameType.imported
      : game.isDrill
      ? RecentGameType.drill
      : game.isIncomplete
      ? RecentGameType.unfinished
      : RecentGameType.finished;

  bool matches(RecentSession game) {
    final imported = game.data['importedPgn'] == true;
    if (imported && (white != null || results.isNotEmpty)) return false;
    if (white != null && (game.data['playerIsWhite'] != false) != white) {
      return false;
    }
    if (results.isNotEmpty && !results.contains(game.outcome)) return false;
    return types.isEmpty || types.contains(typeOf(game));
  }

  RecentFilter copyWith({
    bool? Function()? white,
    Set<RecentGameOutcome>? results,
    Set<RecentGameType>? types,
  }) => RecentFilter(
    white: white != null ? white() : this.white,
    results: results ?? this.results,
    types: types ?? this.types,
  );
}

/// Lichess game_history_screen.dart _FilterGames: chip groups, then Reset and
/// Apply.
class _RecentFilterSheet extends StatefulWidget {
  const _RecentFilterSheet(this.filter);

  final RecentFilter filter;

  @override
  State<_RecentFilterSheet> createState() => _RecentFilterSheetState();
}

class _RecentFilterSheetState extends State<_RecentFilterSheet> {
  late RecentFilter filter = widget.filter;

  static const filterGroupSpace = SizedBox(height: 12.0);

  Set<T> _toggle<T>(Set<T> set, T value, bool selected) =>
      selected ? {...set, value} : ({...set}..remove(value));

  @override
  Widget build(BuildContext context) {
    final strings = l10n(context);
    return BottomSheetScrollableContainer(
      padding: const EdgeInsets.all(16.0),
      children: [
        Filter<bool>(
          key: const ValueKey('recent-filter-side'),
          filterName: strings.side,
          filterType: FilterType.singleChoice,
          choices: const [true, false],
          choiceSelected: (choice) => filter.white == choice,
          choiceLabel: (white) => Text(white ? strings.white : strings.black),
          onSelected: (value, selected) => setState(() {
            filter = filter.copyWith(white: () => selected ? value : null);
          }),
        ),
        filterGroupSpace,
        Filter<RecentGameOutcome>(
          key: const ValueKey('recent-filter-results'),
          filterName: strings.results,
          filterType: FilterType.multipleChoice,
          choices: const [
            RecentGameOutcome.win,
            RecentGameOutcome.loss,
            RecentGameOutcome.draw,
          ],
          choiceSelected: filter.results.contains,
          choiceLabel: (outcome) => Text(switch (outcome) {
            RecentGameOutcome.win => strings.wins,
            RecentGameOutcome.loss => strings.losses,
            _ => strings.draws,
          }),
          onSelected: (value, selected) => setState(() {
            filter = filter.copyWith(
              results: _toggle(filter.results, value, selected),
            );
          }),
        ),
        filterGroupSpace,
        Filter<RecentGameType>(
          key: const ValueKey('recent-filter-types'),
          filterName: strings.games,
          filterType: FilterType.multipleChoice,
          choices: RecentGameType.values,
          choiceSelected: filter.types.contains,
          choiceLabel: (type) => Text(switch (type) {
            RecentGameType.unfinished => strings.recentIncomplete,
            RecentGameType.finished => strings.recentFinished,
            RecentGameType.drill => strings.endgameDrills,
            RecentGameType.imported => strings.recentImported,
          }),
          onSelected: (value, selected) => setState(() {
            filter = filter.copyWith(
              types: _toggle(filter.types, value, selected),
            );
          }),
        ),
        // Lichess uses a Row; long translations at large text sizes stack.
        OverflowBar(
          alignment: MainAxisAlignment.end,
          overflowAlignment: OverflowBarAlignment.end,
          children: [
            TextButton(
              key: const ValueKey('recent-filter-reset'),
              onPressed: () => setState(() => filter = const RecentFilter()),
              child: Text(strings.reset),
            ),
            TextButton(
              key: const ValueKey('recent-filter-apply'),
              onPressed: () => Navigator.of(context).pop(filter),
              child: Text(strings.apply),
            ),
          ],
        ),
      ],
    );
  }
}

class RecentGamesPage extends StatefulWidget {
  const RecentGamesPage({
    this.loadGames,
    this.openGame,
    this.deleteGames,
    this.readPgnForExport,
    super.key,
  });

  final Future<List<RecentSession>> Function()? loadGames;
  final Future<Map<String, dynamic>?> Function(String id)? openGame;
  final Future<void> Function(Iterable<String> ids)? deleteGames;
  final Future<String?> Function(String id)? readPgnForExport;

  @override
  State<RecentGamesPage> createState() => _RecentGamesPageState();
}

/// Recent's list while a game opened from it is shown (D41).
typedef _KeptRecent = ({
  List<RecentSession> games,
  RecentCursor? next,
  int? matching,
  String opened,
});

class _RecentGamesPageState extends State<RecentGamesPage> {
  /// The games loaded so far that match the filter, in order.
  List<RecentSession>? _games;

  /// Where the next page starts; null once every page is loaded.
  RecentCursor? _next;
  bool _loadingMore = false;
  bool _moreFailed = false;

  /// Whether any game is saved, whatever the filter.
  bool _hasGames = false;

  /// How many games match the filter, once known.
  int? _matching;
  final _scroll = ScrollController();

  /// Lichess game_history.dart `_nbPerPage`.
  static const _pageSize = 20;
  Object? _loadError;
  bool _selecting = false;
  bool _busy = false;
  bool _updatingFiles = false;
  bool _exporting = false;
  bool _includePgnAnalysis = true;
  final Set<String> _selected = {};
  RecentFilter _filter = const RecentFilter();

  // Opening a game replaces Recent with a new page; like the scroll position,
  // the filter comes back through the page's storage (#466).
  void _setFilter(RecentFilter filter) {
    _filter = filter;
    PageStorage.maybeOf(context)
        ?.writeState(context, filter, identifier: 'recent-filter');
  }

  Future<void> _showFilter() async {
    // Lichess game_history_screen.dart: the sheet returns the new filter.
    final filter = await showModalBottomSheet<RecentFilter>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _RecentFilterSheet(_filter),
    );
    if (filter == null || !mounted) return;
    setState(() {
      _setFilter(filter);
      _games = null;
      _next = null;
      _matching = null;
    });
    await _reload();
  }

  @override
  void initState() {
    super.initState();
    _filter =
        PageStorage.maybeOf(context)
                ?.readState(context, identifier: 'recent-filter')
            as RecentFilter? ??
        const RecentFilter();
    _scroll.addListener(_onScroll);
    final storage = PageStorage.maybeOf(context);
    final kept =
        storage?.readState(context, identifier: 'recent-kept') as _KeptRecent?;
    if (kept == null) {
      unawaited(_reload());
      return;
    }
    // Back from a game shows the list as it was, at the same place, and
    // reads only the game that was opened (D41).
    storage!.writeState(context, null, identifier: 'recent-kept');
    _games = kept.games;
    _next = kept.next;
    _matching = kept.matching;
    _hasGames = true;
    unawaited(_refreshOpened(kept.opened));
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Lichess game_history_screen.dart `_scrollListener`: the next page loads
  /// 300 pixels before the end of the list.
  void _onScroll() {
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 300) {
      unawaited(_loadMore());
    }
  }

  /// A page that doesn't fill a tall screen can't be scrolled to load more.
  void _fillScreen() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) _onScroll();
    });
  }

  /// The opened game may have changed (played on, analyzed, annotated), so
  /// its row is read again; it leaves the list if it no longer matches.
  Future<void> _refreshOpened(String id) async {
    if (widget.loadGames != null) return _reload();
    final game = (await ActiveSessionStore.recentGame(id))?.light;
    if (!mounted || _games == null) return;
    final games = [..._games!];
    final index = games.indexWhere((entry) => entry.id == id);
    if (index < 0) return;
    setState(() {
      if (game != null && _filter.matches(game)) {
        games[index] = game;
      } else {
        games.removeAt(index);
        if (_matching case final matching?) _matching = matching - 1;
      }
      _games = games;
    });
  }

  /// Loads the list again from the first page.
  Future<void> _reload() async {
    try {
      final RecentPage page;
      final bool hasGames;
      final List<String> stillSaved;
      if (widget.loadGames case final load?) {
        final all = await load();
        page = RecentPage(all.where(_filter.matches).toList(), null);
        hasGames = all.isNotEmpty;
        stillSaved = [
          for (final game in all)
            if (_selected.contains(game.id)) game.id,
        ];
      } else {
        page = await ActiveSessionStore.recentPage(
          filter: _filter,
          max: _pageSize,
        );
        hasGames =
            page.games.isNotEmpty ||
            (_filter.count > 0 &&
                (await ActiveSessionStore.recentPage(max: 1)).games.isNotEmpty);
        stillSaved = _selected.isEmpty
            ? const []
            : await ActiveSessionStore.sortRecentIds(_selected);
        if (!mounted) return;
        await ActiveSessionStore.showUnreadableNotice(context);
      }
      if (!mounted) return;
      setState(() {
        // Keep each page light, as Lichess's history keeps `game.data`.
        _games = [for (final game in page.games) game.light];
        _next = page.next;
        _moreFailed = false;
        _matching = page.hasMore ? null : page.games.length;
        _hasGames = hasGames;
        _loadError = null;
        _selected.retainAll(stillSaved);
        if (!hasGames) {
          _selecting = false;
          _setFilter(const RecentFilter());
        }
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) _scroll.jumpTo(0);
      });
      _fillScreen();
    } catch (error, stackTrace) {
      unawaited(AppDiagnostics.record('recent-games-load', error, stackTrace));
      if (!mounted) return;
      setState(() => _loadError = error);
    }
  }

  /// Lichess game_history.dart `getNext`.
  Future<void> _loadMore() async {
    final after = _next;
    if (after == null || _loadingMore) return;
    final filter = _filter;
    setState(() {
      _loadingMore = true;
      _moreFailed = false;
    });
    try {
      final page = await ActiveSessionStore.recentPage(
        after: after,
        filter: filter,
      );
      if (!mounted) return;
      await ActiveSessionStore.showUnreadableNotice(context);
      // A reload or a new filter meanwhile replaced the list.
      if (!mounted || !identical(after, _next) || filter != _filter) return;
      setState(() {
        _games = [..._games!, for (final game in page.games) game.light];
        _next = page.next;
        if (!page.hasMore) _matching = _games!.length;
      });
      _fillScreen();
    } catch (error, stackTrace) {
      unawaited(AppDiagnostics.record('recent-games-load', error, stackTrace));
      if (mounted) setState(() => _moreFailed = true);
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  bool get _allSelected => _matching != null && _selected.length == _matching;

  /// Select all covers every game matching the filter, loaded or not; only
  /// their ids are read.
  Future<void> _selectAll() async {
    if (_busy) return;
    if (widget.loadGames != null || _next == null) {
      setState(() => _selected.addAll(_games!.map((game) => game.id)));
      return;
    }
    setState(() {
      _busy = true;
      _updatingFiles = true;
    });
    try {
      final ids = await ActiveSessionStore.recentIds(filter: _filter);
      if (!mounted) return;
      setState(() {
        _selected
          ..clear()
          ..addAll(ids);
        _matching = ids.length;
      });
    } catch (error, stackTrace) {
      unawaited(AppDiagnostics.record('recent-games-load', error, stackTrace));
      if (mounted) _showOperationError(l10n(context).recentLoadFailed);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _updatingFiles = false;
        });
      }
    }
  }

  /// Delete all covers every saved game, whatever the filter.
  Future<void> _deleteAll() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _updatingFiles = true;
    });
    final List<String> ids;
    try {
      final load = widget.loadGames;
      ids = load != null
          ? [for (final game in await load()) game.id]
          : await ActiveSessionStore.recentIds();
    } catch (error, stackTrace) {
      unawaited(AppDiagnostics.record('recent-games-load', error, stackTrace));
      if (mounted) _showOperationError(l10n(context).recentLoadFailed);
      return;
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _updatingFiles = false;
        });
      }
    }
    if (mounted) await _deleteGames(ids);
  }

  void _toggleSelection(String id) {
    if (_busy) return;
    setState(() {
      _selecting = true;
      if (!_selected.add(id)) _selected.remove(id);
    });
  }

  void _cancelSelection() {
    if (_busy) return;
    setState(() {
      _selecting = false;
      _selected.clear();
    });
  }

  Future<void> _importGames() async {
    if (_busy) return;
    setState(() => _busy = true);
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    try {
      await PgnFiles.open(context, destination: PgnDestination.recentGames);
      if (mounted) await _reload();
    } catch (error, stackTrace) {
      unawaited(
        AppDiagnostics.record('recent-games-import', error, stackTrace),
      );
      if (mounted) {
        _showOperationError(l10n(context).couldNotOpenPgn);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportSelected({required bool share}) async {
    if (_busy || _selected.isEmpty) return;
    setState(() {
      _busy = true;
      _exporting = true;
    });
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    try {
      // Selection order is irrelevant: use Recent's order.
      final ids = widget.loadGames != null
          ? [
              for (final game in _games ?? <RecentSession>[])
                if (_selected.contains(game.id)) game.id,
            ]
          : await ActiveSessionStore.sortRecentIds(_selected);
      if (ids.isEmpty) return;
      final read =
          widget.readPgnForExport ?? await ActiveSessionStore.exportReader(ids);
      if (!mounted) return;
      // A large selection becomes several files under the 5 MB limit, so
      // each imports back. Each is written out as it fills, to keep memory
      // bounded, and the folder is removed once saved or shared.
      Directory? folder;
      try {
        final files = <File>[];
        var canceled = false;
        final dialog = PgnFiles.showProgress(
          context,
          title: l10n(context).recentExportGames,
          onCancel: () => canceled = true,
        );
        try {
          await for (final part in RecentGamesPgn.exportParts(
            ids,
            read,
            includeAnalysis: _includePgnAnalysis,
            onProgress: (done, total) => dialog.progress.value = done / total,
            isCanceled: () => canceled || !mounted,
          )) {
            folder ??= await _newExportFolder();
            final file = File('${folder.path}/part-${files.length + 1}.pgn');
            await file.writeAsString(part, flush: true);
            files.add(file);
          }
        } finally {
          dialog.close();
        }
        // Final names, which Share passes on: mobile-maia_2026-12-12_1-of-3.pgn, …
        final date = PgnFiles.today();
        for (var i = 0; i < files.length; i++) {
          files[i] = await files[i].rename(
            '${folder!.path}/${PgnFiles.exportName(i, files.length, date)}',
          );
        }
        if (!mounted) return;
        await PgnFiles.exportFiles(
          context,
          files,
          share: share,
          failureMessage: l10n(context).recentExportFailed,
        );
      } finally {
        await folder?.delete(recursive: true).catchError((_) => folder!);
      }
    } on PgnExportCanceled {
      // Canceled: nothing was saved or shared, and the folder is removed.
    } catch (error, stackTrace) {
      unawaited(
        AppDiagnostics.record('recent-games-export', error, stackTrace),
      );
      // Name the game that failed, so a large export can be retried without
      // it (or the game opened to see what is wrong).
      final failed = switch (error) {
        PgnExportGameFailed(:final id) =>
          widget.loadGames != null
              ? _games?.where((game) => game.id == id).firstOrNull
              : await ActiveSessionStore.recentGame(id),
        _ => null,
      };
      if (mounted) {
        _showOperationError(switch (error) {
          PgnExportGameTooLarge() => l10n(context).recentExportGameTooLarge,
          _ when failed != null => l10n(context).recentExportGameFailed(
            failed.localizedTitle(context),
            _recentGameDate(context, failed.history.playedDate),
          ),
          _ => l10n(context).recentExportFailed,
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _exporting = false;
        });
      }
    }
  }

  /// A new folder for export files. Folders over an hour old are left from
  /// an export the app did not finish (Share returns only once the app is
  /// back in front), so they are removed first.
  static Future<Directory> _newExportFolder() async {
    final stale = DateTime.now().subtract(const Duration(hours: 1));
    await for (final old in Directory.systemTemp.list()) {
      if (old is Directory &&
          old.uri.pathSegments.reversed
              .firstWhere((s) => s.isNotEmpty)
              .startsWith('pgn-export-') &&
          (await old.stat()).modified.isBefore(stale)) {
        await old.delete(recursive: true).catchError((_) => old);
      }
    }
    return Directory.systemTemp.createTemp('pgn-export-');
  }

  Future<void> _deleteGames(List<String> ids) async {
    if (_busy || ids.isEmpty) return;
    setState(() => _busy = true);
    try {
      await _confirmAndDeleteGames(ids);
    } catch (error, stackTrace) {
      unawaited(
        AppDiagnostics.record('recent-games-delete', error, stackTrace),
      );
      if (mounted) {
        _showOperationError(l10n(context).recentDeleteFailed);
        // A batch can fail after deleting some entries. Refresh the list so a
        // retry targets the records that actually remain.
        await _reload();
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _updatingFiles = false;
        });
      }
    }
  }

  void _showOperationError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openGame(RecentSession game) async {
    // Guard synchronously as another tap may arrive before the busy frame.
    if (_busy) return;
    setState(() {
      _busy = true;
      _updatingFiles = true;
    });
    var opened = false;
    try {
      final data =
          await (widget.openGame?.call(game.id) ??
              ActiveSessionStore.open(game.id));
      if (!mounted) return;
      if (data == null) {
        _showOperationError(l10n(context).recentOpenFailed);
      } else {
        PageStorage.maybeOf(context)?.writeState(context, (
          games: _games!,
          next: _next,
          matching: _matching,
          opened: game.id,
        ), identifier: 'recent-kept');
        Navigator.pop(context, data);
        opened = true;
      }
    } catch (error, stackTrace) {
      unawaited(AppDiagnostics.record('recent-games-open', error, stackTrace));
      if (mounted) {
        _showOperationError(l10n(context).recentOpenFailed);
      }
    } finally {
      // Keep rejecting callbacks while a successfully opened page exits.
      if (mounted && !opened) {
        setState(() {
          _busy = false;
          _updatingFiles = false;
        });
      }
    }
  }

  Future<void> _confirmAndDeleteGames(List<String> ids) async {
    final count = ids.length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n(context).recentDeleteTitle(count)),
        content: Text(l10n(context).recentDeleteWarning(count)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n(context).cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n(context).deleteAction),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => _updatingFiles = true);
    if (widget.deleteGames case final deleteGames?) {
      await deleteGames(ids);
    } else {
      await ActiveSessionStore.deleteMany(ids);
    }
    if (!mounted) return;
    setState(() {
      _selected.clear();
      _selecting = false;
      _games = null;
      _next = null;
    });
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final games = _games;
    final page = Scaffold(
      appBar: AppBar(
        bottom: _updatingFiles || _exporting
            ? PreferredSize(
                preferredSize: const Size.fromHeight(2),
                child: LinearProgressIndicator(
                  minHeight: 2,
                  semanticsLabel: _exporting
                      ? l10n(context).recentExportGames
                      : l10n(context).recentUpdating,
                ),
              )
            : null,
        leading: _selecting
            ? IconButton(
                tooltip: l10n(context).cancel,
                onPressed: _cancelSelection,
                icon: const Icon(Icons.close),
              )
            : null,
        title: Text(
          _selecting
              ? l10n(context).recentSelectedCount(_selected.length)
              : l10n(context).recentGames,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (_selecting && games != null) ...[
            PopupMenuButton<bool>(
              key: const ValueKey('export-selected-games'),
              tooltip: l10n(context).recentExportGames,
              enabled: _selected.isNotEmpty && !_busy,
              icon: const Icon(Icons.ios_share_outlined),
              onSelected: (share) => unawaited(_exportSelected(share: share)),
              itemBuilder: (_) => [
                PgnAnalysisExportOption<bool>(
                  initialValue: _includePgnAnalysis,
                  onChanged: (value) => _includePgnAnalysis = value,
                ),
                const PopupMenuDivider(),
                PopupMenuItem(
                  value: false,
                  child: Text(l10n(context).savePgnFile),
                ),
                PopupMenuItem(value: true, child: Text(l10n(context).sharePgn)),
              ],
            ),
            IconButton(
              key: const ValueKey('select-all-games'),
              tooltip: _allSelected
                  ? l10n(context).recentClearSelection
                  : l10n(context).recentSelectAll,
              onPressed: () {
                if (_busy) return;
                if (_allSelected) {
                  setState(_selected.clear);
                } else {
                  unawaited(_selectAll());
                }
              },
              icon: const Icon(Icons.select_all),
            ),
            IconButton(
              key: const ValueKey('delete-selected-games'),
              tooltip: l10n(context).deleteAction,
              onPressed: _selected.isEmpty
                  ? null
                  : () => _deleteGames(_selected.toList()),
              icon: const Icon(Icons.delete_outline),
            ),
          ] else ...[
            if (_hasGames)
              // Lichess game_history_screen.dart: a badge counts the groups in use.
              IconButton(
                key: const ValueKey('recent-games-filter'),
                tooltip: l10n(context).filterGames,
                onPressed: _busy ? null : () => unawaited(_showFilter()),
                // The tooltip names the button; the count is visual only.
                icon: ExcludeSemantics(
                  child: Badge.count(
                    backgroundColor: Theme.of(context).colorScheme.secondary,
                    textStyle: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSecondary,
                      fontWeight: FontWeight.bold,
                    ),
                    count: _filter.count,
                    isLabelVisible: _filter.count > 0,
                    child: const Icon(Icons.filter_list),
                  ),
                ),
              ),
            PopupMenuButton<String>(
              key: const ValueKey('recent-games-menu'),
              enabled: !_busy,
              onSelected: (action) {
                if (_busy) return;
                if (action == 'import') unawaited(_importGames());
                if (action == 'select') setState(() => _selecting = true);
                if (action == 'delete-all') unawaited(_deleteAll());
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'import',
                  child: Text(l10n(context).importPgn),
                ),
                if (_hasGames) ...[
                  PopupMenuItem(
                    value: 'select',
                    child: Text(l10n(context).recentSelectGames),
                  ),
                  PopupMenuItem(
                    value: 'delete-all',
                    child: Text(l10n(context).recentDeleteAll),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
      body: Builder(
        builder: (context) {
          if (_loadError != null) {
            return Center(child: Text(l10n(context).recentLoadFailed));
          }
          if (games == null) {
            return const Center(child: CircularProgressIndicator());
          }
          // A filter few games match can need several reads to find any.
          if (games.isEmpty && _next == null) {
            return Center(
              child: Text(
                _hasGames
                    ? l10n(context).noGameFound
                    : l10n(context).recentEmpty,
                textAlign: TextAlign.center,
              ),
            );
          }
          // Lichess game_list_tile.dart: icon, title, date and a colored result.
          // A row and the line under it, as ListView.separated drew them.
          Widget row(RecentSession game, {bool sample = false}) {
            final selected = _selected.contains(game.id);
            final text = Theme.of(context).textTheme;
            final onSurface = Theme.of(context).colorScheme.onSurface;
            final tile = ListTile(
              key: sample ? null : ValueKey('recent-game-${game.id}'),
              selected: selected,
              visualDensity: VisualDensity.compact,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              minVerticalPadding: 10,
              // Lichess's game list keeps the default 16 dp between icon and
              // text; compact density takes 4 dp off the gap, so add it back.
              horizontalTitleGap: 20,
              // Names stand out; the date is small and gray underneath.
              titleTextStyle: text.bodyLarge?.copyWith(
                color: onSurface,
                fontWeight: FontWeight.w600,
              ),
              subtitleTextStyle: text.bodySmall?.copyWith(
                fontSize: 13,
                color: onSurface.withValues(alpha: 0.6),
              ),
              leading: _selecting
                  ? Checkbox(
                      value: selected,
                      onChanged: (_) => _toggleSelection(game.id),
                    )
                  : _recentGameIcon(context, game),
              // One line each, as Lichess's title, so every row has one
              // height (see prototypeItem).
              title: Text(
                game.localizedTitle(context),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: _recentGameSubtitleLines(context, game),
              isThreeLine: true,
              // Three-line tiles pin leading and trailing to the top in
              // Material 3; keep them centered as in two-line rows.
              titleAlignment: ListTileTitleAlignment.center,
              trailing: _recentGameResult(context, game),
              onTap: () {
                if (_busy) return;
                if (_selecting) {
                  _toggleSelection(game.id);
                  return;
                }
                unawaited(_openGame(game));
              },
              onLongPress: () => _toggleSelection(game.id),
            );
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [tile, const Divider(height: 1)],
            );
          }

          return ListView.builder(
            key: const PageStorageKey('recent-games-list'),
            controller: _scroll,
            // Every row has one height (one line each, the opening line kept
            // even when empty), so the list jumps straight back to a row
            // thousands down on Back instead of laying out every row above it.
            // That layout ran a 1.5 GB phone out of memory at 9,000 games.
            prototypeItem: games.isEmpty
                ? null
                : row(games.first, sample: true),
            // Lichess game_history_screen.dart: a last row while more load.
            itemCount: games.length + (_next == null ? 0 : 1),
            itemBuilder: (context, index) {
              if (index == games.length) {
                if (_moreFailed && !_loadingMore) {
                  // Tap to try again, as well as scrolling.
                  return InkWell(
                    onTap: () => unawaited(_loadMore()),
                    child: Center(
                      child: Text(
                        l10n(context).recentLoadFailed,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                return const Center(child: CircularProgressIndicator());
              }
              return row(games[index]);
            },
          );
        },
      ),
    );
    return PopScope(
      canPop: !_busy && !_selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selecting) _cancelSelection();
      },
      child: AbsorbPointer(absorbing: _busy, child: page),
    );
  }
}
