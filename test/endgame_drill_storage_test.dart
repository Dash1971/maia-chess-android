import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/saved_game.dart';
import 'endgame_drill_controller_test.dart'
    show FixedPositions, policy, checkpoint, queenRoot;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late SessionRepository ordinary;
  late EndgameDrillController c;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    directory = await Directory.systemTemp.createTemp('maia-endgame-store-');
    ordinary = SessionRepository(Directory('${directory.path}/sessions'));
    ActiveSessionStore.setTestRepository(ordinary);
    c = EndgameDrillController(
      responseDelay: (_) async {},
      store: EndgameDrillStore(
        repository: SessionRepository(Directory('${directory.path}/drills')),
      ),
      positions: FixedPositions(),
      evaluator: (_, _) async => policy(),
    );
    await ordinary.save({
      'schema': 1,
      'type': 'game',
      'recentState': 'active',
      'pgn': '[Date "2026.11.20"]\n[Result "*"]\n\n1. e4 *',
      'playerIsWhite': true,
      'elo': 1600,
    });
  });
  tearDown(() async {
    c.dispose();
    ActiveSessionStore.setTestRepository(null);
    await directory.delete(recursive: true);
  });
  test('drill autosaves never change the ordinary checkpoint or recent-game archive', () async {
    final file = File('${directory.path}/sessions/active.json'),
        before = await File('${directory.path}/sessions/active.json')
            .readAsString();
    final recentBefore = await ordinary.recent();
    expect(
      await c.newPosition(
        const DrillConfig(kind: EndgameKind.queen, noPawns: true),
      ),
      true,
    );
    await c.newPosition(c.config!, retry: true);
    expect(await file.readAsString(), before);
    expect((await ordinary.recent()).length, recentBefore.length);
    expect(await Directory('${directory.path}/drills/games').exists(), false);
  });

  /// A finished attempt (lost on time) restored from the drill store.
  Future<void> finishedDrill() async {
    await SessionRepository(Directory('${directory.path}/drills')).save(
      checkpoint(
        const DrillConfig(kind: EndgameKind.queen, noPawns: true),
        queenRoot,
        moves: ['e1d2', 'h8g8'],
        timedOut: true,
      ),
    );
    await c.restore();
    expect(c.finished, isTrue);
  }

  test('an unfinished drill is not saved to Recent games', () async {
    await c.newPosition(
      const DrillConfig(kind: EndgameKind.queen, noPawns: true),
    );
    expect(await c.saveGame(), false);
    expect((await ordinary.recent()).where((g) => g.isDrill), isEmpty);
  });
  test(
    'explicit save is idempotent and never replaces the active ordinary game',
    () async {
      final before = await File('${directory.path}/sessions/active.json')
          .readAsString();
      await finishedDrill();
      final id = c.attemptId!;
      expect(await c.saveGame(), true);
      expect(await c.saveGame(), true);
      final saved = (await ordinary.recent()).where((g) => g.id == id).toList();
      expect(saved.length, 1);
      expect(saved.single.isIncomplete, false);
      expect(savedGameTree(saved.single.data).root.position.fen, c.start!.fen);
      expect(
        await File('${directory.path}/sessions/active.json').readAsString(),
        before,
      );
    },
  );
  test('a saved drill keeps its drill label after reopening', () async {
    await finishedDrill();
    final id = c.attemptId!;
    expect(await c.saveGame(), true);
    final reopened = (await ordinary.open(id))!;
    final game = GameController();
    addTearDown(game.dispose);
    await game.restoreGameRecord(reopened, paused: true);
    await ordinary.save(game.snapshot());
    await ordinary.startNew();
    final saved = (await ordinary.recent()).singleWhere((g) => g.id == id);
    expect(saved.isDrill, isTrue);
  });
  test(
    'the drill store opens no database and removes an empty leftover one',
    () async {
      final drills = '${directory.path}/endgame-drills';
      // An earlier 2.8 build left an empty saved-games database here.
      final leftover = await SessionRepository(Directory(drills))
          .databaseForTesting;
      await leftover.close();
      expect(await File('$drills/games.db').exists(), isTrue);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            maiaEngineChannel,
            (call) async =>
                call.method == 'dataDirectory' ? directory.path : null,
          );
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(maiaEngineChannel, null),
      );
      final store = EndgameDrillStore();
      final saved = checkpoint(
        const DrillConfig(kind: EndgameKind.queen),
        queenRoot,
      );
      await store.save(saved);
      await EndgameDrillStore().clear();
      expect(await store.load(), isNull);
      for (var i = 0; i < 50 && await File('$drills/games.db').exists(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(await File('$drills/games.db').exists(), isFalse);
      expect(await File('$drills/active.json').exists(), isTrue);
    },
  );
  test('a drill database with games is kept', () async {
    final drills = Directory('${directory.path}/endgame-drills');
    final old = SessionRepository(drills);
    await old.save({'type': 'game', 'pgn': '1. e4 *'});
    await old.startNew();
    await (await old.databaseForTesting).close();
    await SessionRepository.liveGameOnly(drills).removeUnusedDatabase();
    expect(await File('${drills.path}/games.db').exists(), isTrue);
  });
  test('failed drill repository initialization retries without poisoning the store', () async {
    final before = await File('${directory.path}/sessions/active.json')
        .readAsString();
    var calls = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, (call) async {
          if (call.method != 'dataDirectory') return null;
          if (++calls == 1) {
            throw PlatformException(code: 'temporarily_unavailable');
          }
          return directory.path;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, null),
    );
    final store = EndgameDrillStore();
    await expectLater(store.load(), throwsA(isA<PlatformException>()));
    final saved = checkpoint(
      const DrillConfig(kind: EndgameKind.queen),
      queenRoot,
    );
    await store.save(saved);
    expect(await store.load(), containsPair('attemptId', 'drill-1-1'));
    expect(calls, 2);
    expect(
      await File('${directory.path}/endgame-drills/active.json').exists(),
      true,
    );
    expect(
      await File('${directory.path}/sessions/active.json').readAsString(),
      before,
    );
  });
  test('an actual corrupt drill payload can be replaced without touching ordinary games', () async {
    final before = await File('${directory.path}/sessions/active.json')
        .readAsString();
    final drills = SessionRepository(Directory('${directory.path}/drills'));
    await drills.save({
      'schema': 1,
      'version': 1,
      'type': 'endgame-drill',
      'config': 'corrupt',
    });
    await c.restore();
    expect(c.hasAttempt, false);
    expect(c.problem, DrillProblem.storage);
    expect(
      await c.newPosition(const DrillConfig(kind: EndgameKind.queen)),
      true,
    );
    expect(c.problem, isNull);
    expect(
      await File('${directory.path}/sessions/active.json').readAsString(),
      before,
    );
    expect(await ordinary.recent(), isEmpty);
  });
  test('a drill checkpoint keeps one copy of its moves (#461)', () async {
    final drills = SessionRepository(Directory('${directory.path}/drills'));
    await drills.save(
      checkpoint(
        const DrillConfig(kind: EndgameKind.queen, noPawns: true),
        queenRoot,
        moves: ['e1d2', 'h8g8'],
      ),
    );
    await c.restore();
    expect(c.hasAttempt, true);
    final envelope = jsonDecode(
      await File('${directory.path}/drills/active.json').readAsString(),
    ) as Map;
    final game = (envelope['data'] as Map)['game'] as Map;
    expect(game['tree'], isA<Map>());
    for (final key in ['pgn', 'positions', 'uciMoves']) {
      expect(game.containsKey(key), isFalse, reason: key);
    }
    final reopened = EndgameDrillController(
      responseDelay: (_) async {},
      store: EndgameDrillStore(repository: drills),
      positions: FixedPositions(),
      evaluator: (_, _) async => policy(),
    );
    addTearDown(reopened.dispose);
    await reopened.restore();
    expect(reopened.moves, ['e1d2', 'h8g8']);
    expect(reopened.history, c.history);
  });
}
