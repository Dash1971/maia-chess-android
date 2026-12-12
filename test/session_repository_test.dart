import 'dart:io';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:dartchess/dartchess.dart' as dc;

import 'fixtures/saved_game.dart';

import 'package:flutter/services.dart';

import 'fixtures/immediate_maia_preferences.dart';
import 'fixtures/widget_actions.dart';

void main() {
  group('Core behavior', () {
    late Directory directory;
    late SessionRepository store;
    setUp(() async {
      directory = await Directory.systemTemp.createTemp('maia-sessions-');
      store = SessionRepository(directory);
    });
    tearDown(() async {
      ActiveSessionStore.setTestRepository(null);
      await directory.delete(recursive: true);
    });
    test(
      'writes are ordered and snapshots detach nested mutable lists',
      () async {
        final moves = <String>['e4'];
        final first = store.save({'type': 'game', 'moves': moves});
        moves.add('e5');
        final second = store.save({'type': 'game', 'moves': moves});
        moves.clear();
        await Future.wait([first, second]);
        expect((await store.load())!['moves'], ['e4', 'e5']);
        // Like Lichess, a live-game file that can't be read is no live game.
        await File('${directory.path}/active.json').writeAsString('{broken');
        expect(await SessionRepository(directory).load(), isNull);
      },
    );
    test(
      'the update keeps an older version\'s backup of the live game',
      () async {
        await store.save({'type': 'game', 'pgn': '1. e4 *'});
        await File('${directory.path}/active.json')
            .rename('${directory.path}/active.json.previous');
        await File('${directory.path}/active.json.pending')
            .writeAsString('{partial');
        final restarted = SessionRepository(directory);
        expect(savedGamePgn((await restarted.load())!), '1. e4 *');
        expect(
          await File('${directory.path}/active.json.previous').exists(),
          isFalse,
        );
        expect(
          await File('${directory.path}/active.json.pending').exists(),
          isFalse,
        );
      },
    );
    test(
      'truncated UTF-8 in pending does not hide or block a saved game',
      () async {
        const game = {'type': 'game', 'pgn': '1. e4 *'};
        await store.save(game);
        final pending = File('${directory.path}/active.json.pending');
        await pending.writeAsBytes([...utf8.encode('{"name":"'), 0xe3, 0x81]);
        final restarted = SessionRepository(directory);
        expect(await restarted.load(), game);
        expect((await restarted.recent()).single.data, game);
        const updated = {'type': 'game', 'pgn': '1. e4 e5 *'};
        await restarted.save(updated);
        expect(await SessionRepository(directory).load(), updated);
        expect(await pending.exists(), isFalse);
      },
    );
    test(
      'analysis sessions are excluded while games remain reopenable',
      () async {
        await store.save({'type': 'game', 'pgn': '1. e4 *'});
        final first = (await store.recent()).single.id;
        await store.startNew();
        expect(await SessionRepository(directory).load(), isNull);
        await store.save({'type': 'analysis', 'pgn': '1. d4 *'});
        final entries = await store.recent();
        expect(entries.map((entry) => entry.id), [first]);
        expect((await store.open(first))!['pgn'], '1. e4 *');
        expect((await store.recent()).single.id, first);
      },
    );
    test(
      'replacing a live checkpoint keeps it as an incomplete game',
      () async {
        await store.save({
          'type': 'game',
          'recentState': 'active',
          'pgn': '[Result "*"]\n\n1. e4 *',
        });

        expect(savedGamePgn((await store.load())!), contains('e4'));
        expect(await store.recent(), isEmpty);
        await store.startNew();
        await store.save({'type': 'analysis', 'pgn': '1. d4 *'});
        final restarted = SessionRepository(directory);
        final game = (await restarted.recent()).single;
        expect(game.isIncomplete, isTrue);
        expect((await restarted.open(game.id))!['pgn'], contains('e4'));
      },
    );
    test('incomplete games convert to completed without duplication', () async {
      await store.save({
        'type': 'game',
        'recentState': 'incomplete',
        'pgn': '[Result "*"]\n\n1. e4 *',
      });
      final incomplete = (await store.recent()).single;
      expect(incomplete.isIncomplete, isTrue);
      await store.startNew();
      await store.open(incomplete.id);
      await store.save({
        'type': 'game',
        'recentState': 'completed',
        'pgn': '[Result "1-0"]\n\n1. e4 e5 1-0',
      });

      final completed = (await store.recent()).single;
      expect(completed.id, incomplete.id);
      expect(completed.isIncomplete, isFalse);
      expect(savedGamePgn(completed.data), contains('1-0'));
    });
    test('recent game labels show colors and final result', () {
      for (final (data, title, result) in [
        ((true, 1600, 'completed', '1-0', null), 'Player — Maia 1600', '1-0'),
        (
          (false, 1900, 'completed', '*', '1/2-1/2'),
          'Maia 1900 — Player',
          '1/2-1/2',
        ),
        (
          (false, 1100, 'incomplete', '*', null),
          'Maia 1100 — Player',
          'Incomplete',
        ),
      ]) {
        final (white, elo, state, pgnResult, forced) = data;
        final game = RecentSession('label', DateTime.utc(2026), {
          'playerIsWhite': white,
          'elo': elo,
          'recentState': state,
          'forcedResult': ?forced,
          'pgn': '[Result "$pgnResult"]\n\n$pgnResult',
        });
        expect(game.title, title);
        expect(game.resultLabel, result);
      }
    });
    test(
      'native Review preserves its tree while Recent exposes the played game',
      () async {
        final played = NativeTree.fromPgn('[Result "0-1"]\n\n0-1');
        final analysis = NativeTree.fromPgn('1. d4 {readable note} d5 *');
        final saved = {
          'schema': 2,
          'type': 'review',
          'activeGame': {
            'schema': 2,
            'type': 'game',
            'recentState': 'completed',
            'pgn': '[Result "0-1"]\n\n0-1',
            'tree': played.toJson(),
          },
          'tree': analysis.toJson(),
        };
        await store.save(saved);
        // The nested game keeps only its tree (#461).
        expect(await SessionRepository(directory).load(), {
          ...saved,
          'activeGame': {...saved['activeGame']! as Map}..remove('pgn'),
        });
        final recent = (await store.recent()).single;
        expect(recent.data['type'], 'game');
        expect(recent.resultLabel, '0-1');
        expect(await store.readPgnForExport(recent.id), contains('0-1'));
        await store.startNew();
        final reopened = await store.open(recent.id);
        expect(reopened!['type'], 'game');
        expect(savedGamePgn(reopened), contains('0-1'));
        final standalone = {
          'schema': 2,
          'type': 'analysis',
          'tree': analysis.toJson(),
        };
        await store.save(standalone);
        expect(await SessionRepository(directory).load(), standalone);
        expect((await store.recent()).map((game) => game.id), [recent.id]);
      },
    );
    test('bulk deletion removes selected games', () async {
      await store.save({'type': 'game', 'pgn': '1. e4 *'});
      final first = (await store.recent()).single.id;
      await store.startNew();
      await store.save({'type': 'game', 'pgn': '1. d4 *'});
      final all = await store.recent();
      final second = all.firstWhere((entry) => entry.id != first).id;

      await store.deleteMany([first, second]);

      expect(await store.recent(), isEmpty);
      expect(await store.load(), isNull);
      expect(await SessionRepository(directory).recent(), isEmpty);
    });
    test(
      'deleting an active session removes its backups without resurrection',
      () async {
        await store.save({'type': 'game', 'pgn': '1. e4 *'});
        await store.save({'type': 'game', 'pgn': '1. e4 e5 *'});
        final id = (await store.recent()).single.id;
        await store.open(id);
        await store.delete(id);
        final restarted = SessionRepository(directory);
        expect(await restarted.load(), isNull);
        expect(await restarted.recent(), isEmpty);
      },
    );
    for (final keepArchive in [false, true]) {
      test(
        'discard active preserves existing archives only when requested: $keepArchive',
        () async {
          await store.save({'type': 'game', 'pgn': '*'});
          final id = (await store.recent()).single.id;
          await store.startNew();
          await store.open(id);

          await store.discardActive(keepArchive: keepArchive);

          final restarted = SessionRepository(directory);
          expect(await restarted.load(), isNull);
          expect(
            await restarted.recent(),
            keepArchive ? hasLength(1) : isEmpty,
          );
          if (keepArchive) {
            expect((await restarted.recent()).single.id, id);
            expect((await restarted.open(id))!['pgn'], '*');
          }
        },
      );
    }
    testWidgets(
      'Recent games supports multi-select, select all, and delete all',
      (tester) async {
        final games = <RecentSession>[
          RecentSession('first', DateTime.utc(2026, 9, 5), {
            'type': 'game',
            'recentState': 'incomplete',
            'elo': 500,
            'pgn': '[Event "First"]\n[Date "2026.09.05"]\n[Result "*"]\n\n*',
          }),
          RecentSession('second', DateTime.utc(2026, 9, 4), {
            'type': 'game',
            'recentState': 'completed',
            'elo': 1500,
            'pgn':
                '[Event "Second"]\n[Date "2026.09.04"]\n[Result "1-0"]\n\n1-0',
          }),
          RecentSession('third', DateTime.utc(2026, 9, 3), {
            'type': 'game',
            'recentState': 'completed',
            'elo': 2000,
            'pgn':
                '[Event "Third"]\n[Date "2026.09.03"]\n[Result "0-1"]\n\n0-1',
          }),
        ];
        final deletionBatches = <Set<String>>[];
        await tester.pumpWidget(
          MaterialApp(
            home: RecentGamesPage(
              loadGames: () async => List.of(games),
              deleteGames: (ids) async {
                final deleted = ids.toSet();
                deletionBatches.add(deleted);
                games.removeWhere((game) => deleted.contains(game.id));
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('vs Maia 500'), findsOneWidget);
        expect(find.textContaining('vs Maia 1500'), findsOneWidget);
        expect(find.byIcon(Icons.pause), findsOneWidget);
        expect(find.text('Sep 5, 2026'), findsOneWidget);
        expect(find.text('1-0'), findsOneWidget);
        expect(find.text('Sep 4, 2026'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('recent-games-menu')));
        await tester.pumpAndSettle();
        expect(find.text('Delete all games'), findsOneWidget);
        await tester.tap(find.text('Select games'));
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('vs Maia 500'));
        await tester.pumpAndSettle();
        expect(find.text('1 selected'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('select-all-games')));
        await tester.pumpAndSettle();
        expect(find.text('3 selected'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('select-all-games')));
        await tester.pumpAndSettle();
        expect(find.text('0 selected'), findsOneWidget);
        await tester.tap(find.textContaining('vs Maia 500'));
        await tester.tap(find.textContaining('vs Maia 1500'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('delete-selected-games')));
        await tester.pumpAndSettle();
        expect(find.text('Delete 2 games?'), findsOneWidget);
        await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
        await tester.pumpAndSettle();
        expect(deletionBatches.single, {'first', 'second'});
        expect(find.textContaining('vs Maia 2000'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('recent-games-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete all games'));
        await tester.pumpAndSettle();
        expect(find.text('Delete saved game?'), findsOneWidget);
        await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
        await tester.pumpAndSettle();
        expect(deletionBatches.last, {'third'});
        expect(
          find.textContaining('Completed games and incomplete games'),
          findsOneWidget,
        );
      },
    );
  });
  group('Input boundaries', () {
    test('a semantically corrupt live-game file reads as no game', () async {
      final directory = await Directory.systemTemp.createTemp('maia-corrupt-');
      addTearDown(() => directory.delete(recursive: true));
      final store = SessionRepository(directory);
      await store.save({'type': 'game', 'pgn': '1. e4 *'});
      final file = File('${directory.path}/active.json');
      final envelope = jsonDecode(await file.readAsString()) as Map;
      envelope['updatedAt'] = 42;
      await file.writeAsString(jsonEncode(envelope));
      expect(await SessionRepository(directory).load(), isNull);
    });
  });
  group('Lifecycle and recovery', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    setUpAll(() async {
      final directory = Platform.environment['MAIA_FONT_DIR'];
      if (directory == null) return;
      for (final (family, path) in [
        ('Roboto', '$directory/Roboto-Regular.ttf'),
        ('MaterialIcons', '$directory/MaterialIcons-Regular.otf'),
        ('LichessIcons', 'assets/fonts/LichessIcons.ttf'),
      ]) {
        final loader = FontLoader(family)
          ..addFont(File(path).readAsBytes().then(ByteData.sublistView));
        await loader.load();
      }
    });
    setUp(() {
      setImmediateMaiaPreferences({});
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, (_) async => null);
    });
    tearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, null),
    );
    testWidgets('game checkpoints use timezone-stable UTC timestamps', (
      tester,
    ) async {
      await tester.pumpWidgetAndSettle(
        const MaterialApp(
          home: GamePage(
            startingFen: dc.kInitialFEN,
            startingSide: PlayerSide.white,
          ),
        ),
      );

      final saved = await loadActiveSession();
      expect(saved!['type'], 'game');
      expect(DateTime.parse(saved['savedAt'] as String).isUtc, isTrue);
    });
  });
}
