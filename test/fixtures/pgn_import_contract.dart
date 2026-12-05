import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<BuildContext> importScreen(
  WidgetTester tester, {
  void Function(BuildContext)? onTap,
  String label = 'Original screen',
  Widget Function(Widget)? wrap,
}) async {
  late BuildContext page;
  final screen = Scaffold(
    body: Builder(
      builder: (context) {
        page = context;
        return TextButton(
          onPressed: () => onTap?.call(context),
          child: Text(label),
        );
      },
    ),
  );
  await tester.pumpWidget(wrap?.call(screen) ?? MaterialApp(home: screen));
  return page;
}

double importProgress(WidgetTester tester) => tester
    .widget<LinearProgressIndicator>(
      find.byKey(const ValueKey('pgn-import-progress')),
    )
    .value!;
