import 'support/legacy_tree_fixture.dart';

import 'package:dartchess/dartchess.dart' as dc;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';

import 'recent_games_pgn_export_test.dart' show annotated, incomplete, setup;

import 'package:flutter/services.dart';

import 'fixtures/immediate_maia_preferences.dart';
import 'fixtures/recent_export.dart';

void main() {
  group('Core behavior', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    late Directory dir;
    late SessionRepository store;
    setUp(() async {
      dir = await Directory.systemTemp.createTemp('maia-pgn-roundtrip-');
      store = SessionRepository(dir);
    });
    tearDown(() => dir.delete(recursive: true));
    Future<Map<String, String>> files() async => {
      await for (final entry in dir.list(recursive: true))
        if (entry is File) entry.path: base64Encode(await entry.readAsBytes()),
    };
    // The saved games themselves: the first import after a save fills in that
    // row's duplicate-check columns, which is not a change to the game.
    Future<Object> savedGames() async => {
      for (final MapEntry(:key, :value) in (await files()).entries)
        if (!key.contains('games.db')) key: value,
      'rows': await (await store.databaseForTesting).query(
        'game',
        columns: ['id', 'lastModified', 'data'],
        orderBy: 'id',
      ),
    };
    Future<String> exportAll() async {
      final games = await store.recent();
      return exportRecentPgn(
        games.map((g) => g.id).toList(),
        store.readPgnForExport,
      );
    }

    test(
      'export re-import of raw stored PGNs skips all selected games',
      () async {
        final source = '$annotated\n\n$incomplete\n\n$setup';
        expect(
          (await store.importCollection(await PgnCollection.parse(source)))
              .imported,
          3,
        );
        final before = await files();
        final exported = await exportAll();
        expect(
          exported,
          isNot(source),
        ); // The public exporter reformats these PGNs.
        final result = await SessionRepository(dir)
            .importCollection(await PgnCollection.parse(exported));
        expect(result.imported, 0);
        expect(result.duplicates, 3);
        expect(await files(), before);
        expect(await store.recent(), hasLength(3));
      },
    );
    test(
      'export re-import of app-generated archived and current games skips both',
      () async {
        for (final move in ['e4', 'd4']) {
          final game = playSan(dc.Chess.initial, move);
          await store.save({
            'type': 'game',
            'pgn': TreeFixture.export(
              '*',
              [move],
              const [],
              mainPositions: [dc.kInitialFEN, game.fen],
            ),
            'recentState': 'completed',
          });
          if (move == 'e4') await store.startNew();
        }
        final before = await savedGames();
        final result = await store.importCollection(
          await PgnCollection.parse(await exportAll()),
        );
        expect(result.imported, 0);
        expect(result.duplicates, 2);
        expect(await savedGames(), before);
      },
    );
    test(
      'canonical export matches raw copies within the same incoming collection',
      () async {
        final exported = await exportRecentPgn([
          'one',
          'two',
        ], (id) async => id == 'one' ? annotated : setup);
        final result = await store.importCollection(
          await PgnCollection.parse('$annotated\n$setup\n$exported'),
        );
        expect(result.imported, 2);
        expect(result.duplicates, 2);
        final repeat = await store.importCollection(
          await PgnCollection.parse(await exportAll()),
        );
        expect(repeat.imported, 0);
        expect(repeat.duplicates, 2);
      },
    );
    test('round-trip comparison retains changed annotations, metadata, clocks and variations', () async {
      await store.importCollection(
        await PgnCollection.parse('$annotated\n$setup'),
      );
      final changed = [
        annotated.replaceFirst('café', 'different note'),
        annotated.replaceFirst('0:04:58', '0:04:57'),
        annotated.replaceFirst('Sicilian', 'different variation note'),
        annotated.replaceFirst('1... c5', '1... e6'),
        annotated.replaceFirst('[White "Player"]', '[White "Another player"]'),
        annotated.replaceFirst('[Event', '[Source "Personal"]\n[Event'),
      ];
      final exported = await exportRecentPgn(
        List.generate(changed.length, (i) => '$i'),
        (id) async => changed[int.parse(id)],
      );
      final result = await store.importCollection(
        await PgnCollection.parse(exported),
      );
      expect(result.imported, changed.length);
      expect(result.duplicates, 0);
      expect(await store.recent(), hasLength(changed.length + 2));
    });
    test('line comments not represented by the exporter are never collapsed', () async {
      const withComment =
          '[Event "Line comment"]\n\n1. e4 ; personal note\ne5 *';
      const otherComment =
          '[Event "Line comment"]\n\n1. e4 ; another note\ne5 *';
      await store.importCollection(
        await PgnCollection.parse('$withComment\n$setup'),
      );
      final exported = await exportRecentPgn(['one'], (_) async => withComment);
      final result = await store.importCollection(
        await PgnCollection.parse('$exported\n$otherComment'),
      );
      // Losing an unsupported comment is a content difference, not a duplicate.
      expect(result.imported, 2);
      expect(result.duplicates, 0);
    });
    test('escaped headers and Unicode survive comparison after an export round trip', () async {
      const escaped = r'[Event "Quoted \"game\" \\ archive"]';
      final original = annotated.replaceFirst('[Event "Annotated"]', escaped);
      await store.importCollection(
        await PgnCollection.parse('$original\n$setup'),
      );
      final before = await files();
      final result = await store.importCollection(
        await PgnCollection.parse(await exportAll()),
      );
      expect(result.imported, 0);
      expect(result.duplicates, 2);
      expect(await files(), before);
    });
    for (final entry in {
      'duplicate tags': '[Event "Personal"]\n$incomplete',
      'conflicting result': '[Event "Result"]\n[Result "0-1"]\n\n1. e4 e5 1-0',
      'escape line': '% private source information\n$incomplete',
    }.entries) {
      test(
        'serializer-discarded ${entry.key} is never treated as identical',
        () async {
          await store.importCollection(
            await PgnCollection.parse('${entry.value}\n$setup'),
          );
          final exported = await exportRecentPgn([
            'one',
          ], (_) async => entry.value);
          final result = await store.importCollection(
            await PgnCollection.parse(exported),
          );
          expect(result.imported, 1);
          expect(result.duplicates, 0);
        },
      );
    }
    test('malformed legacy PGN cannot mask a valid empty game', () async {
      await store.save({
        'type': 'game',
        'pgn': 'not a PGN',
        'recentState': 'completed',
      });
      final result = await store.importCollection(
        await PgnCollection.parse('[Event "Empty"]\n\n*\n\n$setup'),
      );
      expect(result.imported, 2);
      expect(result.duplicates, 0);
    });
  });
  group('Position boundaries', () {
    test('audit: root PGN siblings attach to the initial position', () {
      final exported = TreeFixture.export('[Result "*"]\n\n*', const [], const [
        LegacyVariation(
          basePly: 0,
          baseFen: dc.kInitialFEN,
          sanMoves: ['e4', 'e5'],
        ),
        LegacyVariation(
          basePly: 0,
          baseFen: dc.kInitialFEN,
          sanMoves: ['d4', 'd5'],
        ),
      ]);
      final parsed = dc.PgnGame.parsePgn(exported);
      expect(parsed.moves.children, hasLength(2), reason: exported);
    });
    test('audit: custom black-to-move FEN preserves PGN move numbering', () {
      const fen = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR b KQkq - 0 17';
      final session = AnalysisSession.fromFen(fen);
      final exported = TreeFixture.export(session.pgn, const [], const [
        LegacyVariation(basePly: 0, baseFen: fen, sanMoves: ['e5']),
      ]);
      expect(exported, contains('17... e5'));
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
    test('PGN JSON round-trip retains nested siblings, comments and NAGs', () {
      const pgn =
          '[Event "Notes"]\n[Result "*"]\n\n{Introduction} 1. e4 \$1 {Main} (1. d4 {Queen pawn} d5 (1... Nf6 \$5)) e5 (1... c5 {Sicilian}) 2. Nf3 *';
      final session = AnalysisSession.fromPgn(pgn);
      final restored = AnalysisSession.fromJson(
        jsonDecode(jsonEncode(session.toJson())),
      );
      final tree = TreeFixture.parseTree(restored.pgn)
          .map(
            (line) =>
                LegacyVariation.fromJson(jsonDecode(jsonEncode(line.toJson()))),
          )
          .toList();
      final output = TreeFixture.export(restored.pgn, [], tree);
      final parsed = dc.PgnGame.parsePgn(output);
      expect(parsed.moves.children.map((node) => node.data.san), ['e4', 'd4']);
      expect(
        parsed.moves.children.first.children.map((node) => node.data.san),
        ['e5', 'c5'],
      );
      expect(parsed.moves.children.last.children.map((node) => node.data.san), [
        'd5',
        'Nf6',
      ]);
      expect(parsed.moves.children.first.data.nags, [1]);
      for (final note in ['Introduction', 'Main', 'Queen pawn', 'Sicilian']) {
        expect(output, contains(note));
      }
      expect(AnalysisSession.fromPgn(output).sanMoves, ['e4', 'e5', 'Nf3']);
    });
    test('PGN headers retain native lenient movetext behavior', () {
      expect(
        AnalysisSession.fromPgn(
          '[Event "Broken"]\n[Result "*"]\n\n1. DefinitelyNotAMove *',
        ).sanMoves,
        isEmpty,
      );
      expect(
        AnalysisSession.fromPgn(
          '[Event "Broken"]\n[Result "*"]\n\n1. e4 e5 2. garbage *',
        ).sanMoves,
        ['e4', 'e5'],
      );
      expect(
        AnalysisSession.fromPgn('[Event "Empty"]\n[Result "*"]\n\n*').sanMoves,
        isEmpty,
      );
      // Actual illegal moves still fail the native all-branches integrity check.
      expect(
        () => AnalysisSession.fromPgn('[Event "Illegal"]\n\n1. e5 *'),
        throwsFormatException,
      );
    });
  });
}
