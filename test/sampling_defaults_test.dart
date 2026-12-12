import 'fixtures/view.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/l10n/app_localizations.dart';
import 'package:maia_chess/main.dart';
import 'package:maia_chess/src/lichess/widgets/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'settings_organization_test.dart' show settingsApp, openSettings, key;
import 'fixtures/widget_actions.dart';

void main() {
  test(
    'notices cover recommendation boundaries and opening overrides',
    () async {
      final s = await AppLocalizations.delegate.load(const Locale('en'));
      final full = s.samplingFullVarietyNotice;
      final limited = s.samplingRecommendationWarning;
      final deterministic = s.samplingArgmaxNotice;
      final lower = s.samplingLowerNotice;
      final cases = <(double, double, bool, List<String>)>[
        (1, 0.95, true, []),
        (1, 0.95, false, [limited]),
        (1, 0.99, false, [limited]),
        (1, 0.99, true, []),
        (1, 0.94, true, [lower]),
        (1, 0.94, false, [lower, limited]),
        (0.95, 0.95, false, [lower, limited]),
        (1, 0.90, false, [lower, limited]),
        (1, 0.90, true, [lower]),
        (0.5, 1, true, [lower]),
        (0.5, 0.95, true, [lower]),
        (1, 1, false, [full]),
        (1, 1, true, [full]),
        (0, 0.95, false, [deterministic, limited]),
        (0, 0.95, true, [deterministic]),
        (0, 0, false, [deterministic, limited]),
        (0.5, 0, true, [deterministic]),
        (1, 0, false, [deterministic, limited]),
        (0.5, 1, false, [lower, limited]),
      ];
      for (final (temperature, topP, openingVariety, expected) in cases) {
        expect(
          samplingSettingsNotices(
            s,
            temperature: temperature,
            topP: topP,
            openingVariety: openingVariety,
          ),
          expected,
          reason:
              'Temperature $temperature, Top-P $topP, opening $openingVariety',
        );
      }
    },
  );

  testWidgets('fresh UI uses requested ratings and new sampling defaults', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidgetAndSettle(settingsApp());
    expect(find.text('Maia rating · 1500'), findsOneWidget);
    await openSettings(tester);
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
      tester
          .widget<SliderSettingsTile>(
            find.byKey(const ValueKey('analysis-rating-setting')),
          )
          .value,
      1500,
    );
    expect(
      tester.widget<SwitchSettingTile>(key('opening-variety-setting')).value,
      isTrue,
    );
    final second = key('second-maia-engine-setting');
    expect(tester.widget<SwitchSettingTile>(second).value, isFalse);
    await tester.ensureVisible(second);
    await tester.tapAndSettle(
      find.descendant(of: second, matching: find.byType(Switch)),
    );
    expect(
      tester
          .widget<SliderSettingsTile>(
            find.byKey(const ValueKey('second-maia-rating-setting')),
          )
          .value,
      2600,
    );
    expect(key('sampling-recommendation-warning'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidgetAndSettle(const SizedBox.shrink());
  });

  for (final locale in AppLocalizations.supportedLocales) {
    test(
      'strength notices do not depend on opening variety in ${locale.languageCode}',
      () async {
        final s = await AppLocalizations.delegate.load(locale);
        for (final settings in [
          (0.5, 0.95, s.samplingLowerNotice),
          (0.0, 0.95, s.samplingArgmaxNotice),
          (1.0, 0.0, s.samplingArgmaxNotice),
        ]) {
          for (final opening in [true, false]) {
            expect(
              samplingSettingsNotices(
                s,
                temperature: settings.$1,
                topP: settings.$2,
                openingVariety: opening,
              ),
              [settings.$3, if (!opening) s.samplingRecommendationWarning],
            );
          }
        }
      },
    );
    testWidgets(
      'lower settings without opening variety show both notices in ${locale.languageCode}',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          'temperatureV2': 0.5,
          'topPV2': 0.95,
          'maxOpeningVarietyV1': false,
        });
        setTestView(tester, const Size(320, 568));
        final s = await AppLocalizations.delegate.load(locale);
        await tester.pumpWidget(settingsApp(locale: locale, scale: 2));
        await openSettings(tester);
        final notice = key('sampling-recommendation-warning');
        expect(
          tester.widget<Text>(notice).data,
          '${s.samplingLowerNotice}\n\n${s.samplingRecommendationWarning}',
        );
        await Scrollable.ensureVisible(tester.element(notice), alignment: 0.5);
        await tester.pumpAndSettle();
        expect(notice.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidgetAndSettle(const SizedBox.shrink());
      },
    );

    testWidgets(
      'Temperature 0 preserves disabled Top-P and accessible help in ${locale.languageCode}',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          'temperatureV2': 0.0,
          'topPV2': 0.85,
          'analysisElo': 1700,
          secondMaiaEloPreferenceKey: 2300,
          'maxOpeningVarietyV1': false,
        });
        setTestView(tester, const Size(320, 568));
        final s = await AppLocalizations.delegate.load(locale);
        await tester.pumpWidget(settingsApp(locale: locale, scale: 2));
        await openSettings(tester);
        SliderSettingsTile slider(String id) =>
            tester.widget<SliderSettingsTile>(key(id));
        Slider track(String id) => tester.widget<Slider>(
          find.descendant(of: key(id), matching: find.byType(Slider)),
        );
        expect(track('top-p-setting').onChanged, isNull);
        expect(slider('top-p-setting').value, 0.85);
        await tester.ensureVisible(key('top-p-unused-help'));
        await tester.tapAndSettle(key('top-p-unused-help'));
        expect(find.text(s.topPNotUsedHelp), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tapAndSettle(find.text(s.close));
        slider('temperature-setting').onChangeEnd!(0.5);
        await tester.pumpAndSettle();
        expect(track('top-p-setting').onChanged, isNotNull);
        expect(slider('top-p-setting').value, 0.85);
        expect(key('top-p-unused-help'), findsNothing);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getDouble('topPV2'), 0.85);
        expect(prefs.getInt('analysisElo'), 1700);
        expect(prefs.getInt(secondMaiaEloPreferenceKey), 2300);
        expect(prefs.getBool('maxOpeningVarietyV1'), isFalse);
        await tester.pumpWidgetAndSettle(const SizedBox.shrink());
        await tester.pumpWidget(settingsApp(locale: locale, scale: 2));
        await openSettings(tester);
        expect(slider('top-p-setting').value, 0.85);
        expect(slider('temperature-setting').value, 0.5);
        expect(tester.takeException(), isNull);
        await tester.pumpWidgetAndSettle(const SizedBox.shrink());
      },
    );
  }
}
