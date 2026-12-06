import 'fixtures/saved_game.dart';
import 'fixtures/view.dart';
import 'fixtures/image_picker.dart';

import 'package:image_picker/image_picker.dart';

import 'dart:io';
import 'dart:async';

import 'package:chessground/chessground.dart' as cg;
import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/l10n/app_localizations.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/widget_actions.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const placement = '6r1/3k4/8/3KP3/8/8/7R/8';
  final preview = Uint8List.fromList(
    File('third_party/chessground/assets/piece_sets/cburnett/wK.webp')
        .readAsBytesSync(),
  );
  final picks = <bool>[];
  final discarded = <String>[];
  bool cancelImage = false, failReading = false, whiteAtBottom = true;
  String? clipboard;
  Completer<Map<String, Object>>? pendingReading;
  var nativeBusy = false;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    picks.clear();
    discarded.clear();
    cancelImage = false;
    failReading = false;
    whiteAtBottom = true;
    clipboard = null;
    pendingReading = null;
    nativeBusy = false;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(maiaEngineChannel, (call) async {
      if (call.method == 'boardScanBusy') return nativeBusy;
      if (call.method == 'prepareBoardScanImage') {
        if (nativeBusy) throw PlatformException(code: 'scan_busy');
        return {'token': 'home-image', 'preview': preview};
      }
      if (call.method == 'recognizeBoardScanImage') {
        final pending = pendingReading;
        if (pending != null) {
          nativeBusy = true;
          try {
            return await pending.future;
          } finally {
            nativeBusy = false;
          }
        }
        if (failReading) throw PlatformException(code: 'scan_no_board');
        return {'placement': placement, 'whiteAtBottom': whiteAtBottom};
      }
      if (call.method == 'discardBoardScanImage') {
        discarded.add(call.arguments['token'] as String);
      }
      return null;
    });
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        clipboard = call.arguments['text'] as String;
      }
      return null;
    });
  });

  tearDown(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(maiaEngineChannel, null);
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Future<void> mount(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double scale = 1,
    Locale locale = const Locale('en'),
    bool recover = false,
    ImagePicker? picker,
  }) async {
    setTestView(tester, size);
    await tester.pumpWidgetAndSettle(
      MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: GamePage(
          recoverScannerOnStartup: recover,
          scanner: BoardScanner(
            imagePicker:
                picker ??
                TestImagePicker(
                  onPick: (source) {
                    picks.add(source == ImageSource.camera);
                    return cancelImage
                        ? null
                        : XFile('/private/cache/home-photo.jpg');
                  },
                ),
          ),
        ),
      ),
    );
  }

  for (final outcome in ['photo', 'empty', 'error', 'throw']) {
    testWidgets('startup lost-photo recovery: $outcome', (tester) async {
      final plugin = TestImagePicker(
        onRecover: () async {
          switch (outcome) {
            case 'photo':
              return LostDataResponse(
                type: RetrieveType.image,
                files: [XFile('/private/cache/recovered.jpg')],
              );
            case 'error':
              return LostDataResponse(
                exception: PlatformException(code: 'test-private-path'),
              );
            case 'throw':
              throw PlatformException(code: 'test-private-path');
            default:
              return LostDataResponse.empty();
          }
        },
      );
      await mount(tester, recover: true, picker: plugin);
      expect(plugin.recoveries, 1);
      expect(plugin.requests, isEmpty);
      expect(picks, isEmpty);
      if (outcome == 'photo') {
        expect(find.byType(BoardEditorPage), findsOneWidget);
        expect(find.text('Take a photo'), findsNothing);
        expect(discarded, ['home-image']);
        await tester.tapAndSettle(find.byKey(const ValueKey('editor-share')));
        await tester.tapAndSettle(find.text('Copy FEN'));
        expect(clipboard, '$placement w - - 0 1');
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      } else {
        expect(find.byType(BoardEditorPage), findsNothing);
        expect(find.byType(SnackBar), findsNothing);
      }
      await tester.pump(const Duration(seconds: 1));
      expect(plugin.recoveries, 1);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a recovered scan preserves the resumable game', (tester) async {
    final returned = Completer<LostDataResponse>();
    final plugin = TestImagePicker(onRecover: () => returned.future);
    await mount(tester, recover: true, picker: plugin);
    await ActiveSessionStore.save({
      'type': 'game',
      'pgn': AnalysisSession.start().pgn,
      'recentState': 'incomplete',
    });
    final before = await loadActiveSession();
    returned.complete(
      LostDataResponse(
        type: RetrieveType.image,
        files: [XFile('/private/cache/recovered.jpg')],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(BoardEditorPage), findsOneWidget);
    expect(await loadActiveSession(), before);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(await loadActiveSession(), before);
  });

  testWidgets('starting a game during recovery discards the photo', (
    tester,
  ) async {
    final returned = Completer<LostDataResponse>();
    final plugin = TestImagePicker(onRecover: () => returned.future);
    await mount(tester, recover: true, picker: plugin);
    await tester.tapAndSettle(find.byKey(const ValueKey('home-start-game')));
    expect(find.byKey(const ValueKey('game-home-button')), findsOneWidget);
    returned.complete(
      LostDataResponse(
        type: RetrieveType.image,
        files: [XFile('/private/cache/recovered.jpg')],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(BoardEditorPage), findsNothing);
    expect(find.byKey(const ValueKey('game-home-button')), findsOneWidget);
    expect(discarded, ['home-image']);
  });

  testWidgets('late startup recovery cannot cover a screen already opened', (
    tester,
  ) async {
    final returned = Completer<LostDataResponse>();
    final plugin = TestImagePicker(onRecover: () => returned.future);
    await mount(tester, recover: true, picker: plugin);
    final context = tester.element(find.byType(GamePage));
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Other screen')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    returned.complete(
      LostDataResponse(
        type: RetrieveType.image,
        files: [XFile('/private/cache/recovered.jpg')],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Other screen'), findsOneWidget);
    expect(find.byType(BoardEditorPage), findsNothing);
    expect(discarded, ['home-image']);
  });

  Future<void> openScanner(WidgetTester tester) async {
    final scan = find.byKey(const ValueKey('home-scan-board'));
    await tester.ensureVisible(scan);
    await tester.tapAndSettle(scan);
  }

  for (final size in [
    const Size(320, 640),
    const Size(360, 720),
    const Size(844, 390),
    const Size(1024, 768),
  ]) {
    testWidgets(
      'Home shortcuts are direct and Bluetooth stays bottom right at $size',
      (tester) async {
        await mount(tester, size: size);
        final board = find.byKey(const ValueKey('home-board-button'));
        final settings = find.byKey(const ValueKey('home-settings-button'));
        for (final action in [board, settings]) {
          expect(action.hitTestable(), findsOneWidget);
          expect(tester.getSize(action).shortestSide, greaterThanOrEqualTo(56));
        }
        expect(tester.getCenter(board).dx, greaterThan(size.width * .8));
        expect(tester.getCenter(board).dy, greaterThan(size.height - 80));
        for (final name in ['home-scan-board', 'home-endgame-drills']) {
          final action = find.byKey(ValueKey(name));
          await tester.ensureVisible(action);
          await tester.pumpAndSettle();
          expect(action.hitTestable(), findsOneWidget);
          expect(tester.getSize(action).height, greaterThanOrEqualTo(56));
        }
        expect(find.byKey(const ValueKey('home-tools-menu')), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('Cancel source selection preserves the active game', (
    tester,
  ) async {
    await mount(tester);
    await ActiveSessionStore.save({
      'type': 'game',
      'pgn': AnalysisSession.start().pgn,
      'recentState': 'incomplete',
    });
    final before = await loadActiveSession();
    await openScanner(tester);
    expect(find.text('Take a photo'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(BoardEditorPage), findsNothing);
    expect(await loadActiveSession(), before);
    expect(picks, isEmpty);
  });

  testWidgets('Cancel external picker returns Home without replacing a game', (
    tester,
  ) async {
    await mount(tester);
    await ActiveSessionStore.save({
      'type': 'game',
      'pgn': AnalysisSession.start().pgn,
    });
    final before = await loadActiveSession();
    cancelImage = true;
    await openScanner(tester);
    await tester.tapAndSettle(find.text('Choose a photo'));
    expect(find.byType(BoardEditorPage), findsNothing);
    expect(await loadActiveSession(), before);
    expect(picks, [false]);
    expect(discarded, isEmpty);
    expect(tester.takeException(), isNull);
  });

  for (final whiteView in [true, false]) {
    for (final camera in [true, false]) {
      testWidgets(
        'Home scan preserves view through analysis (camera=$camera white=$whiteView)',
        (tester) async {
          await mount(tester);
          whiteAtBottom = whiteView;
          await openScanner(tester);
          await tester.tapAndSettle(
            find.text(camera ? 'Take a photo' : 'Choose a photo'),
          );
          expect(picks, [camera]);
          expect(discarded, ['home-image']);
          expect(find.byType(BoardEditorPage), findsOneWidget);
          await tester.tapAndSettle(find.byKey(const ValueKey('editor-share')));
          await tester.tapAndSettle(find.text('Copy FEN'));
          expect(clipboard, '$placement w - - 0 1');
          ScaffoldMessenger.of(tester.element(find.byType(BoardEditorPage)))
              .removeCurrentSnackBar();
          await tester.pumpAndSettle();
          expect(
            tester
                .widget<BoardEditorPage>(find.byType(BoardEditorPage))
                .onContinue,
            isNotNull,
          );
          await tester.tapAndSettle(
            find.byKey(const ValueKey('editor-analyze')),
          );
          expect(
            find.byType(AnalysisBoardPage),
            findsOneWidget,
            reason: tester
                .widgetList<Text>(find.byType(Text))
                .map((widget) => widget.data)
                .join(' | '),
          );
          expect(
            tester
                .widget<AnalysisBoardPage>(find.byType(AnalysisBoardPage))
                .initialSession
                .positions
                .first,
            '$placement w - - 0 1',
          );
          expect(
            tester
                .widget<AnalysisBoardPage>(find.byType(AnalysisBoardPage))
                .initialFlipped,
            !whiteView,
          );
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(find.byType(BoardEditorPage), findsOneWidget);
          final editor = tester.widget<cg.ChessboardEditor>(
            find.byType(cg.ChessboardEditor),
          );
          expect(cg.writeFen(editor.pieces), placement);
          expect(editor.orientation, whiteView ? dc.Side.white : dc.Side.black);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(find.byType(BoardEditorPage), findsNothing);
          expect(await loadActiveSession(), isNull);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'Back to Home and re-entry reports the previous scan as busy, then retries',
    (tester) async {
      await mount(tester);
      final pending = Completer<Map<String, Object>>();
      pendingReading = pending;
      await openScanner(tester);
      await tester.tap(find.text('Choose a photo'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(nativeBusy, isTrue);
      await tester.binding.handlePopRoute(); // Reading dialog.
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute(); // Editor.
      await tester.pumpAndSettle();
      expect(find.byType(BoardEditorPage), findsNothing);
      await openScanner(tester);
      await tester.tapAndSettle(find.text('Choose a photo'));
      expect(
        find.text('Finishing the previous scan. Try again shortly.'),
        findsOneWidget,
      );
      expect(
        find.text('Could not read the board from this photo.'),
        findsNothing,
      );
      expect(picks, [false]); // No second photo was picked.
      pending.complete({'placement': placement, 'whiteAtBottom': true});
      pendingReading = null;
      await tester.pumpAndSettle();
      expect(
        find.byType(BoardEditorPage),
        findsOneWidget,
      ); // Old job cannot pop the new editor.
      ScaffoldMessenger.of(tester.element(find.byType(BoardEditorPage)))
          .removeCurrentSnackBar();
      await tester.pumpAndSettle();
      await tester.tapAndSettle(find.byKey(const ValueKey('editor-camera')));
      await tester.tapAndSettle(find.text('Take a photo'));
      expect(picks, [false, true]);
      expect(find.byType(AlertDialog), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Home scan failure leaves an editor that can retry', (
    tester,
  ) async {
    await mount(tester);
    failReading = true;
    await openScanner(tester);
    await tester.tapAndSettle(find.text('Choose a photo'));
    expect(find.byType(BoardEditorPage), findsOneWidget);
    expect(
      find.text('No complete board found. Try another photo.'),
      findsOneWidget,
    );
    await tester.tapAndSettle(find.byKey(const ValueKey('scan-error-close')));
    failReading = false;
    await tester.tapAndSettle(find.byKey(const ValueKey('editor-camera')));
    await tester.tapAndSettle(find.text('Take a photo'));
    expect(picks, [false, true]);
    expect(discarded, ['home-image', 'home-image']);
    expect(tester.takeException(), isNull);
  });

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('Localized Home scan menu fits large text in $locale', (
      tester,
    ) async {
      await mount(tester, size: const Size(360, 800), scale: 2, locale: locale);
      await tester.ensureVisible(find.byKey(const ValueKey('home-scan-board')));
      await tester.pumpAndSettle();
      final strings = lookupAppLocalizations(locale);
      expect(find.text(strings.scanBoard), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
