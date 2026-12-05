import 'fixtures/widget_actions.dart';
import 'support/legacy_tree_fixture.dart';

import 'dart:typed_data';

import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:maia_chess/l10n/app_localizations.dart';

import 'fixtures/saved_game.dart';
import 'fixtures/launch_game.dart';
import 'fixtures/electronic_board.dart';
import 'fixtures/immediate_maia_preferences.dart';

void main() {
  String? copiedPgn;
  setUp(() {
    setImmediateMaiaPreferences({});
    copiedPgn = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedPgn = (call.arguments as Map)['text'] as String;
          }
          return null;
        });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, (_) async => null);
  });
  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, null),
  );

  testWidgets('Back cancels promotion before asking to leave the game', (
    tester,
  ) async {
    await ActiveSessionStore.clear();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: GamePage(
          startingFen: '7k/P7/8/8/8/8/8/7K w - - 0 1',
          startingSide: PlayerSide.white,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final fen = boardOf(tester).controller.fen;
    await queueMove(tester, 'a7a8');
    expect(boardOf(tester).controller.pendingPromotion, isNotNull);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(boardOf(tester).controller.pendingPromotion, isNull);
    expect(boardOf(tester).controller.fen, fen);
    expect(find.text('Leave current game?'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Leave current game?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await disposeGame(tester);
  });

  for (final white in [false, true]) {
    for (final multiple in [false, true]) {
      testWidgets(
        'shared normal-game board retains drag premoves white=$white stacked=$multiple',
        (tester) async {
          setImmediateMaiaPreferences({'multiplePremoves': multiple});
          await ActiveSessionStore.clear();
          final maia = ControlledMaia();
          const root = '8/p7/7k/8/8/3Q4/8/4K3 w - - 0 1';
          String square(String name) {
            if (white) return name;
            final s = dc.Square.fromName(name);
            return dc.Square.fromCoords(
              dc.File(7 - s.file),
              dc.Rank(7 - s.rank),
            ).name;
          }

          String move(String uci) =>
              '${square(uci.substring(0, 2))}${square(uci.substring(2))}';
          await tester.pumpWidget(
            MaterialApp(
              home: GamePage(
                startingFen: white
                    ? root
                    : transformEndgameFen(root, swap: true),
                startingSide: white ? PlayerSide.white : PlayerSide.black,
                maiaEvaluator: maia.call,
              ),
            ),
          );
          await tester.pumpAndSettle();
          Future<void> drag(String uci) async {
            final from = squareCenter(tester, square(uci.substring(0, 2)));
            final to = squareCenter(tester, square(uci.substring(2)));
            await tester.dragFrom(from, to - from);
            await tester.pumpAndSettle();
          }

          await drag('d3d4');
          await drag('d4d5');
          if (multiple) await drag('d5d6');
          maia.reply(move('a7a6'));
          await tester.pumpAndSettle();
          expect(maia.requests.length, 2);
          final fen = maia.requests.last.$1;
          expect(
            dc.Setup.parseFen(fen).board
                .pieceAt(dc.Square.fromName(square('d5')))
                ?.role,
            dc.Role.queen,
          );
          if (multiple) {
            expect(find.byKey(const ValueKey('premove-queue')), findsOneWidget);
            maia.reply(move('a6a5'));
            await tester.pumpAndSettle();
            expect(maia.requests.length, 3);
            expect(
              dc.Setup.parseFen(maia.requests.last.$1).board
                  .pieceAt(dc.Square.fromName(square('d6')))
                  ?.role,
              dc.Role.queen,
            );
          }
          await disposeGame(tester);
        },
      );
    }
  }
  for (final penalty in [false, true]) {
    for (final multiple in [false, true]) {
      for (final unlimited in [false, true]) {
        testWidgets(
          'premove penalty=$penalty multiple=$multiple unlimited=$unlimited',
          (tester) async {
            setImmediateMaiaPreferences({
              'premovePenalty': penalty,
              'multiplePremoves': multiple,
            });
            final maia = ControlledMaia();
            await ActiveSessionStore.save(
              gameRecord(
                playerWhite: false,
                preset: unlimited ? 'unlimited' : 'blitz',
              ),
            );
            await tester.pumpWidget(
              MaterialApp(
                home: GamePage(
                  maiaEvaluator: maia.call,
                  clockFactory: () => TestClock(17),
                ),
              ),
            );
            await tester.pumpAndSettle();
            await tester.openRecentGame();
            expect(maia.requests.length, 1);
            await queueMove(tester, 'g8f6');
            if (multiple) await queueMove(tester, 'f6g4');
            maia.reply('e2e4');
            await tester.pumpAndSettle();
            var saved = await loadActiveSession();
            expect(savedGameMoves(saved!), ['e2e4', 'g8f6']);
            final history = saved['clockHistory'] as List;
            expect(
              history[2],
              unlimited ? [5000, 5000] : [5000, penalty ? 6900 : 6983],
            );
            expect(maia.requests.length, 2);
            if (multiple) {
              expect(
                find.byKey(const ValueKey('premove-queue')),
                findsOneWidget,
              );
              maia.reply('d2d4');
              await tester.pumpAndSettle();
              saved = await loadActiveSession();
              expect(savedGameMoves(saved!), ['e2e4', 'g8f6', 'd2d4', 'f6g4']);
              expect(maia.requests.length, 3);
              expect(find.byKey(const ValueKey('premove-queue')), findsNothing);
            }
            await disposeGame(tester);
          },
        );
      }
    }
  }

  for (final playerWhite in [false, true]) {
    testWidgets(
      'queued pieces stay projected through every update, playerWhite=$playerWhite',
      (tester) async {
        setImmediateMaiaPreferences({'multiplePremoves': true});
        final maia = ControlledMaia();
        await ActiveSessionStore.save(
          gameRecord(
            pgn: playerWhite ? '1. e4 *' : null,
            playerWhite: playerWhite,
            preset: 'unlimited',
          ),
        );
        await tester.pumpWidget(
          MaterialApp(home: GamePage(maiaEvaluator: maia.call)),
        );
        await tester.pumpAndSettle();
        await tester.openRecentGame();
        final origin = playerWhite ? 'g1' : 'g8';
        final intermediate = playerWhite ? 'f3' : 'f6';
        final destination = playerWhite ? 'g5' : 'g4';
        await queueMove(tester, '$origin$intermediate');
        await queueMove(tester, '$intermediate$destination');
        final controller = boardOf(tester).controller;
        final updates = <String>[];
        void record() => updates.add(controller.fen);
        controller.addListener(record);
        final knight = dc.Piece(
          color: playerWhite ? dc.Side.white : dc.Side.black,
          role: dc.Role.knight,
        );
        void expectProjected() {
          expect(updates, isNotEmpty);
          for (final fen in updates) {
            final board = dc.Setup.parseFen(fen).board;
            expect(
              board.pieceAt(dc.Square.fromName(destination)),
              knight,
              reason:
                  'Every published position must keep the queued knight at its destination: $fen',
            );
            expect(board.pieceAt(dc.Square.fromName(intermediate)), isNull);
            expect(board.pieceAt(dc.Square.fromName(origin)), isNull);
          }
        }

        void expectOpponentPawn(String square) {
          expect(
            dc.Setup.parseFen(controller.fen).board
                .pieceAt(dc.Square.fromName(square)),
            dc.Piece(
              color: playerWhite ? dc.Side.black : dc.Side.white,
              role: dc.Role.pawn,
            ),
            reason: 'Opponent moves must still update the projected board',
          );
        }

        maia.reply(playerWhite ? 'e7e5' : 'e2e4');
        // Check updates synchronously recorded by the controller, including
        // transitions a settled-board assertion would never see.
        await tester.pumpAndSettle();
        expectProjected();
        expectOpponentPawn(playerWhite ? 'e5' : 'e4');
        final highlights = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((w) => w.painter)
            .whereType<PremoveHighlights>()
            .single;
        expect(highlights.squares, {
          dc.Square.fromName(intermediate): false,
          dc.Square.fromName(destination): true,
        });
        expect(
          savedGameMoves((await loadActiveSession())!),
          playerWhite ? ['e2e4', 'e7e5', 'g1f3'] : ['e2e4', 'g8f6'],
        );
        updates.clear();
        maia.reply(playerWhite ? 'd7d5' : 'd2d4');
        await tester.pumpAndSettle();
        expectProjected();
        expectOpponentPawn(playerWhite ? 'd5' : 'd4');
        expect(
          tester
              .widgetList<CustomPaint>(find.byType(CustomPaint))
              .map((w) => w.painter)
              .whereType<PremoveHighlights>(),
          isEmpty,
        );
        expect(
          savedGameMoves((await loadActiveSession())!),
          playerWhite
              ? ['e2e4', 'e7e5', 'g1f3', 'd7d5', 'f3g5']
              : ['e2e4', 'g8f6', 'd2d4', 'f6g4'],
        );
        controller.removeListener(record);
        await disposeGame(tester);
      },
    );
  }

  testWidgets('Maia mate reveals the real board and cancels projected moves', (
    tester,
  ) async {
    setImmediateMaiaPreferences({'multiplePremoves': true});
    final maia = ControlledMaia();
    await ActiveSessionStore.save(
      gameRecord(pgn: '1. f3 e5 2. g4 *', preset: 'unlimited'),
    );
    await tester.pumpWidget(
      MaterialApp(home: GamePage(maiaEvaluator: maia.call)),
    );
    await tester.pumpAndSettle();
    await tester.openRecentGame();
    await queueMove(tester, 'e2e4');
    await queueMove(tester, 'e4e5');
    maia.reply('d8h4');
    await tester.pumpAndSettle();
    expect(find.text('Black is victorious'), findsOneWidget);
    expect(find.byKey(const ValueKey('premove-queue')), findsNothing);
    expect(maia.requests, hasLength(1));
    final saved = (await loadActiveSession())!;
    expect(savedGameMoves(saved), ['f2f3', 'e7e5', 'g2g4', 'd8h4']);
    expect(boardOf(tester).controller.fen, savedGamePositions(saved).last);
    await disposeGame(tester);
  });

  for (final remaining in [99, 100, 101]) {
    for (final playerWhite in [false, true]) {
      testWidgets(
        '100ms penalty with $remaining ms, playerWhite=$playerWhite',
        (tester) async {
          setImmediateMaiaPreferences({
            'premovePenalty': true,
            'multiplePremoves': true,
          });
          final maia = ControlledMaia();
          await ActiveSessionStore.save(
            gameRecord(
              pgn: playerWhite ? '1. e4 *' : null,
              playerWhite: playerWhite,
              white: playerWhite ? remaining : 5000,
              black: playerWhite ? 5000 : remaining,
            ),
          );
          await tester.pumpWidget(
            MaterialApp(
              home: GamePage(
                maiaEvaluator: maia.call,
                clockFactory: () => TestClock(250),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.openRecentGame();
          await queueMove(tester, playerWhite ? 'g1f3' : 'g8f6');
          maia.reply(playerWhite ? 'e7e5' : 'e2e4');
          await tester.pumpAndSettle();
          final saved = (await loadActiveSession())!;
          final moves = savedGameMoves(saved);
          final history = saved['clockHistory'] as List;
          if (remaining <= 100) {
            expect(moves.length, playerWhite ? 2 : 1);
            expect(saved[playerWhite ? 'whiteMillis' : 'blackMillis'], 0);
            expect(saved['forcedResult'], playerWhite ? '0-1' : '1-0');
            expect(maia.requests.length, 1);
          } else {
            expect(moves.last, playerWhite ? 'g1f3' : 'g8f6');
            expect((history.last as List)[playerWhite ? 0 : 1], 2001);
            expect(saved['forcedResult'], isNull);
          }
          expect(find.byKey(const ValueKey('premove-queue')), findsNothing);
          await disposeGame(tester);
        },
      );
    }
  }

  testWidgets(
    'invalid next premove cancels dependants without penalty or increment',
    (tester) async {
      setImmediateMaiaPreferences({
        'premovePenalty': true,
        'multiplePremoves': true,
      });
      final maia = ControlledMaia();
      const fen = '4k3/8/8/8/8/3b4/P7/1N2K3 b - - 0 1';
      await ActiveSessionStore.save(
        gameRecord(pgn: AnalysisSession.fromFen(fen).pgn),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: GamePage(
            maiaEvaluator: maia.call,
            clockFactory: () => TestClock(17),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.openRecentGame();
      await queueMove(tester, 'b1c3');
      await queueMove(tester, 'c3d5');
      maia.reply('d3b1');
      await tester.pumpAndSettle();
      final saved = (await loadActiveSession())!;
      expect(savedGameMoves(saved), ['d3b1']);
      expect(saved['whiteMillis'], 4983);
      expect((saved['clockHistory'] as List).last, [5000, 5000]);
      expect(saved['forcedResult'], isNull);
      expect(find.byKey(const ValueKey('premove-queue')), findsNothing);
      expect(
        boardOf(tester).controller.fen,
        (playSan(dc.Chess.fromSetup(dc.Setup.parseFen(fen)), 'Bxb1')).fen,
      );
      await disposeGame(tester);
    },
  );

  testWidgets(
    'cancel restores actual position and single mode replaces the previous premove',
    (tester) async {
      for (final multiple in [true, false]) {
        setImmediateMaiaPreferences({'multiplePremoves': multiple});
        final maia = ControlledMaia();
        await ActiveSessionStore.save(
          gameRecord(playerWhite: false, preset: 'unlimited'),
        );
        await tester.pumpWidget(
          MaterialApp(home: GamePage(maiaEvaluator: maia.call)),
        );
        await tester.pumpAndSettle();
        await tester.openRecentGame();
        await queueMove(tester, 'g8f6');
        if (multiple) {
          await queueMove(tester, 'f6g4');
          await tester.tap(find.byKey(const ValueKey('cancel-premoves')));
          await tester.pumpAndSettle();
          expect(boardOf(tester).controller.fen, dc.kInitialFEN);
        } else {
          await queueMove(tester, 'b8c6');
        }
        maia.reply('e2e4');
        await tester.pumpAndSettle();
        expect(
          savedGameMoves((await loadActiveSession())!),
          multiple ? ['e2e4'] : ['e2e4', 'b8c6'],
        );
        await disposeGame(tester);
      }
    },
  );

  for (final completed in [false, true]) {
    testWidgets('tap and hold history controls, completed=$completed', (
      tester,
    ) async {
      final maia = ControlledMaia();
      final history = [
        [60000, 60000],
        [61900, 60000],
        [61900, 61700],
        [62800, 61700],
        [62800, 63000],
      ];
      final record = gameRecord(
        pgn: '1. e4 e5 2. Nf3 Nc6 ${completed ? '1-0' : '*'}',
        history: history,
        white: 61000,
        black: completed ? 0 : 63000,
        result: completed ? '1-0' : null,
      );
      await ActiveSessionStore.save(record);
      await tester.pumpWidget(
        MaterialApp(
          home: GamePage(
            maiaEvaluator: maia.call,
            clockFactory: () => TestClock(0),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.openRecentGame();
      if (completed) {
        Navigator.of(tester.element(find.byType(AlertDialog))).pop();
        await tester.pumpAndSettle();
      }
      final savedBefore = await loadActiveSession();
      final previous = find.byKey(const ValueKey('game-previous-move-button'));
      final next = find.byKey(const ValueKey('game-next-move-button'));
      String clock(String side) {
        final text = tester.widget<Text>(
          find.descendant(
            of: find.byKey(ValueKey('$side-clock')),
            matching: find.byType(Text),
          ),
        );
        return text.data ?? text.textSpan!.toPlainText();
      }

      if (completed) expect(clock('black'), '0:00.00');
      await tester.tap(previous);
      await tester.pumpAndSettle();
      expect(
        boardOf(tester).controller.fen,
        AnalysisSession.fromPgn('1. e4 e5 2. Nf3 *').positions.last,
      );
      if (completed) {
        expect(clock('white'), '1:02');
        expect(clock('black'), '1:01');
      }
      await tester.longPress(previous);
      await tester.pumpAndSettle();
      expect(boardOf(tester).controller.fen, dc.kInitialFEN);
      expect(tester.widget<InkResponse>(previous).onTap, isNull);
      expect(tester.widget<InkResponse>(previous).onLongPress, isNull);
      if (completed) {
        expect(clock('white'), '1:00');
        expect(clock('black'), '1:00');
      }
      await tester.tap(next);
      await tester.pumpAndSettle();
      if (completed) {
        expect(clock('white'), '1:01');
        expect(clock('black'), '1:00');
      }
      await tester.longPress(next);
      await tester.pumpAndSettle();
      expect(
        boardOf(tester).controller.fen,
        AnalysisSession.fromPgn(record['pgn']! as String).positions.last,
      );
      expect(tester.widget<InkResponse>(next).onLongPress, isNull);
      if (completed) {
        expect(clock('white'), '1:01');
        expect(clock('black'), '0:00.00');
      }
      expect(await loadActiveSession(), savedBefore);
      expect(maia.requests, isEmpty);
      await disposeGame(tester);
    });
  }

  testWidgets(
    'legacy history displays unknown, and annotation metadata survives game restore',
    (tester) async {
      const pgn =
          '[TimeControl "600+7"]\n[Event "Keep"]\n[Result "1-0"]\n\n'
          '{Intro} 1. e4 \$1 {Original [%clk 0:09:59.123]} (1. d4 {Variation}) e5 1-0';
      await ActiveSessionStore.save(
        gameRecord(
          pgn: pgn,
          result: '1-0',
          history: [
            null,
            [599123, 600000],
          ],
        ),
      );
      await tester.pumpWidget(const MaterialApp(home: GamePage()));
      await tester.pumpAndSettle();
      await tester.openRecentGame();
      Navigator.of(tester.element(find.byType(AlertDialog))).pop();
      await tester.pumpAndSettle();
      await tester.longPress(
        find.byKey(const ValueKey('game-previous-move-button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('—'), findsNWidgets(2));
      await tester.tap(find.byKey(const ValueKey('game-share-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy PGN'));
      await tester.pumpAndSettle();
      expect(copiedPgn, isNotNull);
      final parsed = dc.PgnGame.parsePgn(copiedPgn!);
      expect(parsed.headers['TimeControl'], '600+7');
      expect(parsed.comments, ['Intro']);
      expect(parsed.moves.children.first.data.nags, [1]);
      expect(copiedPgn, contains('Original [%clk 0:09:59.123]'));
      expect(copiedPgn, contains('Variation'));
      expect(RegExp(r'\[%clk ').allMatches(copiedPgn!).length, 1);
      await disposeGame(tester);
    },
  );
  testWidgets(
    'settings premove preferences persist and disabled premoves stay disabled',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: GamePage()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('home-settings-button')));
      await tester.pumpAndSettle();
      SwitchListTile setting(String name) =>
          tester.widget<SwitchListTile>(find.byKey(ValueKey(name)));
      expect(setting('premoves-setting').value, true);
      expect(setting('premove-penalty-setting').value, false);
      expect(setting('multiple-premoves-setting').value, false);
      setting('premove-penalty-setting').onChanged!(true);
      setting('multiple-premoves-setting').onChanged!(true);
      await tester.pumpAndSettle();
      await disposeGame(tester);
      await tester.pumpWidget(const MaterialApp(home: GamePage()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('home-settings-button')));
      await tester.pumpAndSettle();
      expect(setting('premove-penalty-setting').value, true);
      expect(setting('multiple-premoves-setting').value, true);
      setting('premoves-setting').onChanged!(false);
      await tester.pumpAndSettle();
      expect(setting('premove-penalty-setting').onChanged, isNull);
      await disposeGame(tester);
      final maia = ControlledMaia();
      await ActiveSessionStore.save(
        gameRecord(playerWhite: false, preset: 'unlimited'),
      );
      await tester.pumpWidget(
        MaterialApp(home: GamePage(maiaEvaluator: maia.call)),
      );
      await tester.pumpAndSettle();
      await tester.openRecentGame();
      expect(boardOf(tester).settings.enablePremoves, false);
      await queueMove(tester, 'g8f6');
      maia.reply('e2e4');
      await tester.pumpAndSettle();
      expect(savedGameMoves((await loadActiveSession())!), ['e2e4']);
      await disposeGame(tester);
    },
  );

  for (final ending in [
    ('checkmate', '1. f3 e5 2. g4 Qh4# 0-1', null),
    (
      'stalemate',
      '[FEN "7k/5Q2/6K1/8/8/8/8/8 b - - 0 1"]\n[SetUp "1"]\n1/2-1/2',
      null,
    ),
    ('resignation', '1. e4 e5 0-1', '0-1'),
    ('agreed draw', '1. e4 e5 1/2-1/2', '1/2-1/2'),
    ('timeout', '1. e4 e5 1-0', '1-0'),
  ]) {
    testWidgets(
      'new-game confirmation preserves completed ${ending.$1} on cancel',
      (tester) async {
        await ActiveSessionStore.save(
          gameRecord(pgn: ending.$2, result: ending.$3),
        );
        await tester.pumpWidget(const MaterialApp(home: GamePage()));
        await tester.pumpAndSettle();
        await tester.openRecentGame();
        Navigator.of(tester.element(find.byType(AlertDialog))).pop();
        await tester.pumpAndSettle();
        final before = await loadActiveSession();
        expect(find.byTooltip('New game'), findsOneWidget);
        expect(find.byTooltip('Reset'), findsNothing);
        await tester.tap(find.byKey(const ValueKey('new-game-button')));
        await tester.pumpAndSettle();
        expect(
          tester.widget<AlertDialog>(find.byType(AlertDialog)).title,
          isA<Text>().having((title) => title.data, 'title', 'New game'),
        );
        expect(
          find.text('Your completed game will remain in Recent Games.'),
          findsOneWidget,
        );
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(await loadActiveSession(), before);
        await tester.tap(find.byKey(const ValueKey('new-game-button')));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'New game'));
        await tester.pumpAndSettle();
        expect(savedGameMoves((await loadActiveSession())!), isEmpty);
        expect(find.byTooltip('Reset'), findsOneWidget);
        await disposeGame(tester);
      },
    );
  }

  for (final action in ['cancel', 'takeback', 'reset', 'restart', 'history']) {
    testWidgets('$action clears queued premoves and rejects a late old reply', (
      tester,
    ) async {
      setImmediateMaiaPreferences({
        'multiplePremoves': true,
        'premovePenalty': true,
      });
      final maia = ControlledMaia();
      await ActiveSessionStore.save(
        gameRecord(
          pgn: '1. e4 *',
          history: [
            [60000, 60000],
            [59876, 60000],
          ],
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: GamePage(
            maiaEvaluator: maia.call,
            clockFactory: () => TestClock(0),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.openRecentGame();
      await queueMove(tester, 'g1f3');
      await queueMove(tester, 'f3g5');
      if (action == 'cancel') {
        await tester.tap(find.byKey(const ValueKey('cancel-premoves')));
      } else if (action == 'history') {
        await tester.longPress(
          find.byKey(const ValueKey('game-previous-move-button')),
        );
      } else if (action == 'restart') {
        await disposeGame(tester);
        await tester.pumpWidget(
          MaterialApp(
            home: GamePage(
              maiaEvaluator: maia.call,
              clockFactory: () => TestClock(0),
            ),
          ),
        );
        await tester.openRecentGame();
      } else if (action == 'takeback') {
        await tester.tap(find.byKey(const ValueKey('game-actions-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Takeback'));
      } else {
        await tester.tap(find.byKey(const ValueKey('new-game-button')));
        await tester.pumpAndSettle();
        expect(
          find.text('This game will be permanently erased.'),
          findsOneWidget,
        );
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('premove-queue')), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('new-game-button')));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Reset'));
      }
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('premove-queue')), findsNothing);
      if (action == 'restart') {
        // Complete the request belonging to the removed widget, then the new one.
        final policy = Float32List(4352)..fillRange(0, 4352, -100);
        policy[MaiaEncoding.moveIndex('e7e5', true)] = 100;
        maia.requests.first.$2.complete(policy);
        await tester.pumpAndSettle();
      }
      maia.reply('e7e5');
      await tester.pumpAndSettle();
      final saved = (await loadActiveSession())!;
      expect(
        savedGameMoves(saved),
        ['cancel', 'restart', 'history'].contains(action)
            ? ['e2e4', 'e7e5']
            : [],
      );
      if (action == 'takeback') {
        expect(
          AnalysisSession.fromPgn(saved['pgn'] as String).uciMoves,
          isEmpty,
        );
        expect(
          NativeTree.fromJson(saved['tree'] as Map).root.children,
          isNotEmpty,
        );
        // This checkpoint must restore the actual starting position, not the unplayed line.
        await disposeGame(tester);
        await tester.pumpWidget(
          MaterialApp(home: GamePage(maiaEvaluator: maia.call)),
        );
        await tester.pumpAndSettle();
        await tester.openRecentGame();
        expect(boardOf(tester).controller.fen, dc.kInitialFEN);
      }
      await disposeGame(tester);
    });
  }

  for (final scenario in [
    ('castling', '4k3/p7/8/8/8/8/P7/4K2R b K - 0 1', 'a7a6', 'e1g1'),
    ('promotion', '4k3/P6p/8/8/8/8/8/4K3 b - - 0 1', 'h7h6', 'a7a8q'),
    ('underpromotion', '4k3/P6p/8/8/8/8/8/4K3 b - - 0 1', 'h7h6', 'a7a8n'),
    ('recapture', '4k3/8/8/8/8/3B4/4Pr2/4K3 b - - 0 1', 'f2e2', 'd3e2'),
    ('en passant', '4k3/3p4/8/4P3/8/8/8/4K3 b - - 0 1', 'd7d5', 'e5d6'),
  ]) {
    testWidgets(
      'queued ${scenario.$1} is validated and committed with one charge',
      (tester) async {
        setImmediateMaiaPreferences({
          'multiplePremoves': true,
          'premovePenalty': true,
        });
        final maia = ControlledMaia();
        await ActiveSessionStore.save(
          gameRecord(pgn: AnalysisSession.fromFen(scenario.$2).pgn),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: GamePage(
              maiaEvaluator: maia.call,
              clockFactory: () => TestClock(17),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.openRecentGame();
        if (scenario.$1 == 'underpromotion') {
          boardOf(tester).controller.premove = dc.NormalMove.fromUci(
            scenario.$4,
          );
          await flush(tester);
        } else {
          await queueMove(tester, scenario.$4);
        }
        maia.reply(scenario.$3);
        await tester.pumpAndSettle();
        final saved = (await loadActiveSession())!;
        expect(savedGameMoves(saved), [scenario.$3, scenario.$4]);
        expect((saved['clockHistory'] as List).last, [6900, 5000]);
        await disposeGame(tester);
      },
    );
  }
  for (final draw in [false, true]) {
    testWidgets(
      'final clocks freeze at ${draw ? 'draw agreement' : 'resignation'}',
      (tester) async {
        final clock = TestClock(0);
        final maia = ControlledMaia();
        const fen = '4k3/pp6/8/8/8/8/PP6/4K3 w - - 0 1';
        await ActiveSessionStore.save(
          gameRecord(
            pgn: '[SetUp "1"]\n[FEN "$fen"]\n\n1. a3 a6 *',
            history: [
              [5000, 5000],
              [5000, 5000],
              [5000, 5000],
            ],
          ),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: GamePage(
              clockFactory: () => clock,
              maiaEvaluator: maia.call,
              drawEvaluator: (_) async => const StockfishReview(0, 'a2a3'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.openRecentGame();
        await queueMove(tester, 'a3a4');
        await tester.pumpAndSettle();
        maia.reply('a6a5');
        await tester.pumpAndSettle();
        clock.milliseconds = 1234;
        if (draw) {
          await tester.tap(find.byKey(const ValueKey('game-actions-menu')));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Offer draw'));
          await tester.pumpAndSettle();
          await tester.tap(find.widgetWithText(FilledButton, 'Offer draw'));
        } else {
          await tester.tap(find.byKey(const ValueKey('quick-resign-button')));
          await tester.pumpAndSettle();
          await tester.tap(find.widgetWithText(FilledButton, 'Resign'));
        }
        await tester.pumpAndSettle();
        final saved = (await loadActiveSession())!;
        expect(saved['whiteMillis'], 3766);
        expect(saved['blackMillis'], 7000);
        expect(saved['clockHistory'], [
          [5000, 5000],
          [5000, 5000],
          [5000, 5000],
          [5000, 5000],
          [5000, 7000],
        ]);
        clock.milliseconds = 4999;
        await tester.pump(const Duration(seconds: 1));
        expect(
          tester
              .widget<Text>(
                find.descendant(
                  of: find.byKey(const ValueKey('white-clock')),
                  matching: find.byType(Text),
                ),
              )
              .textSpan!
              .toPlainText(),
          '0:03.7',
        );
        await disposeGame(tester);
      },
    );
  }

  testWidgets(
    'timed takeback replaces mainline clocks and retains existing branch notes',
    (_) async {
      final maia = ControlledMaia();
      const pgn = '1. e4 e5 2. Nf3 {Keep knight note} Nc6 *';
      final controller = GameController(
        maiaEvaluator: maia.call,
        clockFactory: () => TestClock(17),
      );
      await controller.restoreGameRecord(
        Map<String, dynamic>.from(
          gameRecord(
            pgn: pgn,
            history: [
              [60000, 60000],
              [61001, 60000],
              [61001, 61002],
              [62003, 61002],
              [62003, 62004],
            ],
          ),
        ),
      );
      await controller.takeBack();
      await controller.commitHumanMove('f1c4');
      await controller.saveGame();
      final saved = (await loadActiveSession())!;
      final parsed = dc.PgnGame.parsePgn(saved['pgn'] as String);
      final moves = parsed.moves.mainline().toList();
      expect(moves.map((move) => move.san), ['e4', 'e5', 'Bc4']);
      expect(moves.last.comments, ['[%clk 0:00:05]']);
      expect(saved['pgn'], contains('Keep knight note'));
      final branches = TreeFixture.parseTree(saved['pgn'] as String)
          .single
          .children;
      expect(branches.single.sanMoves, ['Nf3', 'Nc6']);
      expect(
        branches.single.annotations.any(
          (note) => note.toString().contains('[%clk'),
        ),
        false,
      );
      expect((saved['clockHistory'] as List).length, 4);
      controller.dispose();
    },
  );

  testWidgets(
    'restored timed takeback removes clock tags from the abandoned branch',
    (tester) async {
      const pgn =
          '[TimeControl "60+2"]\n\n'
          '1. e4 {[%clk 0:01:01.001]} e5 {[%clk 0:01:01.002]} '
          '2. Nf3 \$1 {Keep knight note [%clk 0:01:02.003]} '
          'Nc6 {[%clk 0:01:02.004]} *';
      await ActiveSessionStore.save(
        gameRecord(
          pgn: pgn,
          history: [
            [60000, 60000],
            [61001, 60000],
            [61001, 61002],
            [62003, 61002],
            [62003, 62004],
          ],
        ),
      );
      await tester.pumpWidget(const MaterialApp(home: GamePage()));
      await tester.pumpAndSettle();
      await tester.openRecentGame();
      await tester.tap(find.byKey(const ValueKey('game-actions-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Takeback'));
      await tester.pumpAndSettle();

      final saved = (await loadActiveSession())!;
      final exported = saved['pgn'] as String;
      expect(RegExp(r'\[%clk ').allMatches(exported).length, 2);
      expect(AnalysisSession.fromPgn(exported).uciMoves, ['e2e4', 'e7e5']);
      final native = NativeTree.fromJson(saved['tree'] as Map);
      expect(
        native.root.nodeAt(native.playedPath).children.single.sanMove.san,
        'Nf3',
      );
      expect(exported, contains('Keep knight note'));
      expect(exported, contains(r'$1'));
      final branch = fixtureJson(saved)
          .map(
            (item) => LegacyVariation.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .singleWhere((line) => line.basePly == 2);
      expect(branch.sanMoves, ['Nf3', 'Nc6']);
      expect(branch.annotations.first['nags'], [1]);
      expect(branch.annotations.first['comments'], ['Keep knight note']);
      expect(branch.annotations.toString(), isNot(contains('[%clk')));
      await disposeGame(tester);
      await tester.pumpWidget(const MaterialApp(home: GamePage()));
      await tester.pumpAndSettle();
      await tester.openRecentGame();
      expect(
        boardOf(tester).controller.fen,
        AnalysisSession.fromPgn('1. e4 e5 *').positions.last,
      );
      final maia = ControlledMaia();
      await disposeGame(tester);
      await tester.pumpWidget(
        MaterialApp(home: GamePage(maiaEvaluator: maia.call)),
      );
      await tester.pumpAndSettle();
      await tester.openRecentGame();
      boardOf(tester).onMove!(dc.NormalMove.fromUci('f1c4'));
      await tester.pumpAndSettle();
      final continued = (await loadActiveSession())!['pgn'] as String;
      // The native root owns author prose. Played-PGN summaries are generated
      // export descriptions and must not be imported back as author comments.
      expect(continued, isNot(contains('Unplayed takeback line after ply 2')));
      expect(continued, isNot(contains('Analysis after ply 2')));
      expect(RegExp('Keep knight note').allMatches(continued), hasLength(1));
      expect(TreeFixture.parseTree(continued).single.children.single.sanMoves, [
        'Nf3',
        'Nc6',
      ]);
      await disposeGame(tester);
    },
  );

  testWidgets(
    'mating premove clears later moves without requesting another reply',
    (tester) async {
      setImmediateMaiaPreferences({
        'multiplePremoves': true,
        'premovePenalty': true,
      });
      final maia = ControlledMaia();
      const fen = '8/8/8/8/8/6k1/P3r3/4R1K1 w - - 0 1';
      await ActiveSessionStore.save(
        gameRecord(pgn: AnalysisSession.fromFen(fen).pgn, playerWhite: false),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: GamePage(
            maiaEvaluator: maia.call,
            clockFactory: () => TestClock(17),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.openRecentGame();
      await queueMove(tester, 'e2e1');
      await queueMove(tester, 'e1e2');
      maia.reply('a2a3');
      await tester.pumpAndSettle();
      expect(find.text('Black is victorious'), findsOneWidget);
      expect(savedGameMoves((await loadActiveSession())!), ['a2a3', 'e2e1']);
      expect(find.byKey(const ValueKey('premove-queue')), findsNothing);
      expect(maia.requests.length, 1);
      await disposeGame(tester);
    },
  );

  for (final remaining in [99, 100, 101]) {
    testWidgets('premove penalty without increment, $remaining ms remains', (
      tester,
    ) async {
      setImmediateMaiaPreferences({'premovePenalty': true});
      final maia = ControlledMaia();
      await ActiveSessionStore.save(
        gameRecord(playerWhite: false, preset: 'bullet', black: remaining),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: GamePage(
            maiaEvaluator: maia.call,
            clockFactory: () => TestClock(17),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.openRecentGame();
      await queueMove(tester, 'g8f6');
      maia.reply('e2e4');
      await tester.pumpAndSettle();
      final saved = (await loadActiveSession())!;
      expect(saved['blackMillis'], remaining <= 100 ? 0 : 1);
      expect(
        savedGameMoves(saved),
        remaining <= 100 ? ['e2e4'] : ['e2e4', 'g8f6'],
      );
      await disposeGame(tester);
    });
  }

  testWidgets('single premove accepts the king-to-rook castling gesture', (
    tester,
  ) async {
    final maia = ControlledMaia();
    const fen = '4k3/p7/8/8/8/8/P7/4K2R b K - 0 1';
    await ActiveSessionStore.save(
      gameRecord(pgn: AnalysisSession.fromFen(fen).pgn, preset: 'unlimited'),
    );
    await tester.pumpWidget(
      MaterialApp(home: GamePage(maiaEvaluator: maia.call)),
    );
    await tester.pumpAndSettle();
    await tester.openRecentGame();
    await queueMove(tester, 'e1h1');
    maia.reply('a7a6');
    await tester.pumpAndSettle();
    expect(savedGameMoves((await loadActiveSession())!), ['a7a6', 'e1g1']);
    await disposeGame(tester);
  });
  testWidgets(
    'completed history never starts the clock and Chessnut never queues premoves',
    (tester) async {
      final clocks = <TestClock>[];
      await ActiveSessionStore.save(
        gameRecord(pgn: '1. e4 e5 1-0', result: '1-0'),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: GamePage(
            clockFactory: () {
              final clock = TestClock(0);
              clocks.add(clock);
              return clock;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.openRecentGame();
      Navigator.of(tester.element(find.byType(AlertDialog))).pop();
      await tester.pumpAndSettle();
      await tester.longPress(
        find.byKey(const ValueKey('game-previous-move-button')),
      );
      await tester.pumpAndSettle();
      await tester.longPress(
        find.byKey(const ValueKey('game-next-move-button')),
      );
      await tester.pumpAndSettle();
      expect(clocks, hasLength(1));
      expect(clocks.single.isRunning, isFalse);
      await disposeGame(tester);
      setImmediateMaiaPreferences({
        'multiplePremoves': true,
        'premovePenalty': true,
      });
      final transport = SimulatedElectronicBoard();
      await ActiveSessionStore.save({
        ...gameRecord(pgn: '1. e4 *', preset: 'unlimited'),
        'electronicBoard': 'chessnut-go',
      });
      await tester.pumpWidget(
        MaterialApp(home: GamePage(electronicBoardTransport: transport)),
      );
      await tester.pumpAndSettle();
      await tester.openRecentGame();
      expect(boardOf(tester).controller.interactive, false);
      boardOf(tester).controller.premove = dc.NormalMove.fromUci('g1f3');
      await flush(tester);
      expect(find.byKey(const ValueKey('premove-queue')), findsNothing);
      expect(boardOf(tester).controller.premove, isNull);
      await disposeGame(tester);
      await transport.close();
    },
  );
  testWidgets(
    'dragging a projected piece appends a premove without resizing the board',
    (tester) async {
      setImmediateMaiaPreferences({'multiplePremoves': true});
      final maia = ControlledMaia();
      await ActiveSessionStore.save(
        gameRecord(playerWhite: false, preset: 'unlimited'),
      );
      await tester.pumpWidget(
        MaterialApp(home: GamePage(maiaEvaluator: maia.call)),
      );
      await tester.pumpAndSettle();
      await tester.openRecentGame();
      final boardSize = tester.getSize(
        find.byKey(const ValueKey('game-board')),
      );
      for (final (from, to) in [('g8', 'f6'), ('f6', 'g4')]) {
        final origin = squareCenter(tester, from);
        await tester.dragFrom(origin, squareCenter(tester, to) - origin);
        await tester.pumpAndSettle();
        expect(
          tester.getSize(find.byKey(const ValueKey('game-board'))),
          boardSize,
        );
      }
      expect(find.textContaining('1. g8–f6  2. f6–g4'), findsOneWidget);
      maia.reply('e2e4');
      await tester.pumpAndSettle();
      expect(savedGameMoves((await loadActiveSession())!), ['e2e4', 'g8f6']);
      expect(find.textContaining('1. f6–g4'), findsOneWidget);
      await disposeGame(tester);
    },
  );
  testWidgets(
    'legacy takeback without snapshots preserves both current clocks',
    (_) async {
      final maia = ControlledMaia();
      final controller = GameController(
        maiaEvaluator: maia.call,
        clockFactory: () => TestClock(17),
      );
      await controller.restoreGameRecord(
        Map<String, dynamic>.from(
          gameRecord(pgn: '1. e4 *', white: 7000, black: 9000),
        ),
      );
      await controller.takeBack();
      await controller.saveGame();
      final saved = (await loadActiveSession())!;
      // Undo preserves the saved readings without activating either clock.
      expect(saved['whiteMillis'], 7000);
      expect(saved['blackMillis'], 9000);
      expect(saved['clockHistory'], [null]);
      expect(saved['pgn'], isNot(contains('[%clk')));
      controller.dispose();
    },
  );
}
