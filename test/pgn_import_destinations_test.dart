import 'fixtures/view.dart';
import 'fixtures/pump_io.dart';

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/l10n/app_localizations.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/widget_actions.dart';

const first = '[Event "First"]\n\n1. e4 {keep} e5 (1... c5) *';
const second = '[Event "Second"]\n\n1. d4 d5 *';
// Native PGN skips e9; an illegal standard move retains failure-path coverage.
const invalid = '[Event "Invalid"]\n\n1. e5 *';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late SessionRepository store;
  String? picked;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('maia-pgn-destinations-');
    store = SessionRepository(dir);
    ActiveSessionStore.setTestRepository(store);
    picked = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          maiaEngineChannel,
          (call) async => call.method == 'openPgnFile' ? picked : null,
        );
  });
  tearDown(() async {
    ActiveSessionStore.setTestRepository(null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, null);
    await dir.delete(recursive: true);
  });

  Future<void> recent(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    bool large = false,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(large ? 2 : 1)),
          child: child!,
        ),
        home: const RecentGamesPage(),
      ),
    );
    await pumpUntil(
      tester,
      () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
    );
    await tester.tapAndSettle(find.byKey(const ValueKey('recent-games-menu')));
  }

  testWidgets(
    'empty Recent games imports a collection and skips repeated content',
    (tester) async {
      await tester.runAsync(
        () => store.save({
          'type': 'game',
          'recentState': 'active',
          'pgn': '1. c4 *',
        }),
      );
      final active = await tester.runAsync(store.load);
      picked = '$first\n\n$second\n\n$first';
      await recent(tester);
      await tester.tap(find.text('Import PGN'));
      await pumpUntil(
        tester,
        () => find
            .text('Import 3 games into Recent games?')
            .evaluate()
            .isNotEmpty,
      );
      expect(await pumpIo(tester, store.recent), isEmpty);
      expect(await pumpIo(tester, store.load), active);
      await tester.tap(find.widgetWithText(TextButton, 'Import'));
      await pumpUntil(
        tester,
        () => find.textContaining('2 games imported').evaluate().isNotEmpty,
      );
      await pumpUntil(
        tester,
        () => tester
            .widget<PopupMenuButton<String>>(
              find.byKey(const ValueKey('recent-games-menu')),
            )
            .enabled,
      );
      expect(find.textContaining('1 duplicate skipped'), findsOneWidget);
      expect(find.byType(AnalysisBoardPage), findsNothing);
      expect(await tester.runAsync(store.load), active);
      expect(await tester.runAsync(store.recent), hasLength(2));
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Recent games imports a single game into the list without opening analysis',
    (tester) async {
      picked = first;
      await recent(tester);
      await tester.tap(find.text('Import PGN'));
      await pumpUntil(
        tester,
        () => find.text('1 game added to Recent games.').evaluate().isNotEmpty,
      );
      await pumpUntil(
        tester,
        () => tester
            .widget<PopupMenuButton<String>>(
              find.byKey(const ValueKey('recent-games-menu')),
            )
            .enabled,
      );
      expect(await tester.runAsync(store.recent), hasLength(1));
      expect(await tester.runAsync(store.load), isNull);
      expect(find.byType(AnalysisBoardPage), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Recent games cancellation and invalid collections leave existing games intact',
    (tester) async {
      await tester.runAsync(
        () async => store.importCollection(await PgnCollection.parse(first)),
      );
      await recent(tester);
      await tester.tapAndSettle(find.text('Import PGN'));
      await pumpUntil(
        tester,
        () => tester
            .widget<PopupMenuButton<String>>(
              find.byKey(const ValueKey('recent-games-menu')),
            )
            .enabled,
      );
      expect(await tester.runAsync(store.recent), hasLength(1));
      picked = '$second\n\n$invalid';
      await tester.tapAndSettle(
        find.byKey(const ValueKey('recent-games-menu')),
      );
      await tester.tap(find.text('Import PGN'));
      await pumpUntil(
        tester,
        () => find.text('Could not open PGN.').evaluate().isNotEmpty,
      );
      await pumpUntil(
        tester,
        () => tester
            .widget<PopupMenuButton<String>>(
              find.byKey(const ValueKey('recent-games-menu')),
            )
            .enabled,
      );
      expect(await tester.runAsync(store.recent), hasLength(1));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets(
      'analysis game chooser and empty-list import at 320px/200% ${locale.languageCode}',
      (tester) async {
        setTestView(tester, const Size(320, 720));
        final strings = await AppLocalizations.delegate.load(locale);
        picked = '$first\n\n$second';
        await recent(tester, locale: locale, large: true);
        expect(find.text(strings.importPgn), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidgetAndSettle(const SizedBox.shrink());
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(2)),
              child: child!,
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () async {
                    await PgnFiles.open(
                      context,
                      onAnalyze: (session, tree) async {
                        expect(session.sanMoves, ['d4', 'd5']);
                        await Navigator.of(context).push<void>(
                          MaterialPageRoute(
                            builder: (_) => Scaffold(
                              appBar: AppBar(
                                title: const Text('Selected analysis'),
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await pumpUntil(
          tester,
          () => find.text(strings.pgnGameCount(2)).evaluate().isNotEmpty,
        );
        await tester.tap(find.byKey(const ValueKey('pgn-game-1')));
        await pumpUntil(
          tester,
          () => find.byType(PgnGamesPage).evaluate().isEmpty,
        );
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(PgnGamesPage), findsOneWidget);
        expect(await tester.runAsync(store.recent), isEmpty);
        expect(tester.takeException(), isNull);
        await tester.pumpWidgetAndSettle(const SizedBox.shrink());
      },
    );
  }
}
