import 'fixtures/platform_plugins.dart';
import 'fixtures/view.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/l10n/app_localizations.dart';
import 'package:maia_chess/main.dart';
import 'package:maia_chess/src/lichess/widgets/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/widget_actions.dart';

void main() {
  for (final code in [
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
    testWidgets('history and sampling help remain usable at 200% in $code', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'temperatureV2': 0.5,
        'topPV2': 0.9,
      });
      setTestView(tester, const Size(320, 568));
      final calls = <MethodCall>[];
      var failLink = false;
      installPlatformActions((call) async {
        calls.add(call);
        if (failLink && call.method == 'launchUrl') {
          throw PlatformException(code: 'url_unavailable');
        }
        return null;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          maiaEngineChannel,
          null,
        ),
      );
      final strings = await AppLocalizations.delegate.load(Locale(code));
      await tester.pumpWidgetAndSettle(
        MaterialApp(
          locale: Locale(code),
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
      final settings = find.byKey(const ValueKey('home-settings-button'));
      await tester.ensureVisible(settings);
      await tester.tapAndSettle(settings);
      final toggle = find.byKey(const ValueKey('maia-history-setting'));
      await tester.ensureVisible(toggle);
      expect(tester.widget<SwitchSettingTile>(toggle).value, isFalse);
      expect(tester.takeException(), isNull);
      final help = find.byKey(const ValueKey('sampling-help'));
      await tester.ensureVisible(help);
      await tester.tapAndSettle(help);
      // The approved prose must remain in reading order and scroll to its link.
      final paragraphs = [
        strings.samplingHelpIntro,
        strings.samplingHelpVariety,
        strings.samplingHelpDefaults,
        strings.samplingHelpStrength,
        strings.samplingHelpArgmax,
        strings.samplingHelpTopP,
        strings.samplingHelpResearchIntro,
      ];
      double? previousTop;
      for (final paragraph in paragraphs) {
        final text = find.text(paragraph);
        expect(text, findsOneWidget);
        final top = tester.getTopLeft(text).dy;
        if (previousTop != null) expect(top, greaterThan(previousTop));
        previousTop = top;
      }
      expect(find.byKey(const ValueKey('sampling-help-simple')), findsNothing);
      expect(
        find.byKey(const ValueKey('sampling-help-technical')),
        findsNothing,
      );

      expect(tester.takeException(), isNull);
      expect(find.text(strings.samplingResearchLink), findsOneWidget);
      expect(find.text(strings.samplingResearch), findsNothing);
      expect(strings.samplingResearchLink, isNot(contains('JSONL')));
      expect(strings.samplingResearch, contains('JSONL'));
      expect(find.text(strings.maiaHistoryHelp), findsNothing);
      expect(find.byKey(const ValueKey('history-research-link')), findsNothing);
      for (final (key, path) in [
        ('sampling-research-link', 'guides/choosing-maia-settings/README.md'),
        ('history-research-link', 'studies/move-history-2026-10-09/REPORT.md'),
      ]) {
        if (key == 'history-research-link') {
          await tester.tapAndSettle(find.text(strings.close));
          final historyHelp = find.byKey(const ValueKey('maia-history-help'));
          await tester.ensureVisible(historyHelp);
          await tester.tapAndSettle(historyHelp);
          expect(find.text(strings.maiaHistoryHelp), findsOneWidget);
          expect(find.text(strings.samplingHelpDefaults), findsNothing);
          expect(tester.widget<SwitchSettingTile>(toggle).value, isFalse);
        }
        final link = find.byKey(ValueKey(key));
        await Scrollable.ensureVisible(tester.element(link), alignment: 0.5);
        await tester.pumpAndSettle();
        expect(link.hitTestable(), findsOneWidget);
        await tester.tapAndSettle(link);
        expect(calls.lastWhere((call) => call.method == 'launchUrl').arguments, {
          'url':
              'https://github.com/Dash1971/mobile-maia-research/blob/main/$path',
        });
        failLink = true;
        await tester.tapAndSettle(link);
        expect(find.text(strings.noAppCanOpenLink), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tapAndSettle(find.text(strings.close).last);
        failLink = false;
      }
      await tester.tapAndSettle(find.text(strings.close));
      expect(find.byType(AlertDialog), findsNothing);
      final preferences = await SharedPreferences.getInstance();
      expect(preferences.getDouble('temperatureV2'), 0.5);
      expect(preferences.getDouble('topPV2'), 0.9);
      expect(tester.takeException(), isNull);
      await tester.pumpWidgetAndSettle(const SizedBox.shrink());
    });
  }
}
