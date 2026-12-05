import 'dart:convert';
import 'dart:io';

import 'fixtures/recovery_scenarios.dart' as recovery;
import 'fixtures/session_storage.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    root = await Directory.systemTemp.createTemp('maia-recent-policy-');
  });
  tearDown(() async {
    ActiveSessionStore.setTestRepository(null);
    await root.delete(recursive: true);
  });

  for (final (cause, kind) in [
    for (final cause in ['setup', 'tail', 'parent'])
      for (final kind in ['game', 'review', 'review-source', 'drill'])
        (cause, kind),
    ('setup', 'drill-v3'),
  ]) {
    test(
      'known $cause / $kind recovery preserves only its permitted source',
      () async {
        final normal = SessionRepository(Directory('${root.path}/sessions'));
        if (kind.startsWith('drill')) await normal.save(recovery.game('valid'));
        final normalBefore = recovery.snapshot(root, recursive: true);
        final directory = kind.startsWith('drill')
            ? Directory('${root.path}/endgame-drills')
            : normal.directory;
        await directory.create(recursive: true);
        final bad = recovery.game(cause, live: true);
        final source = kind == 'review-source'
            ? recovery.game('valid', live: true)
            : bad;
        final data = switch (kind) {
          'game' => source,
          'review' => recovery.review(source, '1. d4 d5 *'),
          'review-source' => {
            ...recovery.review(
              source,
              cause == 'setup' ? recovery.unsupportedPgn : '1. d4 *',
            ),
            if (bad['variations'] != null) 'variations': bad['variations'],
          },
          _ => {
            ...recovery.drill(
              cause == 'setup'
                  ? recovery.unsupportedFen
                  : '7k/8/8/8/8/3Q4/8/4K3 w - - 0 1',
              version: kind == 'drill-v3' ? 3 : 2,
            ),
            'game': bad,
          },
        };
        final original = recovery.envelope(data);
        final active = File('${directory.path}/active.json');
        await active.writeAsString(jsonEncode(original));
        final store = SessionRepository(directory);
        final before = await active.readAsBytes();
        await store.recent();
        expect(await active.readAsBytes(), before); // Listing is read-only.
        await expectLater(
          store.load(),
          cause == 'setup'
              ? recovery.releasedSetup
              : recovery.releasedConversion,
        );
        expect(await SessionRepository(directory).load(), isNull);
        final recent = await store.recent();
        if (kind == 'game' || kind.startsWith('review')) {
          final entry = recent.single;
          final expected = {
            ...source,
            'recentState': 'incomplete',
            'clockPaused': true,
          };
          expect(entry.id, original['id']);
          expect(
            entry.data,
            expected,
          ); // Includes raw tail, notes and clock pairs.
          expect(entry.isIncomplete, true);
          final archive = File('${directory.path}/games/${entry.id}.json');
          final saved = await recovery.readJson(archive);
          expect(saved['updatedAt'], original['updatedAt']);
          expect(saved['gameHistory'], original['gameHistory']);
          final archivedBytes = await archive.readAsBytes();
          if (kind == 'review-source') {
            expect((await store.open(entry.id))!['pgn'], source['pgn']);
          } else {
            await expectLater(
              store.open(entry.id),
              cause == 'setup'
                  ? recovery.unsupportedSetup
                  : recovery.failedConversion,
            );
            if (cause == 'setup') {
              await expectLater(
                store.readPgnForExport(entry.id),
                recovery.unsupportedSetup,
              );
            } else {
              expect(await store.readPgnForExport(entry.id), source['pgn']);
            }
            expect(await archive.readAsBytes(), archivedBytes);
          }
        } else {
          expect(recent, isEmpty); // Approved drill checkpoint loss.
        }
        if (kind.startsWith('drill')) {
          await recovery.expectUnchanged(normalBefore);
        }
        await store.startNew();
        await store.save(recovery.game('valid'));
        expect((await store.load())!['pgn'], recovery.game('valid')['pgn']);
      },
    );
  }

  for (final (kind, cause) in [
    ('game', 'tail'),
    ('analysis', 'setup'),
    ('drill', 'setup'),
  ]) {
    test('known $kind recovery clears only the admitted checkpoint', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(maiaPlayEloPreferenceKey, 1900);
      final normal = jsonEncode(recovery.game('valid'));
      if (kind.startsWith('drill')) {
        await prefs.setString('activeSessionV1', normal);
      }
      final bad = recovery.game(cause);
      final data = kind == 'analysis'
          ? {
              'schema': 1,
              'type': 'analysis',
              'session': {'pgn': bad['pgn']},
            }
          : kind.startsWith('drill')
          ? {...recovery.drill(recovery.unsupportedFen), 'game': bad}
          : bad;
      const key = 'activeSessionV1';
      if (kind.startsWith('drill')) {
        await seedDrillCheckpoint(data);
      } else {
        await prefs.setString(key, jsonEncode(data));
      }
      final repository = SessionRepository(root);
      if (kind.startsWith('drill')) {
        await expectLater(EndgameDrillStore().load(), recovery.releasedSetup);
        expect(await EndgameDrillStore().load(), isNull);
      } else {
        ActiveSessionStore.setTestRepository(repository);
        await ActiveSessionStore.prepareHome();
        expect(prefs.getString(key), isNull);
        expect(await repository.load(), isNull);
        if (kind == 'game') {
          final entry = (await repository.recent()).single;
          expect(entry.data, bad);
          final before = recovery.snapshot(root, recursive: true);
          await expectLater(
            repository.open(entry.id),
            recovery.failedConversion,
          );
          expect(recovery.snapshot(root, recursive: true), before);
        } else {
          expect(await repository.recent(), isEmpty); // Drop beta.8 Analysis.
        }
      }
      expect(prefs.getInt(maiaPlayEloPreferenceKey), 1900);
      if (kind.startsWith('drill')) {
        expect(prefs.getString('activeSessionV1'), normal);
      }
    });
  }

  test('future archive generation blocks PGN fallback and leaves the current game intact', () async {
    final store = SessionRepository(root);
    await store.save(recovery.game('valid'));
    final archive = File('${root.path}/games/selected-42.json');
    await archive.parent.create();
    await archive.writeAsString(
      jsonEncode(recovery.envelope(recovery.game('tail'))),
    );
    await File('${archive.path}.pending').writeAsString(
      jsonEncode(recovery.envelope({...recovery.game('tail'), 'schema': 99})),
    );
    final before = recovery.snapshot(root, recursive: true);
    expect(await store.readPgnForExport('selected-42'), isNotNull);
    expect(recovery.snapshot(root, recursive: true), before);
    expect(store.takeUnreadableNotice(), true);
  });

  for (final future in [false, true]) {
    test(
      'Home discards a stale known preference but preserves a future one: $future',
      () async {
        final store = SessionRepository(root);
        await store.save(recovery.game('valid'));
        await store.startNew();
        final original = jsonEncode({
          ...recovery.game('setup'),
          if (future) 'schema': 99,
        });
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('activeSessionV1', original);
        final before = recovery.snapshot(root, recursive: true);
        ActiveSessionStore.setTestRepository(store);
        await ActiveSessionStore.prepareHome();
        expect(await store.load(), isNull);
        expect(prefs.getString('activeSessionV1'), future ? original : isNull);
        expect(recovery.snapshot(root, recursive: true), before);
      },
    );
  }
}
