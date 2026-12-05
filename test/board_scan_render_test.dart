import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:maia_chess/l10n/app_localizations.dart';

import 'board_scan_test.dart' show FakeScanner;
import 'fixtures/widget_actions.dart';

// Opt-in host renders with a synthetic preview, never the user's photo.
void main() {
  testWidgets('capture scanner progress in portrait, landscape and tablet', (
    tester,
  ) async {
    const output = String.fromEnvironment('SCANNER_CAPTURE_DIR');
    if (output.isEmpty) return;
    const root = String.fromEnvironment('FLUTTER_ROOT');
    await tester.runAsync(() async {
      for (final (family, path) in [
        (
          'Roboto',
          '$root/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
        ),
        (
          'MaterialIcons',
          '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        ),
      ]) {
        final loader = FontLoader(family)
          ..addFont(
            Future.value(ByteData.sublistView(File(path).readAsBytesSync())),
          );
        await loader.load();
      }
    });
    final directory = Directory(output)..createSync(recursive: true);
    for (final size in [
      const Size(390, 844),
      const Size(844, 390),
      const Size(1024, 768),
    ]) {
      final scanner = FakeScanner();
      final boundary = GlobalKey();
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidgetAndSettle(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData.dark(useMaterial3: true),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: BoardEditorPage(
              onAnalyze: (_) async {},
              initialFen: AnalysisSession.start().positions.first,
              scanner: scanner,
            ),
          ),
        ),
      );
      final context = tester.element(find.byType(BoardEditorPage));
      final images = tester.widgetList<Image>(find.byType(Image)).toList();
      await tester.runAsync(
        () => Future.wait(
          images.map((image) => precacheImage(image.image, context)),
        ),
      );
      await tester.pumpAndSettle();
      late Uint8List preview;
      await tester.runAsync(() async {
        final image =
            await (boundary.currentContext!.findRenderObject()
                    as RenderRepaintBoundary)
                .toImage();
        preview = (await image.toByteData(format: ui.ImageByteFormat.png))!
            .buffer
            .asUint8List();
        image.dispose();
      });
      await tester.tapAndSettle(find.byKey(const ValueKey('editor-camera')));
      await tester.tapAndSettle(find.text('Choose a photo'));
      await tester.runAsync(
        () => precacheImage(
          MemoryImage(preview),
          tester.element(find.byType(BoardEditorPage)),
        ),
      );
      scanner.pickResult.complete(BoardScanImage('synthetic', preview));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      scanner.onProgress!(
        const BoardScanProgress(BoardScanStage.preparingBoard, 47_000),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      Future<void> capture(String state) => tester.runAsync(() async {
        final image =
            await (boundary.currentContext!.findRenderObject()
                    as RenderRepaintBoundary)
                .toImage();
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File(
          '${directory.path}/$state-${size.width.toInt()}-${size.height.toInt()}.png',
        ).writeAsBytesSync(data!.buffer.asUint8List());
        image.dispose();
      });
      await capture('progress');
      scanner.reading.completeError(
        PlatformException(code: 'scan_read_failed'),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('scan-error-close')), findsOneWidget);
      await capture('failure');
      await tester.tapAndSettle(find.byKey(const ValueKey('scan-error-close')));
      await tester.pumpWidget(const SizedBox());
    }
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}
