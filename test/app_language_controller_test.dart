import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:maia_chess/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/saved_game.dart';
import 'fixtures/launch_game.dart';
import 'fixtures/widget_actions.dart';

void main() {
  group('Core behavior', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    setUp(() => SharedPreferences.setMockInitialValues({}));
    test(
      'rapid selections serialize writes; the latest selection wins',
      () async {
        final firstWrite = Completer<void>();
        final writes = <String?>[];
        final controller = AppLanguageController(
          write: (code) async {
            writes.add(code);
            if (writes.length == 1) await firstWrite.future;
          },
        );
        addTearDown(controller.dispose);
        final first = controller.select('ja');
        final second = controller.select('ko');
        final third = controller.select(null);
        await Future<void>.delayed(Duration.zero);
        expect(writes, ['ja']);
        expect(controller.selectedCode, isNull);
        firstWrite.complete();
        await Future.wait([first, second, third]);
        expect(writes, ['ja', 'ko', null]);
        expect(controller.persistenceFailed, isFalse);
      },
    );
    test('the saved language is in place from the start', () {
      final controller = AppLanguageController(stored: 'ja');
      addTearDown(controller.dispose);
      expect(controller.selectedCode, 'ja');
      expect(controller.persistenceFailed, isFalse);
    });
    test(
      'failed write is reported; retry succeeds and clears the warning',
      () async {
        var fail = true;
        final controller = AppLanguageController(
          write: (_) async {
            if (fail) throw StateError('disk failure');
          },
        );
        addTearDown(controller.dispose);
        await controller.select('zh');
        expect(controller.selectedCode, 'zh');
        expect(controller.persistenceFailed, isTrue);
        fail = false;
        await controller.select('zh');
        expect(controller.persistenceFailed, isFalse);
      },
    );
    test(
      'an obsolete write failure cannot mark a newer selection failed',
      () async {
        final pending = Completer<void>();
        final controller = AppLanguageController(
          write: (code) async {
            if (code == 'ja') {
              await pending.future;
              throw StateError('old write');
            }
          },
        );
        addTearDown(controller.dispose);
        final old = controller.select('ja');
        final latest = controller.select('es');
        pending.complete();
        await Future.wait([old, latest]);
        expect(controller.selectedCode, 'es');
        expect(controller.persistenceFailed, isFalse);
      },
    );
    test(
      'invalid stored choice is removed before a later valid selection',
      () async {
        final writes = <String?>[];
        final controller = AppLanguageController(
          stored: 42,
          write: (code) async {
            writes.add(code);
          },
        );
        addTearDown(controller.dispose);
        expect(controller.selectedCode, isNull);
        await controller.select('ko');
        expect(writes, [null, 'ko']);
        expect(controller.selectedCode, 'ko');
      },
    );
    test('regional and script-aware locale resolution is deliberate', () {
      final supported = AppLocalizations.supportedLocales;
      for (final locale in [
        const Locale('zh', 'CN'),
        const Locale('zh', 'SG'),
        const Locale('zh'),
        const Locale.fromSubtags(
          languageCode: 'zh',
          scriptCode: 'Hans',
          countryCode: 'HK',
        ),
      ]) {
        expect(resolveAppLocale([locale], supported), const Locale('zh'));
      }
      for (final locale in [
        const Locale('zh', 'TW'),
        const Locale('zh', 'HK'),
        const Locale('zh', 'MO'),
        const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
      ]) {
        expect(resolveAppLocale([locale], supported), const Locale('en'));
        expect(
          resolveAppLocale([locale, const Locale('ja')], supported),
          const Locale('ja'),
        );
      }
      expect(
        resolveAppLocale([const Locale('es', 'MX')], supported),
        const Locale('es'),
      );
      expect(
        resolveAppLocale([const Locale('ko', 'KR')], supported),
        const Locale('ko'),
      );
      expect(
        resolveAppLocale([const Locale('it'), const Locale('es')], supported),
        const Locale('es'),
      );
      for (final locale in [
        const Locale('de', 'DE'),
        const Locale('de', 'AT'),
        const Locale('de', 'CH'),
        const Locale('fr', 'FR'),
        const Locale('fr', 'CA'),
        const Locale('ru', 'RU'),
        const Locale('ru', 'KZ'),
        const Locale('hi', 'IN'),
        const Locale('pt'),
        const Locale('pt', 'BR'),
        const Locale('pt', 'PT'),
      ]) {
        expect(
          resolveAppLocale([locale], supported),
          Locale(locale.languageCode),
        );
      }
    });
  });
  group('Language fallback and layout', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final invalid in [
      500,
      true,
      ['ja'],
      'unsupported',
    ]) {
      testWidgets('invalid language preference $invalid falls back safely', (
        tester,
      ) async {
        SharedPreferences.setMockInitialValues({'appLanguageV1': invalid});
        await tester.pumpWidgetAndSettle(
          MaiaChessApp(preferences: await SharedPreferences.getInstance()),
        );
        expect(tester.takeException(), isNull);
        expect(find.text('Play'), findsOneWidget);
        expect(
          (await SharedPreferences.getInstance()).containsKey('appLanguageV1'),
          isFalse,
        );
      });
    }
    testWidgets(
      'system language changes are followed until explicitly overridden',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        addTearDown(tester.platformDispatcher.clearLocalesTestValue);
        tester.platformDispatcher.localesTestValue = const [Locale('ja', 'JP')];
        await tester.pumpWidgetAndSettle(
          MaiaChessApp(preferences: await SharedPreferences.getInstance()),
        );
        expect(find.text('対局'), findsOneWidget);
        tester.platformDispatcher.localesTestValue = const [Locale('es', 'MX')];
        await tester.pumpAndSettle();
        expect(find.text('Jugar'), findsOneWidget);
        tester.platformDispatcher.localesTestValue = const [Locale('pt', 'BR')];
        await tester.pumpAndSettle();
        final portuguese = await AppLocalizations.delegate.load(
          const Locale('pt'),
        );
        expect(find.text(portuguese.play), findsOneWidget);
        final context = tester.element(find.byType(GamePage));
        expect(MaterialLocalizations.of(context).saveButtonLabel, 'Salvar');
        expect(
          MaterialLocalizations.of(context)
              .formatCompactDate(DateTime(2026, 7, 14)),
          '14/07/2026',
        );
        tester.platformDispatcher.localesTestValue = const [Locale('it', 'IT')];
        await tester.pumpAndSettle();
        expect(find.text('Play'), findsOneWidget);
        await tester.tapAndSettle(
          find.byKey(const ValueKey('home-settings-button')),
        );
        await tester.tapAndSettle(
          find.byKey(const ValueKey('app-language-system')),
        );
        final japanese = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('日本語'),
        );
        await tester.scrollUntilVisible(
          japanese,
          100,
          scrollable: find
              .descendant(
                of: find.byType(AlertDialog),
                matching: find.byType(Scrollable),
              )
              .last,
        );
        await tester.tapAndSettle(japanese);
        expect(find.byKey(const ValueKey('app-language-ja')), findsOneWidget);
        tester.platformDispatcher.localesTestValue = const [Locale('ko', 'KR')];
        await tester.pumpAndSettle();
        expect(find.text('対局設定'), findsOneWidget);
      },
    );
    testWidgets('system language change preserves a restored game and clocks', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      tester.platformDispatcher.localesTestValue = const [Locale('en')];
      await ActiveSessionStore.save(
        gameRecord(pgn: '1. e4 e5 *', white: 123000, black: 117000),
      );
      await tester.pumpWidgetAndSettle(
        MaiaChessApp(preferences: await SharedPreferences.getInstance()),
      );
      await tester.openRecentGame();
      await waitForGameBoard(tester);
      final fen = boardOf(tester).controller.fen;
      final saved = await loadActiveSession();
      tester.platformDispatcher.localesTestValue = const [Locale('ja')];
      await tester.pumpAndSettle();
      expect(boardOf(tester).controller.fen, fen);
      expect(find.byTooltip('リセット'), findsOneWidget);
      expect(await loadActiveSession(), saved);
      expect(tester.takeException(), isNull);
      await disposeGame(tester);
    });
  });
}
