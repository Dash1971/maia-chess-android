import 'fixtures/saved_game.dart';
import 'fixtures/view.dart';

import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:maia_chess/src/lichess/widgets/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/widget_actions.dart';

void main() {
  test('natural result is derived from a checkmated board', () {
    dc.Position game = dc.Chess.fromSetup(
      dc.Setup.parseFen('8/8/8/8/8/6k1/4r3/4R1K1 b - - 0 1'),
    );
    game = playSan(game, 'Rxe1#');
    expect(game.isCheckmate, isTrue);
    expect(naturalGameResult(game), '0-1');
  });

  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ActiveSessionStore.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, (_) async => null);
  });

  tearDown(() async {
    await ActiveSessionStore.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, null);
  });

  test('material phase uses the documented endgame boundary', () {
    expect(maiaMaterialPhase(dc.kInitialFEN), 24);
    expect(maiaMaterialPhase('8/8/8/8/8/8/R6r/K6k w - - 0 1'), 4);
    expect(maiaMaterialPhase('7q/8/8/8/8/8/Q7/K6k w - - 0 1'), 8);
    expect(maiaMaterialPhase('6nq/8/8/8/8/8/QN6/K6k w - - 0 1'), 10);
    expect(isMaiaDrawOfferEndgame('7q/8/8/8/8/8/Q7/K6k w - - 0 1'), isTrue);
    expect(isMaiaDrawOfferEndgame('6nq/8/8/8/8/8/QN6/K6k w - - 0 1'), isFalse);
  });

  test('Maia accepts equality or worse and declines a real advantage', () {
    const endgame = '8/8/8/8/8/7k/R7/K7 w - - 0 1';
    expect(
      shouldMaiaAcceptDraw(
        fen: endgame,
        maiaIsWhite: false,
        whiteEvaluation: -30,
      ),
      isTrue,
    );
    expect(
      shouldMaiaAcceptDraw(
        fen: endgame,
        maiaIsWhite: false,
        whiteEvaluation: -31,
      ),
      isFalse,
    );
    expect(
      shouldMaiaAcceptDraw(
        fen: endgame,
        maiaIsWhite: false,
        whiteEvaluation: 250,
      ),
      isTrue,
    );
    expect(
      shouldMaiaAcceptDraw(
        fen: endgame,
        maiaIsWhite: false,
        whiteEvaluation: 0,
        whiteMate: -2,
      ),
      isFalse,
    );
    expect(
      shouldMaiaAcceptDraw(
        fen: endgame,
        maiaIsWhite: false,
        whiteEvaluation: 0,
        whiteMate: 2,
      ),
      isTrue,
    );
  });

  test('game analysis presets use the agreed Stockfish budgets', () {
    expect(
      GameAnalysisQuality.fast.stockfishCommand,
      'go depth 12 movetime 500',
    );
    expect(
      GameAnalysisQuality.balanced.stockfishCommand,
      'go depth 14 movetime 1000',
    );
    expect(
      GameAnalysisQuality.thorough.stockfishCommand,
      'go depth 16 movetime 1500',
    );
    expect(
      GameAnalysisQuality.fromStoredName('invalid'),
      GameAnalysisQuality.fast,
    );
  });

  testWidgets('game analysis quality persists and defaults to Fast', (
    tester,
  ) async {
    setTestView(tester, const Size(800, 1200));

    await tester.pumpWidgetAndSettle(const MaterialApp(home: GamePage()));
    await tester.tapAndSettle(
      find.byKey(const ValueKey('home-settings-button')),
    );

    Finder row(GameAnalysisQuality quality) =>
        find.byKey(ValueKey('game-analysis-quality-${quality.name}'));
    Future<void> choose(GameAnalysisQuality from, String label) async {
      await tester.ensureVisible(row(from));
      await tester.tapAndSettle(row(from));
      await tester.tapAndSettle(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(label),
        ),
      );
      expect(find.byType(AlertDialog), findsNothing);
    }

    Future<void> reopen() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.pumpWidgetAndSettle(const MaterialApp(home: GamePage()));
      await tester.tapAndSettle(
        find.byKey(const ValueKey('home-settings-button')),
      );
    }

    Future<String?> stored() async => (await SharedPreferences.getInstance())
        .getString(gameAnalysisQualityPreferenceKey);

    expect(row(GameAnalysisQuality.fast), findsOneWidget);
    expect(
      find.text('Depth 12 · up to 0.5 seconds per position.'),
      findsOneWidget,
    );
    await choose(GameAnalysisQuality.fast, 'Balanced');
    expect(row(GameAnalysisQuality.balanced), findsOneWidget);
    expect(await stored(), 'balanced');

    await reopen();
    expect(row(GameAnalysisQuality.balanced), findsOneWidget);
    await choose(GameAnalysisQuality.balanced, 'Fast');
    expect(row(GameAnalysisQuality.fast), findsOneWidget);
    expect(await stored(), 'fast');

    await reopen();
    expect(row(GameAnalysisQuality.fast), findsOneWidget);
    expect(
      find.text('Depth 12 · up to 0.5 seconds per position.'),
      findsOneWidget,
    );

    await tester.tapAndSettle(
      find.byKey(const ValueKey('settings-back-button')),
    );
    await tester.ensureVisible(find.text('Analysis Board'));
    await tester.tapAndSettle(find.text('Analysis Board'));
    expect(
      tester.widget<ReviewPage>(find.byType(ReviewPage)).gameAnalysisQuality,
      GameAnalysisQuality.fast,
    );
  });

  testWidgets('an existing Thorough choice survives the default change', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      gameAnalysisQualityPreferenceKey: 'thorough',
    });
    setTestView(tester, const Size(800, 1200));

    await tester.pumpWidgetAndSettle(const MaterialApp(home: GamePage()));
    await tester.tapAndSettle(
      find.byKey(const ValueKey('home-settings-button')),
    );
    expect(
      find.byKey(const ValueKey('game-analysis-quality-thorough')),
      findsOneWidget,
    );
    await tester.ensureVisible(find.text('Reset settings to default'));
    await tester.tapAndSettle(find.text('Reset settings to default'));
    await tester.tapAndSettle(
      find.byKey(const ValueKey('confirm-reset-settings')),
    );
    expect(
      (await SharedPreferences.getInstance()).getString(
        gameAnalysisQualityPreferenceKey,
      ),
      'fast',
    );
  });

  testWidgets('game sound and haptic settings persist independently', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      gameSoundsPreferenceKey: false,
      gameHapticsPreferenceKey: true,
    });
    setTestView(tester, const Size(800, 1200));

    await tester.pumpWidgetAndSettle(const MaterialApp(home: GamePage()));
    await tester.tapAndSettle(
      find.byKey(const ValueKey('home-settings-button')),
    );

    SwitchSettingTile setting(String key) =>
        tester.widget<SwitchSettingTile>(find.byKey(ValueKey(key)));
    expect(setting('game-sounds-setting').value, isFalse);
    expect(setting('game-haptics-setting').value, isTrue);
    setting('game-sounds-setting').onChanged!(true);
    setting('game-haptics-setting').onChanged!(false);
    await tester.pumpAndSettle();

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool(gameSoundsPreferenceKey), isTrue);
    expect(preferences.getBool(gameHapticsPreferenceKey), isFalse);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidgetAndSettle(const MaterialApp(home: GamePage()));
    await tester.tapAndSettle(
      find.byKey(const ValueKey('home-settings-button')),
    );
    expect(setting('game-sounds-setting').value, isTrue);
    expect(setting('game-haptics-setting').value, isFalse);
  });

  testWidgets('last side and time-control settings survive a restart', (
    tester,
  ) async {
    setTestView(tester, const Size(800, 1100));

    await tester.pumpWidgetAndSettle(const MaterialApp(home: GamePage()));

    await tester.tap(find.text('Random'));
    await tester.pump();
    await tester.tapAndSettle(find.text('Unlimited'));
    await tester.tapAndSettle(find.text('Custom').last);

    final sliders = tester.widgetList<Slider>(find.byType(Slider)).toList();
    sliders[1].onChanged!(17);
    sliders[1].onChangeEnd!(17);
    sliders[2].onChanged!(6);
    sliders[2].onChangeEnd!(6);
    await tester.pumpAndSettle();

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString(maiaPlaySidePreferenceKey), 'random');
    expect(preferences.getString(maiaTimePresetPreferenceKey), 'custom');
    expect(preferences.getInt(maiaCustomMinutesPreferenceKey), 17);
    expect(preferences.getInt(maiaCustomIncrementPreferenceKey), 6);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidgetAndSettle(const MaterialApp(home: GamePage()));

    expect(
      tester
          .widget<SegmentedButton<PlayerSide>>(
            find.byType(SegmentedButton<PlayerSide>),
          )
          .selected,
      {PlayerSide.random},
    );
    expect(find.text('Minutes: 17'), findsOneWidget);
    expect(find.text('Increment: 6 seconds'), findsOneWidget);
  });

  testWidgets('an accepted offer records a draw by agreement', (tester) async {
    setTestView(tester, const Size(800, 1000));
    const fen = '8/8/8/8/8/7k/R7/K7 w - - 0 1';

    await tester.pumpWidgetAndSettle(
      MaterialApp(
        home: GamePage(
          startingFen: fen,
          startingSide: PlayerSide.white,
          drawEvaluator: (_) async => const StockfishReview(0, 'a2a3'),
        ),
      ),
    );
    await tester.tapAndSettle(find.byKey(const ValueKey('game-actions-menu')));
    expect(find.text('Offer draw'), findsOneWidget);
    await tester.tapAndSettle(find.text('Offer draw'));
    expect(
      tester.widget<AlertDialog>(find.byType(AlertDialog)).title,
      isA<Text>().having((title) => title.data, 'title', 'Offer draw'),
    );
    await tester.tapAndSettle(find.widgetWithText(TextButton, 'Yes'));

    expect(find.text('The game is a draw'), findsOneWidget);
    final saved = await loadActiveSession();
    expect(saved!['forcedResult'], '1/2-1/2');
    expect(savedGamePgn(saved), contains('[Termination "Draw by agreement"]'));
    expect(savedGamePgn(saved), contains('[Result "1/2-1/2"]'));
  });

  testWidgets('a declined offer cannot repeat in the unchanged position', (
    tester,
  ) async {
    setTestView(tester, const Size(800, 1000));
    const fen = '8/8/8/8/8/7k/R7/K7 w - - 0 1';

    await tester.pumpWidgetAndSettle(
      MaterialApp(
        home: GamePage(
          startingFen: fen,
          startingSide: PlayerSide.white,
          drawEvaluator: (_) async => const StockfishReview(-31, 'h3g3'),
        ),
      ),
    );
    await tester.tapAndSettle(find.byKey(const ValueKey('game-actions-menu')));
    await tester.tapAndSettle(find.text('Offer draw'));
    await tester.tapAndSettle(find.widgetWithText(TextButton, 'Yes'));
    expect(find.text('Maia declined the draw.'), findsWidgets);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tapAndSettle(find.byKey(const ValueKey('game-actions-menu')));
    expect(find.text('Offer draw'), findsNothing);
  });

  testWidgets('evaluation label follows the advantaged side when flipped', (
    tester,
  ) async {
    Future<double> labelY(dc.Side orientation, int evaluation) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 300,
              child: EvaluationBar(
                evaluation: evaluation,
                orientation: orientation,
              ),
            ),
          ),
        ),
      );
      return tester
          .getCenter(find.byKey(const ValueKey('evaluation-score-label')))
          .dy;
    }

    expect(await labelY(dc.Side.white, 100), greaterThan(150));
    expect(await labelY(dc.Side.black, 100), lessThan(150));
    expect(await labelY(dc.Side.white, -100), lessThan(150));
    expect(await labelY(dc.Side.black, -100), greaterThan(150));
  });
}
