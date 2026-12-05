import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

Future<void> pumpUntil(
  WidgetTester tester,
  bool Function() ready, {
  int maxSteps = 200,
  String? reason,
}) async {
  for (var step = 0; step < maxSteps && !ready(); step++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 20));
  }
  expect(ready(), isTrue, reason: reason);
}

Future<T> pumpIo<T>(WidgetTester tester, Future<T> Function() operation) async {
  late T value;
  Object? error;
  StackTrace? stack;
  var done = false;
  unawaited(
    operation().then(
      (result) {
        value = result;
        done = true;
      },
      onError: (Object failure, StackTrace trace) {
        error = failure;
        stack = trace;
        done = true;
      },
    ),
  );
  await pumpUntil(
    tester,
    () => done,
    maxSteps: 400,
    reason: 'repository operation did not complete',
  );
  if (error != null) Error.throwWithStackTrace(error!, stack!);
  return value;
}
