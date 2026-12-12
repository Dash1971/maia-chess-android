import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/sampling_replay.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late SamplingCapture store;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('maia-capture-');
    store = SamplingCapture(
      directory: dir,
      metadata: const {'runtime': 'injected'},
    );
    await store.initialize();
  });
  tearDown(() async {
    await store.flush();
    store.dispose();
    if (await dir.exists()) await dir.delete(recursive: true);
  });
  CapturedDecision begin(String id) => store.begin(
    gameId: id,
    generation: 0,
    ply: 0,
    fen: dc.kInitialFEN,
    positions: [dc.kInitialFEN],
    prefix: [],
    history: false,
    elo: 1500,
    tokens: MaiaEncoding.historicalTokens([
      dc.kInitialFEN,
    ], useMoveHistory: false),
    backend: 'CPU',
    game: {'result': '*', 'startedAt': '2026-12-08T00:00:00Z'},
  )!;

  test('off by default; injected metadata, exact tensors and sampler trace export unchanged', () async {
    expect(store.enabled, isFalse);
    expect(dir.listSync(), isEmpty);
    await store.setEnabled(true);
    final id = SamplingCapture.newId();
    final decision = begin(id), logits = Float32List(4352);
    decision.output(logits);
    final plainRng = Draw(0.4), capturedRng = Draw(0.4);
    final plain = MaiaEncoding.sampleLegalMove(
      dc.Chess.initial,
      standardLegalMoves(dc.Chess.initial),
      logits.toList(),
      temperature: 0.7,
      topP: 0.95,
      random: plainRng,
    );
    final move = MaiaEncoding.sampleLegalMove(
      dc.Chess.initial,
      standardLegalMoves(dc.Chess.initial),
      logits.toList(),
      temperature: 0.7,
      topP: 0.95,
      random: capturedRng,
      onSample: decision.sampling,
    );
    expect(move, plain);
    expect(capturedRng.calls, plainRng.calls);
    decision.finish(
      'committed',
      move: standardUci(dc.Chess.initial, move),
      committedFen: dc.Chess.initial.play(move).fen,
    );
    decision.finish('cancelled-or-stale');
    store.updateGame(id, {'result': '0-1', 'startedAt': 'later'});
    await store.flush();
    final exported = await readExport(store);
    expect(exported, hasLength(1));
    final record = exported.single;
    replay(record);
    expect(record['context'], {'runtime': 'injected'});
    expect(record['outcome'], 'committed');
    expect(record.containsKey('game'), isFalse);
    final report = await SamplingReport.read(await store.export());
    expect(report.summaries[id]!['result'], '0-1');
    expect(report.summaries[id]!['startedAt'], '2026-12-08T00:00:00Z');
    expect(store.records, 1);
    await store.setEnabled(false);
    expect(await readExport(store), hasLength(1));
    final files = Directory('${dir.path}/games')
        .listSync()
        .whereType<File>()
        .toList();
    expect(files, hasLength(1));
    expect(files.single.path.endsWith('.jsonl'), isTrue);
  });

  test('11 games retain exactly the latest ten, oldest first', () async {
    await store.setEnabled(true);
    final ids = <String>[];
    for (var i = 0; i < 11; i++) {
      final id = SamplingCapture.newId();
      ids.add(id);
      begin(id).finish('cancelled-or-stale');
    }
    await store.flush();
    expect(
      (await readExport(store)).map((r) => r['gameId']),
      ids.skip(1).toList().reversed,
    );
    expect(store.records, 10);
  });

  test('launch does not wait for the stored records to be counted', () async {
    await store.setEnabled(true);
    for (var i = 0; i < 2; i++) {
      begin(SamplingCapture.newId()).finish('timeout');
    }
    await store.flush();
    store.dispose();
    store = SamplingCapture(directory: dir, metadata: const {});
    await store.initialize();
    // Capture works at once; the count is still queued.
    expect(store.hasStorage, isTrue);
    expect(store.records, 0);
    begin(SamplingCapture.newId()).finish('timeout');
    await store.loadStoredData();
    expect(store.records, 3);
  });

  test(
    'byte cap deletes oldest game files first and holds after reopen',
    () async {
      store.dispose();
      store = SamplingCapture(
        directory: dir,
        metadata: const {},
        limitBytes: 75000,
      );
      await store.setEnabled(true);
      final ids = <String>[];
      for (var i = 0; i < 3; i++) {
        final id = SamplingCapture.newId();
        ids.add(id);
        begin(id).finish('timeout');
      }
      await store.flush();
      final files = Directory('${dir.path}/games').listSync().whereType<File>();
      expect(
        files.fold<int>(0, (sum, f) => sum + f.lengthSync()),
        lessThanOrEqualTo(75000),
      );
      expect(
        (await readExport(store)).map((r) => r['gameId']),
        ids.skip(1).toList().reversed,
      );
      store.dispose();
      store = SamplingCapture(
        directory: dir,
        metadata: const {},
        limitBytes: 75000,
      );
      await store.loadStoredData();
      expect(store.records, 2);
    },
  );

  test('Clear deletes capture folder; a decision finishing afterward starts a fresh file', () async {
    await store.setEnabled(true);
    final id = SamplingCapture.newId();
    begin(id).finish('committed');
    await store.flush();
    final pending = begin(id);
    final saved = await (await store.export()).copy('${dir.path}-saved.jsonl');
    addTearDown(() => saved.delete());
    final original = saved.readAsBytesSync();
    await store.clear();
    expect(dir.existsSync(), isFalse);
    expect(store.records, 0);
    pending.finish('cancelled-or-stale');
    await store.flush();
    expect(await readExport(store), hasLength(1));
    expect(store.records, 1);
    expect(saved.readAsBytesSync(), original);
    expect(store.enabled, isTrue);
  });

  test(
    'old-format captures are discarded once; new JSONL survives reopen',
    () async {
      final old = Directory('${dir.path}/games/123-0001')
        ..createSync(recursive: true);
      File('${old.path}/old.json').writeAsStringSync('old capture');
      File('${dir.path}/retention.json').writeAsStringSync('{}');
      await store.loadStoredData();
      expect(old.existsSync(), isFalse);
      expect(store.records, 0);
      await store.setEnabled(true);
      begin(SamplingCapture.newId()).finish('timeout');
      await store.flush();
      store.dispose();
      store = SamplingCapture(directory: dir, metadata: const {});
      await store.loadStoredData();
      expect(store.records, 1);
      expect(await readExport(store), hasLength(1));
    },
  );

  test('latest game result is retained even if it arrives before the first decision finishes', () async {
    await store.setEnabled(true);
    final id = SamplingCapture.newId();
    final pending = begin(id);
    store.updateGame(id, {'result': '1-0'});
    pending.finish('clock-expired');
    await store.flush();
    final report = await SamplingReport.read(await store.export());
    expect(report.summaries[id]!['result'], '1-0');
  });

  for (final summaryFirst in [false, true]) {
    test(
      'torn append survives reopen, ${summaryFirst ? 'summary' : 'decision'} append and export',
      () async {
        await store.setEnabled(true);
        final id = SamplingCapture.newId();
        begin(id).finish('timeout');
        await store.flush();
        final file = File('${dir.path}/games/$id.jsonl');
        // A process kill may split JSON and even a UTF-8 sequence.
        await file.writeAsBytes([
          ...utf8.encode('{"schema":1,"tokens":"unfinished'),
          0xe2,
          0x82,
        ], mode: FileMode.append);
        store.dispose();
        store = SamplingCapture(directory: dir, metadata: const {});
        await store.initialize();
        expect(store.enabled, isTrue);
        expect(store.failed, isFalse);
        final resumed = begin(id);
        if (summaryFirst) store.updateGame(id, {'result': '0-1'});
        resumed.finish('clock-expired');
        await store.flush();
        final records = await readExport(store);
        expect(records.map((r) => r['outcome']), ['timeout', 'clock-expired']);
        final output = await store.export();
        final manifest = jsonDecode((await output.readAsLines()).first) as Map;
        expect(manifest['storageErrorObserved'], isTrue);
        if (summaryFirst) expect(manifest['games'][id]['result'], '0-1');
        expect(await SamplingReport.read(output), isA<SamplingReport>());
        expect(store.failed, isFalse);
        await store.clear();
        begin(id).finish('timeout');
        await store.flush();
        final clean = jsonDecode(
          (await (await store.export()).readAsLines()).first,
        ) as Map;
        expect(clean['storageErrorObserved'], isFalse);
      },
    );
  }
}
