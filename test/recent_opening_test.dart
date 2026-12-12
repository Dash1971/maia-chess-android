import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:maia_chess/l10n/app_localizations.dart';
import 'package:maia_chess/main.dart';

import 'fixtures/clock.dart';
import 'fixtures/immediate_maia_preferences.dart';

GameController played(String pgn, {String fen = dc.kInitialFEN}) {
  final controller = GameController(clockFactory: () => TestClock(17));
  controller.startNewGame(
    initialPosition: dc.Chess.fromSetup(dc.Setup.parseFen(fen)),
    headers: {'Result': '*', if (fen != dc.kInitialFEN) 'FEN': fen},
    playerSide: dc.Side.white,
    whiteMillis: 60000,
    blackMillis: 60000,
    incrementMillis: 0,
    timed: false,
  );
  controller.loadGame(
    tree: NativeTree.fromPgn(pgn),
    clockHistory: null,
    playerSide: dc.Side.white,
    whiteMillis: 60000,
    blackMillis: 60000,
    incrementMillis: 0,
    timed: false,
    paused: false,
    activated: true,
    savedStatus: 'gameInProgress',
  );
  return controller;
}

RecentSession row(
  String pgn, {
  Map<String, dynamic> data = const {},
  GameHistory history = const GameHistory(playedOn: '2026-12-09'),
}) => RecentSession('game', DateTime.utc(2026, 12, 9), {
  'type': 'game',
  'recentState': 'completed',
  'playerIsWhite': true,
  'elo': 1500,
  'pgn': pgn,
  ...data,
}, history: history);

Future<void> showGames(WidgetTester tester, List<RecentSession> games) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: RecentGamesPage(loadGames: () async => games),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(OpeningNames.load);
  setUp(() => setImmediateMaiaPreferences({}));

  group('a saved game names its opening in its PGN, as Lichess does', () {
    testWidgets('the deepest named position gives ECO and Opening', (
      tester,
    ) async {
      final controller = played('1. e4 e5 2. Nf3 Nc6 3. Bc4 Nf6 4. a3 *');
      final pgn = controller.exportPgn();
      expect(pgn, contains('[ECO "C55"]'));
      expect(pgn, contains('[Opening "Italian Game: Two Knights Defense"]'));
      final saved = controller.snapshot()['tree'] as Map;
      expect(saved['pgn'], contains('[Opening "Italian Game: Two Knights'));
      controller.dispose();
    });

    testWidgets('a takeback names the opening again', (tester) async {
      final controller = played('1. e4 e5 2. Nf3 Nc6 3. Bc4 Nf6 *');
      controller.takeback(1);
      final pgn = controller.exportPgn();
      expect(pgn, contains('[ECO "C50"]'));
      expect(pgn, contains('[Opening "Italian Game"]'));
      controller.dispose();
    });

    testWidgets('a game from a set position has no opening tags', (
      tester,
    ) async {
      const fen = '4k3/8/8/8/8/8/4P3/4K3 w - - 0 1';
      final controller = played(
        '[SetUp "1"]\n[FEN "$fen"]\n\n1. e4 Kd7 *',
        fen: fen,
      );
      final pgn = controller.exportPgn();
      expect(pgn, isNot(contains('[ECO ')));
      expect(pgn, isNot(contains('[Opening ')));
      controller.dispose();
    });
  });

  group('Recent shows the opening and when the game started', () {
    testWidgets('a game played here shows its opening and start time', (
      tester,
    ) async {
      final started = DateTime.utc(2026, 12, 9, 21, 32);
      await showGames(tester, [
        row(
          '[Result "1-0"]\n[Opening "Italian Game: Two Knights Defense"]\n\n'
          '1. e4 e5 2. Nf3 Nc6 3. Bc4 Nf6 1-0',
          history: GameHistory.started(started),
        ),
      ]);
      // Date symbols are ready once the list has shown.
      final local = started.toLocal();
      final when =
          '${DateFormat.yMMMd('en').format(local)} '
          '${const DefaultMaterialLocalizations().formatTimeOfDay(TimeOfDay.fromDateTime(local))}';
      expect(find.text('Italian Game: Two Knights Defense'), findsOneWidget);
      // Below the date, as in Lichess's game list.
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('recent-opening'))).dy,
        greaterThan(tester.getTopLeft(find.text(when)).dy),
      );
      expect(find.text(when), findsOneWidget);
    });

    testWidgets('rows are the same height with or without an opening', (
      tester,
    ) async {
      await showGames(tester, [
        row(
          '[Result "1-0"]\n[Opening "Sicilian Defense: Najdorf Variation, '
          'English Attack, Anti-English"]\n\n1. e4 c5 1-0',
          history: GameHistory.started(DateTime.utc(2026, 12, 9, 12)),
        ),
        row('[Result "1-0"]\n\n1. e4 e5 1-0'),
      ]);
      final tiles = find.byType(ListTile);
      expect(tiles, findsNWidgets(2));
      expect(
        tester.getSize(tiles.first).height,
        tester.getSize(tiles.last).height,
      );
      final opening = tester.widget<Text>(
        find.byKey(const ValueKey('recent-opening')).first,
      );
      expect(opening.maxLines, 1);
    });

    testWidgets('the icon and result stay centered on three-line rows', (
      tester,
    ) async {
      await showGames(tester, [
        row(
          '[Result "1-0"]\n[Opening "Italian Game"]\n\n1. e4 e5 1-0',
          history: GameHistory.started(DateTime.utc(2026, 12, 9, 12)),
        ),
      ]);
      final tile = find.byType(ListTile);
      final center = tester.getCenter(tile).dy;
      final icon = find.descendant(of: tile, matching: find.byType(Icon));
      final result = find.descendant(of: tile, matching: find.text('1-0'));
      expect(tester.getCenter(icon.first).dy, closeTo(center, 1));
      // Lichess's game list uses the default 24 dp list icon.
      expect(tester.getSize(icon.first), const Size.square(24));
      // And the default 16 dp between the icon and the text.
      final title = find.byWidget(tester.widget<ListTile>(tile).title!);
      expect(
        tester.getTopLeft(title).dx - tester.getTopRight(icon.first).dx,
        16,
      );
      expect(tester.getCenter(result).dy, closeTo(center, 1));
    });

    testWidgets('an import shows its own Opening tag and only its date', (
      tester,
    ) async {
      await showGames(tester, [
        row(
          '[Date "1956.10.17"]\n[Opening "Grünfeld Defense"]\n[Result "0-1"]\n\n'
          '1. Nf3 Nf6 0-1',
          data: {'importedPgn': true},
          history: const GameHistory(playedOn: '1956-10-17'),
        ),
      ]);
      expect(find.text('Grünfeld Defense'), findsOneWidget);
      expect(find.text('Imported · Oct 17, 1956'), findsOneWidget);
    });

    testWidgets('older games and drills keep the date line alone', (
      tester,
    ) async {
      await showGames(tester, [
        row('[Result "1-0"]\n\n1. e4 e5 1-0'),
        RecentSession('drill', DateTime.utc(2026, 12, 8), {
          'type': 'game',
          'recentState': 'completed',
          'playerIsWhite': true,
          'elo': 1500,
          'drillAttemptId': 'drill-1',
          'pgn': '[Opening "Not shown"]\n[Result "1-0"]\n\n1. e4 1-0',
        }, history: const GameHistory(playedOn: '2026-12-08')),
      ]);
      // The opening line stays, empty, so every row is the same height.
      final openings = tester.widgetList<Text>(
        find.byKey(const ValueKey('recent-opening')),
      );
      expect(openings.map((text) => text.data), ['', '']);
      expect(find.text('Dec 9, 2026'), findsOneWidget);
      expect(find.text('Dec 8, 2026'), findsOneWidget);
    });
  });
}
