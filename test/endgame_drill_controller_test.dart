import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

const queenRoot = '7k/8/8/8/8/3Q4/8/4K3 w - - 0 1';

class MemoryDrillStore extends EndgameDrillStore {
  Map<String, dynamic>? data;
  final archives = <String, Map<String, Object?>>{};
  bool fail = false;
  bool failLoad = false;
  int writes = 0;
  @override
  Future<Map<String, dynamic>?> load() async {
    if (failLoad) throw const FileSystemException('unreadable');
    return data;
  }

  @override
  Future<void> save(Map<String, Object?> value) async {
    if (fail) throw const FileSystemException('full');
    data = Map<String, dynamic>.from(jsonDecode(jsonEncode(value)) as Map);
    writes++;
  }

  @override
  Future<void> clear() async {
    data = null;
  }

  @override
  Future<void> archive(String id, Map<String, Object?> data) async {
    if (fail) throw const FileSystemException('full');
    archives[id] = data;
  }
}

class ManualWatch extends Stopwatch {
  int millis = 0;
  bool running = false;
  @override
  bool get isRunning => running;
  @override
  void reset() {
    millis = 0;
  }

  @override
  int get elapsedMilliseconds => millis;
  @override
  Duration get elapsed => Duration(milliseconds: millis);
  @override
  void start() {
    running = true;
  }

  @override
  void stop() {
    running = false;
  }
}

class FixedPositions extends EndgamePositions {
  bool white = true;
  @override
  EndgameStart choose(EndgameKind kind, {required bool noPawns}) =>
      EndgameStart(
        transformEndgameFen(queenRoot, swap: !white),
        'fixture',
        white,
      );
}

Float32List policy({String? uci, String? fen}) {
  final values = Float32List(4352)..fillRange(0, 4352, -100);
  if (uci != null) {
    values[MaiaEncoding.moveIndex(uci, fen!.split(' ')[1] == 'b')] = 100;
  }
  return values;
}

Map<String, dynamic> checkpoint(
  DrillConfig config,
  String root, {
  List<String> moves = const [],
  bool timedOut = false,
  int remaining = 30000,
}) => {
  'version': 1,
  'type': 'endgame-drill',
  'config': config.toJson(),
  'root': root,
  'seedId': 'fixture',
  'playerWhite': root.split(' ')[1] == 'w',
  'attemptId': 'drill-1-1',
  'startedAt': '2026-11-29T00:00:00.000Z',
  'remainingMillis': remaining,
  'timedOut': timedOut,
  'moves': moves,
  'recent': [],
};
Future<void> flush() async {
  for (var i = 0; i < 8; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late MemoryDrillStore store;
  late EndgameDrillController c;
  const config = DrillConfig(
    kind: EndgameKind.queen,
    noPawns: true,
    seconds: 30,
  );
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    store = MemoryDrillStore();
    c = EndgameDrillController(
      store: store,
      positions: FixedPositions(),
      evaluator: (_, _) async => policy(),
    );
  });
  tearDown(() => c.dispose());
  for (final white in [false, true]) {
    for (final seconds in [0, 15, 30, 120, 3600]) {
      test('preparation sets per-side clocks $seconds, White=$white', () async {
        (c.positions as FixedPositions).white = white;
        expect(
          await c.newPosition(
            DrillConfig(kind: EndgameKind.queen, seconds: seconds),
          ),
          true,
        );
        expect(c.remainingMillis, seconds * 1000);
        expect(c.maiaRemainingMillis, seconds == 0 ? 0 : (seconds + 30) * 1000);
        expect(c.clockActivated, false);
        expect(c.gameRecord['clockHistory'], [
          [
            white ? c.remainingMillis : c.maiaRemainingMillis,
            white ? c.maiaRemainingMillis : c.remainingMillis,
          ],
        ]);
      });
    }
  }
  test(
    'v2 roundtrip retains the normal game record, clock history and metadata',
    () async {
      await c.newPosition(config);
      final id = c.attemptId;
      final record = {
        ...c.gameRecord,
        'flipped': true,
        'clockHistory': [
          [30000, 60000],
        ],
      };
      expect(await c.persistGame(record, id!), true);
      final restored = EndgameDrillController(store: store);
      addTearDown(restored.dispose);
      await restored.restore();
      expect(restored.attemptId, id);
      expect(restored.gameRecord['flipped'], true);
      expect(restored.gameRecord['clockHistory'], [
        [30000, 60000],
      ]);
      expect(restored.maiaInitialMillis, 60000);
    },
  );
  test(
    'legacy beta.1 recovery retains equal-time allowance and annotations',
    () async {
      store.data =
          checkpoint(
              config,
              queenRoot,
              moves: ['e1d2', 'h8g8'],
              remaining: 24000,
            )
            ..['annotations'] = [
              {
                'comments': ['note'],
              },
              {},
            ];
      await c.restore();
      expect(c.problem, isNull);
      expect(c.moves, ['e1d2', 'h8g8']);
      expect(c.remainingMillis, 24000);
      expect(c.maiaInitialMillis, 30000);
      expect(c.clockActivated, true);
      expect(c.pgn, contains('note'));
    },
  );
  test('newer records are not overwritten', () async {
    store.data = {'version': 4};
    await c.restore();
    final before = jsonEncode(store.data);
    expect(c.unsupportedCheckpoint, true);
    expect(await c.newPosition(config), false);
    expect(jsonEncode(store.data), before);
  });

  for (final (label, root, moves) in [
    ('100 halfmoves', '7k/3p4/8/4P3/8/8/8/K7 w - - 99 1', ['a1b1']),
    (
      'threefold repetition',
      'r6k/8/8/8/8/8/8/R3K3 w - - 0 1',
      ['e1f1', 'h8g8', 'f1e1', 'g8h8', 'e1f1', 'h8g8', 'f1e1', 'g8h8'],
    ),
  ]) {
    test('version-1 completed $label remains a successful defending draw', () async {
      const defending = DrillConfig(kind: EndgameKind.philidor, seconds: 30);
      store.data = checkpoint(defending, root, moves: moves, remaining: 24000);
      await c.restore();
      expect(c.problem, isNull);
      expect(c.finished, isTrue);
      expect(c.result, '1/2-1/2');
      expect(c.success, isTrue);
      expect(c.remainingMillis, 24000);
      expect(c.gameRecord['clockPaused'], isTrue);
      expect(c.pgn, contains('[Result "1/2-1/2"]'));
      expect(c.attemptId, 'drill-1-1');
      expect(c.startedAt, DateTime.utc(2026, 11, 29));
      // The converted record remains completed after it is saved as version 2.
      expect(await c.persistGame(c.gameRecord, c.attemptId!), isTrue);
      final restored = EndgameDrillController(store: store);
      addTearDown(restored.dispose);
      await restored.restore();
      expect(restored.finished, isTrue);
      expect(restored.result, '1/2-1/2');
      expect(restored.success, isTrue);
    });
  }

  test(
    'v1 uncapturable EP keeps the old unfinished result during conversion',
    () async {
      const root = 'r6k/3p4/8/8/8/8/8/R3K3 b - - 0 1';
      store.data = checkpoint(
        config,
        root,
        moves: [
          'd7d5',
          'e1f1',
          'h8g8',
          'f1e1',
          'g8h8',
          'e1f1',
          'h8g8',
          'f1e1',
          'g8h8',
        ],
      );
      await c.restore();
      expect(c.problem, isNull);
      expect(c.finished, isFalse);
      expect(c.result, isNull);
      expect(c.pgn, contains('[Result "*"]'));
      expect(c.moves, hasLength(9));
    },
  );

  test('v1 reader rejects moves after its historical terminal point without writing', () async {
    store.data = checkpoint(
      config,
      '7k/3p4/8/4P3/8/8/8/K7 w - - 99 1',
      moves: ['a1b1', 'h8g8'],
    );
    final original = jsonEncode(store.data);
    await c.restore();
    expect(c.problem, DrillProblem.storage);
    expect(store.writes, 0);
    expect(jsonEncode(store.data), original);
  });

  test('v1 mate at halfmove 100 remains a win', () async {
    store.data = checkpoint(
      config,
      '7k/8/5KQ1/8/8/8/8/8 w - - 99 1',
      moves: ['g6g7'],
    );
    await c.restore();
    expect(c.problem, isNull);
    expect(c.result, '1-0');
    expect(c.finished, isTrue);
    expect(c.success, isTrue);
  });
  test('failed checkpoint retries the latest live snapshot', () async {
    await c.newPosition(config);
    store.fail = true;
    final latest = {...c.gameRecord, 'whiteMillis': 12345};
    expect(await c.persistGame(latest, c.attemptId!), false);
    expect(c.remainingMillis, 12345);
    store.fail = false;
    expect(await c.retryStorage(), true);
    expect((store.data!['game'] as Map)['whiteMillis'], 12345);
  });
  test('old owner cannot overwrite a new attempt', () async {
    await c.newPosition(config);
    final id = c.attemptId!, old = c.gameRecord;
    await c.newPosition(config, retry: true);
    expect(await c.persistGame(old, id), false);
    expect(store.data!['attemptId'], c.attemptId);
  });
  test('canceled preparation retains the old record', () async {
    await c.newPosition(config);
    final old = jsonEncode(store.data);
    c.addListener(() {
      if (c.busy) c.cancelPreparation();
    });
    expect(await c.newPosition(config), false);
    expect(jsonEncode(store.data), old);
  });
  test('failed warmup does not replace an attempt', () async {
    await c.newPosition(config);
    final fail = EndgameDrillController(
      store: store,
      positions: FixedPositions(),
      evaluator: (_, _) async => null,
    );
    addTearDown(fail.dispose);
    final before = jsonEncode(store.data);
    expect(await fail.newPosition(config), false);
    expect(jsonEncode(store.data), before);
    expect(fail.problem, DrillProblem.engine);
  });
  for (final corrupt in [
    'clock',
    'allowance',
    'root',
    'result',
    'activation',
    'forced-result',
  ]) {
    test('corrupt $corrupt is rejected without changing disk data', () async {
      await c.newPosition(config);
      final saved = Map<String, dynamic>.from(
        jsonDecode(jsonEncode(store.data)) as Map,
      );
      final game = Map<String, dynamic>.from(saved['game'] as Map);
      saved['game'] = game;
      switch (corrupt) {
        case 'clock':
          game['whiteMillis'] = -1;
        case 'allowance':
          saved['maiaInitialMillis'] = 99999;
        case 'root':
          game['pgn'] = '1. e4 *';
        case 'result':
          game['pgn'] = (game['pgn'] as String).replaceFirst(
            '[Result "*"]',
            '[Result "oops"]',
          );
        case 'activation':
          game['whiteMillis'] = 1000;
        case 'forced-result':
          game['forcedResult'] = 'oops';
      }
      store.data = saved;
      final before = jsonEncode(saved);
      final restore = EndgameDrillController(store: store);
      addTearDown(restore.dispose);
      await restore.restore();
      expect(restore.hasAttempt, false);
      expect(restore.problem, DrillProblem.storage);
      expect(jsonEncode(store.data), before);
    });
  }
}
