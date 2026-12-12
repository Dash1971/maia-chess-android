import 'fixtures/view.dart';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/l10n/app_localizations.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/launch_game.dart';
import 'fixtures/widget_actions.dart';

const _najdorf =
    '1. e4 c5 2. Nf3 d6 3. d4 cxd4 4. Nxd4 Nf6 5. Nc3 a6 '
    '6. Bg5 e6 7. f4 Be7 8. Qf3 Qc7 9. O-O-O b5 *';
const _portrait = Size(390, 844);
const _landscape = Size(844, 390);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, (_) async => null);
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, null);
  });

  Widget app({double scale = 1}) {
    final appearance = AppAppearanceController(readColors: () async => null);
    addTearDown(appearance.dispose);
    final maia = ControlledMaia();
    return AppAppearanceSettings(
      controller: appearance,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: appTheme(const AppAppearance(), Brightness.dark),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: AppLanguageSettings(
          selectedCode: null,
          onChanged: (_) {},
          child: GamePage(
            maiaEvaluator: maia.call,
            clockFactory: () => TestClock(0),
          ),
        ),
      ),
    );
  }

  Future<void> openGame(
    WidgetTester tester,
    String pgn, {
    Size view = _portrait,
    double scale = 1,
  }) async {
    setTestView(tester, view);
    await ActiveSessionStore.save(gameRecord(pgn: pgn));
    await tester.pumpWidgetAndSettle(app(scale: scale));
    await tester.openRecentGame();
    await tester.pumpAndSettle();
  }

  Finder inStrip(String text) => find.descendant(
    of: find.byKey(const ValueKey('live-move-strip')),
    matching: find.text(text),
  );

  void expectVisibleInStrip(WidgetTester tester, String move) {
    final strip = tester.getRect(find.byKey(const ValueKey('live-move-strip')));
    final rect = tester.getRect(inStrip(move));
    expect(
      rect.left >= strip.left - 1 && rect.right <= strip.right + 1,
      isTrue,
      reason: '$move at $rect is outside the strip $strip',
    );
  }

  testWidgets('the latest move stays in view after rotating', (tester) async {
    await openGame(tester, _najdorf);
    expectVisibleInStrip(tester, 'b5');

    tester.view.physicalSize = _landscape;
    await tester.pumpAndSettle();
    expectVisibleInStrip(tester, 'b5');

    tester.view.physicalSize = _portrait;
    await tester.pumpAndSettle();
    expectVisibleInStrip(tester, 'b5');
    expect(tester.takeException(), isNull);
    await disposeGame(tester);
  });

  testWidgets('going back to the start scrolls the strip to 1. e4', (
    tester,
  ) async {
    await openGame(tester, _najdorf);
    expectVisibleInStrip(tester, 'b5');

    await tester.longPress(
      find.byKey(const ValueKey('game-previous-move-button')),
    );
    await tester.pumpAndSettle();
    expect(find.text('START'), findsOneWidget);
    expectVisibleInStrip(tester, 'e4');
    await disposeGame(tester);
  });

  testWidgets('stepping keeps the outer panel where it is', (tester) async {
    await openGame(tester, _najdorf, view: const Size(844, 240), scale: 3);
    final previous = find.byKey(const ValueKey('game-previous-move-button'));
    await tester.ensureVisible(previous);
    await tester.pumpAndSettle();
    final before = tester.getRect(previous);

    await tester.tap(previous);
    await tester.pumpAndSettle();
    expect(tester.getRect(previous), before);
    expect(tester.takeException(), isNull);
    await disposeGame(tester);
  });

  testWidgets('tapping a move shows that position, as in Lichess', (
    tester,
  ) async {
    await openGame(tester, _najdorf);
    expect(find.byKey(const ValueKey('game-history-indicator')), findsNothing);

    await tester.ensureVisible(inStrip('Nf6'));
    await tester.pumpAndSettle();
    await tester.tap(inStrip('Nf6'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('game-history-indicator')),
      findsOneWidget,
    );
    expect(
      boardOf(tester).controller.fen,
      'rnbqkb1r/pp2pppp/3p1n2/8/3NP3/8/PPP2PPP/RNBQKB1R w KQkq - 1 5',
    );

    await tester.ensureVisible(inStrip('b5'));
    await tester.pumpAndSettle();
    await tester.tap(inStrip('b5'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('game-history-indicator')), findsNothing);
    await disposeGame(tester);
  });

  testWidgets('a game from a position with Black to move numbers 1...', (
    tester,
  ) async {
    await openGame(
      tester,
      '[SetUp "1"]\n'
      '[FEN "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1"]\n\n'
      '1... c5 2. Nf3 *',
    );
    expect(inStrip('1...'), findsOneWidget);
    expect(inStrip('2.'), findsOneWidget);
    expect(inStrip('Nf3'), findsOneWidget);
    await disposeGame(tester);
  });

  testWidgets('at font size 2.0 moves keep Lichess\'s 34 px of room', (
    tester,
  ) async {
    await openGame(tester, _najdorf, scale: 2);
    final move = tester.renderObject<RenderParagraph>(inStrip('b5'));
    // Lichess's strip is 40 px with 3 px padding; ours gave moves 24 px.
    expect(move.size.height, 34);
    expect(tester.takeException(), isNull);
    await disposeGame(tester);
  });
}
