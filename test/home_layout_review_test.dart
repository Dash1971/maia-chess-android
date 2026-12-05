import 'fixtures/view.dart';

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:maia_chess/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/home_board_setup.dart';

void main() {
  for (final size in [
    const Size(390, 844),
    const Size(844, 390),
    const Size(1024, 768),
  ]) {
    for (final locale in AppLocalizations.supportedLocales) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('Home layout and direct drill entry: $size $locale $scale', (
          tester,
        ) async {
          setTestView(tester, size);
          SharedPreferences.setMockInitialValues({});
          const capture = bool.fromEnvironment('CAPTURE_HOME_UI');
          if (capture && locale.languageCode == 'en' && scale == 1) {
            const root = String.fromEnvironment('FLUTTER_ROOT');
            for (final (family, name) in [
              ('Roboto', 'Roboto-Regular.ttf'),
              ('MaterialIcons', 'MaterialIcons-Regular.otf'),
            ]) {
              await (FontLoader(family)..addFont(
                    Future.value(
                      ByteData.sublistView(
                        File('$root/bin/cache/artifacts/material_fonts/$name')
                            .readAsBytesSync(),
                      ),
                    ),
                  ))
                  .load();
            }
          }
          final key = GlobalKey();
          await tester.pumpWidget(
            RepaintBoundary(
              key: key,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: appTheme(const AppAppearance(), Brightness.dark),
                locale: locale,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
                home: GamePage(
                  maiaEvaluator: (_, _) async => Float32List(4352),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byKey(const ValueKey('home-tools-menu')), findsNothing);
          expect(
            find.byKey(const ValueKey('home-chessnut-toggle')),
            findsNothing,
          );
          for (final name in ['home-settings-button', 'home-board-button']) {
            final button = find.byKey(ValueKey(name));
            expect(button.hitTestable(), findsOneWidget);
            expect(
              tester.getSize(button).shortestSide,
              greaterThanOrEqualTo(56),
            );
          }
          for (final name in [
            'home-analysis-board',
            'home-recent-games',
            'home-endgame-drills',
            'home-scan-board',
          ]) {
            final button = find.byKey(ValueKey(name));
            await tester.ensureVisible(button);
            await tester.pumpAndSettle();
            expect(button.hitTestable(), findsOneWidget);
            expect(tester.getSize(button).height, greaterThanOrEqualTo(56));
          }
          expect(tester.takeException(), isNull);
          if (size == const Size(1024, 768) && scale == 1) {
            final card = find.byKey(const ValueKey('home-play-card'));
            final start = find.byKey(const ValueKey('home-start-game'));
            final time = find.byType(DropdownButtonFormField<TimePreset>);
            expect(tester.getSize(card).height, lessThan(500));
            expect(
              tester.getRect(start).top - tester.getRect(time).bottom,
              lessThanOrEqualTo(16),
            );
          }
          if (capture && locale.languageCode == 'en' && scale == 1) {
            final scrollers = tester.widgetList<Scrollable>(
              find.byType(Scrollable),
            );
            for (final scroller in scrollers) {
              final state = tester.state<ScrollableState>(
                find.byWidget(scroller),
              );
              state.position.jumpTo(0);
            }
            await tester.pumpAndSettle();
            Future<void> captureFrame(
              String prefix,
            ) => tester.runAsync(() async {
              const directory = String.fromEnvironment('HOME_CAPTURE_DIR');
              Directory(directory).createSync(recursive: true);
              final image =
                  await (key.currentContext!.findRenderObject()
                          as RenderRepaintBoundary)
                      .toImage();
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              File(
                '$directory/$prefix-${size.width.toInt()}-${size.height.toInt()}.png',
              ).writeAsBytesSync(bytes!.buffer.asUint8List());
              image.dispose();
            });
            await captureFrame('home');
            await openHomeBoardSetup(tester);
            await captureFrame('board-connect');
            await closeHomeBoardSetup(tester);
          }
          final drills = find.byKey(const ValueKey('home-endgame-drills'));
          await tester.ensureVisible(drills);
          if (size == const Size(390, 844) &&
              locale.languageCode == 'en' &&
              scale == 1) {
            final press = tester.widget<OutlinedButton>(drills).onPressed!;
            press();
            press(); // Both taps arrive before save/navigation completes.
          } else {
            await tester.tap(drills);
          }
          await tester.pumpAndSettle();
          expect(find.byType(EndgameDrillsPage), findsOneWidget);
          await tester.tap(find.byKey(const ValueKey('drill-setup-home')));
          await tester.pumpAndSettle();
          expect(find.byType(EndgameDrillsPage), findsNothing);
          expect(
            find.byKey(const ValueKey('home-board-button')),
            findsOneWidget,
          );
          await tester.pumpWidget(const SizedBox());
          await tester.pump();
        });
      }
    }
  }
}
