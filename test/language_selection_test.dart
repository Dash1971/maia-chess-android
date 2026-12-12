import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/l10n/app_localizations.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  // Opens the language picker from its row and taps [label] in the dialog.
  Future<void> pickLanguage(
    WidgetTester tester,
    String rowCode,
    String label,
  ) async {
    await tester.tap(find.byKey(ValueKey('app-language-$rowCode')));
    await tester.pumpAndSettle();
    final choice = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text(label),
    );
    await tester.scrollUntilVisible(
      choice,
      100,
      scrollable: find
          .descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(Scrollable),
          )
          .last,
    );
    await tester.pumpAndSettle();
    await tester.tap(choice);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  }

  testWidgets('language picker sorts native names like Lichess', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaiaChessApp(preferences: await SharedPreferences.getInstance()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-settings-button')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('app-language-system')));
    await tester.pumpAndSettle();
    // Read the picker's full choice list; the ListView builds lazily.
    final list = tester.widget<ListView>(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(ListView),
      ),
    );
    final items = (list.childrenDelegate as SliverChildListDelegate).children
        .cast<RadioListTile<String>>();
    expect(
      tester
          .widget<RadioGroup<String>>(find.byType(RadioGroup<String>))
          .groupValue,
      'system',
    );
    expect((items.first.title as Text?)?.data, 'System default');
    expect(items.first.value, 'system');
    expect(items.skip(1).map((item) => item.value), [
      'de',
      'en',
      'es',
      'fr',
      'pt',
      'ru',
      'hi',
      'ja',
      'zh',
      'ko',
    ]);
    expect(items.skip(1).map((item) => (item.title as Text?)?.data), [
      'Deutsch',
      'English',
      'Español',
      'Français',
      'Português (Brasil)',
      'Русский',
      'हिन्दी',
      '日本語',
      '简体中文',
      '한국어',
    ]);
    expect(
      items.skip(1).map((item) => item.value).toSet(),
      AppLocalizations.supportedLocales
          .map((locale) => locale.languageCode)
          .toSet(),
    );
  });

  testWidgets('Japanese can be selected and is retained on restart', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaiaChessApp(preferences: await SharedPreferences.getInstance()),
    );
    await tester.pumpAndSettle();
    expect(find.text('Play'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('home-settings-button')));
    await tester.pumpAndSettle();
    await pickLanguage(tester, 'system', '日本語');
    expect(find.byKey(const ValueKey('app-language-ja')), findsOneWidget);

    expect(find.text('対局設定'), findsOneWidget);
    expect(find.text('人間らしい思考時間'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('settings-back-button')));
    await tester.pumpAndSettle();
    expect(find.text('対局'), findsOneWidget);
    expect(find.text('棋譜解析'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      MaiaChessApp(preferences: await SharedPreferences.getInstance()),
    );
    await tester.pumpAndSettle();
    expect(find.text('対局'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('home-settings-button')));
    await tester.pumpAndSettle();
    await pickLanguage(tester, 'ja', 'English');
    expect(find.byKey(const ValueKey('app-language-en')), findsOneWidget);
    expect(find.text('Game settings'), findsOneWidget);
  });

  for (final (code, label) in [
    ('zh', '简体中文'),
    ('ko', '한국어'),
    ('es', 'Español'),
    ('de', 'Deutsch'),
    ('fr', 'Français'),
    ('ru', 'Русский'),
    ('hi', 'हिन्दी'),
    ('pt', 'Português (Brasil)'),
  ]) {
    testWidgets('$label can be selected and is retained on restart', (
      tester,
    ) async {
      final strings = await AppLocalizations.delegate.load(Locale(code));
      await tester.pumpWidget(
        MaiaChessApp(preferences: await SharedPreferences.getInstance()),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('home-settings-button')));
      await tester.pumpAndSettle();
      await pickLanguage(tester, 'system', label);
      expect(find.byKey(ValueKey('app-language-$code')), findsOneWidget);
      expect(find.text(strings.gameSettings), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('settings-back-button')));
      await tester.pumpAndSettle();
      expect(find.text(strings.play), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        MaiaChessApp(preferences: await SharedPreferences.getInstance()),
      );
      await tester.pumpAndSettle();
      expect(find.text(strings.play), findsOneWidget);
      expect(
        (await SharedPreferences.getInstance()).getString('appLanguageV1'),
        code,
      );
    });
  }
}
