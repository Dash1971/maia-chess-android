import 'fixtures/saved_game.dart';

import 'dart:convert';
import 'dart:io';

import 'package:chessground/chessground.dart' as cg;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/saved_games_db.dart';

import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/launch_game.dart';
import 'fixtures/widget_actions.dart';
import 'unsafe_position_test.dart' show reportedBoard;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final engineCalls = <String>[];
  setUp(() {
    engineCalls.clear();
    SharedPreferences.setMockInitialValues({'sentinelSetting': 'keep'});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, (call) async {
          if (call.method == 'predict') engineCalls.add(call.method);
          return null;
        });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, null);
  });

  for (final source in ['game', 'review']) {
    testWidgets(
      'startup archives $source once and waits for Recent selection',
      (tester) async {
        final game = {
          ...gameRecord(
            pgn: '[Date "2020.02.29"]\n\n1. e4 e5 *',
            white: 61000,
            black: 52000,
          ),
          'recentState': 'active',
          'clockPaused': false,
        };
        await ActiveSessionStore.save(
          source == 'review'
              ? {
                  'type': 'review',
                  'activeGame': game,
                  'session': AnalysisSession.fromPgn('1. d4 *').toJson(),
                }
              : game,
        );
        for (var launch = 0; launch < 2; launch++) {
          await tester.pumpWidgetAndSettle(
            MaiaChessApp(preferences: await SharedPreferences.getInstance()),
          );
          expect(find.byKey(const ValueKey('home-start-game')), findsOneWidget);
          expect(find.byType(cg.Chessboard), findsNothing);
          expect(engineCalls, isEmpty);
          expect(await loadActiveSession(), isNull);
          final saved = (await ActiveSessionStore.recent()).single;
          expect(saved.isIncomplete, isTrue);
          expect(savedGamePgn(saved.data), savedGamePgn(game));
          expect(saved.data['whiteMillis'], 61000);
          expect(saved.data['blackMillis'], 52000);
          expect(saved.data['clockPaused'], isTrue);
          expect(saved.history.playedOn, '2020-02-29');
          if (launch == 0) {
            await tester.pumpWidgetAndSettle(const SizedBox.shrink());
          }
        }
        await tester.openRecentGame();
        expect(find.byKey(const ValueKey('game-board')), findsOneWidget);
        expect(
          boardOf(tester).controller.fen,
          AnalysisSession.fromPgn('1. e4 e5 *').positions.last,
        );
        expect(
          (await SharedPreferences.getInstance()).getString('sentinelSetting'),
          'keep',
        );
        await tester.pumpWidgetAndSettle(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'startup drops an old Analysis checkpoint without opening its position',
    (tester) async {
      final saved = {
        'type': 'analysis',
        'session': AnalysisSession.start().toJson(),
        // This is rejected only if the user actually tries to open the position.
        'currentFen': '$reportedBoard w KQkq - 0 1',
      };
      await ActiveSessionStore.save(saved);
      await tester.pumpWidgetAndSettle(
        MaiaChessApp(preferences: await SharedPreferences.getInstance()),
      );
      expect(find.byKey(const ValueKey('home-start-game')), findsOneWidget);
      expect(find.byType(AnalysisBoardPage), findsNothing);
      expect(await loadActiveSession(), isNull);
      expect(engineCalls, isEmpty);
      expect(await ActiveSessionStore.recent(), isEmpty);
      await tester.pumpWidgetAndSettle(const SizedBox.shrink());
    },
  );
  for (final (name, pgn, tree, variations) in [
    ('bare', '*', null, null),
    ('note', '{Keep this note} *', null, null),
    ('semicolon note', ';Keep this explanation\n*', null, null),
    (
      'unplayed branch',
      '*',
      {'version': 2, 'pgn': '1. e4 *', 'playedPath': <int>[]},
      null,
    ),
    (
      'legacy branch',
      '*',
      null,
      [
        {
          'basePly': 0,
          'baseFen': 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
          'sanMoves': ['e4'],
        },
      ],
    ),
    (
      'custom position',
      '[SetUp "1"]\n[FEN "7k/8/8/8/8/3Q4/8/4K3 w - - 0 1"]\n\n*',
      null,
      null,
    ),
  ]) {
    testWidgets('startup archives an unplayed ordinary game: $name', (
      tester,
    ) async {
      await ActiveSessionStore.save({
        ...gameRecord(pgn: pgn),
        'tree': ?tree,
        'variations': ?variations,
      });
      await tester.pumpWidgetAndSettle(
        MaiaChessApp(preferences: await SharedPreferences.getInstance()),
      );
      expect(await loadActiveSession(), isNull);
      final saved = (await ActiveSessionStore.recent()).single;
      expect(saved.isIncomplete, isTrue);
      if (tree == null) expect(savedGamePgn(saved.data), pgn);
      if (tree != null) expect(saved.data['tree'], tree);
      if (tree != null) expect(savedGameMoves(saved.data), isEmpty);
      if (variations != null) expect(saved.data['variations'], variations);
      expect(find.byKey(const ValueKey('home-start-game')), findsOneWidget);
      await tester.pumpWidgetAndSettle(const SizedBox.shrink());
    });
  }

  testWidgets('an initial-position continuation remains in Recent', (
    tester,
  ) async {
    await ActiveSessionStore.save({
      ...gameRecord(),
      'startingFen': 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
    });
    await tester.pumpWidgetAndSettle(
      MaiaChessApp(preferences: await SharedPreferences.getInstance()),
    );
    expect(await ActiveSessionStore.recent(), hasLength(1));
    await tester.pumpWidgetAndSettle(const SizedBox.shrink());
  });

  testWidgets(
    'failed startup archive keeps the original until the next launch',
    (tester) async {
      await ActiveSessionStore.save(
        gameRecord(pgn: '1. e4 e5 *', white: 61000, black: 52000),
      );
      final store = await ActiveSessionStore.repository;
      final active = File('${store.directory.path}/active.json');
      final before = await active.readAsBytes();
      final id = (jsonDecode(await active.readAsString()) as Map)['id'];
      await blockSavedGameWrites(store);
      await tester.pumpWidgetAndSettle(
        MaiaChessApp(preferences: await SharedPreferences.getInstance()),
      );
      expect(
        find.text('Could not access saved-game storage. Please try again.'),
        findsOneWidget,
      );
      expect(find.text('Retry'), findsOneWidget);
      expect(await active.readAsBytes(), before);
      expect(find.byType(cg.Chessboard), findsNothing);
      await tester.pumpWidgetAndSettle(const SizedBox.shrink());
      await allowSavedGameWrites(store);
      ActiveSessionStore.setTestRepository(
        SessionRepository.forTesting(store.directory, inMemory: true),
      );
      await tester.pumpWidgetAndSettle(
        MaiaChessApp(preferences: await SharedPreferences.getInstance()),
      );
      expect(await loadActiveSession(), isNull);
      final game = (await ActiveSessionStore.recent()).single;
      expect(game.id, id);
      expect(game.data['whiteMillis'], 61000);
      expect(game.data['blackMillis'], 52000);
      expect(
        find.text('Could not access saved-game storage. Please try again.'),
        findsNothing,
      );
      await tester.pumpWidgetAndSettle(const SizedBox.shrink());
    },
  );

  testWidgets('an invalid selected game reports a simple open error', (
    tester,
  ) async {
    await ActiveSessionStore.save({
      ...gameRecord(pgn: '1. e4 e5 *'),
      'whiteMillis': 'invalid',
    });
    final id = (await ActiveSessionStore.recent()).single.id;
    await tester.pumpWidgetAndSettle(
      MaiaChessApp(preferences: await SharedPreferences.getInstance()),
    );
    await tester.ensureVisible(find.byKey(const ValueKey('home-recent-games')));
    await tester.tapAndSettle(find.byKey(const ValueKey('home-recent-games')));
    await tester.tapAndSettle(find.byKey(ValueKey('recent-game-$id')));
    expect(
      find.text('Could not open saved game. Please try again.'),
      findsOneWidget,
    );
    expect(
      find.text('Could not access saved-game storage. Please try again.'),
      findsNothing,
    );
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('home-start-game')))
          .onPressed,
      isNotNull,
    );
    await tester.pumpWidgetAndSettle(const SizedBox.shrink());
  });
}
