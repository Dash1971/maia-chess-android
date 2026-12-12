import 'package:dartchess/dartchess.dart' as dc;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/l10n/app_localizations.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/widget_actions.dart';

class CountingCapture extends SamplingCapture {
  CountingCapture({required super.directory}) : super(metadata: const {});
  int clearCalls = 0;
  Completer<void>? clearGate;
  bool failClear = false;
  Future<void>? lastClear;

  @override
  Future<void> clear() {
    clearCalls++;
    return lastClear = _clear();
  }

  Future<void> _clear() async {
    await clearGate?.future;
    if (failClear) {
      failed = true; // The storage controller reports failures this way.
      return;
    }
    await super.clear();
  }
}

Widget captureApp() => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: const Scaffold(
    body: SingleChildScrollView(child: SamplingCaptureSettings()),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late CountingCapture capture;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    directory = await Directory.systemTemp.createTemp('maia-capture-ui-');
    capture = CountingCapture(directory: directory);
    SamplingCapture.instance = capture;
    await capture.setEnabled(true);
    capture
        .begin(
          gameId: SamplingCapture.newId(),
          generation: 0,
          ply: 0,
          fen: dc.kInitialFEN,
          positions: [dc.kInitialFEN],
          prefix: [],
          history: false,
          elo: 1600,
          tokens: Float32List(6208),
          backend: 'test',
        )!
        .finish('timeout');
    await capture.flush();
    await capture.setEnabled(false);
  });
  tearDown(() {
    capture.dispose();
    SamplingCapture.instance = SamplingCapture();
    if (directory.existsSync()) directory.deleteSync(recursive: true);
  });
  final clear = find.byKey(const ValueKey('clear-sampling-data'));
  final confirm = find.byKey(const ValueKey('confirm-clear-sampling-data'));
  Map<String, String> storedBytes() => !directory.existsSync()
      ? {}
      : {
          for (final f in directory.listSync(recursive: true).whereType<File>())
            f.path: base64Encode(f.readAsBytesSync()),
        };

  Future<void> finishAsync(WidgetTester tester, Future<void> operation) async {
    var finished = false;
    unawaited(operation.then((_) => finished = true));
    // Disk/isolate completion runs outside the widget test's fake clock.
    for (var i = 0; i < 250 && !finished; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    expect(finished, isTrue);
  }

  testWidgets(
    'open, cancel, back and barrier dismissal preserve capture bytes',
    (tester) async {
      await tester.pumpWidgetAndSettle(captureApp());
      final before = storedBytes();
      for (final dismissal in ['cancel', 'back', 'barrier']) {
        await tester.tapAndSettle(clear);
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(capture.clearCalls, 0);
        expect(capture.records, 1);
        expect(storedBytes(), before);
        if (dismissal == 'cancel') {
          await tester.tap(find.text('Cancel'));
        } else if (dismissal == 'back') {
          await tester.binding.handlePopRoute();
        } else {
          await tester.tapAt(const Offset(5, 5));
        }
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(capture.clearCalls, 0);
        expect(storedBytes(), before);
        expect(tester.widget<IconButton>(clear).onPressed, isNotNull);
      }
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'repeat taps confirm once, preserve exported copy and update controls',
    (tester) async {
      final saved = File('${directory.path}-saved.jsonl');
      await tester.runAsync(() async {
        await (await capture.export()).copy(saved.path);
      });
      addTearDown(() {
        if (saved.existsSync()) saved.deleteSync();
      });
      final savedBytes = saved.readAsBytesSync();
      capture.clearGate = Completer<void>();
      await tester.pumpWidgetAndSettle(captureApp());
      final open = tester.widget<IconButton>(clear).onPressed!;
      open();
      open();
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(capture.clearCalls, 0);
      final accept = tester.widget<TextButton>(confirm).onPressed!;
      accept();
      accept();
      await tester.pump();
      expect(capture.clearCalls, 1);
      expect(capture.records, 1);
      expect(tester.widget<IconButton>(clear).onPressed, isNull);
      expect(
        tester
            .widget<PopupMenuButton<String>>(
              find.byKey(const ValueKey('sampling-actions')),
            )
            .enabled,
        isFalse,
      );
      open();
      expect(capture.clearCalls, 1);
      capture.clearGate!.complete();
      await tester.pump();
      await finishAsync(tester, capture.lastClear!);
      await tester.pumpAndSettle();
      expect(capture.records, 0);
      expect(storedBytes(), isEmpty);
      expect(saved.readAsBytesSync(), savedBytes);
      expect(find.byType(SamplingCaptureSettings), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Sampling data'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
