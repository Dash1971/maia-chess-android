import 'dart:convert';
import 'dart:io';

import 'fixtures/recovery_scenarios.dart' as recovery;
import 'fixtures/saved_games_db.dart';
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
          final saved = (await savedGameRow(directory, entry.id))!;
          expect(saved['updatedAt'], original['updatedAt']);
          expect(saved['gameHistory'], original['gameHistory']);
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
            expect(await savedGameRow(directory, entry.id), saved);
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

  test('known drill recovery clears only the admitted checkpoint', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(maiaPlayEloPreferenceKey, 1900);
    final normal = recovery.game('valid');
    await ActiveSessionStore.save(normal);
    await seedDrillCheckpoint({
      ...recovery.drill(recovery.unsupportedFen),
      'game': recovery.game('setup'),
    });
    await expectLater(EndgameDrillStore().load(), recovery.releasedSetup);
    expect(await EndgameDrillStore().load(), isNull);
    expect(prefs.getInt(maiaPlayEloPreferenceKey), 1900);
    expect(
      (await (await ActiveSessionStore.repository).load())!['pgn'],
      normal['pgn'],
    );
  });
}
