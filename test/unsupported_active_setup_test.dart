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

  test('unadmitted drill Start cannot overwrite its source', () async {
    await seedDrillCheckpoint({
      ...recovery.drill(recovery.unsupportedFen, version: 3),
      'game': null,
    });
    final controller = drillController();
    await controller.restore();
    expect(
      await controller.newPosition(const DrillConfig(kind: EndgameKind.queen)),
      false,
    );
    expect(controller.unsupportedCheckpoint, true);
    await expectLater(EndgameDrillStore().load(), recovery.unsupportedFormat);
    expect(
      await root
          .list()
          .where((entry) => !entry.path.endsWith('games.db'))
          .toList(),
      isEmpty,
    );
  });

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

  test('future drill file is preserved while the normal recovery slot stays intact', () async {
    final original = {
      ...recovery.drill(recovery.unsupportedFen, version: 99),
      'game': game(),
    };
    await store.save(game(valid: true));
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
    expect((await store.load())!['pgn'], game(valid: true)['pgn']);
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

  for (final recovered in [false, true]) {
    test(
      'source-less v1 drill ${recovered ? 'recovers' : 'restores'} and can start again',
      () async {
        await ActiveSessionStore.save(game(valid: true));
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
        expect(
          (await (await ActiveSessionStore.repository).load())!['pgn'],
          game(valid: true)['pgn'],
        );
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
