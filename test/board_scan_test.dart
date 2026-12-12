import 'dart:async';
import 'dart:io';

import 'package:chessground/chessground.dart' as cg;
import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:maia_chess/main.dart';
import 'package:maia_chess/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/image_picker.dart';
import 'fixtures/view.dart';
import 'fixtures/widget_actions.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const placement = '6r1/3k4/8/3KP3/8/8/7R/8';
  const original = '4k3/8/8/8/3pP3/8/8/4K3 b - e3 17 42';
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory directory;
  late File photo;
  late TestImagePicker picker;
  Completer<Map<String, Object>>? pending;
  String? error, clipboard;
  var scans = 0;
  var bottom = true;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    directory = Directory.systemTemp.createTempSync('maia-scan-');
    photo = File('third_party/chessground/assets/piece_sets/cburnett/wK.webp')
        .copySync('${directory.path}/picked.webp');
    picker = TestImagePicker(onPick: (_) => XFile(photo.path));
    pending = null;
    error = clipboard = null;
    scans = 0;
    bottom = true;
    messenger.setMockMethodCallHandler(maiaEngineChannel, (call) async {
      if (call.method != 'scanBoard') return null;
      scans++;
      expect(call.arguments['path'], photo.path);
      if (error != null) throw PlatformException(code: error!);
      return pending?.future ??
          {'placement': placement, 'whiteAtBottom': bottom};
    });
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        clipboard = call.arguments['text'] as String;
      }
      return null;
    });
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(maiaEngineChannel, null);
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    directory.deleteSync(recursive: true);
  });

  Future<void> mount(
    WidgetTester tester, {
    bool home = false,
    bool recover = false,
  }) async {
    setTestView(tester, const Size(390, 844));
    await tester.pumpWidgetAndSettle(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home
            ? GamePage(
                scanner: BoardScanner(imagePicker: picker),
                recoverScannerOnStartup: recover,
              )
            : BoardEditorPage(
                initialFen: original,
                onAnalyze: (_) async {},
                scanner: BoardScanner(imagePicker: picker),
              ),
      ),
    );
  }

  Future<void> choose(
    WidgetTester tester, {
    bool home = false,
    bool camera = false,
  }) async {
    await tester.tapAndSettle(
      home
          ? find.text('Scan board')
          : find.byKey(const ValueKey('editor-camera')),
    );
    await tester.tapAndSettle(
      find.text(camera ? 'Take a photo' : 'Choose a photo'),
    );
  }

  Future<void> copy(WidgetTester tester) async {
    await tester.tapAndSettle(find.byKey(const ValueKey('editor-share')));
    await tester.tapAndSettle(find.text('Copy FEN'));
  }

  for (final camera in [false, true]) {
    testWidgets(
      'scan from editor preserves metadata and detected view (camera=$camera)',
      (tester) async {
        bottom = false;
        await mount(tester);
        await choose(tester, camera: camera);
        await copy(tester);
        expect(clipboard, '$placement b - e3 17 42');
        expect(
          tester
              .widget<cg.ChessboardEditor>(find.byType(cg.ChessboardEditor))
              .orientation,
          dc.Side.black,
        );
        expect(
          picker.requests.single.source,
          camera ? ImageSource.camera : ImageSource.gallery,
        );
        expect(picker.requests.single.metadata, isFalse);
        expect(scans, 1);
      },
    );
  }

  for (final (code, message) in [
    ('scan_no_board', 'No complete board found. Try another photo.'),
    ('scan_too_large', 'Choose an image smaller than 16 MiB.'),
    ('scan_read_failed', 'Could not read the board from this photo.'),
  ]) {
    testWidgets('$code keeps the draft and allows another scan', (
      tester,
    ) async {
      error = code;
      await mount(tester);
      await choose(tester);
      expect(find.text(message), findsOneWidget);
      expect(photo.existsSync(), isTrue);
      await tester.tapAndSettle(find.text('Close'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pumpAndSettle();
      expect(photo.existsSync(), isFalse);
      await copy(tester);
      expect(clipboard, original);
      error = null;
      await choose(tester);
      expect(scans, 2);
    });
  }

  testWidgets(
    'stage and elapsed display survive rotation; second taps and dismissed results do not replace editor',
    (tester) async {
      pending = Completer();
      await mount(tester);
      await tester.tapAndSettle(find.byKey(const ValueKey('editor-camera')));
      await tester.tap(find.text('Choose a photo'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      final pushed = Completer<void>();
      messenger.handlePlatformMessage(
        maiaEngineChannel.name,
        const StandardMethodCodec().encodeMethodCall(
          const MethodCall('boardScanStage', 'finding_board'),
        ),
        (_) => pushed.complete(),
      );
      await pushed.future;
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('Finding board…'), findsOneWidget);
      expect(find.textContaining('Elapsed:'), findsOneWidget);
      expect(
        await BoardScanner(imagePicker: picker).pick(camera: true),
        isNull,
      );
      expect(picker.requests, hasLength(1));
      tester.view.physicalSize = const Size(844, 390);
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      pending!.complete({'placement': placement, 'whiteAtBottom': true});
      await tester.pumpAndSettle();
      expect(photo.existsSync(), isFalse);
      await copy(tester);
      expect(clipboard, original);
      expect(scans, 1);
    },
  );

  for (final camera in [false, true]) {
    testWidgets('canceling Home picker leaves Home usable (camera=$camera)', (
      tester,
    ) async {
      picker = TestImagePicker(onPick: (_) => null);
      await mount(tester, home: true);
      await choose(tester, home: true, camera: camera);
      expect(find.text('Scan board'), findsOneWidget);
      expect(scans, 0);
      expect(find.byType(BoardEditorPage), findsNothing);
    });
  }

  for (final result in ['photo', 'empty', 'error']) {
    testWidgets('process-death picker recovery: $result', (tester) async {
      picker = TestImagePicker(
        onRecover: () async => switch (result) {
          'photo' => LostDataResponse(
            type: RetrieveType.image,
            files: [XFile(photo.path)],
          ),
          'error' => LostDataResponse(
            exception: PlatformException(code: 'picker_failed'),
          ),
          _ => LostDataResponse.empty(),
        },
      );
      await mount(tester, home: true, recover: true);
      expect(picker.recoveries, 1);
      expect(picker.requests, isEmpty);
      expect(scans, result == 'photo' ? 1 : 0);
      if (result == 'photo') {
        await copy(tester);
        expect(clipboard, '$placement w - - 0 1');
      } else {
        expect(find.byType(BoardEditorPage), findsNothing);
        expect(find.byType(SnackBar), findsNothing);
      }
    });
  }

  testWidgets(
    'recovered photo arriving while Settings is open does not navigate',
    (tester) async {
      final recovered = Completer<LostDataResponse>();
      picker = TestImagePicker(onRecover: () => recovered.future);
      await mount(tester, home: true, recover: true);
      await tester.tapAndSettle(find.byTooltip('Settings'));
      recovered.complete(
        LostDataResponse(type: RetrieveType.image, files: [XFile(photo.path)]),
      );
      await tester.pumpAndSettle();
      expect(scans, 0);
      expect(find.byType(BoardEditorPage), findsNothing);
    },
  );
}
