import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';

// Shared disk operations preserve the exact payloads supplied by each scenario.
Future<Map> readJson(File file) async =>
    jsonDecode(await file.readAsString()) as Map;

/// Every file except the saved-game database, whose rows tests read through
/// the repository.
Map<String, List<int>> snapshot(
  Directory directory, {
  bool recursive = false,
}) => {
  for (final file in directory.listSync(recursive: recursive).whereType<File>())
    if (!file.path.split('/').last.startsWith('games.db'))
      file.path: file.readAsBytesSync(),
};

Future<void> expectUnchanged(Map<String, List<int>> before) async {
  for (final entry in before.entries) {
    expect(await File(entry.key).readAsBytes(), entry.value, reason: entry.key);
  }
}

final unsupportedFormat = throwsA(isA<UnsupportedSessionFormatException>());
final unsupportedSetup = throwsA(isA<UnsupportedCastlingSetupException>());
final failedConversion = throwsA(isA<SavedTreeConversionException>());
final releasedSetup = throwsA(
  isA<UnsupportedCastlingSetupException>().having(
    (error) => error.recovered,
    'released',
    true,
  ),
);
final releasedConversion = throwsA(
  isA<SavedTreeConversionException>().having(
    (error) => error.recovered,
    'slot released',
    true,
  ),
);

// These construct only fields shared by the original scenario payloads.
Map<String, dynamic> review(Map source, String pgn) => {
  'schema': 1,
  'type': 'review',
  'activeGame': source,
  'session': {'pgn': pgn},
};

Map<String, dynamic> drill(String root, {int version = 2}) => {
  'schema': 1,
  'type': 'endgame-drill',
  'version': version,
  'root': root,
};

Map<String, dynamic> drillV1(String root) => {
  'version': 1,
  'type': 'endgame-drill',
  'config': const DrillConfig(kind: EndgameKind.queen).toJson(),
  'root': root,
  'seedId': 'fixture',
  'playerWhite': true,
  'attemptId': 'drill-1-1',
  'startedAt': '2020-01-02T03:04:05.000Z',
  'remainingMillis': 30000,
  'timedOut': false,
  'moves': [],
  'recent': [],
};

Map<String, dynamic> illegalTail(int ply, String fen) => {
  'basePly': ply,
  'baseFen': fen,
  'sanMoves': ['Qh8'],
};

// The two admitted recovery causes share one logical game, not separate models.
const unsupportedFen = '4k3/8/8/8/8/8/8/RK5R w KQ - 0 1';
String get unsupportedPgn => '[SetUp "1"]\n[FEN "$unsupportedFen"]\n\n*';
Map<String, dynamic> game(String cause, {bool live = false}) => {
  'schema': 1,
  'type': 'game',
  'pgn': cause == 'setup'
      ? unsupportedPgn.replaceFirst('\n\n', '\n\n{Original root prose} ')
      : '[Date "2020.01.02"]\n\n{Original root prose} 1. e4 {Original move prose} *',
  'whiteMillis': 1234,
  'blackMillis': 5678,
  'clockHistory': [
    [1234, 5678],
    null,
  ],
  if (live) ...{'recentState': 'active', 'clockPaused': false},
  if (cause == 'tail' || cause == 'parent')
    'variations': [
      cause == 'parent'
          ? {
              'basePly': 1,
              'baseFen': AnalysisSession.start().positions.first,
              'sanMoves': ['e5'],
            }
          : {
              ...illegalTail(
                1,
                AnalysisSession.fromPgn('1. e4 *').positions.last,
              ),
              'annotations': [
                {
                  'comments': ['JSON-only tail note'],
                  'nags': [1],
                },
              ],
            },
    ],
};
Map<String, dynamic> envelope(Map data) => {
  'version': 1,
  'id': 'selected-42',
  'updatedAt': '2020-01-02T03:04:05Z',
  'gameHistory': {
    'version': 1,
    'playedOn': '2020-01-02',
    'startedAt': '2020-01-02T03:04:05.000Z',
  },
  'data': data,
};
