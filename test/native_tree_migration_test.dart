import 'dart:convert';
import 'dart:io';

import 'fixtures/recovery_scenarios.dart' as recovery;
import 'fixtures/saved_games_db.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:maia_chess/main.dart';
import 'package:maia_chess/src/lichess/model/common/node.dart' as nt;

import 'support/legacy_tree_fixture.dart';

import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'fixtures/saved_game.dart';
import 'fixtures/launch_game.dart';
import 'fixtures/immediate_maia_preferences.dart';
import 'fixtures/widget_actions.dart';

void main() {
  group('Core behavior', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    late Directory directory;
    late List<Map<String, dynamic>> cases;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      directory = await Directory.systemTemp.createTemp('maia-tree-migration-');
      cases = (jsonDecode(
        await File('test/fixtures/legacy-unplayed-cases.json').readAsString(),
      ) as List).cast<Map<String, dynamic>>();
    });
    tearDown(() async {
      ActiveSessionStore.setTestRepository(null);
      await directory.delete(recursive: true);
    });
    Map<String, dynamic> oldGame(Map row) => {
      'schema': 1,
      'type': 'game',
      'pgn': savedGamePgn(row),
      'variations': [row['legacyVariation']],
      'whiteMillis': 59123,
      'blackMillis': 42123,
      'clockHistory': [
        {'whiteMillis': 59123, 'blackMillis': 42123},
      ],
      'elo': 1700,
      'playerIsWhite': true,
      'recentState': 'incomplete',
    };
    Map<String, dynamic> envelope(Map data) => {
      'version': 1,
      'id': 'original-42',
      'updatedAt': '2025-08-30T12:34:56.000Z',
      'gameHistory': GameHistory.started(DateTime.utc(2025, 8, 29, 4, 5))
          .toJson(),
      'data': data,
    };
    Future<File> write(Map value, {bool archive = false}) async {
      final file = File(
        '${directory.path}/${archive ? 'games/${value['id']}.json' : 'active.json'}',
      );
      await file.parent.create(recursive: true);
      await file.writeAsString(jsonEncode(value));
      return file;
    }

    // What is saved now: the live-game file, or the archive's database row.
    Future<Object?> stored(
      File file,
      bool archive, [
      String id = 'original-42',
    ]) async => archive
        ? await savedGameRow(directory, id)
        : jsonDecode(await file.readAsString());

    for (final length in [0, 1, 3]) {
      for (final archive in [false, true]) {
        test(
          'one-time conversion preserves ${archive ? 'archived' : 'active'} game identity/date/clocks and $length-ply boundary',
          () async {
            final row = cases.singleWhere((c) => c['playedPlies'] == length);
            final original = envelope(oldGame(row));
            final file = await write(original, archive: archive);
            final repository = SessionRepository(directory);
            final before = jsonDecode(await file.readAsString());
            if (archive) {
              final listed = (await repository.recent()).single;
              expect(listed.id, original['id']);
              expect(listed.data.containsKey('variations'), isTrue);
            } else {
              expect(await repository.hasCheckpoint(), isTrue);
            }
            expect(
              await stored(file, archive),
              before,
            ); // Listing/preflight never converts.
            final data = archive
                ? (await repository.open('original-42'))!
                : (await repository.load())!;
            final savedEnvelope = (await stored(file, archive))! as Map;
            for (final key in ['id', 'updatedAt', 'gameHistory']) {
              expect(savedEnvelope[key], original[key]);
            }
            for (final key in [
              'whiteMillis',
              'blackMillis',
              'clockHistory',
              'elo',
            ]) {
              expect(data[key], (original['data'] as Map)[key]);
            }
            expect(
              AnalysisSession.fromPgn(savedGamePgn(data)).uciMoves,
              AnalysisSession.fromPgn(
                (original['data'] as Map)['pgn'] as String,
              ).uciMoves,
            );
            expect(savedGamePgn(data), contains('Keep editable tail note'));
            expect(data.containsKey('variations'), isFalse);
            final tree = NativeTree.fromJson(data['tree'] as Map);
            expect(tree.playedPath.size, length);
            expect(
              tree.root.mainline.length,
              length + (row['lostEditableTailPliesWithoutConversion'] as int),
            );
            final recovered = tree.root.mainline.elementAt(length);
            expect(recovered.comments!.single.text, 'Keep editable tail note');
            final prose = [...tree.comments];
            tree.root.updateAll((node) {
              if (node is! nt.Branch) return;
              prose.addAll([...?node.comments, ...?node.startingComments]);
            });
            expect(prose.map((c) => c.text), contains('Before tail'));
            expect(data['schema'], 2);
            expect(recovered.nags, [1]);
            expect(tree.export(), isNot(contains('Unplayed takeback line')));
            final once = await stored(file, archive);
            if (archive) {
              await repository.recent();
            } else {
              await repository.load();
            }
            expect(await stored(file, archive), once);
          },
        );
      }
    }
    test(
      'released PGN continuation is not reattached to another clock context',
      () {
        final converted = convertLegacySessionTrees({
          'schema': 1,
          'type': 'game',
          'pgn': '1. e4 {[%clk 0:14:59.900]} (1. e4 c5 {Keep this note}) e5 *',
          'variations': [
            {
              'basePly': 0,
              'baseFen': AnalysisSession.start().positions.first,
              'sanMoves': ['e4', 'c5'],
              'annotations': [
                <String, Object>{},
                {
                  'comments': ['Keep this note'],
                },
              ],
            },
          ],
        });
        final tree = NativeTree.fromJson(converted['tree'] as Map);
        expect(tree.root.children, hasLength(2));
        final played = tree.root.children.first;
        final alternative = tree.root.children.last;
        expect(played.clock, const Duration(milliseconds: 899900));
        expect(played.children.map((n) => n.sanMove.san), ['e5']);
        expect(alternative.children.map((n) => n.sanMove.san), ['c5']);
        expect(
          alternative.children.single.comments!.single.text,
          'Keep this note',
        );
        expect(tree.uciMoves, ['e2e4', 'e7e5']);
        expect(convertLegacySessionTrees(converted), converted);
      },
    );
    for (final name in [
      'S10-promotion-takebacks-beta6.json',
      'stable26-takeback-game.json',
    ]) {
      for (final archive in [false, true]) {
        test(
          'released $name opens from ${archive ? 'Recent' : 'active'} unchanged',
          () async {
            final bytes = await File('test/fixtures/legacy_real/$name')
                .readAsBytes();
            final original =
                jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
            final source = original['data'] as Map;
            final expected = NativeTree.fromPgn(savedGamePgn(source));
            final file = await write(original, archive: archive);
            final repository = SessionRepository(directory);
            final exported = await repository.readPgnForExport(
              original['id'] as String,
            );
            expect(NativeTree.fromPgn(exported!).export(), expected.export());
            expect(
              await stored(file, archive, original['id'] as String),
              original,
            );
            final converted = (await (archive
                ? repository.open(original['id'] as String)
                : repository.load()))!;
            final tree = NativeTree.fromJson(converted['tree'] as Map);
            expect(converted['schema'], 2);
            expect(converted.containsKey('variations'), isFalse);
            expect(tree.export(), expected.export());
            expect(savedGamePgn(converted), expected.export());
            expect(tree.uciMoves, source['uciMoves']);
            expect(tree.playedPath, tree.root.mainlinePath);
            final branch = tree.root.nodeAt(
              tree.playedPath.truncate(
                ((source['variations'] as List).first as Map)['basePly'] as int,
              ),
            );
            expect(branch.children, hasLength(4));
            expect(
              branch.children.map((node) => node.id).toSet(),
              hasLength(4),
            );
            expect(
              branch.children
                  .skip(1)
                  .expand((node) => [node, ...node.mainline])
                  .map((node) => node.clock),
              everyElement(isNull),
            );
            for (final entry in source.entries) {
              if (const [
                'schema',
                'pgn',
                'positions',
                'uciMoves',
                'variations',
              ].contains(entry.key)) {
                continue;
              }
              expect(converted[entry.key], entry.value, reason: '${entry.key}');
            }
            final saved =
                (await stored(file, archive, original['id'] as String))! as Map;
            for (final key in ['id', 'updatedAt', 'gameHistory']) {
              expect(saved[key], original[key]);
            }
            expect(convertLegacySessionTrees(converted), converted);
            final once = await stored(file, archive, original['id'] as String);
            final restarted = SessionRepository(directory);
            expect(
              await (archive
                  ? restarted.open(original['id'] as String)
                  : restarted.load()),
              converted,
            );
            expect(await stored(file, archive, original['id'] as String), once);
          },
        );
      }
    }
    for (final kind in ['review', 'game']) {
      test('$kind nested descriptors reuse the parent copy without empty grades', () async {
        const pgn =
            '1. e4 e5 2. Bc4 {[%clk 0:00:05]} '
            '(2. Nf3 Nc6 3. Bc4 {Parent copy}) (2. Nf3 Nc6 {Child copy}) Nc6 *';
        final session = AnalysisSession.fromPgn(pgn);
        final base = session.positions[2];
        final original = envelope({
          'schema': 1,
          'type': kind,
          if (kind == 'game')
            'pgn': session.pgn
          else
            'session': session.toJson(),
          'currentFen': session.positions.last,
          'flipped': true,
          if (kind == 'review')
            'activeGame': {
              'schema': 1,
              'type': 'game',
              'pgn': '1. d4 *',
              'whiteMillis': 59001,
              'blackMillis': 48002,
            },
          'variations': [
            {
              'basePly': 2,
              'baseFen': base,
              'sanMoves': ['Nf3', 'Nc6', 'Bc4'],
              'annotations': [
                {
                  'nags': [1],
                },
                {},
                {},
              ],
              'children': [
                {
                  'basePly': 2,
                  'baseFen': base,
                  'sanMoves': ['Nf3', 'Nc6'],
                  'annotations': [
                    {
                      'comments': ['Nested JSON note'],
                    },
                    {},
                  ],
                },
              ],
            },
          ],
        });
        final file = await write(original);
        final converted = (await SessionRepository(directory).load())!;
        final expected = NativeTree.fromPgn(
          pgn.replaceFirst(
            '(2. Nf3 Nc6 {Child copy})',
            '(2. Nf3 {Nested JSON note} Nc6 {Child copy})',
          ),
        );
        // Inspect the stored PGN too: reparsing alone could hide empty-NAG formatting.
        expect((converted['tree'] as Map)['pgn'], expected.export());
        final tree = NativeTree.fromJson(converted['tree'] as Map);
        expect(tree.export(), expected.export());
        expect(tree.uciMoves, session.uciMoves);
        final copies = tree.root.mainline.elementAt(1).children;
        expect(copies, hasLength(3));
        expect(
          copies[1].nags,
          isNull,
        ); // Stale JSON grade cannot create nags = [].
        expect(copies[1].comments, isNull);
        expect(copies[2].comments!.single.text, 'Nested JSON note');
        expect(copies.first.clock, const Duration(seconds: 5));
        for (final key in ['session', 'currentFen', 'flipped', 'activeGame']) {
          expect(converted[key], (original['data'] as Map)[key], reason: key);
        }
        final once = await file.readAsBytes();
        expect(await SessionRepository(directory).load(), converted);
        expect(await file.readAsBytes(), once);
      });
    }
    test(
      'a repeated takeback at the played endpoint reuses the unclocked copy',
      () {
        const pgn = '1. e4 e5 2. Nf3 {[%clk 0:00:05]} (2. Nf3) *';
        final tree = NativeTree.fromJson(
          convertLegacySessionTrees({
                'schema': 1,
                'type': 'game',
                'pgn': pgn,
                'variations': [
                  {
                    'basePly': 2,
                    'baseFen': AnalysisSession.fromPgn(pgn).positions[2],
                    'sanMoves': ['Nf3'],
                  },
                ],
              })['tree']
              as Map,
        );
        expect(tree.export(), NativeTree.fromPgn(pgn).export());
        final children = tree.root.mainline.elementAt(1).children;
        expect(children, hasLength(2));
        expect(children.first.clock, const Duration(seconds: 5));
        expect(children.last.clock, isNull);
      },
    );
    for (final (pgn, basePly, sans) in [
      ('1. e4 {[%clk 0:00:01]} (1. e4 c5) c5 *', 0, ['e4', 'c5']),
      (
        '1. e4 e5 2. Nf3 (2. Nf3 Nc6 {[%clk 0:00:09]}) Nc6 3. Bb5 *',
        2,
        ['Nf3', 'Nc6'],
      ),
      (
        '1. e4 e5 2. Nf3 (2. Nf3 Nc6 {[%eval 0.1]}) (2. Nf3 Nc6 {[%eval 0.2]}) Nc6 3. Bb5 *',
        2,
        ['Nf3', 'Nc6'],
      ),
      (
        '1. e4 e5 2. Bc4 (2. Nf3 Nc6 {[%eval 0.1]}) (2. Nf3 Nc6 {[%eval 0.2]}) Nc6 *',
        2,
        ['Nf3', 'Nc6'],
      ),
    ]) {
      test('foreign takeback contexts stay ambiguous: $pgn', () {
        final source = {
          'schema': 1,
          'type': 'game',
          'pgn': pgn,
          'variations': [
            {
              'basePly': basePly,
              'baseFen': AnalysisSession.fromPgn(pgn).positions[basePly],
              'sanMoves': sans,
            },
          ],
        };
        final original = jsonEncode(source);
        expect(
          () => convertLegacySessionTrees(source),
          throwsA(isA<SavedTreeConversionException>()),
        );
        expect(jsonEncode(source), original);
      });
    }
    test('ambiguous existing legacy continuations are not guessed', () {
      expect(
        () => convertLegacySessionTrees({
          'schema': 1,
          'type': 'game',
          'pgn': '1. e4 {[%clk 0:00:01]} (1. e4 {[%clk 0:00:02]} c5) c5 *',
          'variations': [
            {
              'basePly': 0,
              'baseFen': AnalysisSession.start().positions.first,
              'sanMoves': ['e4', 'c5'],
            },
          ],
        }),
        throwsA(isA<SavedTreeConversionException>()),
      );
    });
    for (final archive in [false, true]) {
      test(
        'release duplicate_takebacks converts from ${archive ? 'archive' : 'active'} once',
        () async {
          final pgn = await File(
            'tool/hardening/fixtures/duplicate_takebacks.pgn',
          ).readAsString();
          final session = AnalysisSession.fromPgn(pgn);
          final original = envelope({
            'schema': 1,
            'type': 'game',
            'pgn': pgn,
            'positions': session.positions,
            'uciMoves': session.uciMoves,
            'recentState': 'completed',
            'forcedResult': '1-0',
          });
          final persisted = await write(original, archive: archive);
          final repository = SessionRepository(directory);
          final loaded = (await (archive
              ? repository.open('original-42')
              : repository.load()))!;
          // Exercise production legacy restore and snapshot, not a hand-built
          // schema-2 map: header/annotation loss in the app must fail this case.
          final controller = GameController();
          addTearDown(controller.dispose);
          await controller.restoreGameRecord(loaded, paused: true);
          final converted = controller.snapshot();
          final tree = controller.tree;
          await repository.save(converted);
          if (archive) await repository.startNew();
          final leaves = <String>[];
          void visit(nt.Node node, List<String> moves) {
            if (node.children.isEmpty) leaves.add(moves.join(' '));
            for (final child in node.children) {
              visit(child, [...moves, child.sanMove.san]);
            }
          }

          visit(tree.root, []);
          expect(leaves, hasLength(3));
          expect(leaves.toSet(), hasLength(3));
          for (final note in ['Queen note', 'Reply note']) {
            expect(RegExp(note).allMatches(tree.export()), hasLength(1));
          }
          expect(tree.uciMoves, session.uciMoves);
          expect(
            tree.headers,
            containsPair('Event', 'Synthetic release upgrade regression'),
          );
          expect(tree.headers, containsPair('White', 'Test White'));
          expect(tree.headers, containsPair('Black', 'Test Black'));
          expect(tree.headers, containsPair('TimeControl', '900+10'));
          expect(tree.headers['Result'], '1-0');
          final saved = (await stored(persisted, archive))! as Map;
          for (final key in ['id', 'gameHistory']) {
            expect(saved[key], original[key]);
          }
          final once = await stored(persisted, archive);
          final restarted = SessionRepository(directory);
          final reopened = (await (archive
              ? restarted.open('original-42')
              : restarted.load()))!;
          expect(reopened, converted);
          expect(
            NativeTree.fromJson(reopened['tree'] as Map).export(),
            tree.export(),
          );
          expect(await stored(persisted, archive), once);
        },
      );
    }
    test('legacy cleanup preserves distinct clocks and skips new imports', () {
      const pgn =
          '1. e4 (1. e4 c5 {[%clk 0:00:01]}) '
          '(1. e4 c5 {[%clk 0:00:02]}) e5 *';
      final session = AnalysisSession.fromPgn(pgn);
      final legacy = readSessionTree({
        'positions': session.positions,
        'uciMoves': session.uciMoves,
      }, pgn);
      expect(legacy.root.children, hasLength(3));
      expect(legacy.root.children.skip(1).map((n) => n.children.single.clock), [
        const Duration(seconds: 1),
        const Duration(seconds: 2),
      ]);
      const repeated = '1. e4 (1. e4 c5 {One}) (1. e4 c5 {Two}) e5 *';
      final imported = readSessionTree({
        'type': 'game',
        'importedPgn': true,
      }, repeated);
      expect(imported.root.children, hasLength(3));
    });
    for (final authoritative in [false, true]) {
      test(
        'existing PGN node recovers human JSON notes, authoritative=$authoritative',
        () async {
          final original = envelope({
            'schema': 1,
            'type': 'game',
            'treeIsAuthoritative': authoritative,
            'pgn': '1. e4 *',
            'variations': [
              {
                'basePly': 0,
                'baseFen': AnalysisSession.start().positions.first,
                'sanMoves': ['e4'],
                'annotations': [
                  {
                    'comments': [
                      'Human JSON note [%eval 9.99] [%clk 0:00:01] [%csl Ge4] [%anno "Author"]',
                    ],
                    'startingComments': ['Before move'],
                    'nags': [1, 10],
                  },
                ],
              },
            ],
          });
          final file = await write(original);
          final converted = (await SessionRepository(directory).load())!;
          final tree = NativeTree.fromJson(converted['tree'] as Map);
          final move = tree.root.children.single;
          expect(move.comments!.single.text, 'Human JSON note');
          expect(move.comments!.single.shapes, hasLength(1));
          expect(move.comments!.single.commands, ['[%anno "Author"]']);
          // Mainline starting prose is serialized before move one, becoming
          // native PGN root prose on reopen without losing its placement.
          expect(
            tree.comments.map((comment) => comment.text),
            contains('Before move'),
          );
          expect(move.nags, [10]);
          expect(move.clock, isNull);
          expect(tree.export(), isNot(contains('[%eval')));
          final once = await file.readAsString();
          final reloaded = (await SessionRepository(directory).load())!;
          expect(
            NativeTree.fromJson(reloaded['tree'] as Map).export(),
            tree.export(),
          );
          expect(await file.readAsString(), once);
          final saved = jsonDecode(once) as Map;
          for (final field in ['id', 'updatedAt', 'gameHistory']) {
            expect(saved[field], original[field]);
          }
        },
      );
    }
    test('Review and source game convert independently before a single atomic write', () async {
      final outer = cases[1], source = cases[2];
      final session = AnalysisSession.fromPgn(savedGamePgn(outer));
      final data = {
        'schema': 1,
        'type': 'review',
        'session': session.toJson(),
        'variations': [outer['legacyVariation']],
        'activeGame': oldGame(source),
        'currentFen': session.positions.last,
        'flipped': true,
      };
      final file = await write(envelope(data));
      final converted = (await SessionRepository(directory).load())!;
      expect(NativeTree.fromJson(converted['tree'] as Map).playedPath.size, 1);
      expect(
        NativeTree.fromJson((converted['activeGame'] as Map)['tree'] as Map)
            .playedPath
            .size,
        3,
      );
      expect(converted['currentFen'], data['currentFen']);
      expect(converted['flipped'], isTrue);
      expect((await recovery.readJson(file))['id'], 'original-42');
    });
    test(
      'malformed source PGN is not a recoverable JSON-tail failure',
      () async {
        final file = await write(
          envelope({...oldGame(cases[1]), 'pgn': '1. Qh8 *'}),
        );
        final before = await file.readAsBytes();
        await expectLater(
          SessionRepository(directory).load(),
          throwsA(isA<FormatException>()),
        );
        expect(await file.readAsBytes(), before);
        expect(await Directory('${directory.path}/games').exists(), false);
      },
    );
    test('history is frozen before successful PGN reserialization', () async {
      final data = {
        ...oldGame(cases[1]),
        'pgn': '[Date "2000.01.01"]\n[Date "2001.02.03"]\n\n1. e4 *',
      };
      // Read as dartchess headers: the later duplicate wins.
      expect(GameHistory.fromLegacy(data).playedOn, '2001-02-03');
      final store = SessionRepository(directory);
      final value = envelope(data)..remove('gameHistory');
      await write(value);
      await store.load();
      final current = await recovery.readJson(
        File('${directory.path}/active.json'),
      );
      expect(
        savedGamePgn(current['data'] as Map),
        contains('[Date "2001.02.03"]'),
      );
      expect(
        GameHistory.fromJson(current['gameHistory']).playedOn,
        '2001-02-03',
      );
      await store.prepareHome();
      expect((await store.recent()).single.history.playedOn, '2001-02-03');
    });
    test('read-only export recovers legacy annotations without rewriting the archive', () async {
      final original = envelope(oldGame(cases[1]));
      final file = await write(original, archive: true);
      final pgn = await SessionRepository(directory)
          .readPgnForExport('original-42');
      expect(pgn, contains('Keep editable tail note'));
      expect(await stored(file, true), original);
    });
    test('collection duplicate fingerprints do not rewrite unrelated legacy archives', () async {
      final original = envelope(oldGame(cases[1]));
      final file = await write(original, archive: true);
      await SessionRepository(directory)
          .importCollection(await PgnCollection.parse('1. d4 d5 *'));
      expect(await stored(file, true), original);
    });
  });
  group('Legacy continuations', () {
    setUp(() {
      setImmediateMaiaPreferences({});
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, (_) async => null);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
    });
    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, null);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });
    testWidgets(
      'legacy game variation survives equivalent en-passant FEN notation',
      (tester) async {
        final session = AnalysisSession.fromPgn('1. e4 e5 1-0');
        final fields = session.positions[1].split(' ');
        fields[3] = 'e3';
        final legacyFen = fields.join(' ');
        expect(legacyFen, isNot(session.positions[1]));
        await ActiveSessionStore.save({
          ...gameRecord(pgn: session.pgn, result: '1-0'),
          'variations': [
            LegacyVariation(
              basePly: 1,
              baseFen: legacyFen,
              sanMoves: const ['c5', 'Nf3'],
              annotations: const [
                {
                  'comments': ['Keep Sicilian note'],
                },
              ],
            ).toJson(),
          ],
        });
        await tester.pumpWidgetAndSettle(const MaterialApp(home: GamePage()));
        await tester.openRecentGame();
        final saved = (await loadActiveSession())!;
        final pgn = savedGamePgn(saved);
        expect(pgn, contains('Keep Sicilian note'));
        final root = TreeFixture.parseTree(pgn).single;
        expect(root.sanMoves, ['e4', 'e5']);
        expect(root.children.single.sanMoves, ['c5', 'Nf3']);
        await disposeGame(tester);
      },
    );
    test(
      'variation matching preserves a legally available en-passant distinction',
      () {
        final session = AnalysisSession.fromPgn('1. e4 a6 2. e5 d5 3. Nf3 *');
        final fen = session.positions[4];
        expect(
          dc.Chess.fromSetup(dc.Setup.parseFen(fen)).fen.split(' ')[3],
          'd6',
        );
        final withoutCapture = fen.replaceFirst(' d6 ', ' - ');
        expect(
          () => TreeFixture.export(
            session.pgn,
            session.sanMoves,
            [
              LegacyVariation(
                basePly: 4,
                baseFen: withoutCapture,
                sanMoves: const ['Nc3'],
                annotations: const [
                  {
                    'comments': ['Different legal position'],
                  },
                ],
              ),
            ],
            mainPositions: session.positions,
            preserveEmptyMainline: true,
          ),
          throwsFormatException,
        );
      },
    );
    test('invalid orphan positions fail conversion instead of silently losing saved data', () {
      final session = AnalysisSession.fromPgn('1. e4 e5 *');
      for (final invalid in ['invalid', '8/8/8/8/8/8/8/8 b - - 0 1']) {
        expect(
          () => TreeFixture.export(session.pgn, session.sanMoves, [
            LegacyVariation(
              basePly: 1,
              baseFen: invalid,
              sanMoves: const ['c5'],
            ),
          ], mainPositions: session.positions),
          throwsFormatException,
        );
      }
    });
  });
}
