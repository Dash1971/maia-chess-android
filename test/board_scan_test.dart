import 'fixtures/view.dart';
import 'fixtures/image_picker.dart';

import 'dart:async';
import 'dart:io';

import 'package:chessground/chessground.dart' as cg;
import 'package:flutter/material.dart';
import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:maia_chess/l10n/app_localizations.dart';

import 'fixtures/widget_actions.dart';

class FakeScanner extends BoardScanner {
  final pickResult = Completer<BoardScanImage?>();
  final reading = Completer<String>();
  final cameras = <bool>[];
  final discarded = <String>[];
  bool busy = false;
  @override
  Future<BoardScanImage?> pick({required bool camera}) {
    if (busy) throw PlatformException(code: 'scan_busy');
    cameras.add(camera);
    return pickResult.future;
  }

  dc.Side orientation = dc.Side.white;
  ValueChanged<BoardScanProgress>? onProgress;
  @override
  Future<BoardScanReading> recognize(
    BoardScanImage image, {
    ValueChanged<BoardScanProgress>? onProgress,
    Future<void>? stopProgress,
  }) {
    this.onProgress = onProgress;
    return reading.future.then(
      (placement) => BoardScanReading(placement, orientation),
    );
  }

  @override
  Future<void> discard(BoardScanImage image) async =>
      discarded.add(image.token);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const original = '4k3/8/8/8/3pP3/8/8/4K3 b - e3 17 42';
  const recognized = '6r1/3k4/8/3KP3/8/8/7R/8';
  final preview = Uint8List.fromList(
    File('third_party/chessground/assets/piece_sets/cburnett/wK.webp')
        .readAsBytesSync(),
  );
  BoardScanImage photo() => BoardScanImage('one-image', preview);
  late FakeScanner scanner;
  String? clipboard;
  setUp(() {
    scanner = FakeScanner();
    clipboard = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboard = call.arguments['text'] as String;
          }
          return null;
        });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, null);
  });

  Future<void> mount(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    double scale = 1,
    Size size = const Size(390, 844),
  }) async {
    scanner = FakeScanner();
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
        home: BoardEditorPage(
          onAnalyze: (_) async {},
          initialFen: original,
          scanner: scanner,
        ),
      ),
    );
  }

  Future<void> select(WidgetTester tester, {bool camera = false}) async {
    await tester.tapAndSettle(find.byKey(const ValueKey('editor-camera')));
    await tester.tapAndSettle(
      find.text(camera ? 'Take a photo' : 'Choose a photo'),
    );
  }

  Future<void> copyFen(WidgetTester tester) async {
    await tester.tapAndSettle(find.byKey(const ValueKey('editor-share')));
    await tester.tapAndSettle(find.text('Copy FEN'));
    ScaffoldMessenger.of(tester.element(find.byType(BoardEditorPage)))
        .removeCurrentSnackBar();
    await tester.pumpAndSettle();
  }

  for (final camera in [false, true]) {
    testWidgets(
      'Lichess photo flow directly updates existing editor (camera=$camera)',
      (tester) async {
        await mount(tester);
        await select(tester, camera: camera);
        expect(scanner.cameras, [camera]);
        scanner.pickResult.complete(photo());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump();
        expect(find.text('Reading the board…'), findsOneWidget);
        expect(find.text('Use image'), findsNothing);
        expect(find.text('I checked the position'), findsNothing);
        expect(
          tester
              .widget<IconButton>(find.byKey(const ValueKey('editor-camera')))
              .onPressed,
          isNull,
        );
        scanner.reading.complete(recognized);
        await tester.pumpAndSettle();
        expect(find.text('Board Editor'), findsOneWidget);
        expect(find.byType(cg.ChessboardEditor), findsOneWidget);
        expect(find.byType(AlertDialog), findsNothing);
        expect(scanner.discarded, ['one-image']);
        await copyFen(tester);
        expect(clipboard, '$recognized b - e3 17 42');
      },
    );
  }

  for (final flipped in [false, true]) {
    testWidgets(
      'correct an upside-down scan without changing the view (flipped=$flipped)',
      (tester) async {
        await mount(tester);
        await select(tester);
        scanner.pickResult.complete(photo());
        await tester.pump();
        scanner.reading.complete(recognized);
        await tester.pumpAndSettle();
        if (flipped) {
          await tester.tapAndSettle(
            find.byKey(const ValueKey('board-editor-flip')),
          );
        }
        await copyFen(tester);
        expect(
          clipboard,
          '$recognized b - e3 17 42',
        ); // View flip does not repair placement.
        final orientation = tester
            .widget<cg.ChessboardEditor>(find.byType(cg.ChessboardEditor))
            .orientation;
        await tester.tapAndSettle(find.byKey(const ValueKey('editor-menu')));
        await tester.tapAndSettle(
          find.byKey(const ValueKey('editor-menu-rotate')),
        );
        expect(
          tester
              .widget<cg.ChessboardEditor>(find.byType(cg.ChessboardEditor))
              .orientation,
          orientation,
        );
        await copyFen(tester);
        expect(clipboard, '8/R7/8/8/3PK3/8/4k3/1r6 b - - 17 42');
        await tester.tapAndSettle(find.byKey(const ValueKey('editor-menu')));
        await tester.tapAndSettle(
          find.byKey(const ValueKey('editor-menu-rotate')),
        );
        await copyFen(tester);
        expect(clipboard, '$recognized b - - 17 42');
      },
    );
  }

  for (final phase in ['pick', 'recognize']) {
    testWidgets(
      '$phase native failure leaves editor usable for an immediate retry',
      (tester) async {
        await mount(tester);
        var picks = 0, readings = 0, discards = 0;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(maiaEngineChannel, (call) async {
              switch (call.method) {
                case 'prepareBoardScanImage':
                  picks++;
                  if (phase == 'pick' && picks == 1) {
                    throw PlatformException(code: 'scan_read_failed');
                  }
                  return {'token': 'retry-$picks', 'preview': preview};
                case 'recognizeBoardScanImage':
                  readings++;
                  if (phase == 'recognize' && readings == 1) {
                    throw PlatformException(code: 'scan_read_failed');
                  }
                  return {'placement': recognized, 'whiteAtBottom': true};
                case 'discardBoardScanImage':
                  discards++;
              }
              return null;
            });
        await tester.pumpWidgetAndSettle(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: BoardEditorPage(
              onAnalyze: (_) async {},
              initialFen: original,
              scanner: BoardScanner(imagePicker: TestImagePicker()),
            ),
          ),
        );
        await select(tester);
        if (phase == 'recognize') {
          expect(find.byType(AlertDialog), findsOneWidget);
          expect(find.byType(SnackBar), findsNothing);
          await tester.tapAndSettle(
            find.byKey(const ValueKey('scan-error-close')),
          );
        } else {
          expect(find.byType(AlertDialog), findsNothing);
          expect(find.byType(SnackBar), findsOneWidget);
        }
        await copyFen(tester);
        expect(clipboard, original);
        ScaffoldMessenger.of(tester.element(find.byType(BoardEditorPage)))
            .removeCurrentSnackBar();
        await tester.pumpAndSettle();
        await select(tester);
        expect(find.byType(AlertDialog), findsNothing);
        expect(picks, 2);
        expect(discards, phase == 'pick' ? 1 : 2);
        await copyFen(tester);
        expect(clipboard, '$recognized b - e3 17 42');
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'closing choices and canceling picker preserve the complete FEN',
    (tester) async {
      await mount(tester);
      await tester.tapAndSettle(find.byKey(const ValueKey('editor-camera')));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(scanner.cameras, isEmpty);
      await select(tester);
      scanner.pickResult.complete(null);
      await tester.pumpAndSettle();
      expect(scanner.discarded, isEmpty);
      await copyFen(tester);
      expect(clipboard, original);
    },
  );

  for (final failure in [
    'scan_no_board',
    'scan_too_large',
    'scan_picker_unavailable',
    'scan_read_failed',
  ]) {
    testWidgets(
      '$failure retains photo/error until Close and preserves the original board',
      (tester) async {
        await mount(tester);
        await select(tester);
        scanner.pickResult.complete(photo());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        scanner.reading.completeError(PlatformException(code: failure));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.byType(LinearProgressIndicator), findsNothing);
        expect(find.byType(SnackBar), findsNothing);
        expect(find.byType(Image), findsWidgets);
        await tester.tapAndSettle(
          find.byKey(const ValueKey('scan-error-close')),
        );
        expect(scanner.discarded, ['one-image']);
        await copyFen(tester);
        expect(clipboard, original);
      },
    );
  }

  testWidgets('a malformed placement is atomic and remains editable', (
    tester,
  ) async {
    await mount(tester);
    await select(tester);
    scanner.pickResult.complete(photo());
    await tester.pump();
    scanner.reading.complete('not a FEN');
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tapAndSettle(find.byKey(const ValueKey('scan-error-close')));
    await copyFen(tester);
    expect(clipboard, original);
  });

  testWidgets(
    'Copy keeps the EP selection while scanned analysis handoff removes a phantom capture',
    (tester) async {
      const prior = 'k7/8/8/3pP3/8/8/8/4K3 w - d6 17 42';
      const scanned = 'k7/8/8/4P3/8/8/8/4K3';
      BoardEditorResult? result;
      scanner = FakeScanner();
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                await Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => BoardEditorPage(
                      onAnalyze: (position) async {
                        result = position;
                      },
                      initialFen: prior,
                      scanner: scanner,
                    ),
                  ),
                );
              },
              child: const Text('Open editor'),
            ),
          ),
        ),
      );
      await tester.tapAndSettle(find.text('Open editor'));
      await select(tester);
      scanner.pickResult.complete(photo());
      await tester.pump();
      scanner.reading.complete(scanned);
      await tester.pumpAndSettle();
      await copyFen(tester);
      expect(clipboard, '$scanned w - d6 17 42');
      await tester.tapAndSettle(find.byKey(const ValueKey('editor-analyze')));
      expect(result!.fen, '$scanned w - - 17 42');
      expect(
        AnalysisSession.fromFen(result!.fen).positions.single,
        result!.fen,
      );
    },
  );

  testWidgets('a scan keeps a legal en-passant capture in the same position', (
    tester,
  ) async {
    await mount(tester);
    await select(tester);
    scanner.pickResult.complete(photo());
    await tester.pump();
    scanner.reading.complete(original.split(' ').first);
    await tester.pumpAndSettle();
    await copyFen(tester);
    expect(clipboard, original);
  });

  for (final dismiss in ['back', 'dispose']) {
    testWidgets(
      'real bridge stops progress polling on $dismiss before native replies',
      (tester) async {
        final native = Completer<Map<String, Object>>();
        var polls = 0;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(maiaEngineChannel, (call) async {
              if (call.method == 'prepareBoardScanImage') {
                return {'token': 'owned', 'preview': preview};
              }
              if (call.method == 'recognizeBoardScanImage') {
                return native.future;
              }
              if (call.method == 'boardScanProgress') {
                polls++;
                return {'stage': 'finding_board', 'durationMs': 500};
              }
              return null;
            });
        await tester.pumpWidgetAndSettle(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: BoardEditorPage(
              onAnalyze: (_) async {},
              initialFen: original,
              scanner: BoardScanner(imagePicker: TestImagePicker()),
            ),
          ),
        );
        await select(tester);
        await tester.pump(const Duration(milliseconds: 300));
        expect(polls, greaterThan(0));
        if (dismiss == 'back') {
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
        } else {
          await tester.pumpWidget(
            const MaterialApp(home: Text('Other screen')),
          );
          await tester.pump();
        }
        final stoppedAt = polls;
        await tester.pump(const Duration(seconds: 2));
        expect(native.isCompleted, isFalse);
        expect(polls, stoppedAt);
        native.complete({'placement': recognized, 'whiteAtBottom': true});
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.byType(SnackBar), findsNothing);
        if (dismiss == 'back') {
          await copyFen(tester);
          expect(clipboard, original);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final orientation in dc.Side.values) {
    testWidgets(
      'scan uses detected $orientation view without changing FEN metadata',
      (tester) async {
        await mount(tester);
        // The detected view replaces even a manually flipped editor view.
        await tester.tapAndSettle(
          find.byKey(const ValueKey('board-editor-flip')),
        );
        scanner.orientation = orientation;
        await select(tester);
        scanner.pickResult.complete(photo());
        await tester.pump();
        scanner.reading.complete(recognized);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<cg.ChessboardEditor>(find.byType(cg.ChessboardEditor))
              .orientation,
          orientation,
        );
        await copyFen(tester);
        expect(clipboard, '$recognized b - e3 17 42');
      },
    );
  }

  for (final fails in [false, true]) {
    testWidgets(
      'Back dismisses reading and ignores late ${fails ? 'failure' : 'success'}',
      (tester) async {
        await mount(tester);
        await select(tester);
        scanner.pickResult.complete(photo());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        // Outside taps remain blocked, matching Lichess's photo dialog.
        await tester.tapAt(const Offset(4, 4));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        await tester.tapAndSettle(find.byKey(const ValueKey('editor-menu')));
        await tester.tapAndSettle(
          find.byKey(const ValueKey('editor-menu-clear')),
        );
        await tester.tapAndSettle(
          find.byKey(const ValueKey('board-editor-flip')),
        );
        if (fails) {
          scanner.reading.completeError(
            PlatformException(code: 'scan_read_failed'),
          );
        } else {
          scanner.reading.complete(recognized);
        }
        await tester.pumpAndSettle();
        expect(find.byType(SnackBar), findsNothing);
        expect(
          tester
              .widget<cg.ChessboardEditor>(find.byType(cg.ChessboardEditor))
              .orientation,
          dc.Side.black,
        );
        await copyFen(tester);
        expect(clipboard, '8/8/8/8/8/8/8/8 b - - 17 42');
        expect(scanner.discarded, ['one-image']);
        expect(
          tester
              .widget<IconButton>(find.byKey(const ValueKey('editor-camera')))
              .onPressed,
          isNotNull,
        );
      },
    );
  }

  testWidgets('Back closes a failed scan without changing its editor', (
    tester,
  ) async {
    await mount(tester);
    await select(tester);
    scanner.pickResult.complete(photo());
    await tester.pump();
    scanner.reading.completeError(PlatformException(code: 'scan_no_board'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('scan-error-close')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    await copyFen(tester);
    expect(clipboard, original);
  });

  testWidgets('scan preserves editor castling selections like Lichess', (
    tester,
  ) async {
    const castlePosition = 'r3k2r/8/8/8/8/8/8/R3K2R';
    await mount(tester);
    await select(tester);
    scanner.pickResult.complete(photo());
    await tester.pump();
    scanner.reading.complete(castlePosition);
    await tester.pumpAndSettle();
    await copyFen(tester);
    // The existing position had no selected rights. Scanning cannot infer history.
    expect(clipboard, '$castlePosition b - e3 17 42');

    await tester.pumpWidget(const SizedBox());
    scanner = FakeScanner();
    await tester.pumpWidgetAndSettle(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BoardEditorPage(
          onAnalyze: (_) async {},
          initialFen: '$castlePosition w Kq - 0 1',
          scanner: scanner,
        ),
      ),
    );
    await select(tester);
    scanner.pickResult.complete(photo());
    await tester.pump();
    scanner.reading.complete(castlePosition);
    await tester.pumpAndSettle();
    await copyFen(tester);
    expect(clipboard, '$castlePosition w Kq - 0 1');
  });

  testWidgets(
    'fresh editor scan keeps only physically possible default rights',
    (tester) async {
      scanner = FakeScanner();
      await tester.pumpWidgetAndSettle(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: BoardEditorPage(
            onAnalyze: (_) async {},
            initialFen: AnalysisSession.start().positions.first,
            scanner: scanner,
          ),
        ),
      );
      await select(tester);
      scanner.pickResult.complete(photo());
      await tester.pump();
      // White h1 rook and Black e8 king are absent: only Q can be exported.
      scanner.reading.complete('r5kr/8/8/8/8/8/8/R3K3');
      await tester.pumpAndSettle();
      await copyFen(tester);
      expect(clipboard, 'r5kr/8/8/8/8/8/8/R3K3 w Q - 0 1');
    },
  );

  testWidgets('late progress after editor disposal is harmless', (
    tester,
  ) async {
    await mount(tester);
    await select(tester);
    scanner.pickResult.complete(photo());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpWidget(const MaterialApp(home: Text('Other screen')));
    scanner.onProgress!(
      const BoardScanProgress(BoardScanStage.readingPieces, 60000),
    );
    scanner.reading.complete(recognized);
    await tester.pumpAndSettle();
    expect(scanner.discarded, ['one-image']);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'leaving while the external picker is open discards a late image',
    (tester) async {
      await mount(tester);
      await select(tester);
      await tester.pumpWidget(const MaterialApp(home: Text('Other screen')));
      scanner.pickResult.complete(photo());
      await tester.pumpAndSettle();
      expect(scanner.discarded, ['one-image']);
      expect(find.text('Other screen'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'platform bridge uses scoped token and rejects malformed model responses',
    (tester) async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, (call) async {
            calls.add(call);
            return switch (call.method) {
              'prepareBoardScanImage' => {
                'token': 'selected',
                'preview': preview,
              },
              'recognizeBoardScanImage' => {
                'placement': 'not/a/board',
                'whiteAtBottom': true,
              },
              _ => null,
            };
          });
      final picker = TestImagePicker();
      final service = BoardScanner(imagePicker: picker);
      final image = await service.pick(camera: true);
      expect(image!.token, 'selected');
      expect(picker.requests.single.width, 1288);
      expect(picker.requests.single.height, 1288);
      expect(picker.requests.single.metadata, isFalse);
      await expectLater(service.recognize(image), throwsFormatException);
      await service.discard(image);
      expect(calls.map((c) => c.method), [
        'boardScanBusy',
        'prepareBoardScanImage',
        'recognizeBoardScanImage',
        'discardBoardScanImage',
      ]);
      expect(calls[2].arguments, {'token': 'selected'});
    },
  );

  for (final locale in AppLocalizations.supportedLocales) {
    for (final size in [
      const Size(320, 740),
      const Size(844, 390),
      const Size(1024, 768),
    ]) {
      testWidgets(
        '${locale.languageCode} camera choices at $size with large text',
        (tester) async {
          final semantics = tester.ensureSemantics();
          try {
            await mount(tester, locale: locale, scale: 2, size: size);
            await tester.tapAndSettle(
              find.byKey(const ValueKey('editor-camera')),
            );
            expect(find.byType(ListTile), findsNWidgets(2));
            expect(find.byType(Checkbox), findsNothing);
            await tester.binding.handlePopRoute();
            await tester.pumpAndSettle();
            await tester.tapAndSettle(
              find.byKey(const ValueKey('editor-menu')),
            );
            final context = tester.element(
              find.byKey(const ValueKey('editor-menu-rotate')),
            );
            expect(
              find.text(AppLocalizations.of(context)!.editorRotatePosition),
              findsOneWidget,
            );
            final strings = AppLocalizations.of(context)!;
            await tester.binding.handlePopRoute();
            await tester.pumpAndSettle();
            await tester.tapAndSettle(
              find.byKey(const ValueKey('editor-camera')),
            );
            await tester.tapAndSettle(find.text(strings.scanChoosePhoto));
            scanner.pickResult.complete(photo());
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 300));
            for (final stage in BoardScanStage.values) {
              scanner.onProgress!(BoardScanProgress(stage, 60000));
              await tester.pump();
              expect(find.text(stage.label(strings)), findsOneWidget);
              expect(
                find.text(strings.scanStageProgress(stage.index + 1, 5)),
                findsOneWidget,
              );
              expect(
                tester
                    .widget<LinearProgressIndicator>(
                      find.byType(LinearProgressIndicator),
                    )
                    .value,
                stage.index / 5,
              );
              expect(find.text(strings.scanElapsed(60)), findsOneWidget);
              expect(find.text(strings.scanStillProcessing), findsOneWidget);
              expect(tester.takeException(), isNull);
            }
            scanner.reading.completeError(
              PlatformException(code: 'scan_read_failed'),
            );
            await tester.pumpAndSettle();
            expect(find.text(strings.scanReadFailed), findsOneWidget);
            expect(find.text(strings.close), findsOneWidget);
            await tester.ensureVisible(
              find.byKey(const ValueKey('scan-error-close')),
            );
            await tester.tapAndSettle(
              find.byKey(const ValueKey('scan-error-close')),
            );
            expect(find.byType(AlertDialog), findsNothing);
            scanner.busy = true;
            await tester.tapAndSettle(
              find.byKey(const ValueKey('editor-camera')),
            );
            await tester.tapAndSettle(find.text(strings.scanChoosePhoto));
            expect(find.text(strings.scanFinishingPrevious), findsOneWidget);
            expect(tester.takeException(), isNull);
            ScaffoldMessenger.of(tester.element(find.byType(BoardEditorPage)))
                .removeCurrentSnackBar();
            await tester.pumpAndSettle();
          } finally {
            semantics.dispose();
          }
        },
      );
    }
  }
}
