import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';

// Recent's list keeps light rows, as Lichess's history keeps
// `ExportedGame.data` (a LightExportedGame): what a row shows and what the
// filters read must be the same as the full game's.
void main() {
  final longGame = [
    for (var i = 0; i < 60; i++) '${i + 1}. Nf3 Nf6 ${i + 1}... Ng1 Ng8',
  ].join(' ');
  final games = <String, Map<String, dynamic>>{
    'maia win': {
      'recentState': 'completed',
      'timePreset': 'custom',
      'customMinutes': 7,
      'customIncrement': 2,
      'elo': 1900,
      'playerIsWhite': true,
      'pgn': '[Opening "Italian Game"]\n[Result "1-0"]\n\n1. e4 e5 1-0',
      'tree': {'comments': List.filled(200, 'long analysis comment')},
    },
    'resigned as Black': {
      'recentState': 'completed',
      'elo': 1500,
      'playerIsWhite': false,
      'timePreset': 'blitz',
      'forcedResult': '1-0',
      'pgn': '1. d4 d5 *',
    },
    'unfinished': {
      'recentState': 'incomplete',
      'elo': 1600,
      'playerIsWhite': true,
      'pgn': '1. e4 *',
    },
    'no state, no result': {'elo': 1600, 'pgn': longGame},
    'duplicate Result tags': {
      'recentState': 'completed',
      'playerIsWhite': true,
      'pgn': '[Result "1-0"]\n[Result "0-1"]\n\n1. e4 *',
    },
    'imported': {
      'recentState': 'completed',
      'importedPgn': true,
      'importedWhite': 'Carlsen',
      'importedBlack': 'Nepomniachtchi',
      'importedResult': '1/2-1/2',
      'pgn': '[Opening "Ruy Lopez"]\n\n1. e4 e5 1/2-1/2',
    },
    'drill': {
      'recentState': 'completed',
      'playerIsWhite': true,
      'drillAttemptId': 'attempt-1',
      'forcedResult': '1-0',
      'pgn': '[Opening "Should not show"]\n\n1. Qh7# 1-0',
    },
  };

  final filters = [
    const RecentFilter(),
    const RecentFilter(white: true),
    const RecentFilter(white: false),
    for (final outcome in RecentGameOutcome.values)
      RecentFilter(results: {outcome}),
    for (final type in RecentGameType.values) RecentFilter(types: {type}),
  ];

  for (final MapEntry(key: name, value: data) in games.entries) {
    test('a light row shows and filters like the full game: $name', () {
      final full = RecentSession('id', DateTime.utc(2026), {
        'type': 'game',
        ...data,
      }, history: const GameHistory(playedOn: '2026-12-01'));
      final light = full.light;
      expect(light.id, full.id);
      expect(light.title, full.title);
      expect(light.resultLabel, full.resultLabel);
      expect(light.outcome, full.outcome);
      expect(light.openingName, full.openingName);
      expect(light.isDrill, full.isDrill);
      expect(light.isIncomplete, full.isIncomplete);
      expect(light.history.playedOn, full.history.playedOn);
      for (final key in ['timePreset', 'customMinutes', 'customIncrement']) {
        expect(light.data[key], full.data[key]);
      }
      for (final filter in filters) {
        expect(filter.matches(light), filter.matches(full));
      }
      // No moves, tree or analysis are kept.
      expect(light.data.keys, isNot(contains('pgn')));
      expect(light.data.keys, isNot(contains('tree')));
      expect(jsonEncode(light.data).length, lessThan(300));
    });
  }
}
