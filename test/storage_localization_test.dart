import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/l10n/app_localizations.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/widget_actions.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(maiaEngineChannel, null));

  Widget localized(Locale locale, Widget home) => MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  );

  for (final language in [
    'en',
    'ja',
    'zh',
    'ko',
    'es',
    'de',
    'fr',
    'ru',
    'hi',
    'pt',
  ]) {
    testWidgets(
      'Recent Games $language localizes deletion and original metadata',
      (tester) async {
        final data = <String, dynamic>{
          'type': 'game',
          'playerIsWhite': false,
          'elo': 500,
          'recentState': 'incomplete',
          'pgn': '[Black "Maia 500"]\n[Date "2026.09.05"]\n[Result "*"]\n\n1. e4 *',
        };
        final original = Map<String, dynamic>.from(data);
        final date = DateTime(2026, 9, 5);
        final games = [
          RecentSession('one', date, data),
          RecentSession('two', date, {...data}),
        ];
        await tester.pumpWidgetAndSettle(
          localized(
            Locale(language),
            RecentGamesPage(
              loadGames: () async => games,
              deleteGames: (_) async =>
                  throw StateError('canonical filesystem detail'),
            ),
          ),
        );
        final strings = AppLocalizations.of(
          tester.element(find.byType(RecentGamesPage)),
        )!;
        expect(find.text(strings.recentMaiaPlayer('500')), findsNWidgets(2));
        expect(find.text(strings.recentIncomplete), findsNWidgets(2));
        for (final label in tester.widgetList<Text>(
          find.text(strings.recentIncomplete),
        )) {
          expect(label.semanticsLabel, strings.recentIncomplete);
          expect(label.textAlign, TextAlign.center);
        }
        expect(find.text('2026/09/05'), findsNWidgets(2));
        await tester.tapAndSettle(
          find.byKey(const ValueKey('recent-games-menu')),
        );
        await tester.tapAndSettle(find.text(strings.recentDeleteAll));
        expect(find.text(strings.recentDeleteTitle(2)), findsOneWidget);
        expect(find.text(strings.recentDeleteWarning(2)), findsOneWidget);
        await tester.tapAndSettle(find.text(strings.deleteAction));
        expect(find.text(strings.recentDeleteFailed), findsOneWidget);
        expect(
          find.textContaining('canonical filesystem detail'),
          findsNothing,
        );
        expect(data, original);
        // The singular warning uses its own ICU branch and opens without rewriting data.
        await tester.longPress(find.byKey(const ValueKey('recent-game-one')));
        await tester.pumpAndSettle();
        await tester.tapAndSettle(
          find.byKey(const ValueKey('delete-selected-games')),
        );
        expect(find.text(strings.recentDeleteTitle(1)), findsOneWidget);
        expect(find.text(strings.recentDeleteWarning(1)), findsOneWidget);
        await tester.tapAndSettle(find.text(strings.cancel));
        expect(data, original);
      },
    );

    testWidgets(
      'PGN share $language passes localized native chooser title and exact PGN',
      (tester) async {
        final calls = <MethodCall>[];
        messenger.setMockMethodCallHandler(maiaEngineChannel, (call) async {
          calls.add(call);
          return null;
        });
        const pgn = '[White "Player"]\n[Result "*"]\n\n1. e4 *';
        await tester.pumpWidgetAndSettle(
          localized(
            Locale(language),
            Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => PgnFiles.export(context, pgn, share: true),
                  child: const Text('test share'),
                ),
              ),
            ),
          ),
        );
        final strings = AppLocalizations.of(
          tester.element(find.text('test share')),
        )!;
        await tester.tapAndSettle(find.text('test share'));
        expect(calls.single.method, 'sharePgn');
        expect(calls.single.arguments, {
          'pgn': pgn,
          'shareTitle': strings.sharePgn,
        });
      },
    );

    testWidgets('diagnostic fallback $language uses translated instructions', (
      tester,
    ) async {
      await tester.pumpWidgetAndSettle(
        localized(Locale(language), const DiagnosticsErrorScreen()),
      );
      final strings = AppLocalizations.of(
        tester.element(find.byType(DiagnosticsErrorScreen)),
      )!;
      expect(find.text(strings.diagnosticsScreenError), findsOneWidget);
      expect(find.text(strings.diagnosticsScreenInstructions), findsOneWidget);
      expect(find.text(strings.copyDiagnostics), findsOneWidget);
    });
  }
}
