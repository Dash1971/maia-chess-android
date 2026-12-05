import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'pump_io.dart';

Future<void> openHomeBoardSetup(WidgetTester tester) async {
  if (find.byKey(const ValueKey('home-board-setup')).evaluate().isNotEmpty) {
    return;
  }
  final button = find.byKey(const ValueKey('home-board-button'));
  await pumpUntil(
    tester,
    () =>
        button.evaluate().isNotEmpty &&
        tester.widget<IconButton>(button).onPressed != null,
    reason: 'Home board setup did not become available',
  );
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

Future<void> closeHomeBoardSetup(WidgetTester tester) async {
  final toggle = find.byKey(const ValueKey('home-board-setup'));
  if (toggle.evaluate().isEmpty) return;
  final context = tester.element(toggle);
  final route = ModalRoute.of(context)!;
  expect(
    route.isCurrent,
    true,
    reason: 'Resolve board selection before closing setup',
  );
  Navigator.of(context).pop();
  await tester.pumpAndSettle();
}
