import 'fixtures/saved_game.dart';
import 'fixtures/view.dart';

import 'package:dartchess/dartchess.dart' as dc;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/launch_game.dart';
import 'fixtures/widget_actions.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ActiveSessionStore.clear();
    messenger.setMockMethodCallHandler(maiaEngineChannel, (_) async => null);
  });
  tearDown(() async {
    await ActiveSessionStore.clear();
    messenger.setMockMethodCallHandler(maiaEngineChannel, null);
  });

  void largeScreen(WidgetTester tester) {
    setTestView(tester, const Size(1000, 1400));
  }

  void expectRange(Slider slider) {
    expect(slider.min, 600);
    expect(slider.max, 2600);
    expect(slider.divisions, 20);
  }

  Future<void> openSettings(WidgetTester tester) async {
    await tester.tapAndSettle(
      find.byKey(const ValueKey('home-settings-button')),
    );
    if (find.byKey(const ValueKey('adaptive-settings')).evaluate().isNotEmpty) {
      await tester.tapAndSettle(
        find.byKey(
          ValueKey('settings-category-${Icons.analytics_outlined.codePoint}'),
        ),
      );
    }
  }

  Slider ratingSlider(WidgetTester tester, String label) =>
      tester.widget<Slider>(
        find.descendant(
          of: find.ancestor(
            of: find.text(label),
            matching: find.byType(ListTile),
          ),
          matching: find.byType(Slider),
        ),
      );

  testWidgets('2600 reaches both analysis engines through the real channel', (
    tester,
  ) async {
    largeScreen(tester);
    final received = <int>[];
    messenger.setMockMethodCallHandler(maiaEngineChannel, (call) async {
      if (call.method == 'predict') {
        final arguments = Map<Object?, Object?>.from(call.arguments as Map);
        received.add(arguments['selfElo'] as int);
        expect(arguments['opponentElo'], arguments['selfElo']);
        return Float32List(4352);
      }
      return null;
    });
    await tester.pumpWidgetAndSettle(
      MaterialApp(
        home: ReviewPage(
          source: NativeTree.fromPgn('*'),
          playerIsWhite: true,

          onHome: () => true,
          maiaElo: 2600,
          secondMaiaElo: 2600,
          stockfishAnalyzer: StockfishAnalyzer.withFactory(
            () async => throw StateError('No native Stockfish in widget test'),
          ),
        ),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(received, [2600, 2600]);
    await tester.pumpWidgetAndSettle(const SizedBox.shrink());
    for (final startingRating in [500, 2600, 5000]) {
      final received = <int>[];
      SharedPreferences.setMockInitialValues({'humanTiming': false});
      messenger.setMockMethodCallHandler(maiaEngineChannel, (call) async {
        if (call.method == 'predict') {
          received.add((call.arguments as Map)['selfElo'] as int);
          expect((call.arguments as Map)['opponentElo'], received.last);
          return Float32List(4352);
        }
        return null;
      });
      await tester.pumpWidgetAndSettle(
        MaterialApp(
          home: GamePage(
            startingFen: dc.kInitialFEN,
            startingSide: PlayerSide.black,
            startingElo: startingRating,
          ),
        ),
      );
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(received, [normalizeMaiaRating(startingRating)]);
      expect(
        (await loadActiveSession())?['elo'],
        normalizeMaiaRating(startingRating),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidgetAndSettle(const SizedBox.shrink());
    }
  });

  for (final rating in [500, 600, 650, 1600, 2400, 2500, 2600]) {
    testWidgets('all saved ratings $rating reload and legacy 500 migrates', (
      tester,
    ) async {
      largeScreen(tester);
      SharedPreferences.setMockInitialValues({
        maiaPlayEloPreferenceKey: rating,
        'analysisElo': rating,
        secondMaiaEloPreferenceKey: rating,
        secondMaiaEnabledPreferenceKey: true,
      });
      final expected = rating == 500 ? 600 : rating;
      for (var restart = 0; restart < 2; restart++) {
        await tester.pumpWidgetAndSettle(const MaterialApp(home: GamePage()));
        expect(find.text('Maia rating · $expected'), findsOneWidget);
        final play = tester.widget<Slider>(find.byType(Slider).first);
        expectRange(play);
        expect(play.value, expected);
        await openSettings(tester);
        for (final label in [
          'Maia analysis rating: $expected',
          'Second Maia analysis rating: $expected',
        ]) {
          expectRange(ratingSlider(tester, label));
          expect(ratingSlider(tester, label).value, expected);
        }
        final preferences = await SharedPreferences.getInstance();
        for (final key in [
          maiaPlayEloPreferenceKey,
          'analysisElo',
          secondMaiaEloPreferenceKey,
        ]) {
          expect(preferences.getInt(key), expected);
        }
        await tester.pumpWidgetAndSettle(const SizedBox.shrink());
      }
    });
  }

  for (final invalid in <Object>['2600', 2600.0, 500.0, true, 400, 550, 2700]) {
    testWidgets('invalid rating $invalid resets without slider exceptions', (
      tester,
    ) async {
      largeScreen(tester);
      SharedPreferences.setMockInitialValues({
        maiaPlayEloPreferenceKey: invalid,
        'analysisElo': invalid,
        secondMaiaEloPreferenceKey: invalid,
        secondMaiaEnabledPreferenceKey: true,
      });
      await tester.pumpWidgetAndSettle(const MaterialApp(home: GamePage()));
      expect(find.text('Maia rating · 1500'), findsOneWidget);
      await openSettings(tester);
      expect(find.text('Maia analysis rating: 1500'), findsOneWidget);
      expect(find.text('Second Maia analysis rating: 2600'), findsOneWidget);
      final preferences = await SharedPreferences.getInstance();
      for (final key in [
        maiaPlayEloPreferenceKey,
        'analysisElo',
        secondMaiaEloPreferenceKey,
      ]) {
        expect(preferences.containsKey(key), isFalse);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Play and both analysis sliders persist the new upper endpoint', (
    tester,
  ) async {
    largeScreen(tester);
    SharedPreferences.setMockInitialValues({
      secondMaiaEnabledPreferenceKey: true,
    });
    await tester.pumpWidgetAndSettle(const MaterialApp(home: GamePage()));
    final play = tester.widget<Slider>(find.byType(Slider).first);
    play.onChanged!(2600);
    play.onChangeEnd!(2600);
    await tester.pumpAndSettle();
    await openSettings(tester);
    for (final label in [
      'Maia analysis rating: 1500',
      'Second Maia analysis rating: 2600',
    ]) {
      final slider = ratingSlider(tester, label);
      slider.onChanged!(2600);
      slider.onChangeEnd!(2600);
      await tester.pumpAndSettle();
    }
    await tester.pumpWidgetAndSettle(const SizedBox.shrink());
    await tester.pumpWidgetAndSettle(const MaterialApp(home: GamePage()));
    expect(find.text('Maia rating · 2600'), findsOneWidget);
    await openSettings(tester);
    expect(find.text('Maia analysis rating: 2600'), findsOneWidget);
    expect(find.text('Second Maia analysis rating: 2600'), findsOneWidget);
  });

  for (final rating in [500, 2600]) {
    testWidgets('Continue defaults $rating migrate and upper endpoint starts', (
      tester,
    ) async {
      largeScreen(tester);
      SharedPreferences.setMockInitialValues({
        maiaPlayEloPreferenceKey: rating,
      });
      await tester.pumpWidgetAndSettle(
        MaterialApp(
          home: AnalysisBoardPage(
            initialSession: AnalysisSession.fromFen(dc.kInitialFEN),
            maiaElo: 1600,
            evaluator: (_) async => const StockfishReview(0, 'e2e4'),
            maiaEvaluator: (_, _) async => null,
          ),
        ),
      );
      await tester.tapAndSettle(
        find.byKey(const ValueKey('analysis-actions-menu')),
      );
      await tester.ensureVisible(find.text('Continue from here'));
      await tester.tapAndSettle(find.text('Continue from here'));
      final slider = tester.widget<Slider>(
        find.byKey(const ValueKey('continuation-rating')),
      );
      expectRange(slider);
      expect(slider.value, rating == 500 ? 600 : 2600);
      slider.onChanged!(2600);
      await tester.pump();
      await tester.tapAndSettle(
        find.byKey(const ValueKey('continuation-start-game')),
      );
      expect(tester.widget<GamePage>(find.byType(GamePage)).startingElo, 2600);
      expect((await loadActiveSession())?['elo'], 2600);
      expect(
        (await SharedPreferences.getInstance()).getInt(
          maiaPlayEloPreferenceKey,
        ),
        rating == 500 ? 600 : 2600,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidgetAndSettle(const SizedBox.shrink());
    });
  }

  testWidgets('legacy active-game rating stays 500 until a new game starts', (
    tester,
  ) async {
    largeScreen(tester);
    SharedPreferences.setMockInitialValues({maiaPlayEloPreferenceKey: 500});
    await ActiveSessionStore.save({
      ...gameRecord(preset: 'unlimited'),
      'elo': 500,
      'pgn': '[White "Player"]\n[Black "Maia-3 79M (500)"]\n[Result "*"]\n\n1. e4 e5 *',
    });
    await tester.pumpWidgetAndSettle(const MaterialApp(home: GamePage()));
    await tester.openRecentGame();
    final legacy = (await loadActiveSession())!;
    final legacyId = (await ActiveSessionStore.recent()).single.id;
    expect(legacy['elo'], 500);
    expect(
      (await SharedPreferences.getInstance()).getInt(maiaPlayEloPreferenceKey),
      600,
    );
    await tester.tapAndSettle(find.byKey(const ValueKey('game-home-button')));
    expect(find.text('Leave current game?'), findsOneWidget);
    await tester.tapAndSettle(find.widgetWithText(FilledButton, 'Continue'));
    expect(find.text('Maia rating · 600'), findsOneWidget);
    expectRange(tester.widget<Slider>(find.byType(Slider).first));
    final retained = (await loadActiveSession())!;
    expect(retained['elo'], 500);
    expect(retained['pgn'], legacy['pgn']);
    expect(retained['recentState'], 'incomplete');
    expect((await ActiveSessionStore.recent()).single.id, legacyId);
    await openSettings(tester);
    expect(await loadActiveSession(), retained);
    await tester.tapAndSettle(
      find.byKey(const ValueKey('settings-back-button')),
    );
    await tester.tapAndSettle(find.text('Play'));
    expect((await loadActiveSession())?['elo'], 600);
    expect((await loadActiveSession())?['pgn'], contains('Maia-3 79M (600)'));
    expect(tester.takeException(), isNull);
  });
}
