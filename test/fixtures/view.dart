import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void setTestView(
  WidgetTester tester,
  Size physicalSize, {
  double pixelRatio = 1,
}) {
  tester.view.physicalSize = physicalSize;
  tester.view.devicePixelRatio = pixelRatio;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}
