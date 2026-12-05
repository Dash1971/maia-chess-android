import 'dart:convert';
import 'dart:io';

import 'fixtures/recovery_scenarios.dart' as recovery;
import 'fixtures/session_storage.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'endgame_drill_controller_test.dart'
    show FixedPositions, queenRoot, policy;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late File active;
  late SessionRepository store;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    root = await Directory.systemTemp.createTemp('unsupported-active-');
    active = File('${root.path}/active.json');
    store = SessionRepository(root);
  });
  tearDown(() async {
    ActiveSessionStore.setTestRepository(null);
    await root.delete(recursive: true);
  });

  EndgameDrillController drillController() {
    final controller = EndgameDrillController(
      store: EndgameDrillStore(),
      positions: FixedPositions(),
      evaluator: (_, _) async => policy(),
    );
    addTearDown(controller.dispose);
    return controller;
  }

  Map<String, dynamic> game({bool valid = false}) =>
      recovery.game(valid ? 'valid' : 'setup');
  Map<String, dynamic> envelope(Map data) => recovery.envelope(data);
  Future<void> held(Future<dynamic> Function() operation, Matcher error) async {
    final before = recovery.snapshot(root, recursive: true);
    await expectLater(operation(), error);
    expect(recovery.snapshot(root, recursive: true), before);
  }

  Future<void> preserved(File original, String raw) async {
    final copies = recovery
        .snapshot(original.parent)
        .entries
        .where((entry) => entry.key.startsWith('${original.path}.unreadable-'));
    expect(copies.map((entry) => entry.value), [
      utf8.encode(raw),
    ], reason: original.path);
  }

  for (final suffix in ['', '.previous', '.pending']) {
    test(
      'future active$suffix moves only when D58 actually releases the active slot',
      () async {
        final original = envelope(game());
        await active.writeAsString(jsonEncode(original));
        final file = File('${active.path}$suffix');
        final raw = jsonEncode({...original, 'version': 99});
        await file.writeAsString(raw);
        final before = recovery.snapshot(root, recursive: true);
        await store.recent();
        expect(recovery.snapshot(root, recursive: true), before);
        expect(store.takeUnreadableNotice(), true);
        if (suffix.isEmpty) {
          expect(await store.load(), isNull);
          expect(recovery.snapshot(root, recursive: true), before);
          await store.startNew();
          await store.save(game(valid: true));
          expect(await store.load(), game(valid: true));
        } else {
          await expectLater(store.load(), recovery.releasedSetup);
          expect((await store.recent()).single.data, game());
          expect(await store.load(), isNull);
        }
        await preserved(file, raw);
        expect(store.takeUnreadableNotice(), false);
      },
    );
  }

  Map<String, dynamic> unknownRecord(String kind) {
    final source = {...game()}..remove('type');
    if (!kind.endsWith('missing')) source['type'] = 'unrecognized-source';
    if (kind.startsWith('review')) return recovery.review(source, '1. d4 *');
    if (kind.startsWith('drill')) {
      return {...recovery.drill(recovery.unsupportedFen), 'game': source};
    }
    return source;
  }

  final heldShapes = <(String, Map<String, dynamic>, Matcher)>[
    for (final kind in [
      'root-missing',
      'root-unknown',
      'review-missing',
      'review-unknown',
      'drill-missing',
      'drill-unknown',
    ])
      (kind, unknownRecord(kind), recovery.unsupportedFormat),
    (
      'unknown parent of a known failed child',
      {
        'schema': 1,
        'type': 'unrecognized-parent',
        'game': recovery.game('tail'),
      },
      recovery.unsupportedFormat,
    ),
    for (final review in [false, true])
      (
        'unknown archive state, Review=$review',
        review
            ? recovery.review({
                ...game(),
                'recentState': 'unknown-state',
              }, '1. d4 *')
            : {...game(), 'recentState': 'unknown-state'},
        throwsFormatException,
      ),
    for (final version in [2, 3])
      for (final explicitNull in [false, true])
        (
          'v$version drill source ${explicitNull ? 'null' : 'missing'}',
          {
            ...recovery.drill(recovery.unsupportedFen, version: version),
            if (explicitNull) 'game': null,
          },
          recovery.unsupportedFormat,
        ),
  ];
  for (final (name, data, error) in heldShapes) {
    test('unadmitted $name remains untouched', () async {
      await active.writeAsString(jsonEncode(envelope(data)));
      await held(() => SessionRepository(root).load(), error);
    });
  }

  for (final drill in [false, true]) {
    test(
      'unadmitted ${drill ? 'drill Start' : 'legacy preference'} cannot overwrite its source',
      () async {
        final prefs = await SharedPreferences.getInstance();
        final data = drill
            ? {
                ...recovery.drill(recovery.unsupportedFen, version: 3),
                'game': null,
              }
            : unknownRecord('root-unknown');
        const key = 'activeSessionV1';
        final original = jsonEncode(data);
        if (drill) {
          await seedDrillCheckpoint(data);
        } else {
          await prefs.setString(key, original);
        }
        if (drill) {
          final controller = drillController();
          await controller.restore();
          expect(
            await controller.newPosition(
              const DrillConfig(kind: EndgameKind.queen),
            ),
            false,
          );
          expect(controller.unsupportedCheckpoint, true);
        } else {
          ActiveSessionStore.setTestRepository(store);
          await ActiveSessionStore.prepareHome();
          expect(await ActiveSessionStore.takeUnreadableNotice(), true);
          expect(await ActiveSessionStore.takeUnreadableNotice(), false);
        }
        if (drill) {
          await expectLater(
            EndgameDrillStore().load(),
            recovery.unsupportedFormat,
          );
        } else {
          expect(prefs.getString(key), original);
        }
        expect(await root.list().toList(), isEmpty);
        if (!drill) {
          await store.save(game(valid: true));
          await ActiveSessionStore.prepareHome();
          expect(prefs.getString(key), original);
          expect(await store.load(), isNull);
          expect((await store.recent()).single.data, game(valid: true));
          expect(await ActiveSessionStore.takeUnreadableNotice(), false);
          // A later process still preserves and notices the unknown preference.
          ActiveSessionStore.setTestRepository(store);
          await ActiveSessionStore.prepareHome();
          expect(prefs.getString(key), original);
          expect(await ActiveSessionStore.takeUnreadableNotice(), true);
          expect(await ActiveSessionStore.takeUnreadableNotice(), false);
        }
      },
    );
  }

  for (final operation in ['save', 'startNew', 'open', 'childReturn']) {
    test(
      'destructive $operation preflights current disk data, not a cached game',
      () async {
        await store.save(game(valid: true));
        final restore = await store.preserveCheckpoint();
        final safe = File('${root.path}/games/safe.json');
        await safe.parent.create();
        await safe.writeAsString(
          jsonEncode({...envelope(game(valid: true)), 'id': 'safe'}),
        );
        await active.writeAsString(
          jsonEncode(envelope(unknownRecord('root-unknown'))),
        );
        final before = recovery.snapshot(root, recursive: true);
        await expectLater(switch (operation) {
          'save' => store.save(game(valid: true)),
          'startNew' => store.startNew(),
          'open' => store.open('safe'),
          _ => restore(),
        }, recovery.unsupportedSetup);
        expect(recovery.snapshot(root, recursive: true), before);
      },
    );
  }

  for (final suffix in ['.previous', '.pending']) {
    test(
      'an unselected unsupported $suffix leaves the valid selected game usable',
      () async {
        await active.writeAsString(jsonEncode(envelope(game(valid: true))));
        await File('${active.path}$suffix')
            .writeAsString(jsonEncode(envelope(game())));
        final before = recovery.snapshot(root);
        expect(await store.load(), game(valid: true));
        expect((await store.recent()).single.data, game(valid: true));
        expect(recovery.snapshot(root), before);
      },
    );
  }
  for (final malformed in [false, true]) {
    test(
      'selected unsupported fallback survives a ${malformed ? 'malformed' : 'missing'} primary',
      () async {
        if (malformed) await active.writeAsString('{malformed');
        await File('${active.path}.previous')
            .writeAsString(jsonEncode(envelope(game())));
        await expectLater(store.load(), recovery.releasedSetup);
        expect(await store.load(), isNull);
        expect((await store.recent()).single.data, game());
      },
    );
  }

  for (final futurePreference in [false, true]) {
    test(
      'future ${futurePreference ? 'preference' : 'file'} is preserved without blocking known setup recovery',
      () async {
        final prefs = await SharedPreferences.getInstance();
        final preference = jsonEncode({
          ...game(),
          if (futurePreference) 'schema': 99,
        });
        await prefs.setString('activeSessionV1', preference);
        final raw = jsonEncode(
          envelope({...game(), if (!futurePreference) 'schema': 99}),
        );
        await active.writeAsString(raw);
        ActiveSessionStore.setTestRepository(store);
        await ActiveSessionStore.prepareHome();
        expect(
          prefs.getString('activeSessionV1'),
          futurePreference ? preference : isNull,
        );
        if (!futurePreference) await preserved(active, raw);
        expect(await store.load(), isNull);
        final entry = (await store.recent()).single;
        expect(entry.data, game());
        final before = recovery.snapshot(root, recursive: true);
        await expectLater(store.open(entry.id), recovery.unsupportedSetup);
        expect(recovery.snapshot(root, recursive: true), before);
      },
    );
  }
  test('future drill file is preserved while the normal recovery slot stays intact', () async {
    final prefs = await SharedPreferences.getInstance();
    final normal = jsonEncode(game(valid: true));
    final original = {
      ...recovery.drill(recovery.unsupportedFen, version: 99),
      'game': game(),
    };
    await prefs.setString('activeSessionV1', normal);
    final file = File('${root.path}/drills/active.json');
    await file.parent.create();
    final raw = jsonEncode(envelope(original));
    await file.writeAsString(raw);
    final drills = EndgameDrillStore(
      repository: SessionRepository(file.parent),
    );
    final before = recovery.snapshot(root, recursive: true);
    expect(await drills.load(), isNull);
    expect(await drills.takeUnreadableNotice(), true);
    expect(await drills.load(), isNull);
    expect(await drills.takeUnreadableNotice(), false);
    expect(recovery.snapshot(root, recursive: true), before);
    expect(await file.readAsString(), raw);
    expect(prefs.getString('activeSessionV1'), normal);
  });

  test('unknown archive destination rejects D58 before releasing the original active slot', () async {
    await active.writeAsString(jsonEncode(envelope(game())));
    final pending = File('${root.path}/games/selected-42.json.pending');
    await pending.parent.create();
    await pending.writeAsString(
      jsonEncode({...envelope(game()), 'version': 99}),
    );
    await held(store.load, recovery.unsupportedFormat);
    expect(store.takeUnreadableNotice(), true);
    await held(store.load, recovery.unsupportedFormat);
    expect(store.takeUnreadableNotice(), false);
  });

  test(
    'rejected archives stay listable but cannot replace a valid current game',
    () async {
      await active.writeAsString(jsonEncode(envelope(game())));
      await expectLater(store.load(), recovery.releasedSetup);
      await store.save(game(valid: true));
      final before = recovery.snapshot(root, recursive: true);
      expect(await store.recent(), hasLength(2));
      await held(() => store.open('selected-42'), recovery.unsupportedSetup);
      await held(
        () => store.readPgnForExport('selected-42'),
        recovery.unsupportedSetup,
      );
      for (final invalid in [
        {...game(valid: true), 'currentFen': recovery.unsupportedFen},
        {...game(), 'variations': recovery.game('tail')['variations']},
      ]) {
        await held(() => store.save(invalid), recovery.unsupportedSetup);
      }
      expect(recovery.snapshot(root, recursive: true), before);
      expect((await store.load())!['pgn'], game(valid: true)['pgn']);
      expect(
        (await store.importCollection(await PgnCollection.parse('1. d4 *')))
            .imported,
        1,
      );
    },
  );

  test('failed tombstone retains its archived source and retries with one identity', () async {
    final original = jsonEncode(envelope(game()));
    await active.writeAsString(original);
    final blocker = Directory('${active.path}.pending');
    await blocker.create();
    await expectLater(store.load(), throwsA(isA<FileSystemException>()));
    expect(await active.readAsString(), original);
    final archive = File('${root.path}/games/selected-42.json');
    expect((await recovery.readJson(archive))['data'], game());
    await blocker.delete();
    await expectLater(SessionRepository(root).load(), recovery.releasedSetup);
    expect(await SessionRepository(root).load(), isNull);
    expect((await SessionRepository(root).recent()).single.id, 'selected-42');
  });
  test(
    'failed preference archive retains its source until durable retry',
    () async {
      final prefs = await SharedPreferences.getInstance();
      final original = jsonEncode(game());
      await prefs.setString('activeSessionV1', original);
      final blocker = File('${root.path}/games');
      await blocker.writeAsString('archive blocker');
      ActiveSessionStore.setTestRepository(store);
      await expectLater(
        ActiveSessionStore.prepareHome(),
        throwsA(isA<FileSystemException>()),
      );
      // The preference is removed only after its exact source is durable.
      final saved = await recovery.readJson(active);
      expect(saved['data'], jsonDecode(original));
      expect(prefs.getString('activeSessionV1'), isNull);
      await blocker.delete();
      await ActiveSessionStore.prepareHome();
      final entry = (await store.recent()).single;
      expect(entry.id, saved['id']);
      expect(entry.data, game());
      expect(await store.load(), isNull);
      await expectLater(store.open(entry.id), recovery.unsupportedSetup);
    },
  );

  for (final recovered in [false, true]) {
    test(
      'source-less v1 drill ${recovered ? 'recovers' : 'restores'} and can start again',
      () async {
        final prefs = await SharedPreferences.getInstance();
        final ordinary = jsonEncode(game(valid: true));
        await prefs.setString('activeSessionV1', ordinary);
        await seedDrillCheckpoint({
          'schema': 1,
          ...recovery.drillV1(recovered ? recovery.unsupportedFen : queenRoot),
        });
        final controller = drillController();
        await controller.restore();
        expect(controller.unsupportedCheckpoint, false);
        expect(controller.recoveredCheckpoint, recovered);
        if (recovered) expect(await EndgameDrillStore().load(), isNull);
        if (!recovered) expect(controller.hasAttempt, true);
        expect(
          await controller.newPosition(
            const DrillConfig(kind: EndgameKind.queen),
          ),
          true,
        );
        expect(await EndgameDrillStore().load(), isNotNull);
        expect(prefs.getString('activeSessionV1'), ordinary);
      },
    );
  }
  test(
    'valid opaque records are not subjected to recovery-kind restrictions',
    () async {
      const opaque = {
        'schema': 1,
        'type': 'opaque',
        'note': 'Valid generic payload',
      };
      await store.save(opaque);
      expect(await store.load(), opaque);
      await store.startNew();
      expect(await store.load(), isNull);
    },
  );
}
