import 'fixtures/saved_game.dart';

import 'package:chessground/chessground.dart' as cg;
import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:maia_chess/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'fixtures/electronic_board.dart';
import 'fixtures/launch_game.dart' show TestClock;
import 'fixtures/home_board_setup.dart';
import 'fixtures/widget_actions.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Chessnut state changes language while preserving saved PGN', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, (_) async => null);
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, null),
    );
    await ActiveSessionStore.save({
      'type': 'game',
      'recentState': 'incomplete',
      'pgn': '1. e4 e5 2. Nf3 Nc6 *',
      'status':
          'Your move on Chessnut.', // Canonical status from a legacy save.
      'electronicBoard': 'chessnut-go',
      'clockPaused': true,
    });
    dc.Position position = dc.Chess.initial;
    for (final san in ['e4', 'e5', 'Nf3', 'Nc6']) {
      position = playSan(position, san);
    }
    final board = SimulatedElectronicBoard()..connectFen = position.fen;
    final locale = ValueNotifier(const Locale('ja'));
    addTearDown(locale.dispose);
    await tester.pumpWidgetAndSettle(
      ValueListenableBuilder<Locale>(
        valueListenable: locale,
        builder: (context, value, _) => MaterialApp(
          locale: value,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: GamePage(electronicBoardTransport: board),
        ),
      ),
    );
    await tester.openRecentGame();
    expect(find.text('Chessnut未接続'), findsOneWidget);
    await tester.tapAndSettle(
      find.byKey(const ValueKey('chessnut-inline-reconnect')),
    );
    expect(find.text('Chessnutで指してください。'), findsOneWidget);
    locale.value = const Locale('es');
    await tester.pumpAndSettle();
    expect(find.text('Haz tu jugada en Chessnut.'), findsOneWidget);
    expect(find.text('Chessnutで指してください。'), findsNothing);
    await tester.tapAndSettle(
      find.byKey(const ValueKey('chessnut-status-button')),
    );
    await tester.tapAndSettle(
      find.widgetWithText(ListTile, 'Jugar en la aplicación'),
    );
    final saved = await loadActiveSession();
    expect(saved!['pgn'], contains('1. e4 e5 2. Nf3 Nc6'));
    expect(saved['status'], 'Your move.');
    expect(saved['statusCode'], 'yourMove');
    expect(saved['pgn'], isNot(contains('Juega')));
    expect(tester.takeException(), isNull);
    await tester.pumpWidgetAndSettle(const SizedBox.shrink());
    await board.close();
  });

  testWidgets('open conclusion updates title and actions after locale change', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, (_) async => null);
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, null),
    );
    final locale = ValueNotifier(const Locale('en'));
    addTearDown(locale.dispose);
    await tester.pumpWidgetAndSettle(
      ValueListenableBuilder<Locale>(
        valueListenable: locale,
        builder: (context, value, _) => MaterialApp(
          locale: value,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: const GamePage(
            startingFen: '7k/8/5KQ1/8/8/8/8/8 w - - 0 1',
            startingSide: PlayerSide.white,
          ),
        ),
      ),
    );
    final board = tester.widget<cg.Chessboard>(
      find.byKey(const ValueKey('game-board')),
    );
    board.onMove!(dc.NormalMove.fromUci('g6g7'));
    await tester.pumpAndSettle();
    expect(find.text('White is victorious'), findsOneWidget);
    final before = await loadActiveSession();
    locale.value = const Locale('es');
    await tester.pumpAndSettle();
    final strings = await AppLocalizations.delegate.load(const Locale('es'));
    expect(find.text(strings.whiteIsVictorious), findsOneWidget);
    expect(find.text(strings.analysisBoard), findsOneWidget);
    expect(find.text(strings.rematch), findsOneWidget);
    expect(find.text('White is victorious'), findsNothing);
    expect(
      find.byKey(const ValueKey('game-conclusion-dialog')),
      findsOneWidget,
    );
    final after = await loadActiveSession();
    expect(after!['pgn'], before!['pgn']);
    expect(after['statusCode'], before['statusCode']);
    expect(tester.takeException(), isNull);
    await tester.pumpWidgetAndSettle(const SizedBox.shrink());
  });

  testWidgets(
    'upstream clock display survives locale changes without altering saved milliseconds',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, (_) async => null);
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(maiaEngineChannel, null),
      );
      await ActiveSessionStore.save({
        'type': 'game',
        'recentState': 'incomplete',
        'pgn': '1. e4 e5 *',
        'timePreset': 'blitz',
        'whiteMillis': 9500,
        'blackMillis': 180000,
        'clockPaused': true,
      });
      final locale = ValueNotifier(const Locale('en'));
      addTearDown(locale.dispose);
      await tester.pumpWidgetAndSettle(
        ValueListenableBuilder<Locale>(
          valueListenable: locale,
          builder: (context, value, _) => MaterialApp(
            locale: value,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: GamePage(clockFactory: () => TestClock(0)),
          ),
        ),
      );
      await tester.openRecentGame();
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
        '0:09.5',
      );
      locale.value = const Locale('es');
      await tester.pumpAndSettle();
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
        '0:09.5',
      );
      expect((await loadActiveSession())!['whiteMillis'], 9500);
      expect(tester.takeException(), isNull);
      await tester.pumpWidgetAndSettle(const SizedBox.shrink());
    },
  );

  testWidgets(
    'open About dialog updates paragraphs and links after locale change',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      PackageInfo.setMockInitialValues(
        appName: 'Mobile Maia Preview',
        packageName: 'maia_chess',
        version: '1.0',
        buildNumber: '1',
        buildSignature: '',
      );
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, (_) async => null);
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(maiaEngineChannel, null),
      );
      final locale = ValueNotifier(const Locale('en'));
      addTearDown(locale.dispose);
      await tester.pumpWidgetAndSettle(
        ValueListenableBuilder<Locale>(
          valueListenable: locale,
          builder: (context, value, _) => MaterialApp(
            locale: value,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: const GamePage(),
          ),
        ),
      );
      await tester.tapAndSettle(find.byTooltip('About'));
      final english = await AppLocalizations.delegate.load(const Locale('en'));
      expect(find.text(english.aboutPoweredBy), findsOneWidget);
      expect(
        find.text(
          MaterialLocalizations.of(tester.element(find.byType(AboutDialog)))
              .viewLicensesButtonLabel,
        ),
        findsOneWidget,
      );
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, (call) async {
            if (call.method == 'openUrl') {
              throw PlatformException(code: 'url_unavailable');
            }
            return null;
          });
      await tester.ensureVisible(find.text('Open Brilly Finder'));
      await tester.tapAndSettle(find.text('Open Brilly Finder'));
      expect(find.text(english.noAppCanOpenLink), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tapAndSettle(find.text(english.close).last);
      locale.value = const Locale('es');
      await tester.pumpAndSettle();
      final spanish = await AppLocalizations.delegate.load(const Locale('es'));
      expect(find.byType(AboutDialog), findsOneWidget);
      expect(find.text(spanish.aboutPoweredBy), findsOneWidget);
      expect(find.text(spanish.aboutLicence), findsOneWidget);
      expect(find.text(spanish.maiaProjectSource), findsOneWidget);
      expect(find.text(spanish.mobileMaiaSource), findsOneWidget);
      expect(find.text(english.aboutPoweredBy), findsNothing);
      expect(find.text(english.mobileMaiaSource), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidgetAndSettle(const SizedBox.shrink());
    },
  );

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('About project credits and links at 200%: $locale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      PackageInfo.setMockInitialValues(
        appName: 'Mobile Maia Preview',
        packageName: 'maia_chess',
        version: '2.8',
        buildNumber: '2801',
        buildSignature: '',
      );
      final links = <String>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(maiaEngineChannel, (call) async {
        if (call.method == 'openUrl') {
          links.add((call.arguments as Map)['url'] as String);
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(maiaEngineChannel, null),
      );
      final strings = await AppLocalizations.delegate.load(locale);
      await tester.pumpWidgetAndSettle(
        MaterialApp(
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: const GamePage(),
        ),
      );
      await tester.tapAndSettle(find.byIcon(Icons.info_outline));
      expect(find.byType(AboutDialog), findsOneWidget);
      expect(find.text(strings.aboutLichessCredits), findsOneWidget);
      expect(find.text(strings.aboutScannerCredits), findsOneWidget);
      if (locale.languageCode == 'de') {
        final label = MaterialLocalizations.of(
          tester.element(find.byType(AboutDialog)),
        ).viewLicensesButtonLabel;
        expect(strings.aboutScannerCredits, contains(label));
      }
      expect(find.text(strings.aboutIndependent), findsOneWidget);
      for (final name in [
        'Lichess Mobile',
        'Open Board Scanner',
        'Open Brilly Finder',
      ]) {
        await tester.ensureVisible(find.text(name));
        await tester.tapAndSettle(find.text(name));
      }
      expect(links, [
        lichessMobileProjectUrl,
        openBoardScannerProjectUrl,
        openBrillyFinderProjectUrl,
      ]);
      expect(
        await tester.runAsync(
          () => rootBundle.loadString('assets/board_scanner/MODEL-LICENSE.md'),
        ),
        contains('What the models were trained on'),
      );
      expect(
        await tester.runAsync(
          () => rootBundle.loadString('assets/board_scanner/LICENSE.txt'),
        ),
        contains('GNU AFFERO GENERAL PUBLIC LICENSE'),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidgetAndSettle(const SizedBox());
    });
  }

  for (final code in ['ja', 'zh', 'ko', 'es', 'de', 'fr', 'ru', 'hi', 'pt']) {
    testWidgets('setup, sampling help and native errors use $code', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, (_) async => null);
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(maiaEngineChannel, null),
      );
      final board = _PermissionDeniedBoard();
      final strings = await AppLocalizations.delegate.load(Locale(code));
      await tester.pumpWidgetAndSettle(
        MaterialApp(
          locale: Locale(code),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: GamePage(electronicBoardTransport: board),
        ),
      );
      expect(
        find.text(
          strings.drillRatingValue(
            displayNumber(tester.element(find.byType(GamePage)), 1500),
          ),
        ),
        findsOneWidget,
      );
      await openHomeBoardSetup(tester);
      await tester.tapAndSettle(
        find.byKey(const ValueKey('chessnut-connect-button')),
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('home-board-setup')),
          matching: find.text(strings.chessnutPermissionPending),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Sensitive raw native error'), findsNothing);
      await closeHomeBoardSetup(tester);
      final settings = find.byKey(const ValueKey('home-settings-button'));
      await tester.ensureVisible(settings);
      await tester.tapAndSettle(settings);
      final help = find.byKey(const ValueKey('sampling-help'));
      await tester.ensureVisible(help);
      await tester.tapAndSettle(help);
      expect(find.text(strings.samplingHelpIntro), findsOneWidget);
      expect(find.text(strings.samplingHelpTopP), findsOneWidget);
      expect(find.text(strings.samplingHelpArgmax), findsOneWidget);
      expect(find.text(strings.samplingHelpStrength), findsOneWidget);
      expect(find.text(strings.samplingHelpDefaults), findsOneWidget);
      expect(find.text('Temperature and Top-P'), findsNothing);
      await tester.tapAndSettle(find.text(strings.close));
      expect(tester.takeException(), isNull);
      await tester.pumpWidgetAndSettle(const SizedBox.shrink());
      await board.close();
    });
  }
}

class _PermissionDeniedBoard extends SimulatedElectronicBoard {
  @override
  Future<void> connect() async => throw PlatformException(
    code: 'permission_pending',
    message: 'Sensitive raw native error',
  );
}
