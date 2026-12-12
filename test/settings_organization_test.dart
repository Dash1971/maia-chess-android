import 'fixtures/view.dart';
import 'fixtures/session_storage.dart';

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/l10n/app_localizations.dart';
import 'package:maia_chess/main.dart';
import 'package:maia_chess/src/lichess/widgets/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'endgame_drill_controller_test.dart' show checkpoint, queenRoot;
import 'fixtures/widget_actions.dart';

class _SettingsCapture extends SamplingCapture {
  bool blockReset = false;
  bool failReset = false;
  @override
  bool get busy => blockReset || super.busy;
  @override
  Future<void> setEnabled(bool value) async {
    if (failReset) throw StateError('Test preference failure');
    await super.setEnabled(value);
  }

  @override
  Future<void> initialize() async {}
  @override
  Future<void> loadStoredData() async {}
}

Widget settingsApp({
  Locale locale = const Locale('en'),
  double scale = 1,
  AppLanguageController? language,
  Widget? home,
}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xff5d735f),
      brightness: Brightness.dark,
    ),
    scaffoldBackgroundColor: const Color(0xff171a18),
    useMaterial3: true,
    fontFamilyFallback:
        Platform.environment['MAIA_SETTINGS_JAPANESE_FONT'] != null
        ? const ['ScreenshotJapanese']
        : null,
  ),
  locale: locale,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!,
  ),
  home: language == null
      ? home ?? const GamePage()
      : ListenableBuilder(
          listenable: language,
          builder: (context, _) => AppLanguageSettings(
            selectedCode: language.selectedCode,
            onChanged: language.select,
            child: const GamePage(),
          ),
        ),
);

Finder key(String value) => find.byKey(ValueKey(value));
Future<void> openSettings(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await tester.tapAndSettle(key('home-settings-button'));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _SettingsCapture capture;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    capture = _SettingsCapture()
      ..enabled = true
      ..records = 24;
    SamplingCapture.instance = capture;
  });
  tearDown(() {
    capture.dispose();
    SamplingCapture.instance = SamplingCapture();
  });

  testWidgets(
    'reset restores every Settings preference and preserves stored game data',
    (tester) async {
      final before = <String, Object>{
        'premovesEnabled': false,
        'premovePenalty': true,
        'multiplePremoves': true,
        'autoClaimThreefold': true,
        'humanTiming': false,
        'maiaUseMoveHistoryV1': true,
        'temperatureV2': 0.5,
        'topPV2': 0.9,
        'analysisElo': 1800,
        secondMaiaEnabledPreferenceKey: true,
        secondMaiaEloPreferenceKey: 2200,
        gameAnalysisQualityPreferenceKey: 'thorough',
        gameSoundsPreferenceKey: true,
        gameHapticsPreferenceKey: false,
        'chessnutBoardSounds': false,
        samplingCapturePreference: true,
        appLanguagePreferenceKey: 'ja',
        maiaScorePreferenceKey: true,
        appAppearancePreferenceKey: const AppAppearance(
          mode: ThemeMode.light,
          systemColors: true,
          pureBlack: true,
        ).encode(),
        boardPreferenceKey: const BoardPreferences(
          board: BoardDesign.blue,
          pieces: PieceDesign.merida,
          coordinates: false,
          lastMove: false,
        ).encode(),
        'endgameDrillSettingsV1': jsonEncode({
          'kind': 'bishopKnight',
          'noPawns': true,
          'elo': 2400,
          'times': {
            'queen': {'preset': 'custom', 'seconds': 17, 'increment': 2},
            'bishopKnight': {'preset': '120', 'seconds': 120, 'increment': 0},
          },
        }),
        'savedGame': 'saved-session-sentinel',
        'recentGames': 'saved-games-sentinel',
        maiaPlayEloPreferenceKey: 1800,
      };
      final drillBefore = checkpoint(
        const DrillConfig(kind: EndgameKind.queen, seconds: 17, increment: 2),
        queenRoot,
        moves: ['d3d4', 'h8h7'],
        remaining: 12000,
      );
      SharedPreferences.setMockInitialValues(before);
      await seedDrillCheckpoint(drillBefore);
      final language = AppLanguageController(
        stored: before[appLanguagePreferenceKey],
      );
      addTearDown(language.dispose);
      await tester.pumpWidget(settingsApp(language: language));
      await openSettings(tester);
      final prefs = await SharedPreferences.getInstance();
      for (final entry in before.entries) {
        expect(prefs.get(entry.key), entry.value);
      }
      for (final id in [
        'analysis-rating-setting',
        'second-maia-engine-setting',
        'second-maia-rating-setting',
        'game-analysis-quality-thorough',
      ]) {
        expect(
          find.descendant(
            of: key('analysis-settings-section'),
            matching: key(id),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: key('engine-settings-section'),
            matching: key(id),
          ),
          findsNothing,
        );
      }
      expect(
        find.textContaining('See information button for details.'),
        findsNothing,
      );
      for (final id in [
        'premove-penalty-setting',
        'multiple-premoves-setting',
      ]) {
        expect(tester.widget<SwitchSettingTile>(key(id)).onChanged, isNull);
      }
      await tester.ensureVisible(key('premoves-setting'));
      await tester.tapAndSettle(
        find.descendant(
          of: key('premoves-setting'),
          matching: find.byType(Switch),
        ),
      );
      for (final id in [
        'premove-penalty-setting',
        'multiple-premoves-setting',
      ]) {
        final child = tester.widget<SwitchSettingTile>(key(id));
        expect(child.onChanged, isNotNull);
        expect(child.value, isTrue);
        expect(tester.getSize(key(id)).height, greaterThanOrEqualTo(48));
      }
      expect(
        find.descendant(
          of: key('engine-settings-section'),
          matching: key('reset-settings-defaults'),
        ),
        findsNothing,
      );
      await tester.ensureVisible(key('reset-settings-defaults'));
      await tester.tapAndSettle(key('reset-settings-defaults'));
      await tester.tapAndSettle(key('confirm-reset-settings'));
      final defaults = <String, Object>{
        'premovesEnabled': true,
        'premovePenalty': false,
        'multiplePremoves': false,
        'autoClaimThreefold': false,
        'humanTiming': true,
        'maiaUseMoveHistoryV1': false,
        'temperatureV2': 1.0,
        'topPV2': 0.95,
        'maxOpeningVarietyV1': true,
        'analysisElo': 1500,
        secondMaiaEnabledPreferenceKey: false,
        secondMaiaEloPreferenceKey: 2600,
        gameAnalysisQualityPreferenceKey: 'fast',
        gameSoundsPreferenceKey: false,
        gameHapticsPreferenceKey: true,
        'chessnutBoardSounds': true,
        samplingCapturePreference: false,
        appAppearancePreferenceKey: const AppAppearance().encode(),
        maiaScorePreferenceKey: false,
        boardPreferenceKey: const BoardPreferences().encode(),
      };
      for (final entry in defaults.entries) {
        expect(prefs.get(entry.key), entry.value);
      }
      for (final id in ['savedGame', 'recentGames', maiaPlayEloPreferenceKey]) {
        expect(prefs.get(id), before[id]);
      }
      expect(prefs.containsKey('endgameDrillSettingsV1'), isFalse);
      final recovered = EndgameDrillController();
      await recovered.restore();
      expect(recovered.problem, isNull);
      expect(recovered.moves, ['d3d4', 'h8h7']);
      expect(recovered.config!.seconds, 17);
      expect(recovered.config!.increment, 2);
      expect(recovered.remainingMillis, 12000);
      expect(recovered.paused, true);
      recovered.dispose();
      final converted = (await EndgameDrillStore().load())!;
      final original = drillBefore;
      expect(converted['version'], 3);
      expect(converted['schema'], 2);
      for (final field in [
        'config',
        'root',
        'seedId',
        'playerWhite',
        'attemptId',
        'startedAt',
        'remainingMillis',
        'timedOut',
        'moves',
        'recent',
      ]) {
        expect(converted[field], original[field], reason: field);
      }
      final convertedTree = NativeTree.fromJson(
        (converted['game'] as Map)['tree'] as Map,
      );
      expect(convertedTree.playedPath.size, 2);
      expect(convertedTree.root.position.fen, queenRoot);
      expect(capture.records, 24);
      expect(capture.enabled, isFalse);
      expect(language.selectedCode, isNull);
      expect(prefs.containsKey(appLanguagePreferenceKey), isFalse);
      expect(
        tester.getTopLeft(key('reset-settings-defaults')).dy,
        lessThan(tester.getTopLeft(key('copy-diagnostics')).dy),
      );
      expect(key('second-maia-rating-setting'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidgetAndSettle(const SizedBox());
      await tester.pumpWidget(settingsApp(language: language));
      await openSettings(tester);
      expect(
        tester.widget<SwitchSettingTile>(key('game-sounds-setting')).value,
        isFalse,
      );
      expect(
        tester.widget<SwitchSettingTile>(key('game-haptics-setting')).value,
        isTrue,
      );
      expect(
        tester.widget<SwitchSettingTile>(key('chessnut-sounds-toggle')).value,
        isTrue,
      );
      expect(key('game-analysis-quality-fast'), findsOneWidget);
      for (final entry in defaults.entries) {
        expect(prefs.get(entry.key), entry.value);
      }
      await tester.pumpWidgetAndSettle(const SizedBox());
      await tester.pumpWidgetAndSettle(
        settingsApp(home: const EndgameDrillsPage()),
      );
      final kinds = find.byType(DropdownButtonFormField<EndgameKind>);
      expect(
        tester.widget<DropdownButtonFormField<EndgameKind>>(kinds).initialValue,
        EndgameKind.pawnWin,
      );
      expect(tester.widget<Slider>(find.byType(Slider)).value, 1800);
      for (final kind in EndgameKind.values) {
        tester.widget<DropdownButtonFormField<EndgameKind>>(kinds).onChanged!(
          kind,
        );
        await tester.pump();
        expect(
          tester
              .widget<DropdownButtonFormField<String>>(
                find.byType(DropdownButtonFormField<String>),
              )
              .initialValue,
          '${kind.defaultSeconds}',
        );
      }
      final s = AppLocalizations.of(
        tester.element(find.byType(EndgameDrillsPage)),
      )!;
      expect(find.text(s.drillResume), findsOneWidget);
      expect(await EndgameDrillStore().load(), converted);
      await tester.pumpWidgetAndSettle(const SizedBox());
    },
  );

  testWidgets(
    'reset respects capture operations and recovers from a failed write',
    (tester) async {
      await tester.pumpWidget(settingsApp());
      await openSettings(tester);
      capture.blockReset = true;
      capture.notifyListeners();
      await tester.pump();
      await tester.ensureVisible(key('reset-settings-defaults'));
      expect(
        tester.widget<TextButton>(key('reset-settings-defaults')).onPressed,
        isNull,
      );
      capture.blockReset = false;
      capture.failReset = true;
      capture.notifyListeners();
      await tester.pumpAndSettle();
      await tester.tapAndSettle(key('reset-settings-defaults'));
      await tester.tapAndSettle(key('confirm-reset-settings'));
      expect(
        find.text('Some settings could not be reset. Please try again.'),
        findsOneWidget,
      );
      expect(capture.records, 24);
      expect(capture.enabled, isTrue);
      capture.failReset = false;
      await tester.tapAndSettle(key('reset-settings-defaults'));
      await tester.tapAndSettle(key('confirm-reset-settings'));
      expect(capture.enabled, isFalse);
      expect(capture.records, 24);
      expect(tester.takeException(), isNull);
      await tester.pumpWidgetAndSettle(const SizedBox());
    },
  );

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets(
      'reset confirmation preserves settings on dismissal in ${locale.languageCode}',
      (tester) async {
        setTestView(tester, const Size(320, 568));
        final before = <String, Object>{
          'endgameDrillSettingsV1': '{"kind":"rook","noPawns":true}',
          'endgameDrillSessionV1': 'untouched-drill-checkpoint',
          'temperatureV2': 0.5,
          'humanTiming': true,
          samplingCapturePreference: true,
          appLanguagePreferenceKey: locale.languageCode,
          maiaScorePreferenceKey: true,
          boardPreferenceKey: const BoardPreferences(
            coordinates: false,
            magnify: false,
          ).encode(),
        };
        SharedPreferences.setMockInitialValues(before);
        await tester.pumpWidget(settingsApp(locale: locale, scale: 2));
        await openSettings(tester);
        final strings = await AppLocalizations.delegate.load(locale);
        final prefs = await SharedPreferences.getInstance();
        for (final dismiss in ['cancel', 'back', 'outside']) {
          await tester.ensureVisible(key('reset-settings-defaults'));
          await tester.tapAndSettle(key('reset-settings-defaults'));
          expect(find.text(strings.resetSettingsConfirmation), findsOneWidget);
          expect(find.text(strings.resetSettingsKeepData), findsOneWidget);
          expect(key('confirm-reset-settings').hitTestable(), findsOneWidget);
          if (dismiss == 'cancel') {
            await tester.tap(find.text(strings.cancel));
          } else if (dismiss == 'back') {
            await tester.binding.handlePopRoute();
          } else {
            await tester.tapAt(const Offset(1, 1));
          }
          await tester.pumpAndSettle();
          expect(find.byType(AlertDialog), findsNothing);
          for (final entry in before.entries) {
            expect(prefs.get(entry.key), entry.value);
          }
          expect(capture.enabled, isTrue);
          expect(capture.records, 24);
          expect(tester.takeException(), isNull);
        }
        await tester.pumpWidgetAndSettle(const SizedBox());
      },
    );
  }

  testWidgets('reset confirmation cannot proceed while capture becomes busy', (
    tester,
  ) async {
    await tester.pumpWidget(settingsApp());
    await openSettings(tester);
    await tester.ensureVisible(key('reset-settings-defaults'));
    await tester.tapAndSettle(key('reset-settings-defaults'));
    capture.blockReset = true;
    capture.notifyListeners();
    await tester.pump();
    expect(
      tester.widget<TextButton>(key('confirm-reset-settings')).onPressed,
      isNull,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    capture.blockReset = false;
    capture.notifyListeners();
    await tester.pumpAndSettle();
    expect(capture.enabled, isTrue);
    expect(capture.records, 24);
    await tester.pumpWidgetAndSettle(const SizedBox());
  });

  testWidgets(
    'all settings actions remain accessible at 320px and 200% in every language',
    (tester) async {
      setTestView(tester, const Size(320, 568));
      final semantics = tester.ensureSemantics();
      try {
        for (final locale in AppLocalizations.supportedLocales) {
          SharedPreferences.setMockInitialValues({
            secondMaiaEnabledPreferenceKey: true,
          });
          final strings = await AppLocalizations.delegate.load(locale);
          await tester.pumpWidget(settingsApp(locale: locale, scale: 2));
          await openSettings(tester);
          for (final id in [
            'premove-penalty-setting',
            'multiple-premoves-setting',
            'maia-history-help',
            'sampling-actions',
            'clear-sampling-data',
            'second-maia-engine-setting',
            'second-maia-rating-setting',
            'game-analysis-quality-fast',
            'reset-settings-defaults',
          ]) {
            final switches = find.descendant(
              of: key(id),
              matching: find.byType(Switch),
            );
            final target = switches.evaluate().isNotEmpty ? switches : key(id);
            await tester.ensureVisible(target);
            await tester.pumpAndSettle();
            expect(
              target.hitTestable(),
              findsOneWidget,
              reason: '${locale.languageCode}: $id',
            );
            expect(
              tester.takeException(),
              isNull,
              reason: '${locale.languageCode}: $id',
            );
          }
          await tester.ensureVisible(key('maia-history-help'));
          await tester.pumpAndSettle();
          final helpNode = tester.getSemantics(key('maia-history-help'));
          expect(
            helpNode.getSemanticsData().tooltip,
            '${strings.help} ${strings.maiaHistorySetting}',
          );
          final switchNode = tester.getSemantics(
            find.descendant(
              of: key('maia-history-setting'),
              matching: find.byType(Switch),
            ),
          );
          expect(helpNode.id, isNot(switchNode.id));
          expect(switchNode.label, strings.maiaHistorySetting);
          await tester.ensureVisible(key('sampling-actions'));
          await tester.pumpAndSettle();
          expect(
            tester.getSize(key('clear-sampling-data')).shortestSide,
            greaterThanOrEqualTo(48),
          );
          expect(
            tester.getSize(key('sampling-actions')).shortestSide,
            greaterThanOrEqualTo(48),
          );
          expect(
            tester.getCenter(key('sampling-actions')).dy,
            tester.getCenter(key('clear-sampling-data')).dy,
          );
          expect(
            tester
                .getSemantics(key('clear-sampling-data'))
                .getSemanticsData()
                .tooltip,
            strings.clearSamplingData,
          );
          expect(
            tester
                .getSemantics(
                  find.descendant(
                    of: key('sampling-actions'),
                    matching: find.byType(IconButton),
                  ),
                )
                .getSemanticsData()
                .tooltip,
            contains(strings.shareAndExport),
          );
          await tester.pumpWidgetAndSettle(const SizedBox());
        }
      } finally {
        semantics.dispose();
      }
    },
  );

  // Actual Settings screen, opt-in only. No emulator/APK build or CI goldens.
  final output = Platform.environment['MAIA_SETTINGS_SCREENSHOT_DIR'];
  if (output != null) {
    testWidgets('render Settings proposal', (tester) async {
      setTestView(tester, const Size(412, 892));
      final previousShadows = debugDisableShadows;
      debugDisableShadows = false;
      try {
        final font = Platform.environment['MAIA_REPORT_FONT']!;
        final loader = FontLoader('Roboto')
          ..addFont(
            Future.value(ByteData.sublistView(File(font).readAsBytesSync())),
          );
        await tester.runAsync(loader.load);
        final japaneseFont =
            Platform.environment['MAIA_SETTINGS_JAPANESE_FONT'];
        if (japaneseFont != null) {
          final japanese = FontLoader('ScreenshotJapanese')
            ..addFont(
              Future.value(
                ByteData.sublistView(File(japaneseFont).readAsBytesSync()),
              ),
            );
          await tester.runAsync(japanese.load);
        }
        final locale = Locale(
          Platform.environment['MAIA_SETTINGS_LOCALE'] ?? 'en',
        );
        final strings = await AppLocalizations.delegate.load(locale);
        for (final family in ['MaterialIcons', 'LichessIcons']) {
          final loader = FontLoader(family)
            ..addFont(
              rootBundle.load(
                family == 'MaterialIcons'
                    ? 'fonts/MaterialIcons-Regular.otf'
                    : 'assets/fonts/LichessIcons.ttf',
              ),
            );
          await tester.runAsync(loader.load);
        }
        SharedPreferences.setMockInitialValues({
          secondMaiaEnabledPreferenceKey: true,
        });
        final boundaryKey = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundaryKey,
            child: settingsApp(locale: locale),
          ),
        );
        await openSettings(tester);
        Future<void> shot(String name) async {
          await tester.pumpAndSettle();
          final boundary =
              boundaryKey.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          await tester.runAsync(() async {
            final image = await boundary.toImage(pixelRatio: 2);
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            await Directory(output).create(recursive: true);
            await File('$output/$name.png')
                .writeAsBytes(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }

        for (final section in ['game', 'engine', 'analysis']) {
          await Scrollable.ensureVisible(
            tester.element(key('$section-settings-section')),
            alignment: 0,
          );
          await shot(section);
        }
        await tester.ensureVisible(key('copy-diagnostics'));
        await shot('reset-settings');
        await tester.tap(key('reset-settings-defaults'));
        await shot('reset-confirmation');
        await tester.tapAndSettle(find.text(strings.cancel));
        await tester.ensureVisible(key('sampling-help'));
        await tester.tap(key('sampling-help'));
        await shot('engine-help');
        await tester.tapAndSettle(find.text(strings.close));
        await tester.ensureVisible(key('maia-history-help'));
        await tester.tap(key('maia-history-help'));
        await shot('history-help');
        await tester.tapAndSettle(find.text(strings.close));
        final samplingHelp = find.descendant(
          of: key('sampling-data-toggle'),
          matching: find.byType(IconButton),
        );
        await tester.ensureVisible(samplingHelp);
        await tester.tap(samplingHelp);
        await shot('sampling-help');
        await tester.tapAndSettle(find.text(strings.close));
        await tester.ensureVisible(key('sampling-actions'));
        await tester.tap(key('sampling-actions'));
        await shot('sampling-menu');
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tester.pumpWidgetAndSettle(const SizedBox());
      } finally {
        debugDisableShadows = previousShadows;
      }
    });
  }
}
