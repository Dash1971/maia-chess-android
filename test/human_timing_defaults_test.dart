import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:maia_chess/src/lichess/widgets/settings.dart';

import 'settings_organization_test.dart' show settingsApp, openSettings, key;
import 'fixtures/widget_actions.dart';

void main() {
  for (final (name, seed, enabled) in <(String, Map<String, Object>, bool)>[
    ('fresh install', {}, true),
    ('saved off', {'humanTiming': false}, false),
    ('saved on', {'humanTiming': true}, true),
    ('invalid string', {'humanTiming': 'false'}, true),
    ('invalid number', {'humanTiming': 1}, true),
  ]) {
    testWidgets('$name uses the 2.6 timing default only when needed', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(seed);
      await tester.pumpWidget(settingsApp());
      await openSettings(tester);
      expect(
        tester.widget<SwitchSettingTile>(key('human-timing-setting')).value,
        enabled,
      );
      await tester.pumpWidgetAndSettle(const SizedBox.shrink());
    });
  }

  testWidgets('turning the new default off persists through an app restart', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(settingsApp());
    await openSettings(tester);
    final toggle = key('human-timing-setting');
    expect(tester.widget<SwitchSettingTile>(toggle).value, isTrue);
    await tester.ensureVisible(toggle);
    await tester.tapAndSettle(
      find.descendant(of: toggle, matching: find.byType(Switch)),
    );
    expect(
      (await SharedPreferences.getInstance()).getBool('humanTiming'),
      isFalse,
    );
    await tester.pumpWidgetAndSettle(const SizedBox.shrink());
    await tester.pumpWidget(settingsApp());
    await openSettings(tester);
    expect(tester.widget<SwitchSettingTile>(toggle).value, isFalse);
    await tester.pumpWidgetAndSettle(const SizedBox.shrink());
  });
}
