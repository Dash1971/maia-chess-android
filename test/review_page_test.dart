import 'fixtures/platform_plugins.dart';
import 'fixtures/saved_game.dart';
import 'fixtures/review_contract.dart';
import 'fixtures/view.dart';
import 'fixtures/pump_io.dart';
import 'support/legacy_tree_fixture.dart';

import 'dart:async';
import 'dart:math' show pi;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:chessground/chessground.dart' as cg;
import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/l10n/app_localizations.dart';
import 'package:maia_chess/main.dart';
import 'package:maia_chess/src/lichess/widgets/settings.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/immediate_maia_preferences.dart';

// Capture metrics while TextPainter's paragraph is alive; the painter owns
// and disposes it immediately after drawing.
class _GraphLabelCanvas extends TestRecordingCanvas {
  final labels = <(double, double, int)>[];

  @override
  void drawParagraph(ui.Paragraph paragraph, Offset offset) {
    labels.add((
      paragraph.longestLine,
      paragraph.height,
      paragraph.computeLineMetrics().length,
    ));
    super.noSuchMethod(Invocation.method(#drawParagraph, [paragraph, offset]));
  }
}

const fork = '1. e4 e5 2. Nf3 Nc6 3. Nc3 Nf6 4. Bc4 Nxe4 5. Nxe4 d5';
const reviewGame =
    r'1. e4 e5 (1... c5 $3) 2. Nf3 Nc6 3. Nc3 Nf6 4. Bc4 Nxe4 $14 5. Nxe4 d5 6. Bd3 *';

NativeTree analyzedGame() {
  final tree = NativeTree.fromPgn(reviewGame);
  final session = AnalysisSession.fromPgn(reviewGame);
  PgnAnalysisAnnotations.write(
    tree,
    scores: [for (final _ in session.positions) const StockfishReview(10, '')],
    positions: session.positions,
    uciMoves: session.uciMoves,
    classifications: const [
      ClassifiedMove(ply: 8, classification: MoveClassification.brilliant),
      ClassifiedMove(ply: 11, classification: MoveClassification.dubious),
    ],
  );
  return tree;
}

List<String> positions(String pgn) => AnalysisSession.fromPgn(pgn).positions;
Finder row(String name) => find.byKey(ValueKey('classification-row-$name'));
Finder count(String name, bool white) => find
    .descendant(of: row(name), matching: find.byType(InkWell))
    .at(white ? 0 : 1);

Widget host(
  Widget child, {
  Locale locale = const Locale('en'),
  double scale = 1,
}) => MaterialApp(
  locale: locale,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!,
  ),
  home: child,
);

Future<void> mount(
  WidgetTester tester,
  NativeTree source, {
  Future<void> Function(NativeTree)? save,
  MoveClassificationRunner? classifier,
  Future<StockfishReview> Function(String)? evaluator,
  GameAnalysisQuality quality = GameAnalysisQuality.fast,
  bool editable = false,
}) async {
  await tester.pumpWidget(
    host(
      ReviewPage(
        source: source,
        playerIsWhite: true,
        editableMainline: editable,
        onHome: () => true,
        onContentSaved: save,
        evaluator: evaluator ?? (_) async => const StockfishReview(10, ''),
        classifier: classifier,
        maiaEvaluator: (_, _) async => null,
        gameAnalysisQuality: quality,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(OpeningNames.load);

  testWidgets(
    'Black-to-move notation starts on its real move without an empty row',
    (tester) async {
      const fen = 'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 12';
      for (final moves in ['*', '12... e5 *']) {
        await reviewPump(
          tester,
          reviewContract(
            key: UniqueKey(),
            source: NativeTree.fromPgn('[FEN "$fen"]\n\n$moves'),
            evaluator: (_) async => const StockfishReview(0, 'e7e5'),
            maiaEvaluator: (_, _) async => null,
          ),
        );
        final list = find.byKey(const ValueKey('analysis-move-list'));
        expect(
          find.descendant(of: list, matching: find.text('12.')),
          findsNothing,
        );
        expect(
          find.descendant(of: list, matching: find.text('12...')),
          moves == '*' ? findsNothing : findsOneWidget,
        );
        expect(
          find.descendant(of: list, matching: find.text('e5')),
          moves == '*' ? findsNothing : findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      }
    },
  );

  test('analysis session loads FEN and preserves setup headers', () {
    const fen = '8/8/8/8/8/4k3/8/4K3 w - - 0 1';
    final session = AnalysisSession.fromFen(fen);
    expect(session.positions, [fen]);
    expect(session.pgn, contains('[SetUp "1"]'));
    expect(session.pgn, contains('[FEN "$fen"]'));
  });

  test('analysis session reconstructs PGN position history', () {
    final session = AnalysisSession.fromPgn(
      '[Event "Test"]\n[Result "*"]\n\n1. e4 e5 2. Nf3 *',
    );
    expect(session.uciMoves, ['e2e4', 'e7e5', 'g1f3']);
    expect(session.sanMoves, ['e4', 'e5', 'Nf3']);
    expect(session.positions, hasLength(4));
    expect(session.positions.length, session.sanMoves.length + 1);
    expect(() => NativeTree.fromPgn('1. e4 e4 *'), throwsFormatException);
  });

  test('opening names prefer the longest known sequence', () {
    expect(
      OpeningNames.identify(['e2e4', 'e7e5', 'g1f3', 'b8c6', 'f1b5']),
      'C60 · Ruy Lopez',
    );
  });

  test('Lichess opening data recognizes the Smith-Morra Gambit', () {
    expect(
      OpeningNames.identify(['e2e4', 'c7c5', 'd2d4', 'c5d4', 'c2c3']),
      'B21 · Sicilian Defense: Smith-Morra Gambit',
    );
  });

  test('analysis tree survives persistent JSON round trip', () async {
    setImmediateMaiaPreferences({});
    const variation = LegacyVariation(
      basePly: 0,
      baseFen: dc.kInitialFEN,
      sanMoves: ['e4', 'e5'],
      children: [
        LegacyVariation(
          basePly: 1,
          baseFen: 'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1',
          sanMoves: ['c5'],
        ),
      ],
    );
    await ActiveSessionStore.save({
      'type': 'analysis',
      'session': AnalysisSession.start().toJson(),
      'variations': [variation.toJson()],
      'currentFen': variation.baseFen,
      'flipped': true,
    });

    final restored = await loadActiveSession();
    final tree = LegacyVariation.fromJson(
      Map<String, dynamic>.from(fixtureJson(restored!).single as Map),
    );
    expect(restored['type'], 'analysis');
    expect(restored['flipped'], isTrue);
    expect(tree.sanMoves, ['e4', 'e5']);
    expect(tree.children.single.sanMoves, ['c5']);
  });

  test('a timed-out Maia reply does not wedge the inference queue', () async {
    var invocation = 0;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(maiaEngineChannel, (_) {
      invocation++;
      if (invocation == 1) return Completer<Object?>().future;
      return Future<Object?>.value(Float32List(4352));
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(maiaEngineChannel, null),
    );

    await expectLater(
      MaiaInferenceQueue.predict({
        'tokens': Float32List(64 * 97),
        'selfElo': 1500,
        'opponentElo': 1500,
      }, timeout: const Duration(milliseconds: 10)),
      throwsA(isA<TimeoutException>()),
    );
    final recovered = await MaiaInferenceQueue.predict({
      'tokens': Float32List(64 * 97),
      'selfElo': 1500,
      'opponentElo': 1500,
    });

    expect(recovered, hasLength(4352));
    expect(invocation, 2);
  });

  test('replaceable Maia requests are isolated by caller scope', () async {
    final firstReply = Completer<Object?>();
    var invocation = 0;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(maiaEngineChannel, (_) {
      invocation++;
      if (invocation == 1) return firstReply.future;
      return Future<Object?>.value(Float32List(4352));
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(maiaEngineChannel, null),
    );
    final arguments = <String, Object>{
      'tokens': Float32List(64 * 97),
      'selfElo': 1500,
      'opponentElo': 1500,
    };

    final blocker = MaiaInferenceQueue.predict(arguments);
    await Future<void>.delayed(Duration.zero);
    final fromPageA = MaiaInferenceQueue.predict(
      arguments,
      replaceableScope: MaiaInferenceScope(),
    );
    final fromPageB = MaiaInferenceQueue.predict(
      arguments,
      replaceableScope: MaiaInferenceScope(),
    );
    firstReply.complete(Float32List(4352));

    expect(await blocker, isNotNull);
    expect(await fromPageA, isNotNull);
    expect(await fromPageB, isNotNull);
    expect(invocation, 3);
  });

  testWidgets('board editor uses selected piece as a Lichess-style toggle', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: BoardEditorPage(
          onAnalyze: (_) async {},
          initialFen: dc.kInitialFEN,
        ),
      ),
    );

    var board = tester.widget<cg.ChessboardEditor>(
      find.byType(cg.ChessboardEditor),
    );
    await tester.tap(find.byKey(const ValueKey('editor-pawn-white')));
    await tester.pump();
    expect(cg.writeFen(board.pieces), contains('PPPPPPPP'));
    await tester.tap(find.byKey(const ValueKey('editor-pawn-white')));
    await tester.pump();
    board = tester.widget<cg.ChessboardEditor>(
      find.byType(cg.ChessboardEditor),
    );
    board.onEditedSquare!(dc.Square.e2);
    await tester.pump();
    board = tester.widget<cg.ChessboardEditor>(
      find.byType(cg.ChessboardEditor),
    );
    expect(board.pieces[dc.Square.e2], isNull);

    board.onEditedSquare!(dc.Square.e4);
    await tester.pump();
    board = tester.widget<cg.ChessboardEditor>(
      find.byType(cg.ChessboardEditor),
    );
    expect(board.pieces[dc.Square.e4], isNotNull);
    expect(find.text('Continue'), findsNothing);
  });

  testWidgets('board editor flip changes orientation without changing setup', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: BoardEditorPage(
          onAnalyze: (_) async {},
          initialFen: dc.kInitialFEN,
        ),
      ),
    );

    var board = tester.widget<cg.ChessboardEditor>(
      find.byType(cg.ChessboardEditor),
    );
    final initialFen = cg.writeFen(board.pieces);
    expect(board.orientation, dc.Side.white);

    await tester.tap(find.byKey(const ValueKey('board-editor-flip')));
    await tester.pump();
    board = tester.widget<cg.ChessboardEditor>(
      find.byType(cg.ChessboardEditor),
    );
    expect(board.orientation, dc.Side.black);
    expect(cg.writeFen(board.pieces), initialFen);

    await tester.tap(find.byKey(const ValueKey('editor-pawn-white')));
    await tester.pump();
    board = tester.widget<cg.ChessboardEditor>(
      find.byType(cg.ChessboardEditor),
    );
    board.onEditedSquare!(dc.Square.e2);
    await tester.pump();
    board = tester.widget<cg.ChessboardEditor>(
      find.byType(cg.ChessboardEditor),
    );
    expect(board.pieces[dc.Square.e2], isNull);

    await tester.tap(find.byKey(const ValueKey('board-editor-flip')));
    await tester.pump();
    board = tester.widget<cg.ChessboardEditor>(
      find.byType(cg.ChessboardEditor),
    );
    expect(board.orientation, dc.Side.white);
    expect(board.pieces[dc.Square.e2], isNull);
    expect(find.byTooltip('Flip board'), findsOneWidget);
  });

  // Keep pure diagnostics tests before error-injecting widget cases: the static
  // preference-write queue must not outlive a widget test's fake-time zone.
  test('diagnostics persist exception evidence and version metadata', () async {
    setImmediateMaiaPreferences({gameAnalysisQualityPreferenceKey: 'balanced'});
    PackageInfo.setMockInitialValues(
      appName: 'Mobile Maia',
      packageName: 'com.dash1971.maia_chess',
      version: '1.6.6',
      buildNumber: '19',
      buildSignature: '',
    );
    await AppDiagnostics.record(
      'test-source',
      StateError('diagnostic-test-error'),
      StackTrace.fromString('diagnostic-test-stack'),
    );

    final report = await AppDiagnostics.report();
    expect(report, contains('version=1.6.6 build=19'));
    expect(report, contains('[test-source]'));
    expect(report, contains('diagnostic-test-error'));
    expect(report, contains('diagnostic-test-stack'));
    expect(report, contains('retention=maxAgeDays:14'));
    expect(
      report,
      contains('gameAnalysisQuality=balanced depth=14 moveTimeMs=1000'),
    );
  });

  test('diagnostics remove expired and excess entries', () async {
    final old = DateTime.now()
        .toUtc()
        .subtract(const Duration(days: 15))
        .toIso8601String();
    setImmediateMaiaPreferences({
      'diagnosticEntriesV1': <String>['$old [expired-entry]'],
    });
    for (var index = 0; index < 45; index++) {
      await AppDiagnostics.recordEvent('retention-entry-$index');
    }

    final report = await AppDiagnostics.report();
    final preferences = await SharedPreferences.getInstance();
    final entries = preferences.getStringList('diagnosticEntriesV1')!;
    expect(entries, hasLength(40));
    expect(report, isNot(contains('expired-entry')));
    expect(report, isNot(contains('retention-entry-0')));
    expect(report, contains('retention-entry-44'));
    expect(
      entries.fold<int>(0, (sum, entry) => sum + entry.length),
      lessThanOrEqualTo(128000),
    );
  });

  test('diagnostics enforce the total character ceiling', () async {
    final timestamp = DateTime.now().toUtc().toIso8601String();
    final payload = List.filled(5000, 'x').join();
    setImmediateMaiaPreferences({
      'diagnosticEntriesV1': List.generate(
        40,
        (index) => '$timestamp [large-entry-$index] $payload',
      ),
    });

    final report = await AppDiagnostics.report();
    final preferences = await SharedPreferences.getInstance();
    final entries = preferences.getStringList('diagnosticEntriesV1')!;
    expect(entries, hasLength(25));
    expect(report, isNot(contains('[large-entry-0]')));
    expect(report, contains('[large-entry-39]'));
    expect(
      entries.fold<int>(0, (sum, entry) => sum + entry.length),
      lessThanOrEqualTo(128000),
    );
  });

  for (final action in ['Clear moves', 'Load a position from FEN']) {
    testWidgets('$action confirms replacement and preserves orientation', (
      tester,
    ) async {
      setImmediateMaiaPreferences({});
      const afterE4 =
          'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1';
      await reviewPump(
        tester,
        MaterialApp(
          home: AnalysisBoardPage(
            initialSession: AnalysisSession.start(),
            maiaElo: 1600,
            initialTree: TreeFixture.native(AnalysisSession.start().pgn, const [
              LegacyVariation(
                basePly: 0,
                baseFen: dc.kInitialFEN,
                sanMoves: ['e4'],
              ),
            ]),
            initialCurrentFen: afterE4,
            initialFlipped: true,
            evaluator: (_) async => const StockfishReview(0, 'e2e4'),
          ),
        ),
      );
      final moveList = find.byKey(const ValueKey('analysis-move-list'));
      expect(
        find.descendant(of: moveList, matching: find.text('e4')),
        findsOneWidget,
      );

      Future<void> replace() async {
        await reviewTap(
          tester,
          find.byKey(const ValueKey('analysis-actions-menu')),
        );
        await reviewTap(tester, find.text(action));
        if (action != 'Clear moves') {
          await tester.enterText(find.byType(TextField), dc.kInitialFEN);
          await reviewTap(tester, find.widgetWithText(FilledButton, 'Load'));
        }
      }

      final before = await pumpIo(tester, loadActiveSession);
      await replace();
      expect(find.text('Clear all moves and variations?'), findsOneWidget);
      await reviewTap(tester, find.widgetWithText(TextButton, 'Cancel'));
      expect(await loadActiveSession(), before);
      expect(reviewBoard(tester).controller.fen, afterE4);
      await replace();
      await reviewTap(
        tester,
        find.widgetWithText(
          FilledButton,
          action == 'Clear moves' ? 'Clear moves' : 'Load',
        ),
      );

      final board = reviewBoard(tester);
      expect(board.controller.fen, dc.kInitialFEN);
      expect(board.orientation, dc.Side.black);
      expect(board.settings.dragFeedbackScale, 2.0);
      expect(board.settings.dragFeedbackOffset, const Offset(0.0, -1.0));
      expect(board.settings.dragTargetKind, cg.DragTargetKind.circle);
      expect(
        board.settings.animationDuration,
        const Duration(milliseconds: 150),
      );
      expect(
        find.descendant(of: moveList, matching: find.text('e4')),
        findsNothing,
      );
      expect(await pumpIo(tester, loadActiveSession), before);
      expect(
        find.text('Could not save analysis. The game is unchanged.'),
        findsNothing,
      );
      ScaffoldMessenger.of(tester.element(find.byType(ReviewPage)))
          .removeCurrentSnackBar();
      await reviewTap(
        tester,
        find.byKey(const ValueKey('analysis-actions-menu')),
      );
      await reviewTap(tester, find.text('Board Editor'));
      await pumpUntil(
        tester,
        () => find.byType(BoardEditorPage).evaluate().isNotEmpty,
      );
      final editor = tester.widget<BoardEditorPage>(
        find.byType(BoardEditorPage),
      );
      expect(editor.initialFen, dc.kInitialFEN);
      expect(editor.initialFlipped, true);
      expect(await pumpIo(tester, loadActiveSession), before);
    });
  }

  testWidgets('About shows the package version instead of a hard-coded value', (
    tester,
  ) async {
    setImmediateMaiaPreferences({});
    PackageInfo.setMockInitialValues(
      appName: 'Mobile Maia',
      packageName: 'com.dash1971.maia_chess',
      version: '1.6.6',
      buildNumber: '19',
      buildSignature: '',
    );
    await reviewPump(
      tester,
      MaiaChessApp(preferences: await SharedPreferences.getInstance()),
    );
    await reviewTap(tester, find.byTooltip('About'));

    expect(find.text('1.6.6'), findsOneWidget);
    expect(find.text('1.6.4'), findsNothing);
    expect(find.text('Copy diagnostics'), findsNothing);
    expect(find.text('View licenses'), findsOneWidget);
    expect(find.text('Mobile Maia source code'), findsOneWidget);
    expect(find.textContaining('runs entirely on your phone'), findsOneWidget);
    expect(
      find.text(l10n(tester.element(find.byType(AlertDialog))).aboutLicence),
      findsOneWidget,
    );
    expect(find.textContaining('without any warranty'), findsOneWidget);
    expect(find.textContaining('redistribute and modify'), findsOneWidget);
  });

  testWidgets('sampling help explains Temperature and Top-P', (tester) async {
    setImmediateMaiaPreferences({});
    final calls = <MethodCall>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    installPlatformActions((call) async {
      calls.add(call);
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(maiaEngineChannel, null),
    );
    await reviewPump(
      tester,
      MaiaChessApp(preferences: await SharedPreferences.getInstance()),
    );
    expect(find.byKey(const ValueKey('sampling-help')), findsNothing);
    await reviewTap(tester, find.byKey(const ValueKey('home-settings-button')));
    await tester.ensureVisible(find.byKey(const ValueKey('sampling-help')));
    await reviewTap(tester, find.byKey(const ValueKey('sampling-help')));

    expect(find.text('Temperature and Top-P'), findsOneWidget);
    expect(find.text('Simple explanation'), findsNothing);
    expect(find.text('Technical explanation'), findsNothing);
    expect(find.textContaining('about 300 Elo points'), findsOneWidget);
    expect(
      find.textContaining('some very low-probability blunders'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('sampling-help-technical')), findsNothing);
    expect(find.textContaining('exp((logit'), findsNothing);
    expect(find.textContaining('Top-P 0.60'), findsOneWidget);

    final link = find.byKey(const ValueKey('sampling-research-link'));
    await tester.ensureVisible(link);
    await reviewTap(tester, link);
    final openUrl = calls.singleWhere((call) => call.method == 'launchUrl');
    expect(openUrl.arguments, {
      'url':
          'https://github.com/Dash1971/mobile-maia-research/blob/'
          'main/guides/choosing-maia-settings/README.md',
    });
    await reviewTap(tester, find.text('Close'));
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final setting in [
    ('temperatureV2', 'temperature-setting'),
    ('topPV2', 'top-p-setting'),
  ]) {
    testWidgets('neutral sampling guidance follows ${setting.$1} alone', (
      tester,
    ) async {
      setImmediateMaiaPreferences({
        'temperatureV2': 1.0,
        'topPV2': 1.0,
        'maxOpeningVarietyV1': false,
        setting.$1: 0.6,
      });
      await reviewPump(
        tester,
        MaiaChessApp(preferences: await SharedPreferences.getInstance()),
      );
      await reviewTap(
        tester,
        find.byKey(const ValueKey('home-settings-button')),
      );

      final warning = find.byKey(
        const ValueKey('sampling-recommendation-warning'),
      );
      expect(warning, findsOneWidget);
      final warningText = tester.widget<Text>(warning);
      expect(warningText.data, contains('more limited opening repertoire'));
      final theme = Theme.of(tester.element(warning));
      expect(warningText.style?.color, theme.colorScheme.onSurfaceVariant);
      expect(warningText.style?.fontSize, theme.textTheme.bodySmall?.fontSize);

      SliderSettingsTile slider() =>
          tester.widget<SliderSettingsTile>(find.byKey(ValueKey(setting.$2)));
      slider().onChangeEnd!(1.0);
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(warning).data,
        contains('more unusual blunders'),
      );
      final preferences = await SharedPreferences.getInstance();
      expect(preferences.getDouble('temperatureV2'), 1.0);
      expect(preferences.getDouble('topPV2'), 1.0);

      slider().onChangeEnd!(0.6);
      await tester.pumpAndSettle();
      expect(warning, findsOneWidget);
      expect(preferences.getDouble(setting.$1), 0.6);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('existing sampling choices persist until engine reset', (
    tester,
  ) async {
    setImmediateMaiaPreferences({
      'temperatureV2': 0.5,
      'topPV2': 0.9,
      'maxOpeningVarietyV1': false,
    });
    await reviewPump(
      tester,
      MaiaChessApp(preferences: await SharedPreferences.getInstance()),
    );
    await reviewTap(tester, find.byKey(const ValueKey('home-settings-button')));

    expect(
      tester
          .widget<SliderSettingsTile>(
            find.byKey(const ValueKey('temperature-setting')),
          )
          .value,
      0.5,
    );
    expect(
      tester
          .widget<SliderSettingsTile>(
            find.byKey(const ValueKey('top-p-setting')),
          )
          .value,
      0.9,
    );
    expect(
      find.byKey(const ValueKey('sampling-recommendation-warning')),
      findsOneWidget,
    );
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getDouble('temperatureV2'), 0.5);
    expect(preferences.getDouble('topPV2'), 0.9);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await reviewPump(
      tester,
      MaiaChessApp(preferences: await SharedPreferences.getInstance()),
    );
    await reviewTap(tester, find.byKey(const ValueKey('home-settings-button')));
    expect(
      tester
          .widget<SliderSettingsTile>(
            find.byKey(const ValueKey('temperature-setting')),
          )
          .value,
      0.5,
    );
    expect(
      tester
          .widget<SliderSettingsTile>(
            find.byKey(const ValueKey('top-p-setting')),
          )
          .value,
      0.9,
    );
    final reset = find.text('Reset settings to default');
    await tester.ensureVisible(reset);
    await reviewTap(tester, reset);
    await reviewTap(
      tester,
      find.byKey(const ValueKey('confirm-reset-settings')),
    );

    expect(
      tester
          .widget<SliderSettingsTile>(
            find.byKey(const ValueKey('temperature-setting')),
          )
          .value,
      1.0,
    );
    expect(
      tester
          .widget<SliderSettingsTile>(
            find.byKey(const ValueKey('top-p-setting')),
          )
          .value,
      0.95,
    );
    expect(
      find.byKey(const ValueKey('sampling-recommendation-warning')),
      findsNothing,
    );
    expect(preferences.getDouble('temperatureV2'), 1.0);
    expect(preferences.getDouble('topPV2'), 0.95);
  });

  testWidgets(
    'Continue from here uses home play defaults, not analysis rating',
    (tester) async {
      setImmediateMaiaPreferences({
        maiaPlayEloPreferenceKey: 2200,
        maiaPlaySidePreferenceKey: PlayerSide.black.name,
        maiaTimePresetPreferenceKey: TimePreset.custom.name,
        maiaCustomMinutesPreferenceKey: 12,
        maiaCustomIncrementPreferenceKey: 4,
      });
      await reviewPump(
        tester,
        MaterialApp(
          home: AnalysisBoardPage(
            initialSession: AnalysisSession.fromFen(
              'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1',
            ),
            maiaElo: 1600,
            evaluator: (_) async => const StockfishReview(0, 'e2e4'),
            maiaEvaluator: (_, _) async => null,
          ),
        ),
      );
      await reviewTap(
        tester,
        find.byKey(const ValueKey('analysis-actions-menu')),
      );
      await tester.ensureVisible(find.text('Continue from here'));
      await tester.pumpAndSettle();
      await reviewTap(tester, find.text('Continue from here'));

      expect(find.text('Play Maia rating: 2200'), findsOneWidget);
      expect(find.text('Minutes: 12'), findsOneWidget);
      expect(find.text('Increment: 4 seconds'), findsOneWidget);
      expect(
        tester
            .widget<DropdownButtonFormField<PlayerSide>>(
              find.byKey(const ValueKey('continuation-side')),
            )
            .initialValue,
        PlayerSide.black,
      );
      tester
          .widget<Slider>(find.byKey(const ValueKey('continuation-rating')))
          .onChanged!(2000);
      await tester.pump();
      await reviewTap(
        tester,
        find.byKey(const ValueKey('continuation-start-game')),
      );

      final game = tester.widget<GamePage>(find.byType(GamePage));
      expect(game.startingElo, 2000);
      expect(game.startingSide, PlayerSide.black);
      expect(game.startingTimePreset, TimePreset.custom);
      expect(game.startingCustomMinutes, 12);
      expect(game.startingCustomIncrement, 4);
      final activeGame = await loadActiveSession();
      expect(activeGame?['elo'], 2000);
      expect(activeGame?['timePreset'], 'custom');
      expect(activeGame?['customMinutes'], 12);
      expect(activeGame?['customIncrement'], 4);
      final preferences = await SharedPreferences.getInstance();
      expect(preferences.getInt(maiaPlayEloPreferenceKey), 2200);
      expect(preferences.getString(maiaTimePresetPreferenceKey), 'custom');
    },
  );

  testWidgets('Continue from here can override the clock for one game', (
    tester,
  ) async {
    setImmediateMaiaPreferences({
      maiaPlaySidePreferenceKey: PlayerSide.black.name,
      maiaTimePresetPreferenceKey: TimePreset.unlimited.name,
    });
    await reviewPump(
      tester,
      MaterialApp(
        home: AnalysisBoardPage(
          initialSession: AnalysisSession.fromFen(
            'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1',
          ),
          maiaElo: 1600,
          evaluator: (_) async => const StockfishReview(0, 'e2e4'),
          maiaEvaluator: (_, _) async => null,
        ),
      ),
    );
    await reviewTap(
      tester,
      find.byKey(const ValueKey('analysis-actions-menu')),
    );
    await tester.ensureVisible(find.text('Continue from here'));
    await tester.pumpAndSettle();
    await reviewTap(tester, find.text('Continue from here'));
    tester
        .widget<DropdownButtonFormField<TimePreset>>(
          find.byKey(const ValueKey('continuation-time-control')),
        )
        .onChanged!(TimePreset.blitzFive);
    await tester.pump();
    await reviewTap(
      tester,
      find.byKey(const ValueKey('continuation-start-game')),
    );

    expect(
      tester.widget<GamePage>(find.byType(GamePage)).startingTimePreset,
      TimePreset.blitzFive,
    );
    final activeGame = await loadActiveSession();
    expect(activeGame?['timePreset'], TimePreset.blitzFive.name);
    final preferences = await SharedPreferences.getInstance();
    expect(
      preferences.getString(maiaTimePresetPreferenceKey),
      TimePreset.unlimited.name,
    );
  });

  testWidgets('second Maia engine settings persist across app restarts', (
    tester,
  ) async {
    setImmediateMaiaPreferences({});
    await reviewPump(
      tester,
      MaiaChessApp(preferences: await SharedPreferences.getInstance()),
    );
    await reviewTap(tester, find.byKey(const ValueKey('home-settings-button')));

    final toggle = find.byKey(const ValueKey('second-maia-engine-setting'));
    await tester.ensureVisible(toggle);
    expect(tester.widget<SwitchSettingTile>(toggle).value, isFalse);
    await reviewTap(
      tester,
      find.descendant(of: toggle, matching: find.byType(Switch)),
    );
    expect(
      tester
          .widget<SliderSettingsTile>(
            find.byKey(const ValueKey('second-maia-rating-setting')),
          )
          .value,
      2600,
    );

    final ratingTile = find.byKey(const ValueKey('second-maia-rating-setting'));
    tester.widget<SliderSettingsTile>(ratingTile).onChangeEnd!(2200);
    await tester.pumpAndSettle();
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool(secondMaiaEnabledPreferenceKey), isTrue);
    expect(preferences.getInt(secondMaiaEloPreferenceKey), 2200);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await reviewPump(
      tester,
      MaiaChessApp(preferences: await SharedPreferences.getInstance()),
    );
    await reviewTap(tester, find.byKey(const ValueKey('home-settings-button')));
    await tester.ensureVisible(toggle);
    expect(tester.widget<SwitchSettingTile>(toggle).value, isTrue);
    expect(
      tester
          .widget<SliderSettingsTile>(
            find.byKey(const ValueKey('second-maia-rating-setting')),
          )
          .value,
      2200,
    );
  });

  final invalidEnginePreferences = <String, Object>{
    maiaPlayEloPreferenceKey: '1500',
    maiaPlaySidePreferenceKey: 1,
    maiaTimePresetPreferenceKey: 'unsupported',
    maiaCustomMinutesPreferenceKey: 0,
    maiaCustomIncrementPreferenceKey: 31,
    'humanTiming': 'false',
    'premovesEnabled': 1,
    'premovePenalty': 'false',
    'multiplePremoves': 0,
    'temperatureV2': -0.1,
    'topPV2': 1.1,
    'analysisElo': 2700,
    secondMaiaEnabledPreferenceKey: 'true',
    secondMaiaEloPreferenceKey: 400,
    gameAnalysisQualityPreferenceKey: 'unsupported',
    gameSoundsPreferenceKey: 'false',
    gameHapticsPreferenceKey: 1,
    'chessnutBoardSounds': 'true',
  };
  for (final entry in invalidEnginePreferences.entries) {
    testWidgets('invalid ${entry.key} defaults without blocking startup', (
      tester,
    ) async {
      setImmediateMaiaPreferences({
        entry.key: entry.value,
        'unrelatedPreference': 'keep',
      });
      await reviewPump(tester, const MaterialApp(home: GamePage()));

      final startGame = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Play'),
      );
      final analysisBoard = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Analysis Board'),
      );
      expect(startGame.onPressed, isNotNull);
      expect(analysisBoard.onPressed, isNotNull);

      final preferences = await SharedPreferences.getInstance();
      expect(preferences.containsKey(entry.key), isFalse);
      expect(preferences.getString('unrelatedPreference'), 'keep');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'played game confirms Home and Reset erases before empty Home exit',
    (tester) async {
      setTestView(tester, const Size(800, 1000));
      setImmediateMaiaPreferences({});
      await reviewPump(
        tester,
        MaiaChessApp(preferences: await SharedPreferences.getInstance()),
      );
      expect(find.byKey(const ValueKey('game-home-button')), findsNothing);

      await reviewTap(tester, find.text('Play'));
      expect(find.byKey(const ValueKey('game-home-button')), findsOneWidget);
      reviewBoard(tester).onMove!(dc.NormalMove.fromUci('e2e4'));
      await tester.pumpAndSettle();
      expect(savedGamePgn((await loadActiveSession())!), contains('e4'));

      await reviewTap(tester, find.byKey(const ValueKey('game-home-button')));
      expect(find.text('Leave current game?'), findsOneWidget);
      expect(find.text('Are you sure?'), findsOneWidget);
      await reviewTap(tester, find.widgetWithText(TextButton, 'No'));
      expect(find.text('Play'), findsNothing);

      await reviewTap(tester, find.byKey(const ValueKey('new-game-button')));
      expect(
        tester.widget<AlertDialog>(find.byType(AlertDialog)).title,
        isA<Text>().having((title) => title.data, 'title', 'Reset'),
      );
      expect(
        find.text('This game will be permanently erased.'),
        findsOneWidget,
      );
      await reviewTap(tester, find.widgetWithText(FilledButton, 'Reset'));
      expect(find.byKey(const ValueKey('game-home-button')), findsOneWidget);

      await reviewTap(tester, find.byKey(const ValueKey('game-home-button')));
      expect(find.text('Leave current game?'), findsNothing);
      expect(await ActiveSessionStore.recent(), isEmpty);
      expect(find.text('Play'), findsOneWidget);
      expect(find.byKey(const ValueKey('game-home-button')), findsNothing);
    },
  );

  testWidgets('live game uses compact Lichess-style controls and menus', (
    tester,
  ) async {
    setTestView(tester, const Size(800, 1000));
    setImmediateMaiaPreferences({});
    await reviewPump(
      tester,
      MaiaChessApp(preferences: await SharedPreferences.getInstance()),
    );
    expect(find.byTooltip('About'), findsOneWidget);

    await reviewTap(tester, find.text('Play'));
    expect(find.byTooltip('About'), findsNothing);
    expect(find.byTooltip('Share and export'), findsOneWidget);
    expect(find.byKey(const ValueKey('live-move-strip')), findsOneWidget);
    expect(find.text('Maia3 1500elo'), findsOneWidget);
    expect(find.textContaining('offline'), findsNothing);
    expect(find.byIcon(Icons.smart_toy_outlined), findsNothing);
    expect(find.byKey(const ValueKey('quick-resign-button')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('game-previous-move-button')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('game-next-move-button')), findsOneWidget);
    expect(find.byKey(const ValueKey('game-first-move-button')), findsNothing);
    expect(find.byKey(const ValueKey('game-latest-move-button')), findsNothing);
    expect(find.byKey(const ValueKey('game-history-indicator')), findsNothing);
    for (final key in ['game-previous-move-button', 'game-next-move-button']) {
      final size = tester.getSize(find.byKey(ValueKey(key)));
      expect(size.height, 56);
      expect(size.width, greaterThan(48));
    }

    await reviewTap(tester, find.byKey(const ValueKey('game-share-menu')));
    expect(find.text('Copy PGN'), findsOneWidget);
    expect(find.text('Copy FEN'), findsOneWidget);
    await reviewTap(tester, find.text('Copy FEN'));
    expect(find.text('Copy FEN'), findsNothing);

    final before = tester.widget<cg.Chessboard>(
      find.byKey(const ValueKey('game-board')),
    );
    expect(before.orientation, dc.Side.white);
    await reviewTap(tester, find.byKey(const ValueKey('game-actions-menu')));
    expect(find.text('Flip board'), findsOneWidget);
    expect(find.text('Analysis Board'), findsOneWidget);
    expect(find.text('Resign'), findsOneWidget);
    expect(find.text('Takeback'), findsOneWidget);
    expect(find.text('Reset'), findsOneWidget);
    await reviewTap(tester, find.text('Flip board'));
    final after = tester.widget<cg.Chessboard>(
      find.byKey(const ValueKey('game-board')),
    );
    expect(after.orientation, dc.Side.black);
  });

  testWidgets('live game history controls browse moves without changing play', (
    tester,
  ) async {
    setTestView(tester, const Size(800, 1000));
    setImmediateMaiaPreferences({});
    final maia = Completer<Float32List>();
    final feedback = <GameFeedbackEvent>[];
    await reviewPump(
      tester,
      MaterialApp(
        home: GamePage(
          startingFen: dc.kInitialFEN,
          startingSide: PlayerSide.white,
          startingElo: 1500,
          maiaEvaluator: (_, _) => maia.future,
          gameFeedbackPlayer: (event, soundsEnabled, hapticsEnabled) async {
            expect(soundsEnabled, isFalse);
            expect(hapticsEnabled, isTrue);
            feedback.add(event);
          },
        ),
      ),
    );

    var board = reviewBoard(tester);
    board.onMove!(dc.NormalMove.fromUci('e2e4'));
    await tester.pump();
    await tester.pump();
    final afterE4 = playSan(dc.Chess.initial, 'e4');
    String positionCore(String fen) => fen.split(' ').take(4).join(' ');
    board = reviewBoard(tester);
    expect(positionCore(board.controller.fen), positionCore(afterE4.fen));
    expect(feedback, [GameFeedbackEvent.move]);

    await reviewTap(
      tester,
      find.byKey(const ValueKey('game-previous-move-button')),
    );
    expect(
      find.byKey(const ValueKey('game-history-indicator')),
      findsOneWidget,
    );
    expect(find.text('START'), findsOneWidget);
    board = reviewBoard(tester);
    expect(positionCore(board.controller.fen), positionCore(dc.kInitialFEN));
    expect(board.controller.interactive, isFalse);

    await reviewTap(
      tester,
      find.byKey(const ValueKey('game-next-move-button')),
    );
    expect(find.byKey(const ValueKey('game-history-indicator')), findsNothing);
    board = reviewBoard(tester);
    expect(positionCore(board.controller.fen), positionCore(afterE4.fen));
    expect(feedback, [GameFeedbackEvent.move]);

    await tester.longPress(
      find.byKey(const ValueKey('game-previous-move-button')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('game-history-indicator')),
      findsOneWidget,
    );
    expect(find.text('START'), findsOneWidget);
    board = reviewBoard(tester);
    expect(positionCore(board.controller.fen), positionCore(dc.kInitialFEN));

    await tester.longPress(find.byKey(const ValueKey('game-next-move-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('game-history-indicator')), findsNothing);
    board = reviewBoard(tester);
    expect(positionCore(board.controller.fen), positionCore(afterE4.fen));

    await tester.pumpWidget(const SizedBox.shrink());
    maia.complete(Float32List(4352));
    await tester.pump();
  });

  testWidgets('post-game actions keep Home in the app bar only', (
    tester,
  ) async {
    setTestView(tester, const Size(800, 1000));
    setImmediateMaiaPreferences({});
    await reviewPump(
      tester,
      MaiaChessApp(preferences: await SharedPreferences.getInstance()),
    );
    await reviewTap(tester, find.text('Play'));
    await reviewTap(tester, find.byKey(const ValueKey('quick-resign-button')));
    await reviewTap(tester, find.widgetWithText(TextButton, 'Yes'));

    expect(find.text('Rematch'), findsOneWidget);
    expect(find.byKey(const ValueKey('game-home-button')), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Home'), findsNothing);

    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    await reviewTap(tester, find.byKey(const ValueKey('game-home-button')));

    expect(find.text('Leave current game?'), findsNothing);
    expect(find.text('Play'), findsOneWidget);
  });

  testWidgets('custom FEN starts Maia only when it is Maia turn', (
    tester,
  ) async {
    setImmediateMaiaPreferences({});
    var predictions = 0;
    const blackToMove =
        'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR b KQkq - 0 1';
    const cases = [
      (dc.kInitialFEN, PlayerSide.white, 0),
      (dc.kInitialFEN, PlayerSide.black, 1),
      (blackToMove, PlayerSide.white, 1),
      (blackToMove, PlayerSide.black, 0),
    ];

    for (var caseIndex = 0; caseIndex < cases.length; caseIndex++) {
      final (fen, side, expectedPredictions) = cases[caseIndex];
      predictions = 0;
      await reviewPump(
        tester,
        MaterialApp(
          home: GamePage(
            key: ValueKey('turn-case-$caseIndex'),
            startingFen: fen,
            startingSide: side,
            startingElo: 1600,
            maiaEvaluator: (_, _) async {
              predictions++;
              return Float32List(4352);
            },
          ),
        ),
      );
      for (
        var attempt = 0;
        attempt < 50 && predictions < expectedPredictions;
        attempt++
      ) {
        await tester.pump(const Duration(milliseconds: 20));
      }

      expect(predictions, expectedPredictions, reason: '$fen / $side');
      expect(find.text('Your turn.'), findsNothing);
      expect(find.text('Maia3 1600elo'), findsOneWidget);
      expect(find.textContaining('offline'), findsNothing);
      final board = tester.widget<cg.Chessboard>(
        find.byKey(const ValueKey('game-board')),
      );
      expect(
        board.controller.game.playerSide,
        side == PlayerSide.white ? cg.PlayerSide.white : cg.PlayerSide.black,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    }
  });

  testWidgets('live board accepts both tap and drag moves', (tester) async {
    setTestView(tester, const Size(800, 1000));
    setImmediateMaiaPreferences({});
    const mateInOne = '7k/8/5KQ1/8/8/8/8/8 w - - 0 1';
    final expected = playSan(
      dc.Chess.fromSetup(dc.Setup.parseFen(mateInOne)),
      'Qg7#',
    );

    Future<cg.Chessboard> startPosition() async {
      await reviewPump(
        tester,
        const MaterialApp(
          home: GamePage(
            startingFen: mateInOne,
            startingSide: PlayerSide.white,
            startingElo: 1600,
          ),
        ),
      );
      final board = tester.widget<cg.Chessboard>(
        find.byKey(const ValueKey('game-board')),
      );
      expect(board.settings.pieceShiftMethod, cg.PieceShiftMethod.either);
      expect(board.settings.dragFeedbackScale, 2.0);
      expect(board.settings.dragFeedbackOffset, const Offset(0.0, -1.0));
      expect(board.settings.dragTargetKind, cg.DragTargetKind.circle);
      expect(
        board.settings.animationDuration,
        const Duration(milliseconds: 150),
      );
      expect(board.controller.game.playerSide, cg.PlayerSide.white);
      return board;
    }

    Offset squareCenter(Rect board, int file, int rank) {
      final square = board.width / 8;
      return Offset(
        board.left + (file + 0.5) * square,
        board.top + (7 - rank + 0.5) * square,
      );
    }

    var board = await startPosition();
    var rect = tester.getRect(find.byKey(const ValueKey('game-board')));
    await tester.tapAt(squareCenter(rect, 6, 5));
    await tester.pump();
    await tester.tapAt(squareCenter(rect, 6, 6));
    await tester.pumpAndSettle();
    expect(board.controller.fen, expected.fen);
    expect(find.byKey(const ValueKey('live-move-scroll')), findsOneWidget);
    expect(find.text('White is victorious'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('game-conclusion-dialog')),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    board = await startPosition();
    rect = tester.getRect(find.byKey(const ValueKey('game-board')));
    final boardTopBeforeDrag = rect.top;
    final from = squareCenter(rect, 6, 5);
    final to = squareCenter(rect, 6, 6);
    await tester.dragFrom(from, to - from);
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byKey(const ValueKey('game-board'))).top,
      boardTopBeforeDrag,
    );
    expect(board.controller.fen, expected.fen);
    expect(find.text('White is victorious'), findsOneWidget);
  });

  test('a unique best material sacrifice is classified as brilliant', () {
    const before = '6k1/7p/8/7Q/8/8/8/6K1 w - - 0 1';
    dc.Position game = dc.Chess.fromSetup(dc.Setup.parseFen(before));
    final move = standardLegalMoves(game)
        .firstWhere((candidate) => standardUci(game, candidate) == 'h5h7');
    expect(game.isLegal(move), isTrue);
    game = game.play(move);

    final classifications = MoveClassifier.classify(
      scores: const [
        StockfishReview(
          300,
          'h5h7',
          lines: [
            StockfishLine(evaluation: 300, moves: ['h5h7']),
            StockfishLine(evaluation: -300, moves: ['h5h3']),
          ],
        ),
        StockfishReview(300, ''),
      ],
      positions: [before, game.fen],
      uciMoves: const ['h5h7'],
    );

    expect(classifications.single.classification, MoveClassification.brilliant);
  });

  test('a unique best quiet move is not mislabeled brilliant', () {
    const before = dc.kInitialFEN;
    dc.Position game = playSan(dc.Chess.initial, 'e4');
    final classifications = MoveClassifier.classify(
      scores: const [
        StockfishReview(
          300,
          'e2e4',
          lines: [
            StockfishLine(evaluation: 300, moves: ['e2e4']),
            StockfishLine(evaluation: -300, moves: ['d2d4']),
          ],
        ),
        StockfishReview(300, ''),
      ],
      positions: [before, game.fen],
      uciMoves: const ['e2e4'],
    );

    expect(classifications.single.classification, MoveClassification.good);
  });

  test('game phases use position features instead of fixed move numbers', () {
    const opening = dc.kInitialFEN;
    const middlegame = 'rn1qk1nr/pppppppp/8/8/8/8/PPPPPPPP/RN1QK1NR w - - 0 1';
    const endgame = '3qk3/pppppppp/8/8/8/8/PPPPPPPP/3QK3 w - - 0 1';

    final phases = GamePhaseDetector.detect(const [
      opening,
      middlegame,
      endgame,
    ]);
    expect(phases.middlegamePly, 1);
    expect(phases.endgamePly, 2);
  });

  testWidgets('classification counts cycle through matching moves', (
    tester,
  ) async {
    final selected = <int>[];
    Future<void> pump(int selectedPly) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MoveClassificationSummary(
            moves: const [
              ClassifiedMove(
                ply: 1,
                classification: MoveClassification.blunder,
              ),
              ClassifiedMove(
                ply: 5,
                classification: MoveClassification.blunder,
              ),
            ],
            selectedPly: selectedPly,
            onSelected: selected.add,
          ),
        ),
      ),
    );

    await pump(1);
    await tester.tap(find.text('2'));
    expect(selected, [5]);
    await pump(5);
    await tester.tap(find.text('2'));
    expect(selected, [5, 1]);
  });

  testWidgets('review page uses a fixed internally scrolling tab panel', (
    tester,
  ) async {
    setTestView(tester, const Size(1080, 2400), pixelRatio: 3);

    await tester.pumpWidget(
      reviewContract(
        source: NativeTree.fromPgn('1. b4'),
        evaluator: (_) async => const StockfishReview(0, 'e2e4'),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Game review'), findsOneWidget);
    expect(find.textContaining('Variation:'), findsNothing);
    expect(find.byKey(const ValueKey('analysis-move-list')), findsOneWidget);
    expect(find.byKey(const ValueKey('first-move-button')), findsNothing);
    expect(find.byKey(const ValueKey('last-move-button')), findsNothing);
    for (final key in ['previous-move-button', 'next-move-button']) {
      final size = tester.getSize(find.byKey(ValueKey(key)));
      expect(size.height, 56);
      expect(size.width, greaterThan(48));
    }
    expect(
      tester
          .widget<InkWell>(find.byKey(const ValueKey('previous-move-button')))
          .onTap,
      isNull,
    );
    await tester.longPress(find.byKey(const ValueKey('next-move-button')));
    await tester.pump();
    expect(
      tester
          .widget<InkWell>(find.byKey(const ValueKey('next-move-button')))
          .onTap,
      isNull,
    );
    await tester.longPress(find.byKey(const ValueKey('previous-move-button')));
    await tester.pump();
    expect(
      tester
          .widget<InkWell>(find.byKey(const ValueKey('previous-move-button')))
          .onTap,
      isNull,
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('graph-tab'))).height,
      greaterThanOrEqualTo(48),
    );
    expect(find.byType(ActionChip), findsNothing);
    expect(find.text('1.'), findsOneWidget);
    expect(find.text('b4'), findsOneWidget);
    expect(find.text('Computer analysis graph'), findsNothing);
    expect(find.byTooltip('Flip board'), findsOneWidget);
    expect(find.text('0.0'), findsWidgets);

    await tester.tap(find.byTooltip('Computer analysis'));
    await tester.pump();
    expect(find.text('Run computer analysis'), findsOneWidget);
    await reviewTap(
      tester,
      find.byKey(const ValueKey('run-computer-analysis')),
    );
    expect(find.byType(AnalysisGraph), findsOneWidget);
    expect(find.text('White'), findsOneWidget);
    expect(find.text('100.0%'), findsOneWidget);
    expect(find.text('Black'), findsOneWidget);
    expect(find.text('Not enough moves'), findsOneWidget);
    expect(find.text('Position 0 of 1  ·  0.0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('analysis engine toggle hides output without locking the board', (
    tester,
  ) async {
    setTestView(tester, const Size(1080, 2400), pixelRatio: 3);
    await reviewPump(
      tester,
      reviewContract(
        source: NativeTree.fromPgn('*'),
        evaluator: (_) async => const StockfishReview(25, 'e2e4'),
      ),
    );

    expect(find.byTooltip('About'), findsNothing);
    expect(find.byKey(const ValueKey('analysis-share-menu')), findsOneWidget);
    final boardRect = tester.getRect(find.byType(cg.Chessboard));
    final barRect = tester.getRect(find.byType(EvaluationBar));
    expect(barRect.left, greaterThan(boardRect.right));
    expect(
      find.descendant(
        of: find.byType(EvaluationBar),
        matching: find.byType(RotatedBox),
      ),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('analysis-engine-lines')), findsOneWidget);

    final toggle = find.byKey(const ValueKey('analysis-engine-toggle'));
    expect(tester.getSize(toggle).width, greaterThanOrEqualTo(48));
    expect(tester.getSize(toggle).height, greaterThanOrEqualTo(48));
    expect(tester.widget<Text>(find.text('SF')).maxLines, 1);
    expect(tester.widget<Text>(find.text('SF')).softWrap, isFalse);

    await tester.tap(toggle);
    await tester.pump();
    expect(find.byKey(const ValueKey('analysis-engine-lines')), findsNothing);
    expect(
      tester.widget<EvaluationBar>(find.byType(EvaluationBar)).enabled,
      isFalse,
    );

    final board = reviewBoard(tester);
    board.onMove!(dc.NormalMove.fromUci('e2e4'));
    await tester.pump();
    expect(board.controller.fen, isNot(dc.kInitialFEN));
  });

  testWidgets('analysis engine toggle stays on one line at 200% text scale', (
    tester,
  ) async {
    setTestView(tester, const Size(1080, 2400), pixelRatio: 3);
    await reviewPump(
      tester,
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2)),
        child: reviewContract(
          source: NativeTree.fromPgn('*'),
          evaluator: (_) async => const StockfishReview(25, 'e2e4'),
        ),
      ),
    );

    final toggle = find.byKey(const ValueKey('analysis-engine-toggle'));
    expect(tester.getSize(toggle).width, greaterThanOrEqualTo(48));
    expect(tester.getSize(toggle).height, greaterThanOrEqualTo(48));
    expect(find.text('SF'), findsOneWidget);
    expect(tester.widget<Text>(find.text('SF')).maxLines, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('full-game computer analysis can be stopped', (tester) async {
    setTestView(tester, const Size(1080, 2400), pixelRatio: 3);
    final stalled = Completer<StockfishReview>();
    var evaluations = 0;
    await reviewPump(
      tester,
      reviewContract(
        source: NativeTree.fromPgn('1. e4 *'),
        evaluator: (_) {
          evaluations++;
          if (evaluations == 1) {
            return Future.value(const StockfishReview(0, 'e2e4'));
          }
          return stalled.future;
        },
      ),
    );
    await tester.tap(find.byTooltip('Computer analysis'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('run-computer-analysis')));
    await tester.pump();

    expect(
      find.byKey(const ValueKey('cancel-computer-analysis')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('cancel-computer-analysis')));
    await tester.pump();
    expect(find.text('Computer analysis stopped.'), findsWidgets);
    expect(find.byKey(const ValueKey('run-computer-analysis')), findsOneWidget);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    stalled.complete(const StockfishReview(0, 'e7e5'));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(evaluations, 2);
    expect(find.text('Computer analysis stopped.'), findsWidgets);
    expect(find.byType(AnalysisGraph), findsNothing);
  });

  testWidgets('graph-ready classification exposes Stop and keeps the graph', (
    tester,
  ) async {
    setTestView(tester, const Size(1080, 2400), pixelRatio: 3);
    final stalled = Completer<List<ClassifiedMove>>();
    await reviewPump(
      tester,
      reviewContract(
        source: NativeTree.fromPgn('1. e4 *'),
        evaluator: (_) async => const StockfishReview(0, 'e2e4'),
        classifier: ({
          required scores,
          required positions,
          required uciMoves,
        }) => stalled.future,
      ),
    );
    await tester.tap(find.byTooltip('Computer analysis'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('run-computer-analysis')));
    await tester.pump();
    await tester.pump();

    expect(find.byType(AnalysisGraph), findsOneWidget);
    expect(find.text('Graph ready · classifying moves…'), findsOneWidget);
    final stop = find.byKey(const ValueKey('cancel-computer-analysis'));
    expect(stop, findsOneWidget);
    await tester.ensureVisible(stop);
    await tester.pump();
    await tester.tap(stop);
    await tester.pump();
    expect(find.byType(AnalysisGraph), findsOneWidget);
    expect(find.text('Computer analysis stopped.'), findsWidgets);

    stalled.complete(const []);
    await tester.pumpAndSettle();
    expect(find.byType(AnalysisGraph), findsOneWidget);
  });

  test('accuracy is computed separately for White and Black', () {
    final accuracy = GameAccuracy.fromScores(const [
      StockfishReview(0, ''),
      StockfishReview(0, ''),
      StockfishReview(300, ''),
      StockfishReview(300, ''),
    ]);

    expect(accuracy.white, 100);
    expect(accuracy.black, lessThan(50));
    expect(GameAccuracy.moveAccuracy(50, 50), 100);
    expect(GameAccuracy.moveAccuracy(40, 60), 100);
  });

  test('accuracy matches lila, including a move that scores 0%', () {
    // White throws away a winning position at ply 20. Expected values come
    // from a port of lila AccuracyPercent.gameAccuracy and scalalib
    // Maths.harmonicMean (each move floored at 1%).
    final accuracy = GameAccuracy.fromScores([
      for (final cp in [
        30,
        20,
        40,
        30,
        50,
        40,
        60,
        50,
        80,
        70,
        120,
        100,
        200,
        180,
        300,
        280,
        500,
        480,
        800,
        780,
        900,
        -900,
        -850,
        -900,
        -880,
        -950,
        -900,
        -1000,
        -980,
        -1000,
        -1000,
      ])
        StockfishReview(cp, ''),
    ]);
    expect(accuracy.white, closeTo(39.4892, 0.001));
    expect(accuracy.black, closeTo(82.4057, 0.001));
  });

  test('accuracy window follows lila at a multiple of 10 positions', () {
    // 30 positions (29 moves): lila's window is 29 / 10 = 2, not 3. Expected
    // values from the same lila port.
    final accuracy = GameAccuracy.fromScores([
      for (final cp in [
        30,
        20,
        40,
        30,
        50,
        40,
        60,
        50,
        80,
        70,
        120,
        100,
        200,
        180,
        300,
        280,
        500,
        480,
        800,
        780,
        900,
        -900,
        -850,
        -900,
        -880,
        -950,
        -900,
        -1000,
        -980,
        -1000,
      ])
        StockfishReview(cp, ''),
    ]);
    expect(accuracy.white, closeTo(25.7419, 0.001));
    expect(accuracy.black, closeTo(77.9161, 0.001));
  });

  test('multi-move computer analysis produces both accuracy values', () {
    final accuracy = GameAccuracy.fromScores(const [
      StockfishReview(20, ''),
      StockfishReview(-40, ''),
      StockfishReview(-10, ''),
      StockfishReview(-180, ''),
      StockfishReview(-120, ''),
      StockfishReview(-260, ''),
      StockfishReview(-220, ''),
      StockfishReview(-500, ''),
      StockfishReview(-450, ''),
    ]);

    expect(accuracy.white, isNotNull);
    expect(accuracy.black, isNotNull);
    expect(accuracy.white, inInclusiveRange(0, 100));
    expect(accuracy.black, inInclusiveRange(0, 100));
  });

  testWidgets(
    'non-Book classified move is clickable and renders a board badge',
    (tester) async {
      final start = dc.kInitialFEN.replaceFirst('PPPPPPPP', '1PPPPPPP');
      dc.Position game = playSan(
        dc.Chess.fromSetup(dc.Setup.parseFen(start)),
        'f3',
      );
      final afterF3 = game.fen;
      await reviewPump(
        tester,
        reviewContract(
          source: NativeTree.fromPgn('[SetUp "1"]\n[FEN "$start"]\n\n1. f3 *'),
          evaluator: (fen) async => fen == afterF3
              ? const StockfishReview(-250, 'e7e5')
              : const StockfishReview(0, 'e2e4'),
        ),
      );
      await tester.tap(find.byTooltip('Computer analysis'));
      await tester.pump();
      await reviewTap(
        tester,
        find.byKey(const ValueKey('run-computer-analysis')),
      );

      expect(find.text('Blunder'), findsOneWidget);
      final graph = tester.widget<AnalysisGraph>(find.byType(AnalysisGraph));
      expect(
        graph.classifications.single.classification,
        MoveClassification.blunder,
      );
      graph.onSelected(1);
      await tester.pumpAndSettle();

      final painter = reviewPainter(tester);
      expect(painter.annotationSquare, 'f3');
      expect(painter.classification, MoveClassification.blunder);
      await tester.tap(find.byTooltip('Move list'));
      await tester.pump();
      expect(find.text('f3??'), findsOneWidget);
    },
  );

  testWidgets(
    'computer analysis evaluates the complete Analysis Board root line',
    (tester) async {
      setTestView(tester, const Size(1080, 2400), pixelRatio: 3);

      const start = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';
      const moves = [
        'e4',
        'e5',
        'Nf3',
        'Nc6',
        'Bb5',
        'a6',
        'Ba4',
        'Nf6',
        'O-O',
        'Be7',
        'Re1',
        'b5',
        'Bb3',
        'd6',
        'c3',
      ];
      final evaluated = <String>[];
      await reviewPump(
        tester,
        reviewContract(
          source: NativeTree.fromPgn(moves.join(' ')),
          evaluator: (fen) async {
            evaluated.add(fen);
            return StockfishReview(evaluated.length * 10, 'e2e4');
          },
        ),
      );

      await tester.tap(find.byTooltip('Computer analysis'));
      await tester.pump();
      await reviewTap(
        tester,
        find.byKey(const ValueKey('run-computer-analysis')),
      );

      expect(find.byType(AnalysisGraph), findsOneWidget);
      expect(find.textContaining('Not enough moves'), findsNothing);
      expect(evaluated.toSet(), hasLength(16));
      expect(find.textContaining('Position 0 of 15'), findsOneWidget);

      final graph = tester.widget<AnalysisGraph>(find.byType(AnalysisGraph));
      graph.onSelected(15);
      await tester.pumpAndSettle();
      final board = reviewBoard(tester);
      dc.Position replay = dc.Chess.fromSetup(dc.Setup.parseFen(start));
      for (final san in moves) {
        expect(replay.isLegal(replay.parseSan(san)!), isTrue);
        replay = replay.play(replay.parseSan(san)!);
      }
      expect(board.controller.fen, replay.fen);
    },
  );

  testWidgets('editing an analyzed root line clears stale graph annotations', (
    tester,
  ) async {
    dc.Position game = playSan(dc.Chess.initial, 'f3');
    final afterF3 = game.fen;
    await reviewPump(
      tester,
      reviewContract(
        source: NativeTree.fromPgn('1. f3 *'),
        evaluator: (fen) async => fen == afterF3
            ? const StockfishReview(-250, 'e7e5')
            : const StockfishReview(0, 'e2e4'),
      ),
    );
    await tester.tap(find.byTooltip('Computer analysis'));
    await tester.pump();
    await reviewTap(
      tester,
      find.byKey(const ValueKey('run-computer-analysis')),
    );
    expect(find.byType(AnalysisGraph), findsOneWidget);

    tester.widget<AnalysisGraph>(find.byType(AnalysisGraph)).onSelected(1);
    await tester.pumpAndSettle();
    final board = reviewBoard(tester);
    board.onMove!(dc.NormalMove.fromUci('e7e5'));
    await tester.pumpAndSettle();

    expect(find.byType(AnalysisGraph), findsNothing);
    expect(find.text('Run computer analysis'), findsOneWidget);
    expect(find.byKey(const ValueKey('review-board-overlay')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('post-game analysis branches are included in copied PGN', (
    tester,
  ) async {
    dc.Position replay = dc.Chess.initial;
    final positions = <String>[replay.fen];
    final uciMoves = <String>[];
    for (final san in const ['e4', 'e5']) {
      final move = standardLegalMoves(replay)
          .firstWhere((candidate) => replay.makeSan(candidate).$2 == san);
      uciMoves.add(standardUci(replay, move));
      expect(replay.isLegal(move), isTrue);
      replay = replay.play(move);
      positions.add(replay.fen);
    }
    List<LegacyVariation> savedTree = const [];
    await tester.pumpWidget(
      reviewContract(
        source: NativeTree.fromPgn('[Result "*"]\n\n1. e4 e5 *'),
        onContentSaved: (variations) async {
          savedTree = fixtureLines(variations);
        },
        evaluator: (_) async => const StockfishReview(0, 'g1f3'),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byKey(const ValueKey('next-move-button')));
    await tester.pump(const Duration(seconds: 1));
    final board = reviewBoard(tester);
    board.onMove!(dc.NormalMove.fromUci('c7c5'));
    await tester.pump(const Duration(seconds: 1));

    await flushReviewContent(tester);
    expect(savedTree, hasLength(1));
    expect(savedTree.single.children.single.sanMoves, ['c5']);
    final copied = TreeFixture.export(
      '[Result "*"]\n\n1. e4 e5 *',
      const [],
      savedTree,
    );
    expect(copied, contains('1. e4 e5 ( 1... c5 ) *'));
  });

  testWidgets('graph appears before background classifications finish', (
    tester,
  ) async {
    dc.Position game = dc.Chess.initial;
    final move = standardLegalMoves(game)
        .firstWhere((candidate) => standardUci(game, candidate) == 'f2f3');
    expect(game.isLegal(move), isTrue);
    game = game.play(move);
    final classifications = Completer<List<ClassifiedMove>>();
    await reviewPump(
      tester,
      reviewContract(
        source: NativeTree.fromPgn('[Result "*"]\n\n1. f3 *'),
        evaluator: (_) async => const StockfishReview(0, 'e2e4'),
        classifier: ({
          required scores,
          required positions,
          required uciMoves,
        }) => classifications.future,
      ),
    );
    await tester.tap(find.byTooltip('Computer analysis'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('run-computer-analysis')));
    for (
      var i = 0;
      i < 20 && find.byType(AnalysisGraph).evaluate().isEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 10));
    }

    expect(find.byType(AnalysisGraph), findsOneWidget);
    expect(find.text('Graph ready · classifying moves…'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('move-classification-summary')),
      findsNothing,
    );

    classifications.complete(const [
      ClassifiedMove(ply: 1, classification: MoveClassification.blunder),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('Graph ready · classifying moves…'), findsNothing);
    expect(
      find.byKey(const ValueKey('move-classification-summary')),
      findsOneWidget,
    );
  });

  testWidgets('evaluation bar uses signed Lichess-style score', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(height: 300, child: EvaluationBar(evaluation: -200)),
        ),
      ),
    );

    expect(find.text('-2.0'), findsOneWidget);
  });

  testWidgets('evaluation bar preserves signed mate distance', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 300,
            child: EvaluationBar(evaluation: 0, mate: -3),
          ),
        ),
      ),
    );

    expect(find.text('#-3'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('invalid engine bestmove cannot crash review rendering', (
    tester,
  ) async {
    const start = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';
    await reviewPump(
      tester,
      reviewContract(
        source: NativeTree.fromPgn(AnalysisSession.fromFen(start).pgn),
        evaluator: (_) async => const StockfishReview(0, '0000'),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.byType(cg.Chessboard), findsOneWidget);
  });

  testWidgets('moving on the review board creates an analyzed variation', (
    tester,
  ) async {
    final maiaHistoryLengths = <int>[];
    await reviewPump(
      tester,
      reviewContract(
        source: NativeTree.fromPgn('[Result "*"]\n\n*'),
        evaluator: (_) async => const StockfishReview(20, 'e7e5'),
        maiaEvaluator: (positions, _) async {
          maiaHistoryLengths.add(positions.length);
          return null;
        },
      ),
    );

    var board = reviewBoard(tester);
    board.onMove!(dc.NormalMove.fromUci('e2e4'));
    await tester.pumpAndSettle();
    board = reviewBoard(tester);
    board.onMove!(dc.NormalMove.fromUci('e7e5'));
    await tester.pumpAndSettle();

    expect(find.text('e4'), findsOneWidget);
    expect(find.text('e5'), findsOneWidget);
    expect(find.textContaining('Variation:'), findsNothing);
    expect(find.byType(ActionChip), findsNothing);
    final moveList = find.byKey(const ValueKey('analysis-move-list'));
    final e4Move = find.descendant(of: moveList, matching: find.text('e4'));
    await tester.ensureVisible(e4Move);
    await reviewTap(tester, e4Move);
    board = reviewBoard(tester);
    expect(board.controller.lastMove?.uci, 'e2e4');
    expect(
      board.controller.interactive,
      isTrue,
      reason: 'Earlier variation nodes must remain playable for branching.',
    );
    final e5Move = find.descendant(of: moveList, matching: find.text('e5'));
    await tester.ensureVisible(e5Move);
    await reviewTap(tester, e5Move);
    await tester.ensureVisible(find.byTooltip('Previous move'));
    await reviewTap(tester, find.byTooltip('Previous move'));
    board = reviewBoard(tester);
    expect(board.controller.lastMove?.uci, 'e2e4');
    expect(maiaHistoryLengths.last, 2);
    await tester.ensureVisible(find.byTooltip('Next move'));
    await reviewTap(tester, find.byTooltip('Next move'));
    board = reviewBoard(tester);
    expect(board.controller.lastMove?.uci, 'e7e5');
    expect(tester.takeException(), isNull);
  });

  testWidgets('nested variation Maia history follows its actual parent line', (
    tester,
  ) async {
    dc.Position replay = dc.Chess.initial;
    final expectedHistory = <String>[replay.fen];
    for (final san in const ['e4', 'c5', 'Nc3']) {
      expect(replay.isLegal(replay.parseSan(san)!), isTrue);
      replay = replay.play(replay.parseSan(san)!);
      expectedHistory.add(replay.fen);
    }
    final histories = <List<String>>[];
    await reviewPump(
      tester,
      reviewContract(
        source: NativeTree.fromPgn('1. e4 e5 (1... c5 2. Nf3 (2. Nc3)) *'),
        initialCurrentFen: expectedHistory.last,
        evaluator: (_) async => const StockfishReview(0, 'a2a3'),
        maiaEvaluator: (positions, _) async {
          histories.add(List.of(positions));
          return null;
        },
      ),
    );

    expect(histories.last, expectedHistory);
    await tester.tap(find.byTooltip('Computer analysis'));
    await tester.pump();
    await reviewTap(
      tester,
      find.byKey(const ValueKey('run-computer-analysis')),
    );
    expect(
      tester.widget<AnalysisGraph>(find.byType(AnalysisGraph)).selectedPly,
      2,
    );
  });

  testWidgets('variation analysis is reused when navigating an explored line', (
    tester,
  ) async {
    var stockfishCalls = 0;
    var maiaCalls = 0;
    await reviewPump(
      tester,
      reviewContract(
        source: NativeTree.fromPgn('[Result "*"]\n\n*'),
        evaluator: (fen) async {
          stockfishCalls++;
          final turn = fen.split(' ')[1];
          return StockfishReview(0, turn == 'w' ? 'g1f3' : 'e7e5');
        },
        maiaEvaluator: (positions, _) async {
          maiaCalls++;
          final turn = positions.last.split(' ')[1];
          return turn == 'w' ? 'g1f3' : 'e7e5';
        },
      ),
    );

    var board = reviewBoard(tester);
    board.onMove!(dc.NormalMove.fromUci('e2e4'));
    await tester.pumpAndSettle();
    board = reviewBoard(tester);
    board.onMove!(dc.NormalMove.fromUci('e7e5'));
    await tester.pumpAndSettle();
    final stockfishAfterPlaying = stockfishCalls;
    final maiaAfterPlaying = maiaCalls;

    await tester.ensureVisible(find.byTooltip('Previous move'));
    await reviewTap(tester, find.byTooltip('Previous move'));
    await tester.ensureVisible(find.byTooltip('Next move'));
    await reviewTap(tester, find.byTooltip('Next move'));

    expect(stockfishCalls, stockfishAfterPlaying);
    expect(maiaCalls, maiaAfterPlaying);
  });

  testWidgets(
    'Maia row shows three moves and clickable Other opens all probabilities',
    (tester) async {
      setTestView(tester, const Size(360, 720));
      const start = dc.kInitialFEN;
      final policy = List<double>.filled(4352, 0);
      policy[MaiaEncoding.moveIndex('e2e4', false)] = 4;
      policy[MaiaEncoding.moveIndex('g1f3', false)] = 3;
      policy[MaiaEncoding.moveIndex('d2d4', false)] = 2;
      policy[MaiaEncoding.moveIndex('h2h3', false)] = 1;
      await reviewPump(
        tester,
        reviewContract(
          source: NativeTree.fromPgn(AnalysisSession.fromFen(start).pgn),
          evaluator: (_) async => const StockfishReview(20, 'e2e4'),
          maiaPolicyEvaluator: (_, _) async => policy,
        ),
      );

      expect(find.text('raw'), findsNothing);
      expect(find.text('e4 54%'), findsOneWidget);
      expect(find.text('Nf3 20%'), findsOneWidget);
      expect(find.text('d4 7%'), findsOneWidget);
      expect(find.text('h3 3%'), findsNothing);
      expect(find.text('Other 19%'), findsOneWidget);
      expect(find.byIcon(Icons.more_horiz), findsNothing);
      expect(find.textContaining('Matches Stockfish'), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.byKey(const ValueKey('maia-other')));
      await reviewTap(tester, find.byKey(const ValueKey('maia-other')));
      expect(find.text('Maia 1500 move probabilities'), findsOneWidget);
      expect(
        find.textContaining('Temperature and Top-P are not applied'),
        findsOneWidget,
      );
      expect(find.byType(ListTile), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('late Maia policy cannot replace the selected position', (
    tester,
  ) async {
    dc.Position game = dc.Chess.initial;
    expect(game.isLegal(game.parseSan('e4')!), isTrue);
    game = game.play(game.parseSan('e4')!);
    final afterE4 = game.fen;
    final first = Completer<List<double>?>();
    final second = Completer<List<double>?>();
    await tester.pumpWidget(
      reviewContract(
        source: NativeTree.fromPgn('1. e4 *'),
        evaluator: (fen) async =>
            StockfishReview(0, fen == afterE4 ? 'e7e5' : 'e2e4'),
        maiaPolicyEvaluator: (positions, _) =>
            positions.length == 1 ? first.future : second.future,
      ),
    );
    await tester.pump();
    await tester.tap(find.byTooltip('Next move'));
    await tester.pump();

    final secondPolicy = certainReviewPolicy('e7e5', true);
    second.complete(secondPolicy);
    await tester.pumpAndSettle();
    expect(find.text('e5 100%'), findsOneWidget);

    final firstPolicy = certainReviewPolicy('e2e4', false);
    first.complete(firstPolicy);
    await tester.pumpAndSettle();
    expect(find.text('e5 100%'), findsOneWidget);
    expect(find.text('e4 100%'), findsNothing);
  });

  testWidgets('late second Maia policy cannot replace the selected position', (
    tester,
  ) async {
    dc.Position game = playSan(dc.Chess.initial, 'e4');
    final afterE4 = game.fen;
    final requests = <String, Completer<List<double>?>>{};
    Future<List<double>?> evaluate(List<String> positions, int elo) {
      final completer = Completer<List<double>?>();
      requests['${positions.length}-$elo'] = completer;
      return completer.future;
    }

    await tester.pumpWidget(
      reviewContract(
        source: NativeTree.fromPgn('1. e4 *'),
        maiaElo: 1600,
        secondMaiaElo: 2400,
        evaluator: (fen) async =>
            StockfishReview(0, fen == afterE4 ? 'e7e5' : 'e2e4'),
        maiaPolicyEvaluator: evaluate,
      ),
    );
    await tester.pump();
    await tester.tap(find.byTooltip('Next move'));
    await tester.pump();

    requests['2-1600']!.complete(certainReviewPolicy('e7e5', true));
    requests['2-2400']!.complete(certainReviewPolicy('g8f6', true));
    await tester.pumpAndSettle();
    expect(find.text('e5 100%'), findsOneWidget);
    expect(find.text('Nf6 100%'), findsOneWidget);

    requests['1-1600']!.complete(certainReviewPolicy('d2d4', false));
    requests['1-2400']!.complete(certainReviewPolicy('c2c4', false));
    await tester.pumpAndSettle();
    expect(find.text('e5 100%'), findsOneWidget);
    expect(find.text('Nf6 100%'), findsOneWidget);
    expect(find.text('d4 100%'), findsNothing);
    expect(find.text('c4 100%'), findsNothing);
  });

  testWidgets('Maia probabilities wrap on compact large-text layouts', (
    tester,
  ) async {
    setTestView(tester, const Size(320, 568));
    final policy = List<double>.filled(4352, 0);
    policy[MaiaEncoding.moveIndex('e2e4', false)] = 4;
    policy[MaiaEncoding.moveIndex('g1f3', false)] = 3;
    policy[MaiaEncoding.moveIndex('d2d4', false)] = 2;
    policy[MaiaEncoding.moveIndex('h2h3', false)] = 1;
    await reviewPump(
      tester,
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.6)),
          child: child!,
        ),
        home: reviewContract(
          host: false,
          source: NativeTree.fromPgn('*'),
          evaluator: (_) async => const StockfishReview(20, 'e2e4'),
          maiaPolicyEvaluator: (_, _) async => policy,
        ),
      ),
    );

    await tester.ensureVisible(
      find.byKey(const ValueKey('analysis-engine-lines')),
    );
    expect(find.text('e4 54%'), findsOneWidget);
    expect(find.text('Other 19%'), findsOneWidget);
    final rowCenters = [
      'M1500',
      'e4 54%',
      'Nf3 20%',
      'd4 7%',
      'Other 19%',
    ].map((text) => tester.getCenter(find.text(text)).dy).toList();
    rowCenters.sort();
    expect(rowCenters.last - rowCenters.first, greaterThan(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'optional second Maia engine shows an independent probability row',
    (tester) async {
      final requestedRatings = <int>[];
      Future<List<double>> policyFor(List<String> _, int elo) async {
        requestedRatings.add(elo);
        final policy = List<double>.filled(4352, -20);
        policy[MaiaEncoding.moveIndex(elo == 1600 ? 'e2e4' : 'g1f3', false)] =
            20;
        return policy;
      }

      await reviewPump(
        tester,
        MaterialApp(
          // The shipped default remains dark. Light-mode semantic text has
          // separate contrast coverage in app_appearance_test.dart.
          theme: appTheme(const AppAppearance(), Brightness.dark),
          home: reviewContract(
            host: false,
            source: NativeTree.fromPgn('*'),
            maiaElo: 1600,
            secondMaiaElo: 2400,
            evaluator: (_) async => const StockfishReview(20, 'a2a3'),
            maiaPolicyEvaluator: policyFor,
          ),
        ),
      );

      expect(requestedRatings, containsAll(<int>[1600, 2400]));
      final primary = find.byKey(const ValueKey('maia-engine-line'));
      final secondary = find.byKey(const ValueKey('second-maia-engine-line'));
      expect(
        find.descendant(of: primary, matching: find.text('e4 100%')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: secondary, matching: find.text('Nf3 100%')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<Text>(
              find.descendant(of: primary, matching: find.text('M1600')),
            )
            .style
            ?.color,
        primaryMaiaAnalysisColor,
      );
      expect(
        tester
            .widget<Text>(
              find.descendant(of: secondary, matching: find.text('M2400')),
            )
            .style
            ?.color,
        secondaryMaiaAnalysisColor,
      );
    },
  );

  testWidgets('second Maia failure does not remove the primary result', (
    tester,
  ) async {
    await reviewPump(
      tester,
      reviewContract(
        source: NativeTree.fromPgn('*'),
        maiaElo: 1600,
        secondMaiaElo: 2400,
        evaluator: (_) async => const StockfishReview(20, 'a2a3'),
        maiaPolicyEvaluator: (_, elo) async {
          if (elo == 2400) throw StateError('second engine failed');
          final policy = certainReviewPolicy('e2e4', false);
          return policy;
        },
      ),
    );

    expect(
      find.descendant(
        of: find.byKey(const ValueKey('maia-engine-line')),
        matching: find.text('e4 100%'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('second-maia-engine-line')),
        matching: find.text('Unavailable'),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'analysis root is an unbracketed mainline and paths survive branching',
    (tester) async {
      await reviewPump(
        tester,
        reviewContract(
          source: NativeTree.fromPgn('[Result "*"]\n\n*'),
          evaluator: (_) async => const StockfishReview(20, 'a2a3'),
        ),
      );

      var board = reviewBoard(tester);
      board.onMove!(dc.NormalMove.fromUci('e2e4'));
      await tester.pumpAndSettle();
      board = reviewBoard(tester);
      board.onMove!(dc.NormalMove.fromUci('e7e5'));
      await tester.pumpAndSettle();
      board = reviewBoard(tester);
      board.onMove!(dc.NormalMove.fromUci('g1f3'));
      await tester.pumpAndSettle();

      final moveList = find.byKey(const ValueKey('analysis-move-list'));
      expect(
        find.descendant(of: moveList, matching: find.text('(')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('mainline-move-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('mainline-move-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('mainline-move-2')), findsOneWidget);

      final firstMainMove = find.byKey(const ValueKey('mainline-move-0'));
      await tester.ensureVisible(firstMainMove);
      await reviewTap(tester, firstMainMove);
      board = reviewBoard(tester);
      board.onMove!(dc.NormalMove.fromUci('c7c5'));
      await tester.pumpAndSettle();

      dc.Position replay = dc.Chess.initial;
      replay = replay.play(replay.parseSan('e4')!);
      replay = replay.play(replay.parseSan('e5')!);
      final afterE4E5 = replay.fen;
      replay = replay.play(replay.parseSan('Nf3')!);
      final afterE4E5Nf3 = replay.fen;
      final sicilian = playSan(playSan(dc.Chess.initial, 'e4'), 'c5');
      String positionCore(String fen) => fen.split(' ').take(3).join(' ');

      final secondMainMove = find.byKey(const ValueKey('mainline-move-1'));
      await tester.ensureVisible(secondMainMove);
      await reviewTap(tester, secondMainMove);
      board = reviewBoard(tester);
      expect(positionCore(board.controller.fen), positionCore(afterE4E5));

      final c5 = find.descendant(of: moveList, matching: find.text('c5'));
      await tester.ensureVisible(c5);
      await reviewTap(tester, c5);
      board = reviewBoard(tester);
      expect(positionCore(board.controller.fen), positionCore(sicilian.fen));

      final thirdMainMove = find.byKey(const ValueKey('mainline-move-2'));
      await tester.ensureVisible(thirdMainMove);
      await reviewTap(tester, thirdMainMove);
      board = reviewBoard(tester);
      expect(positionCore(board.controller.fen), positionCore(afterE4E5Nf3));
    },
  );

  testWidgets(
    'stepping back from a directly authored root creates a variation',
    (tester) async {
      List<LegacyVariation> saved = const [];
      await reviewPump(
        tester,
        reviewContract(
          source: NativeTree.fromPgn('[Result "*"]\n\n*'),
          onContentSaved: (variations) async {
            saved = fixtureLines(variations);
          },
          evaluator: (_) async => const StockfishReview(0, 'a2a3'),
        ),
      );

      for (final uci in const ['e2e4', 'e7e5', 'g1f3', 'b8c6', 'f1b5']) {
        final board = reviewBoard(tester);
        board.onMove!(dc.NormalMove.fromUci(uci));
        await tester.pumpAndSettle();
      }

      await tester.ensureVisible(find.byTooltip('Previous move'));
      await reviewTap(tester, find.byTooltip('Previous move'));
      final board = reviewBoard(tester);
      board.onMove!(dc.NormalMove.fromUci('d2d4'));
      await tester.pumpAndSettle();

      await flushReviewContent(tester);
      expect(saved, hasLength(1));
      expect(saved.single.sanMoves, ['e4', 'e5', 'Nf3', 'Nc6', 'Bb5']);
      expect(saved.single.children, hasLength(1));
      expect(saved.single.children.single.basePly, 4);
      expect(saved.single.children.single.sanMoves, ['d4']);
      expect(find.byKey(const ValueKey('mainline-move-5')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('branching from a variation creates a nested clickable line', (
    tester,
  ) async {
    await reviewPump(
      tester,
      reviewContract(
        source: NativeTree.fromPgn('[Result "*"]\n\n1. e4 e5 *'),
        evaluator: (_) async => const StockfishReview(0, ''),
      ),
    );

    var board = reviewBoard(tester);
    board.onMove!(dc.NormalMove.fromUci('d2d4'));
    await tester.pumpAndSettle();
    board = reviewBoard(tester);
    board.onMove!(dc.NormalMove.fromUci('d7d5'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('d4'));
    await reviewTap(tester, find.text('d4'));
    board = reviewBoard(tester);
    board.onMove!(dc.NormalMove.fromUci('c7c5'));
    await tester.pumpAndSettle();

    expect(find.text('c5'), findsOneWidget);
    expect(find.byType(ActionChip), findsNothing);
    await tester.ensureVisible(find.text('c5'));
    await reviewTap(tester, find.text('c5'));
    board = reviewBoard(tester);
    expect(board.controller.lastMove?.uci, 'c7c5');
    expect(find.textContaining('Variation:'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('long press promotes a variation and preserves PGN branches', (
    tester,
  ) async {
    final session = AnalysisSession.fromPgn(
      '[Event "Analysis"]\n[Result "*"]\n\n1. e4 e5 2. Nf3 *',
    );
    List<LegacyVariation> saved = const [];
    await reviewPump(
      tester,
      reviewContract(
        source: NativeTree.fromPgn(
          '[Event "Analysis"]\n[Result "*"]\n\n1. e4 e5 (1... c5 2. Nf3) 2. Nf3 *',
        ),
        evaluator: (_) async => const StockfishReview(0, 'a2a3'),
        onContentSaved: (variations) async {
          saved = fixtureLines(variations);
        },
      ),
    );

    await tester.ensureVisible(find.text('c5'));
    await tester.longPress(find.text('c5'));
    await tester.pumpAndSettle();
    expect(find.text('Promote variation'), findsOneWidget);
    expect(find.text('Make main line'), findsOneWidget);
    expect(find.text('Delete from here'), findsOneWidget);
    await reviewTap(tester, find.text('Promote variation'));

    await flushReviewContent(tester);
    expect(saved.first.sanMoves, ['e4', 'c5', 'Nf3']);
    expect(saved.first.children.single.sanMoves, ['e5', 'Nf3']);
    final exported = TreeFixture.export(session.pgn, const [], saved);
    expect(exported, contains('1. e4 c5 ( 1... e5 2. Nf3 ) 2. Nf3 *'));
  });

  testWidgets('long press deletes the selected move and continuation', (
    tester,
  ) async {
    final session = AnalysisSession.fromPgn(
      '[Result "*"]\n\n1. e4 e5 2. Nf3 *',
    );
    List<LegacyVariation> saved = const [];
    await reviewPump(
      tester,
      reviewContract(
        source: NativeTree.fromPgn(session.pgn),
        evaluator: (_) async => const StockfishReview(0, 'a2a3'),
        onContentSaved: (variations) async {
          saved = fixtureLines(variations);
        },
      ),
    );

    await tester.longPress(find.byKey(const ValueKey('mainline-move-1')));
    await tester.pumpAndSettle();
    await reviewTap(tester, find.text('Delete from here'));

    await flushReviewContent(tester);
    expect(saved.single.sanMoves, ['e4']);
    expect(find.text('e5'), findsNothing);
    expect(find.text('Nf3'), findsNothing);
  });

  testWidgets('full graph awaits an evaluation already in flight', (
    tester,
  ) async {
    const start = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';
    final firstEvaluation = Completer<StockfishReview>();
    var startEvaluations = 0;
    await tester.pumpWidget(
      reviewContract(
        source: NativeTree.fromPgn('1. e4 *'),
        maiaEvaluator: (_, _) async => 'd2d4',
        evaluator: (fen) {
          if (fen == start) {
            startEvaluations++;
            return firstEvaluation.future;
          }
          return Future.value(const StockfishReview(-40, 'g1f3'));
        },
      ),
    );
    await tester.pump();
    // Maia's selected-position result must not wait for the pending SF future.
    await tester.pump();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('maia-engine-line')),
        matching: find.text('d4'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Computer analysis'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('run-computer-analysis')));
    await tester.pump();
    expect(find.byType(AnalysisGraph), findsNothing);

    firstEvaluation.complete(const StockfishReview(120, 'e2e4'));
    await tester.pumpAndSettle();

    final paint = tester.widget<CustomPaint>(
      find.descendant(
        of: find.byType(AnalysisGraph),
        matching: find.byType(CustomPaint),
      ),
    );
    final painter = paint.painter! as AnalysisGraphPainter;
    expect(painter.scores.first.evaluation, 120);
    expect(startEvaluations, 1);
  });

  testWidgets('evaluation bar renders forced mate at both extremes', (
    tester,
  ) async {
    for (final mate in const [-1, 1]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 300,
              child: EvaluationBar(evaluation: 0, mate: mate),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'mate=$mate');
    }
  });

  testWidgets('stepping and graph selection survive a checkmate position', (
    tester,
  ) async {
    setTestView(tester, const Size(1080, 2400), pixelRatio: 3);

    const checkmate =
        'rnb1kbnr/pppp1ppp/8/4p3/6Pq/5P2/PPPPP2P/RNBQKBNR w KQkq - 1 3';

    Future<StockfishReview> evaluator(String fen) async => fen == checkmate
        ? const StockfishReview(0, '(none)', mate: -1)
        : const StockfishReview(25, 'e2e4');

    await reviewPump(
      tester,
      reviewContract(
        source: NativeTree.fromPgn('1. f3 e5 2. g4 Qh4#'),
        evaluator: evaluator,
      ),
    );

    for (var ply = 0; ply < 4; ply++) {
      await reviewTap(tester, find.byKey(const ValueKey('next-move-button')));
    }
    expect(find.text('#-1'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('Computer analysis'));
    await tester.pump();
    await reviewTap(
      tester,
      find.byKey(const ValueKey('run-computer-analysis')),
    );
    expect(find.byType(AnalysisGraph), findsOneWidget);
    await tester.tapAt(tester.getCenter(find.byType(AnalysisGraph)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('every next-move transition in the reported long game renders', (
    tester,
  ) async {
    setTestView(tester, const Size(1080, 2400), pixelRatio: 3);

    const pgn = '''
[Result "1/2-1/2"]

1. b4 e5 2. Bb2 Nc6 3. b5 Nd4 4. e3 Nxb5 5. Bxb5 c6 6. Be2 d6
7. Nf3 Nf6 8. c4 Be7 9. Nc3 O-O 10. O-O h6 11. a4 Nh7 12. d4 exd4
13. exd4 f5 14. d5 c5 15. Re1 f4 16. Bd3 Ng5 17. Nxg5 Bxg5 18. Ne4 f3
19. Nxg5 Qxg5 20. g3 Qh5 21. h4 Qg4 22. Be4 Bf5 23. Bxf3 Qh3
24. Qe2 Rae8 25. Qf1 Rxe1 26. Rxe1 Qxf1+ 27. Kxf1 Bd3+ 28. Be2 Bc2
29. a5 b6 30. axb6 axb6 31. Rc1 Be4 32. Ke1 Re8 33. Kd2 Bf5
34. Re1 Rf8 35. Bd3 Bg4 36. Re7 Rxf2+ 37. Kc3 Rf3 38. Rb7 Bf5
39. Rxb6 Rxd3+ 40. Kc2 Rxg3+ 41. Kc1 Rg1+ 42. Kd2 Rg2+
43. Kc1 Rg1+ 44. Kd2 Rg2+ 45. Kc1 Rg1+ 1/2-1/2
''';
    final parsed = dc.PgnGame.parsePgn(pgn);
    dc.Position replay = dc.PgnGame.startingPosition(parsed.headers);
    final positions = <String>[replay.fen];
    final uciMoves = <String>[];
    final sanMoves = <String>[];
    for (final node in parsed.moves.mainline()) {
      final move = replay.parseSan(node.san);
      expect(move, isNotNull, reason: node.san);
      uciMoves.add(standardUci(replay, move!));
      sanMoves.add(node.san);
      replay = replay.play(move);
      positions.add(replay.fen);
    }

    await reviewPump(
      tester,
      reviewContract(
        source: NativeTree.fromPgn(pgn),
        evaluator: (_) async => const StockfishReview(0, 'e2e4'),
      ),
    );
    final tabPanel = find.byKey(const ValueKey('analysis-tab-panel'));
    final initialPanelSize = tester.getSize(tabPanel);

    for (var ply = 1; ply < positions.length; ply++) {
      await tester.ensureVisible(find.byTooltip('Next move'));
      await reviewTap(tester, find.byTooltip('Next move'));
      expect(tester.takeException(), isNull, reason: 'failed at ply $ply');
    }
    final board = reviewBoard(tester);
    expect(board.controller.fen, positions.last);
    expect(tester.getSize(tabPanel), initialPanelSize);
    final moveList = find.byKey(const ValueKey('analysis-move-list'));
    final moveScroll = find.byKey(const ValueKey('analysis-move-scroll'));
    final selectedMove = find.byKey(const ValueKey('analysis-selected-move'));
    expect(moveScroll, findsOneWidget);
    expect(selectedMove, findsOneWidget);
    var scrollRect = tester.getRect(moveScroll);
    var selectedRect = tester.getRect(selectedMove);
    expect(selectedRect.top, greaterThanOrEqualTo(scrollRect.top - 0.5));
    expect(selectedRect.bottom, lessThanOrEqualTo(scrollRect.bottom + 0.5));
    final moveScrollable = find.descendant(
      of: moveList,
      matching: find.byType(SingleChildScrollView),
    );
    final scrollController = tester
        .widget<SingleChildScrollView>(moveScrollable)
        .controller!;
    expect(scrollController.offset, greaterThan(0));

    await tester.ensureVisible(find.byTooltip('Previous move'));
    await tester.longPress(find.byTooltip('Previous move'));
    await tester.pumpAndSettle();
    await reviewTap(tester, find.byTooltip('Next move'));

    expect(scrollController.offset, closeTo(0, 0.5));
    scrollRect = tester.getRect(moveScroll);
    selectedRect = tester.getRect(selectedMove);
    expect(selectedRect.top, greaterThanOrEqualTo(scrollRect.top - 0.5));
    expect(selectedRect.bottom, lessThanOrEqualTo(scrollRect.bottom + 0.5));
  });

  test('graph phase labels stay single-line through the final ply', () {
    final game = AnalysisSession.fromPgn(
      '1. e3 d5 2. c3 e6 3. Be2 Bd6 4. Nf3 f5 5. O-O Nf6 '
      '6. Bb5+ c6 7. Ba4 Nbd7 8. Ng5 Qe7 9. b4 O-O 10. Bb2 Ne4 '
      '11. Qh5 Nxg5 12. Qxg5 Qxg5 13. d4 Qh4 14. Bc1 Qxh2# 0-1',
    );
    for (final (positions, label, boundary) in [
      (game.positions, 'Middlegame', 27),
      (
        [...List.filled(28, dc.kInitialFEN), game.positions[27]],
        'Mittelspiel',
        28,
      ),
    ]) {
      expect(GamePhaseDetector.detect(positions).middlegamePly, boundary);
      for (final width in [200.0, 560.0]) {
        final canvas = _GraphLabelCanvas();
        AnalysisGraphPainter(
          scores: List.filled(positions.length, const StockfishReview(0, '')),
          positions: positions,
          middlegameLabel: label,
          selectedPly: 27,
        ).paint(canvas, Size(width, 130));
        expect(canvas.labels, hasLength(2));
        for (final (width, _, lines) in canvas.labels) {
          expect(lines, 1);
          expect(4 + width, lessThanOrEqualTo(130));
        }
        final rotations = canvas.invocations.where(
          (call) => call.invocation.memberName == #rotate,
        );
        expect(rotations, hasLength(canvas.labels.length));
        expect(
          rotations.map((call) => call.invocation.positionalArguments.single),
          everyElement(closeTo(pi / 2, 0.000001)),
        );
        final anchors = canvas.invocations
            .where((call) => call.invocation.memberName == #translate)
            .toList();
        for (var i = 0; i < canvas.labels.length; i++) {
          expect(
            anchors[i].invocation.positionalArguments.first,
            inInclusiveRange(canvas.labels[i].$2, width - 4),
          );
        }
        final boundaryX = boundary * width / (positions.length - 1);
        final anchor =
            anchors.last.invocation.positionalArguments.first as double;
        if (boundaryX + canvas.labels.last.$2 > width - 4) {
          expect(anchor, lessThan(boundaryX));
        }
      }
    }
  });

  test('analysis graph fills black above and white below the curve', () async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    AnalysisGraphPainter(
      scores: const [StockfishReview(0, ''), StockfishReview(0, '')],
      selectedPly: 0,
    ).paint(canvas, const Size(200, 100));
    final image = await recorder.endRecording().toImage(200, 100);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);

    Color pixelAt(int x, int y) {
      final offset = (y * 200 + x) * 4;
      return Color.fromARGB(
        bytes!.getUint8(offset + 3),
        bytes.getUint8(offset),
        bytes.getUint8(offset + 1),
        bytes.getUint8(offset + 2),
      );
    }

    expect(pixelAt(100, 25), const Color(0xff262421));
    expect(pixelAt(100, 75), const Color(0xffeeeeee));
  });

  test('checkmate position is handled without starting Stockfish', () async {
    const checkmate =
        'rnb1kbnr/pppp1ppp/8/4p3/6Pq/5P2/PPPPP2P/RNBQKBNR w KQkq - 1 3';
    final review = await StockfishAnalyzer.instance.evaluate(checkmate);

    expect(review.mate, -1);
    expect(review.bestMove, '(none)');
    expect(review.whiteWinningChances, lessThan(-0.99));
  });

  test('material arithmetic matches Lichess side-relative scoring', () {
    const fen = 'r5k1/3Q1pp1/2p4p/4P1b1/p3R3/3P4/6PP/R5K1 w - - 0 1';
    final difference = MaterialDifferenceData.fromFen(fen);

    expect(difference.white.score, 10);
    expect(difference.black.score, -10);
    expect(difference.white.pieces, {'q': 1, 'r': 1});
    expect(difference.black.pieces, {'p': 1, 'b': 1});
  });

  testWidgets('material icons use Lichess role order and positive-side score', (
    tester,
  ) async {
    setTestView(tester, const Size(1080, 2400), pixelRatio: 3);
    const fen = 'r5k1/3Q1pp1/2p4p/4P1b1/p3R3/3P4/6PP/R5K1 w - - 0 1';
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              MaterialDifference(fen: fen, side: dc.Side.white),
              MaterialDifference(fen: fen, side: dc.Side.black),
            ],
          ),
        ),
      ),
    );

    final whiteIcons = tester
        .widgetList<Icon>(
          find.descendant(
            of: find.byKey(const ValueKey('white-material')),
            matching: find.byType(Icon),
          ),
        )
        .toList();
    final blackIcons = tester
        .widgetList<Icon>(
          find.descendant(
            of: find.byKey(const ValueKey('black-material')),
            matching: find.byType(Icon),
          ),
        )
        .toList();
    expect(whiteIcons.map((icon) => icon.icon?.codePoint), [0xf447, 0xf445]);
    expect(blackIcons.map((icon) => icon.icon?.codePoint), [0xf443, 0xf43a]);
    expect(
      [...whiteIcons, ...blackIcons].map((icon) => icon.icon?.fontFamily),
      everyElement('LichessIcons'),
    );
    expect(
      [...whiteIcons, ...blackIcons].map((icon) => icon.size),
      everyElement(13.0),
    );
    final score = tester.widget<Text>(find.text('+10'));
    expect(score.style?.fontSize, 14.0);
    expect(score.style?.color?.a, closeTo(0.5, 0.01));
  });

  testWidgets('material display preserves bishop versus knight imbalance', (
    tester,
  ) async {
    const fen = '4k3/8/8/8/8/8/8/2B1K1n1 w - - 0 1';
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              MaterialDifference(fen: fen, side: dc.Side.white),
              MaterialDifference(fen: fen, side: dc.Side.black),
            ],
          ),
        ),
      ),
    );

    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Icon &&
            widget.icon == const IconData(0xf43a, fontFamily: 'LichessIcons'),
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Icon &&
            widget.icon == const IconData(0xf441, fontFamily: 'LichessIcons'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('+'), findsNothing);
  });

  testWidgets('material rows stay on the matching side of the board', (
    tester,
  ) async {
    const fen = 'rnbqk1nr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';
    await reviewPump(
      tester,
      const MaterialApp(
        home: GamePage(
          startingFen: fen,
          startingSide: PlayerSide.white,
          startingElo: 1600,
        ),
      ),
    );
    expect(tester.takeException(), isNull);

    final board = tester.getRect(find.byType(cg.Chessboard));
    final blackMaterial = tester.getRect(
      find.byKey(const ValueKey('black-material')),
    );
    final whiteMaterial = tester.getRect(
      find.byKey(const ValueKey('white-material')),
    );
    expect(blackMaterial.left, greaterThanOrEqualTo(board.right));
    expect(whiteMaterial.left, greaterThanOrEqualTo(board.right));
    expect(blackMaterial.bottom, lessThanOrEqualTo(whiteMaterial.top));
    setTestView(tester, const Size(390, 844));
    await tester.pumpAndSettle();
    final portraitBoard = tester.getRect(find.byType(cg.Chessboard));
    expect(
      tester.getRect(find.byKey(const ValueKey('black-material'))).bottom,
      lessThanOrEqualTo(portraitBoard.top),
    );
    expect(
      tester.getRect(find.byKey(const ValueKey('white-material'))).top,
      greaterThanOrEqualTo(portraitBoard.bottom),
    );
    expect(find.text('+3'), findsOneWidget);
  });
  group('Book review', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    setUpAll(OpeningNames.load);
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('actual table fills fork-trick gaps, both colors, and excludes later moves', () {
      final line = positions('$fork 6. Bd3 *');
      final book = BookReview.fromPositions(line);
      expect(book.lastPly, 10);
      expect(book.pliesFor(true), [1, 3, 5, 7, 9]);
      expect(book.pliesFor(false), [2, 4, 6, 8, 10]);
      expect(book.contains(0), isFalse);
      expect(book.contains(8), isTrue);
      expect(book.contains(9), isTrue);
      expect(book.contains(11), isFalse);
      expect(OpeningNames.lastNamedIndex([line[8]]), -1);
      expect(OpeningNames.lastNamedIndex([line[9]]), -1);
      expect(
        BookReview.fromPositions(line.take(9).toList()).lastPly,
        lessThan(8),
      );
      expect(BookReview.fromPositions([dc.kInitialFEN, 'invalid']).lastPly, 0);
    });

    test(
      'transpositions, Fried Liver and legal EP normalization use positions',
      () {
        final a = positions('1. e4 e5 2. Nf3 Nc6 3. Bb5 *');
        final b = positions('1. e4 Nc6 2. Nf3 e5 3. Bb5 *');
        expect(a.last.split(' ').take(4), b.last.split(' ').take(4));
        expect(BookReview.fromPositions(a).lastPly, 5);
        expect(BookReview.fromPositions(b).lastPly, 5);
        final liver = positions(
          '1. e4 e5 2. Nf3 Nc6 3. Bc4 Nf6 4. Ng5 d5 5. exd5 Nxd5 6. Nxf7 *',
        );
        expect(BookReview.fromPositions(liver).lastPly, 11);
        final raw = a.last.replaceFirst(RegExp(r'\d+ \d+$'), '77 90');
        expect(OpeningNames.lastNamedIndex([raw]), 0);
        final e4 = positions('1. e4 *').last;
        expect(
          OpeningNames.identifyPositions([e4.replaceFirst(' - ', ' e3 ')]),
          OpeningNames.identifyPositions([e4]),
        );
        final blackStart = positions(
          '[SetUp "1"]\n[FEN "${a[1]}"]\n\n1... e5 2. Nf3 Nc6 3. Bb5 *',
        );
        final book = BookReview.fromPositions(blackStart);
        expect(book.pliesFor(false), [1, 3]);
        expect(book.pliesFor(true), [2, 4]);
      },
    );

    for (final quality in GameAnalysisQuality.values) {
      test(
        '${quality.name}: skipped opening awards retain first later evidence window',
        () async {
          final session = AnalysisSession.fromPgn('$fork 6. Bd3 *');
          final scores = [
            for (var i = 0; i < session.positions.length; i++)
              StockfishReview(i == 11 ? -900 : 0, ''),
          ];
          final before = scores.map((s) => s.evaluation).toList();
          final accuracyBefore = GameAccuracy.fromScores(scores);
          final excluded = {for (var i = 1; i <= 10; i++) i};
          final raw = MoveClassifier.classify(
            scores: scores,
            positions: session.positions,
            uciMoves: session.uciMoves,
          );
          expect(
            raw.any(
              (m) =>
                  m.ply == 11 && m.classification == MoveClassification.blunder,
            ),
            isTrue,
          );
          final filtered = MoveClassifier.classify(
            scores: scores,
            positions: session.positions,
            uciMoves: session.uciMoves,
            excludedPlies: excluded,
          );
          expect(filtered.map((m) => m.ply), [11]);
          final job = MoveClassificationJob.spawn(
            scores: scores,
            positions: session.positions,
            uciMoves: session.uciMoves,
            excludedPlies: excluded,
          );
          final isolated = await job.result;
          await job.terminated;
          expect(isolated.map((m) => m.ply), [11]);
          expect(scores.map((s) => s.evaluation), before);
          expect(GameAccuracy.fromScores(scores).white, accuracyBefore.white);
        },
      );
    }

    test(
      'production model skips Book awards without changing the later decision',
      () async {
        final session = AnalysisSession.fromPgn('$fork 6. Bd3 *');
        final model = await OpenBrillyFinderAssets.load();
        final scores = [
          for (var i = 0; i < session.positions.length; i++)
            StockfishReview(i == 11 ? -900 : 0, ''),
        ];
        final trace = <Map<String, Object?>>[];
        final result = MoveClassifier.classify(
          scores: scores,
          positions: session.positions,
          uciMoves: session.uciMoves,
          exchangeModelJson: model,
          excludedPlies: {for (var i = 1; i <= 10; i++) i},
          trace: trace.add,
        );
        expect(trace.map((row) => row['ply']), [11]);
        expect(result.single.ply, 11);
        expect(result.single.classification, MoveClassification.blunder);
      },
    );

    testWidgets(
      'Book count wraps by side; other grade navigation skips opening annotations',
      (tester) async {
        setTestView(tester, const Size(430, 1050));
        var selected = 10;
        final book = BookReview.fromPositions(positions('$fork *'));
        Widget summary() => host(
          Scaffold(
            body: MoveClassificationSummary(
              moves: const [
                ClassifiedMove(
                  ply: 8,
                  classification: MoveClassification.brilliant,
                ),
                ClassifiedMove(
                  ply: 11,
                  classification: MoveClassification.brilliant,
                ),
              ],
              book: book,
              selectedPly: selected,
              onSelected: (p) => selected = p,
            ),
          ),
        );
        await tester.pumpWidget(summary());
        await tester.tap(count('book', true));
        expect(selected, 1);
        await tester.pumpWidget(summary());
        await tester.tap(count('book', true));
        expect(selected, 3);
        await tester.tap(count('book', false));
        expect(selected, 2);
        await tester.tap(count('brilliant', true));
        expect(selected, 11);
        await tester.tap(count('brilliant', false));
        expect(selected, 11, reason: 'zero count disabled');
        expect(
          tester.getTopLeft(row('book')).dy,
          greaterThan(tester.getTopLeft(row('brilliant')).dy),
        );
        expect(
          tester.getTopLeft(row('book')).dy,
          lessThan(tester.getTopLeft(row('good')).dy),
        );
      },
    );

    for (final quality in GameAnalysisQuality.values) {
      testWidgets(
        '${quality.name}: full rerun replaces old grades and leaves Book moves ungraded',
        (tester) async {
          setTestView(tester, const Size(430, 1200));
          String? output;
          await mount(
            tester,
            analyzedGame(),
            quality: quality,
            save: (tree) async => output = tree.export(),
            classifier:
                ({
                  required scores,
                  required positions,
                  required uciMoves,
                }) async => [
                  const ClassifiedMove(
                    ply: 8,
                    classification: MoveClassification.brilliant,
                  ),
                  const ClassifiedMove(
                    ply: 10,
                    classification: MoveClassification.blunder,
                  ),
                  const ClassifiedMove(
                    ply: 11,
                    classification: MoveClassification.mistake,
                  ),
                ],
          );
          await tester.tap(find.byTooltip('Computer analysis'));
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text('Run computer analysis'));
          await tester.tap(find.text('Run computer analysis'));
          await tester.pumpAndSettle();
          expect(
            tester
                .widget<MoveClassificationSummary>(
                  find.byType(MoveClassificationSummary),
                )
                .book
                .lastPly,
            10,
          );
          await flushReviewContent(tester);
          final restored = NativeTree.fromPgn(output!);
          expect(
            PgnAnalysisAnnotations.read(restored).classifications
                .map((m) => m.ply),
            [11],
          );
          expect(restored.playedMoves.elementAt(7).nags, [14]);
          expect(restored.playedMoves.elementAt(9).nags ?? [], isEmpty);
        },
      );
    }

    testWidgets(
      'selected opening has the Book badge; a sideline cannot inherit it',
      (tester) async {
        setTestView(tester, const Size(430, 1050));
        await mount(tester, analyzedGame());
        final move = find.byKey(const ValueKey('mainline-move-7'));
        await tester.ensureVisible(move);
        await tester.tap(move);
        await tester.pumpAndSettle();
        expect(reviewPainter(tester).book, isTrue);
        expect(reviewPainter(tester).classification, isNull);
        expect(find.text('Nxe4⩲'), findsOneWidget);
        final sideline = find.text('c5!!');
        await tester.ensureVisible(sideline);
        await tester.tap(sideline);
        await tester.pumpAndSettle();
        // The sideline has no review overlay, so no inherited Book badge.
        expect(
          find.byKey(const ValueKey('review-board-overlay')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Fast analysis can be reopened and replaced by Thorough, including an empty result',
      (tester) async {
        setTestView(tester, const Size(430, 1200));
        var source = analyzedGame();
        var run = 0;
        for (final quality in [
          GameAnalysisQuality.fast,
          GameAnalysisQuality.thorough,
          GameAnalysisQuality.thorough,
        ]) {
          String? saved;
          await mount(
            tester,
            source,
            quality: quality,
            save: (tree) async => saved = tree.export(),
            classifier:
                ({
                  required scores,
                  required positions,
                  required uciMoves,
                }) async {
                  run++;
                  return run == 3
                      ? []
                      : [
                          ClassifiedMove(
                            ply: 11,
                            classification: run == 1
                                ? MoveClassification.blunder
                                : MoveClassification.good,
                          ),
                        ];
                },
          );
          await tester.tap(find.byTooltip('Computer analysis'));
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text('Run computer analysis'));
          await tester.tap(find.text('Run computer analysis'));
          await tester.pumpAndSettle();
          await flushReviewContent(tester);
          source = NativeTree.fromPgn(saved!);
          final marks = PgnAnalysisAnnotations.read(source).classifications;
          expect(
            marks.map((m) => m.classification),
            run == 3
                ? []
                : [
                    run == 1
                        ? MoveClassification.blunder
                        : MoveClassification.good,
                  ],
          );
          expect(marks.every((m) => m.ply == 11), isTrue);
          expect(source.playedMoves.elementAt(7).nags, [14]);
          // Lose all route-local state before the next quality rerun.
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpAndSettle();
        }
      },
    );

    testWidgets('deleting the later named continuation removes gap labels', (
      tester,
    ) async {
      setTestView(tester, const Size(430, 1200));
      String? saved;
      await mount(
        tester,
        analyzedGame(),
        editable: true,
        save: (tree) async => saved = tree.export(),
      );
      final d5 = find.byKey(const ValueKey('mainline-move-9'));
      await tester.ensureVisible(d5);
      await tester.longPress(d5);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete from here'));
      await tester.pumpAndSettle();
      final nxe4 = find.byKey(const ValueKey('mainline-move-7'));
      expect(
        find.descendant(of: nxe4, matching: find.byType(BookReviewIcon)),
        findsNothing,
      );
      await flushReviewContent(tester);
      final tree = NativeTree.fromPgn(saved!);
      expect(tree.playedMoves.length, 9);
    });

    testWidgets(
      'source replacement clears the old Book boundary, graph and badge',
      (tester) async {
        setTestView(tester, const Size(430, 1050));
        await mount(tester, analyzedGame());
        final e4 = find.byKey(const ValueKey('mainline-move-0'));
        await tester.tap(e4);
        await tester.pumpAndSettle();
        expect(reviewPainter(tester).book, isTrue);
        await mount(tester, NativeTree.fromPgn('1. d4 d5 *'));
        expect(find.byType(BookReviewIcon), findsNothing);
        await tester.tap(find.byTooltip('Computer analysis'));
        await tester.pumpAndSettle();
        expect(find.byType(AnalysisGraph), findsNothing);
      },
    );

    for (final locale in AppLocalizations.supportedLocales) {
      testWidgets(
        '${locale.languageCode}: localized Book row stays usable at large text',
        (tester) async {
          setTestView(tester, const Size(320, 1000));
          final semantics = tester.ensureSemantics();
          await tester.pumpWidget(
            host(
              Scaffold(
                body: SingleChildScrollView(
                  child: Column(
                    children: [
                      MoveClassificationSummary(
                        moves: const [],
                        book: BookReview.fromPositions(positions('$fork *')),
                        selectedPly: 0,
                        onSelected: (_) {},
                      ),
                    ],
                  ),
                ),
              ),
              locale: locale,
              scale: 2,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final l = AppLocalizations.of(
            tester.element(find.byType(MoveClassificationSummary)),
          )!;
          expect(find.text(l.classificationBook), findsOneWidget);
          semantics.dispose();
        },
      );
    }
  });
}
