import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Exact default WidgetTester operations, followed by the default settle.
extension WidgetActions on WidgetTester {
  Future<void> tapAndSettle(FinderBase<Element> target) async {
    await tap(target);
    await pumpAndSettle();
  }

  Future<void> pumpWidgetAndSettle(Widget widget) async {
    await pumpWidget(widget);
    await pumpAndSettle();
  }
}
