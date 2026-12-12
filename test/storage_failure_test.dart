import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:dartchess/dartchess.dart' as dc;

import 'fixtures/launch_game.dart';
import 'fixtures/widget_actions.dart';
import 'fixtures/view.dart';
import 'fixtures/pump_io.dart';
import 'fixtures/saved_game.dart';
import 'fixtures/immediate_maia_preferences.dart';

import 'package:maia_chess/main.dart';
import 'package:maia_chess/l10n/app_localizations.dart';

void main() {
  for (final back in [false, true]) {
    for (final finished in [false, true]) {
      for (final fails in [false, true]) {
        testWidgets(
          '${back ? 'Back' : 'Home'} leaves ${finished ? 'finished' : 'live'} game without awaiting ${fails ? 'failed' : 'held'} save',
          (tester) async {
            setTestView(tester, const Size(800, 1000));
            setImmediateMaiaPreferences({});
            final directory = (await tester.runAsync(
              () => Directory.systemTemp.createTemp('maia-exit-save-'),
            ))!;
            final store = _HeldSaveAcknowledgment(directory);
            ActiveSessionStore.setTestRepository(store);
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
                .setMockMethodCallHandler(maiaEngineChannel, (_) async => null);
            final acknowledgment = Completer<void>();
            addTearDown(() async {
              if (!acknowledgment.isCompleted) acknowledgment.complete();
              ActiveSessionStore.setTestRepository(null);
              TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
                  .setMockMethodCallHandler(maiaEngineChannel, null);
              await tester.runAsync(() => directory.delete(recursive: true));
            });
            await tester.runAsync(
              () => store.save(
                gameRecord(
                  pgn:
                      '[Event "Exit save"]\n[Date "2001.02.03"]\n'
                      '${finished ? '1. f3 e5 2. g4' : '1. e4 e5'} *',
                  preset: 'unlimited',
                  playerWhite: !finished,
                ),
              ),
            );
            final maia = ControlledMaia();
            await tester.pumpWidgetAndSettle(
              MaterialApp(home: GamePage(maiaEvaluator: maia.call)),
            );
            await tester.openRecentGame();
            final lastGood = (await pumpIo(tester, store.load))!;
            final id = (await pumpIo(tester, store.recent)).single.id;
            final active = File('${directory.path}/active.json');
            final lastGoodBytes = await tester.runAsync(active.readAsBytes);
            store.failSaves = fails;
            boardOf(tester)
                .onMove!(dc.NormalMove.fromUci(finished ? 'd8h4' : 'g1f3'));
            if (finished) {
              final conclusion = find.byKey(
                const ValueKey('game-conclusion-dialog'),
              );
              await pumpUntil(tester, () => conclusion.evaluate().isNotEmpty);
              Navigator.of(tester.element(conclusion)).pop();
              await tester.pumpAndSettle();
            } else {
              await pumpUntil(tester, () => maia.requests.isNotEmpty);
            }
            final strings = await AppLocalizations.delegate.load(
              const Locale('en'),
            );
            final warning = find.text(strings.gameSaveFailed);
            if (fails) {
              await pumpUntil(tester, () => warning.evaluate().isNotEmpty);
              await tester.pumpAndSettle();
              expect(find.byTooltip('Close').hitTestable(), findsOneWidget);
              await tester.tapAndSettle(find.byTooltip('Close'));
              expect(warning, findsNothing);
            } else {
              final latest = (await pumpIo(tester, store.load))!;
              expect(savedGameMoves(latest), [
                ...savedGameMoves(lastGood),
                finished ? 'd8h4' : 'g1f3',
              ]);
              store.nextAcknowledgment = acknowledgment;
            }
            final savesBeforeExit = store.saves;
            if (back) {
              unawaited(tester.binding.handlePopRoute());
            } else {
              await tester.tap(find.byKey(const ValueKey('game-home-button')));
            }
            await tester.pump();
            if (!finished) {
              await pumpUntil(
                tester,
                () => find.text(strings.leaveCurrentGame).evaluate().isNotEmpty,
              );
              await tester.pumpAndSettle();
              await tester.tap(find.widgetWithText(TextButton, strings.yes));
            }
            await pumpUntil(
              tester,
              () =>
                  find.byKey(const ValueKey('game-board')).evaluate().isEmpty &&
                  (back
                          ? find.byType(RecentGamesPage)
                          : find.byKey(const ValueKey('home-start-game')))
                      .evaluate()
                      .isNotEmpty,
              reason: 'Exit must not await the save acknowledgment',
            );
            expect(store.saves, savesBeforeExit + 1);
            expect(
              store.lastSnapshot!['recentState'],
              finished ? 'completed' : 'incomplete',
            );
            expect(tester.takeException(), isNull);
            if (fails) {
              await pumpUntil(tester, () => warning.evaluate().isNotEmpty);
              expect(await tester.runAsync(active.readAsBytes), lastGoodBytes);
              store.failSaves = false;
              await disposeGame(tester);
              final restarted = SessionRepository.forTesting(directory);
              ActiveSessionStore.setTestRepository(restarted);
              await tester.pumpWidgetAndSettle(
                MaterialApp(
                  home: GamePage(maiaEvaluator: ControlledMaia().call),
                ),
              );
              final homeRecent = find.byKey(
                const ValueKey('home-recent-games'),
              );
              await pumpUntil(
                tester,
                () =>
                    homeRecent.evaluate().isNotEmpty &&
                    tester.widget<ButtonStyleButton>(homeRecent).onPressed !=
                        null,
              );
              final recent = (await pumpIo(tester, restarted.recent)).single;
              expect(recent.id, id);
              expect(recent.isIncomplete, isTrue);
              expect(recent.data['pgn'], lastGood['pgn']);
              expect(savedGameMoves(recent.data), savedGameMoves(lastGood));
              await tester.openRecentGame(id: id);
              expect(
                boardOf(tester).controller.fen,
                savedGamePositions(lastGood).last,
              );
            } else {
              expect(acknowledgment.isCompleted, isFalse);
              expect(store.heldSave, isNotNull);
              // Start a new game while the old save still awaits acknowledgment.
              if (back) {
                await tester.binding.handlePopRoute();
                await tester.pump();
              }
              final play = find.byKey(const ValueKey('home-start-game'));
              await pumpUntil(
                tester,
                () =>
                    play.hitTestable().evaluate().isNotEmpty &&
                    tester.widget<FilledButton>(play).onPressed != null,
              );
              await tester.tap(play);
              await pumpUntil(
                tester,
                () => find
                    .byKey(const ValueKey('game-board'))
                    .evaluate()
                    .isNotEmpty,
              );
              acknowledgment.complete();
              await pumpIo(tester, () => store.heldSave!);
              final current = (await pumpIo(tester, store.load))!;
              expect(savedGameMoves(current), isEmpty);
              final recent = await pumpIo(tester, store.recent);
              final old = recent.singleWhere((game) => game.id == id);
              expect(savedGameMoves(old.data), [
                ...savedGameMoves(lastGood),
                finished ? 'd8h4' : 'g1f3',
              ]);
              expect(old.isIncomplete, !finished);
              final currentEnvelope =
                  jsonDecode(await pumpIo(tester, active.readAsString)) as Map;
              expect(currentEnvelope['id'], isNot(id));
              expect(warning, findsNothing);
            }
            await disposeGame(tester);
          },
        );
      }
    }
  }

  for (final unreadableActive in [false, true]) {
    test(
      'failed archive open does not change the active game identity with ${unreadableActive ? 'unreadable' : 'readable'} checkpoint',
      () async {
        final directory = await Directory.systemTemp.createTemp(
          'maia-open-failure-',
        );
        addTearDown(() => directory.delete(recursive: true));
        final store = SessionRepository(directory);
        await store.save({'type': 'game', 'pgn': '1. e4 *'});
        final firstId = (await store.recent()).single.id;
        await store.startNew();
        await store.save({'type': 'game', 'pgn': '1. d4 *'});
        final secondId = (await store.recent()).first.id;
        expect(secondId, isNot(firstId));
        await store.open(firstId);
        // The live game is replaced through a temporary file; a directory in its
        // place makes the switch's write fail, as a full disk would.
        final active = File('${directory.path}/active.json');
        if (unreadableActive) await active.delete();
        final blocker = Directory(
          unreadableActive ? active.path : '${active.path}.tmp',
        );
        await blocker.create();
        await expectLater(
          store.open(secondId),
          throwsA(isA<FileSystemException>()),
        );
        await blocker.delete();
        if (!unreadableActive) {
          expect(
            (await SessionRepository(directory).load())!['pgn'],
            '1. e4 *',
          );
        }
        // Loading in a different repository must not be needed to repair the live
        // repository's identity after a failed open. Resume the original game.
        await store.save({'type': 'game', 'pgn': '1. e4 e5 *'});
        final recent = await store.recent();
        expect(recent, hasLength(2));
        expect(
          recent.singleWhere((game) => game.id == firstId).data['pgn'],
          '1. e4 e5 *',
        );
        expect(
          recent.singleWhere((game) => game.id == secondId).data['pgn'],
          '1. d4 *',
        );
      },
    );
  }

  test('a failed checkpoint write does not block later saves', () async {
    final directory = await Directory.systemTemp.createTemp(
      'maia-write-failure-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final store = SessionRepository(directory);
    await store.save({'type': 'game', 'pgn': '1. e4 *'});
    final active = File('${directory.path}/active.json');
    await active.delete();
    final obstruction = Directory(active.path);
    await obstruction.create();
    await expectLater(
      store.save({'type': 'game', 'pgn': '1. d4 *'}),
      throwsA(isA<FileSystemException>()),
    );
    await obstruction.delete();
    await store.save({'type': 'game', 'pgn': '1. e4 e5 *'});
    expect((await SessionRepository(directory).load())!['pgn'], '1. e4 e5 *');
  });

  test(
    'large archives remain sorted, reopenable, and deletable after restart',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'maia-archive-scale-',
      );
      addTearDown(() => directory.delete(recursive: true));
      await Directory('${directory.path}/games').create();
      for (var i = 0; i < 1000; i++) {
        await File('${directory.path}/games/game-$i.json').writeAsString(
          jsonEncode({
            'version': 1,
            'id': 'game-$i',
            'updatedAt': DateTime.utc(2026)
                .add(Duration(minutes: i))
                .toIso8601String(),
            'data': {
              'type': 'game',
              'elo': i,
              'playerIsWhite': i.isEven,
              'pgn': '[Event "Game $i"]\n[Result "*"]\n\n1. e4 *',
            },
          }),
        );
      }
      final store = SessionRepository(directory);
      final watch = Stopwatch()..start();
      final recent = await store.recent();
      watch.stop();
      expect(recent, hasLength(1000));
      expect(recent.first.title, 'Maia 999 — Player');
      expect(recent.last.title, 'Player — Maia 0');
      expect((await store.open('game-450'))!['pgn'], contains('Game 450'));
      await store.deleteMany(['game-999', 'game-450', 'game-0']);
      final restarted = SessionRepository(directory);
      expect(await restarted.load(), isNull);
      final remaining = await restarted.recent();
      expect(remaining, hasLength(997));
      expect(remaining.map((e) => e.id), isNot(contains('game-450')));
      // Host observation, not a phone latency assertion.
      // ignore: avoid_print
      print('ARCHIVE: list 1000 games ${watch.elapsedMilliseconds} ms');
    },
    timeout: const Timeout(Duration(minutes: 1)),
  );
}

/// Hold completion after enqueueing the real serialized write, not before it.
class _HeldSaveAcknowledgment extends SessionRepository {
  _HeldSaveAcknowledgment(super.directory) : super.forTesting();
  Completer<void>? nextAcknowledgment;
  Future<void>? heldSave;
  Map<String, Object?>? lastSnapshot;
  int saves = 0;
  bool failSaves = false;

  @override
  Future<void> save(Map<String, Object?> data) {
    saves++;
    lastSnapshot = Map.of(data);
    if (failSaves) {
      return Future.error(const FileSystemException('Injected save failure'));
    }
    final saved = super.save(data);
    final acknowledgment = nextAcknowledgment;
    if (acknowledgment == null) return saved;
    nextAcknowledgment = null;
    return heldSave = saved.then((_) => acknowledgment.future);
  }
}
