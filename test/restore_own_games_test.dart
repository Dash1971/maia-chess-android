import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';

import 'fixtures/recent_export.dart';

/// Headers as Play and drills write them (game_controller_commands.dart,
/// endgame_drills.dart and _setDrillPgnHeaders).
String game({
  String white = 'Player',
  String black = 'Maia-3 79M (1600)',
  String result = '1-0',
  String site = 'Mobile Maia',
  String event = 'Mobile Maia Game',
  String moves = '1. e4 e5 2. Qh5 Nc6 3. Bc4 Nf6 4. Qxf7#',
}) =>
    '[Event "$event"]\n[Site "$site"]\n[Date "2026.11.20"]\n[Round "-"]\n'
    '[White "$white"]\n[Black "$black"]\n[Result "$result"]\n'
    '[TimeControl "600+5"]\n\n$moves $result';

String drill({String result = '0-1'}) =>
    '[Event "Mobile Maia Endgame Drill"]\n[Site "Mobile Maia"]\n'
    '[Date "2026.11.21"]\n[White "Player"]\n[Black "Maia 1500"]\n'
    '[Result "$result"]\n[SetUp "1"]\n[FEN "8/8/8/3Kp3/3PP2k/8/8/8 w - - 0 1"]\n'
    '[TimeControl "300+0"]\n[XMobileMaiaDrill "pawnWin"]\n'
    '[XMobileMaiaDrillVariant "fixed"]\n'
    '[XMobileMaiaDrillMaiaTimeSeconds "330"]\n\n1. Kxe5 $result';

void main() {
  late Directory directory;
  late SessionRepository store;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('maia-restore-');
    store = SessionRepository(directory);
  });
  tearDown(() => directory.delete(recursive: true));

  Future<List<RecentSession>> import(List<String> games) async {
    await store.importCollection(await PgnCollection.parse(games.join('\n\n')));
    return store.recent();
  }

  test('an exported Maia game comes back as a Maia game', () async {
    final restored = (await import([
      game(white: 'Maia-3 79M (1800)', black: 'Player', result: '0-1'),
    ])).single;
    expect(restored.data['importedPgn'], isNull);
    expect(restored.data['playerIsWhite'], isFalse);
    expect(restored.data['elo'], 1800);
    expect(restored.title, 'Maia 1800 — Player');
    expect(RecentFilter.typeOf(restored), RecentGameType.finished);
    expect(restored.outcome, RecentGameOutcome.win);
    expect(restored.history.playedOn, '2026-11-20');
  });

  test('an unfinished one comes back unfinished', () async {
    final restored = (await import([game(result: '*')])).single;
    expect(restored.data['importedPgn'], isNull);
    expect(restored.data['playerIsWhite'], isTrue);
    expect(RecentFilter.typeOf(restored), RecentGameType.unfinished);
    expect(restored.outcome, RecentGameOutcome.incomplete);
  });

  test('a finished drill comes back as a drill', () async {
    final restored = (await import([drill()])).single;
    expect(restored.isDrill, isTrue);
    expect(restored.data['elo'], 1500);
    expect(RecentFilter.typeOf(restored), RecentGameType.drill);
    expect(restored.outcome, RecentGameOutcome.loss);
  });

  test('anything else is still an import', () async {
    final rows = await import([
      game(site: 'lichess.org'),
      game(event: 'Mobile Maia Analysis'),
      game(white: 'Player', black: 'Player'),
      game(black: 'Maia-3 79M (?)'),
      game(white: 'Alice', black: 'Bob'),
      drill(result: '*'),
    ]);
    expect(rows, hasLength(6));
    for (final row in rows) {
      expect(row.data['importedPgn'], isTrue, reason: row.title);
      expect(RecentFilter.typeOf(row), RecentGameType.imported);
    }
  });

  test('export and import back gives the same games, once', () async {
    final first = await import([
      game(),
      game(result: '*', moves: '1. d4 d5'),
      drill(),
    ]);
    final ids = [for (final game in first) game.id];
    final pgn = await exportRecentPgn(ids, await store.exportReader(ids));

    // Importing the export again finds every game already there.
    final again = await store.importCollection(await PgnCollection.parse(pgn));
    expect(again.imported, 0);
    expect(again.duplicates, 3);

    await store.deleteMany(ids);
    final restored = await import([pgn]);
    String describe(RecentSession g) =>
        '${RecentFilter.typeOf(g)} ${g.title} ${g.resultLabel} '
        '${g.history.playedOn}';
    expect(restored.map(describe), first.map(describe));
  });

  test(
    'a game imported from elsewhere stays an import after a round trip',
    () async {
      // A Lichess game against Maia: the side and rating are read, as before,
      // but it was not played here.
      const lichess =
          '[Event "Rated blitz game"]\n[Site "https://lichess.org/abcd1234"]\n'
          '[Date "2026.10.01"]\n[White "Player"]\n'
          '[Black "Maia-3 79M (1600)"]\n[Result "0-1"]\n\n'
          '1. f3 e5 2. g4 Qh4# 0-1';
      final first = (await import([lichess])).single;
      expect(first.data['importedPgn'], isTrue);
      final ids = [first.id];
      final pgn = await exportRecentPgn(ids, await store.exportReader(ids));
      expect(pgn, contains('[Site "https://lichess.org/abcd1234"]'));

      await store.deleteMany(ids);
      final again = (await import([pgn])).single;
      expect(again.data['importedPgn'], isTrue);
      expect(RecentFilter.typeOf(again), RecentGameType.imported);
      expect(again.title, first.title);
      expect(again.history.playedOn, '2026-10-01');
    },
  );
}
