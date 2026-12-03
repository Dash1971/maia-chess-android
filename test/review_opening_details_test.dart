import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:maia_chess/l10n/app_localizations.dart';

import 'fixtures/widget_actions.dart';

const longName =
    'D00 · Queen’s Pawn Game: Accelerated London System, Steinitz Countergambit, Morris Countergambit Accepted';
final action = find.byKey(const ValueKey('review-opening-details'));
final label = find.byKey(const ValueKey('review-opening-name'));
Widget app({
  double width = 320,
  double scale = 1,
  bool bold = false,
  bool rtl = false,
  String? name = longName,
  Locale locale = const Locale('en'),
}) => MaterialApp(
  locale: locale,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context)
        .copyWith(textScaler: TextScaler.linear(scale), boldText: bold),
    child: child!,
  ),
  home: Scaffold(
    body: Center(
      child: Directionality(
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
        child: SizedBox(
          width: width,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ReviewOpeningName(name: name),
              const SizedBox(key: ValueKey('below-opening'), height: 10),
            ],
          ),
        ),
      ),
    ),
  ),
);

void main() {
  for (final scale in [1.0, 1.5, 2.0, 3.0]) {
    for (final bold in [false, true]) {
      testWidgets(
        'truncation keeps row and content fixed at $scale, bold $bold',
        (tester) async {
          const short = 'C60 · Ruy Lopez';
          final row = find.byType(ReviewOpeningName);
          final below = find.byKey(const ValueKey('below-opening'));
          await tester.pumpWidgetAndSettle(
            app(width: 700, scale: scale, bold: bold, name: short),
          );
          expect(action, findsNothing);
          final rowRect = tester.getRect(row);
          final belowRect = tester.getRect(below);
          if (scale == 1) expect(rowRect.height, 28);

          await tester.pumpWidgetAndSettle(
            app(width: 700, scale: scale, bold: bold),
          );
          expect(action, findsOneWidget);
          expect(tester.getRect(row), rowRect);
          expect(tester.getRect(below), belowRect);
          // The compact action remains tappable on both the text and the icon.
          for (final target in [label, find.byIcon(Icons.info_outline)]) {
            await tester.tapAndSettle(target);
            expect(find.byType(AlertDialog), findsOneWidget);
            await tester.tapAndSettle(find.text('Close'));
            expect(tester.getRect(row), rowRect);
            expect(tester.getRect(below), belowRect);
          }

          await tester.pumpWidgetAndSettle(
            app(width: 700, scale: scale, bold: bold, name: short),
          );
          expect(action, findsNothing);
          expect(tester.getRect(row), rowRect);
          expect(tester.getRect(below), belowRect);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
  testWidgets(
    'info uses full available width and follows resize, text size and name',
    (tester) async {
      const short = 'C60 · Ruy Lopez';
      await tester.pumpWidgetAndSettle(app(width: 700, name: short));
      expect(action, findsNothing);
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: label, matching: find.byType(RichText)),
      );
      final exactWidth = paragraph.getMaxIntrinsicWidth(double.infinity) + 24;
      // An icon must not steal the space needed by a name that otherwise fits.
      await tester.pumpWidgetAndSettle(app(width: exactWidth + 1, name: short));
      expect(action, findsNothing);
      expect(find.byIcon(Icons.info_outline), findsNothing);
      await tester.pumpWidgetAndSettle(app(width: exactWidth - 1, name: short));
      expect(action, findsOneWidget);
      await tester.pumpWidgetAndSettle(
        app(width: exactWidth + 1, name: short, scale: 2),
      );
      expect(action, findsOneWidget);
      await tester.pumpWidgetAndSettle(app(width: 700, name: short));
      expect(action, findsNothing);
      await tester.pumpWidgetAndSettle(app(width: 320));
      expect(action, findsOneWidget);
      await tester.pumpWidgetAndSettle(app(name: null));
      expect(action, findsNothing);
      expect(label, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  for (final dismissal in ['Close', 'Back', 'outside']) {
    testWidgets('dialog dismisses via $dismissal without changing the label', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidgetAndSettle(app());
        final rect = tester.getRect(label);
        expect(tester.getSemantics(action).label, longName);
        await tester.tapAndSettle(label);
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text(longName), findsNWidgets(2));
        if (dismissal == 'Close') {
          await tester.tap(find.text('Close'));
        } else if (dismissal == 'Back') {
          await tester.binding.handlePopRoute();
        } else {
          await tester.tapAt(const Offset(5, 5));
        }
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(tester.getRect(label), rect);
      } finally {
        semantics.dispose();
      }
    });
  }
  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('localized details ${locale.languageCode} at large text', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final strings = await AppLocalizations.delegate.load(locale);
      await tester.pumpWidgetAndSettle(
        app(locale: locale, scale: 2, bold: true, rtl: true),
      );
      await tester.tapAndSettle(action);
      expect(find.text(strings.phaseOpening), findsOneWidget);
      expect(find.text(strings.close).hitTestable(), findsOneWidget);
      final full = find.byKey(const ValueKey('review-opening-full-name'));
      await tester.ensureVisible(full);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tapAndSettle(find.text(strings.close));
    });
  }
}
