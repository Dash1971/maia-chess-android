import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chessground/chessground.dart' as cg;
import 'package:dartchess/dartchess.dart' as dc;
import 'package:maia_chess/main.dart';
import 'package:maia_chess/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'endgame_drill_controller_test.dart'
    show MemoryDrillStore, ManualWatch, policy;
import 'fixtures/widget_actions.dart';

// Opt-in, host-only renders of actual widgets, not an Android screenshot claim.
void main() {
  testWidgets('capture reviewed phone and tablet drill screens', (
    tester,
  ) async {
    const capture = bool.fromEnvironment('CAPTURE_DRILL_UI');
    if (!capture) return;
    final root = const String.fromEnvironment('FLUTTER_ROOT');
    await tester.runAsync(() async {
      final font = FontLoader('Roboto');
      for (final weight in ['Regular']) {
        font.addFont(
          Future.value(
            ByteData.sublistView(
              File(
                '$root/bin/cache/artifacts/material_fonts/Roboto-$weight.ttf',
              ).readAsBytesSync(),
            ),
          ),
        );
      }
      await font.load();
      final icons = FontLoader('MaterialIcons')
        ..addFont(
          Future.value(
            ByteData.sublistView(
              File(
                '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
              ).readAsBytesSync(),
            ),
          ),
        );
      await icons.load();
      final lichess = FontLoader('LichessIcons')
        ..addFont(
          Future.value(
            ByteData.sublistView(
              File('assets/fonts/LichessIcons.ttf').readAsBytesSync(),
            ),
          ),
        );
      await lichess.load();
      final cupertino = FontLoader('packages/cupertino_icons/CupertinoIcons')
        ..addFont(
          rootBundle.load('packages/cupertino_icons/assets/CupertinoIcons.ttf'),
        );
      await cupertino.load();
    });
    final output = Directory(
      const String.fromEnvironment(
        'DRILL_CAPTURE_DIR',
        defaultValue: 'build/review-captures/endgame-drills',
      ),
    )..createSync(recursive: true);
    for (final size in [
      const Size(390, 844),
      const Size(844, 390),
      const Size(1024, 768),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      SharedPreferences.setMockInitialValues({});
      ManualWatch? watch;
      final prefix = size.width < 500
          ? 'phone'
          : size.width < 1000
          ? 'landscape'
          : 'tablet';
      final c = EndgameDrillController(
        responseDelay: (_) async {},
        store: MemoryDrillStore(),
        positions: EndgamePositions(random: Random(285)),
        clockFactory: () => watch = ManualWatch(),
        evaluator: (_, _) async => policy(),
      );
      final key = GlobalKey();
      await tester.pumpWidgetAndSettle(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
              colorScheme: ColorScheme.fromSeed(
                seedColor: const Color(0xff548c5a),
                brightness: Brightness.dark,
              ),
              fontFamily: 'Roboto',
            ),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: EndgameDrillsPage(controller: c),
          ),
        ),
      );
      Future<void> save(String name) async {
        // Let the host's asynchronous SVG decoding complete before capture.
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage();
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          File('${output.path}/$name.png')
              .writeAsBytesSync(data!.buffer.asUint8List());
          image.dispose();
        });
      }

      tester
          .widget<DropdownButtonFormField<EndgameKind>>(
            find.byType(DropdownButtonFormField<EndgameKind>),
          )
          .onChanged!(EndgameKind.queenPieces);
      await tester.pump();
      if (size.width < 500) {
        tester
            .widget<DropdownButtonFormField<EndgameKind>>(
              find.byType(DropdownButtonFormField<EndgameKind>),
            )
            .onChanged!(EndgameKind.queen);
        await tester.pump();
        await save('phone-pawn-option');
        tester
            .widget<DropdownButtonFormField<EndgameKind>>(
              find.byType(DropdownButtonFormField<EndgameKind>),
            )
            .onChanged!(EndgameKind.queenPieces);
        await tester.pump();
        await save('phone-setup');
        await tester.tapAndSettle(
          find.byKey(const ValueKey('drill-practice-tips')),
        );
        await save('phone-tips');
        await tester.tapAndSettle(find.text('Close'));
      }
      if (size.width > 500) {
        tester
            .widget<DropdownButtonFormField<EndgameKind>>(
              find.byType(DropdownButtonFormField<EndgameKind>),
            )
            .onChanged!(EndgameKind.lucena);
        await tester.pump();
        await save('$prefix-setup');
        await tester.ensureVisible(
          find.byType(DropdownButtonFormField<String>),
        );
        await tester.pumpAndSettle();
        await save('$prefix-time-settings');
      }
      await tester.ensureVisible(find.byKey(const ValueKey('start-drill')));
      await tester.tap(find.byKey(const ValueKey('start-drill')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byKey(const ValueKey('game-board')), findsOneWidget);
      await save('$prefix-ready');
      final position = dc.Chess.fromSetup(dc.Setup.parseFen(c.fen));
      final first = standardLegalMoves(position).first;
      tester.widget<cg.Chessboard>(find.byType(cg.Chessboard)).onMove!(first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      watch?.millis = 1000;

      await tester.pump();
      await save('$prefix-playing');
      if (size.width < 500) {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await save('phone-resume');
        await tester.tapAndSettle(
          find.widgetWithText(OutlinedButton, 'Resume'),
        );
        await tester.tapAndSettle(
          find.byKey(const ValueKey('game-actions-menu')),
        );
        await save('phone-menu');
        await tester.tapAndSettle(find.text('Resign'));
        await tester.tapAndSettle(find.widgetWithText(TextButton, 'Yes'));
        await save('phone-result-pause');
        await tester.pump(const Duration(milliseconds: 1600));
        await tester.pumpAndSettle();
        await save('phone-completed');
        await tester.tapAndSettle(find.text('Drill menu'));
        await save('phone-returned-menu');
      }
      if (size.width < 500) {
        tester
            .widget<DropdownButtonFormField<EndgameKind>>(
              find.byType(DropdownButtonFormField<EndgameKind>),
            )
            .onChanged!(EndgameKind.pawnDraw);
        await tester.pump();
        await save('phone-draw-setup');
        await tester.ensureVisible(find.byKey(const ValueKey('start-drill')));
        await tester.tap(find.byKey(const ValueKey('start-drill')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        await save('phone-draw-ready');
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      c.dispose();
    }
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}
