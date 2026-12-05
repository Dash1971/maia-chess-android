part of '../main.dart';

/// Historical facts, independent of autosave and review activity. A UTC
/// DateTime is used only as a calendar container by [playedDate], never converted
/// to the device timezone. Legacy PGNs establish a day, not an exact start time.
class GameHistory {
  const GameHistory({this.playedOn, this.startedAt});
  final String? playedOn;
  final DateTime? startedAt;

  DateTime? get playedDate => _calendarDate(playedOn);

  factory GameHistory.started(DateTime instant) =>
      GameHistory(playedOn: _dateText(instant), startedAt: instant.toUtc());

  factory GameHistory.fromJson(Object? value) {
    if (value is! Map) return const GameHistory();
    if (value['version'] != 1) {
      throw UnsupportedSessionFormatException('gameHistory', value['version']);
    }
    final date = _calendarDate(value['playedOn']);
    if (date == null) return const GameHistory();
    final timestamp = value['startedAt'];
    final parsed = timestamp is String ? DateTime.tryParse(timestamp) : null;
    // We write canonical UTC timestamps. Do not normalize malformed dates into
    // a believable start instant or reinterpret an unzoned legacy value.
    final started =
        parsed != null && parsed.isUtc && parsed.toIso8601String() == timestamp
        ? parsed
        : null;
    return GameHistory(playedOn: _dateText(date), startedAt: started);
  }

  factory GameHistory.fromLegacy(Object? data) {
    final game = gameData(data);
    final pgn = game?['pgn'];
    if (pgn is! String) return const GameHistory();
    final header = RegExp(r'\s*\[([A-Za-z0-9_]+)\s+"((?:[^"\\]|\\.)*)"\s*\]');
    var offset = pgn.startsWith('\uFEFF') ? 1 : 0;
    String? date;
    var count = 0;
    while (offset < pgn.length) {
      final match = header.matchAsPrefix(pgn, offset);
      if (match == null) {
        break; // Never interpret tags inside movetext/comments.
      }
      offset = match.end;
      if (offset > 8192) return const GameHistory();
      if (match[1] == 'Date') {
        count++;
        date = match[2];
      }
    }
    if (count != 1 ||
        date == null ||
        !RegExp(r'^\d{4}\.\d{2}\.\d{2}$').hasMatch(date)) {
      return const GameHistory();
    }
    final parsed = _calendarDate(date.replaceAll('.', '-'));
    return GameHistory(playedOn: parsed == null ? null : _dateText(parsed));
  }

  static Map? gameData(Object? data) {
    if (data is! Map) return null;
    if (data['type'] == 'review') {
      final game = data['activeGame'];
      return game is Map && game['type'] == 'game' ? game : null;
    }
    return data['type'] == 'game' ? data : null;
  }

  static DateTime? _calendarDate(Object? text) {
    if (text is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text)) {
      return null;
    }
    final year = int.parse(text.substring(0, 4));
    final month = int.parse(text.substring(5, 7));
    final day = int.parse(text.substring(8));
    if (year < 1 || month < 1 || month > 12 || day < 1 || day > 31) return null;
    final date = DateTime.utc(year, month, day);
    return date.year == year && date.month == month && date.day == day
        ? date
        : null;
  }

  static String _dateText(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  Map<String, Object?> toJson() => {
    'version': 1,
    'playedOn': playedOn,
    'startedAt': startedAt?.toUtc().toIso8601String(),
  };
}

/// A newer format is not corruption: neither overwrite it nor roll back to an
/// older backup. The caller's existing storage-error UI can report the failure.
class UnsupportedSessionFormatException implements Exception {
  const UnsupportedSessionFormatException(this.area, this.version);
  final String area;
  final Object? version;
  @override
  String toString() =>
      'Unsupported saved-session $area version: $version. '
      'Update Mobile Maia to read this data; the unsupported data was preserved.';
}

/// Missing schema belongs to legacy snapshots. An explicit unsupported schema
/// is not corruption and must not be rewritten by an older reader.
void validateSessionSchema(Object? data, {bool checkSetup = true}) {
  if (data is! Map) return;
  if (data.containsKey('schema') &&
      data['schema'] != 1 &&
      data['schema'] != 2) {
    throw UnsupportedSessionFormatException('session', data['schema']);
  }
  if (data['tree'] case final Map tree) {
    if (tree['version'] != 2) {
      throw UnsupportedSessionFormatException('tree', tree['version']);
    }
  }
  if (data['type'] == 'review') {
    validateSessionSchema(data['activeGame'], checkSetup: checkSetup);
  }
  if (data['type'] == 'endgame-drill') {
    if (data['version'] != 1 && data['version'] != 2 && data['version'] != 3) {
      throw UnsupportedSessionFormatException('endgame-drill', data['version']);
    }
    validateSessionSchema(data['game'], checkSetup: checkSetup);
  }
  if (checkSetup) _validateStoredCastling(data);
}

/// Only these known checkpoints may release a slot after a recognized failure.
/// Generic repository payloads are not required to have these app-specific kinds.
void _validateRecoveryShape(Object? data) {
  final kind = data is Map ? data['type'] : null;
  if (!const ['game', 'review', 'analysis', 'endgame-drill'].contains(kind)) {
    throw UnsupportedSessionFormatException('checkpoint kind', kind);
  }
  final sourceKey = kind == 'review'
      ? 'activeGame'
      : kind == 'endgame-drill'
      ? 'game'
      : null;
  final source = sourceKey == null ? null : (data as Map)[sourceKey];
  final requiresSource =
      kind == 'endgame-drill' && (data as Map)['version'] != 1;
  if ((source != null || requiresSource) &&
      (source is! Map || source['type'] != 'game')) {
    throw UnsupportedSessionFormatException(
      'checkpoint source kind',
      source is Map ? source['type'] : null,
    );
  }
}

/// Castling-only preflight before migration/rotation can change original bytes.
/// Other malformed data keeps its existing recovery behavior. Future formats
/// are rejected by the schema/envelope guard before this known-record check.
void _validateStoredCastling(Object? data) {
  final pending = <Object?>[data];
  void checkFen(String fen) {
    try {
      final setup = dc.Setup.parseFen(fen);
      validateStandardCastling(setup.board, dc.Castles.fromSetup(setup));
    } on UnsupportedCastlingSetupException {
      rethrow;
    } on Exception {
      // This preflight does not replace ordinary FEN/record validation.
    }
  }

  while (pending.isNotEmpty) {
    final value = pending.removeLast();
    if (value is List) {
      pending.addAll(value);
    } else if (value is Map) {
      // Drill restoration owns its version guard; don't inspect future data.
      if (value['type'] == 'endgame-drill' &&
          value['version'] != 1 &&
          value['version'] != 2 &&
          value['version'] != 3) {
        continue;
      }
      for (final entry in value.entries) {
        final field = entry.value;
        if (field is Map || field is List) {
          if (entry.key == 'historyPrefix' && field is List) {
            for (final fen in field.whereType<String>()) {
              checkFen(fen);
            }
          } else {
            pending.add(field);
          }
        } else if (field is String) {
          if (const [
            'fen',
            'baseFen',
            'currentFen',
            'root',
          ].contains(entry.key)) {
            checkFen(field);
          } else if (entry.key == 'pgn') {
            try {
              pg.visitPgnGames(
                field,
                parseMoves: false,
                onGame: (record) {
                  final fen = record.game.headers['FEN'];
                  if (fen != null) checkFen(fen);
                },
              );
            } on UnsupportedCastlingSetupException {
              rethrow;
            } on Exception {
              /* Existing PGN validation handles malformed data. */
            }
          }
        }
      }
    }
  }
}
