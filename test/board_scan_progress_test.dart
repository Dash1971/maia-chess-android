import 'dart:async';

import 'fixtures/image_picker.dart';

import 'package:flutter/services.dart';
import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const placement = 'r3k2r/8/8/8/8/8/8/R3K2R';
  const secret = 'private-photo-token-and-exif';
  final image = BoardScanImage(
    secret,
    Uint8List.fromList([1, 2, 3]),
    preparationMs: 31,
  );

  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, null);
  });

  Future<String> entries() async {
    await AppDiagnostics.recordEvent('test-flush');
    return (await SharedPreferences.getInstance())
        .getStringList('diagnosticEntriesV1')!
        .join('\n');
  }

  Map<String, Object> snapshot(String stage, int ms) => {
    'stage': stage,
    'durationMs': ms,
    'failure': 'none',
    'timings': {
      'preparing_photo': 10,
      'loading_scanner': 20,
      'finding_board': 30,
      'preparing_board': 40,
      'reading_pieces': 50,
      secret: 123,
    },
    'token': secret,
    'placement': placement,
    'exif': secret,
  };

  test(
    'real stage polling is monotonic, bounded and stops after success',
    () async {
      final result = Completer<Map<String, Object>>();
      Object? status = snapshot('finding_board', 100);
      var polls = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, (call) async {
            if (call.method == 'recognizeBoardScanImage') return result.future;
            if (call.method == 'boardScanProgress') {
              polls++;
              return status;
            }
            return null;
          });
      addTearDown(() async {
        if (!result.isCompleted) {
          result.complete({'placement': placement, 'whiteAtBottom': true});
        }
      });
      final updates = <BoardScanProgress>[];
      final reading = const BoardScanner().recognize(
        image,
        onProgress: updates.add,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(updates.single.stage, BoardScanStage.findingBoard);
      status = snapshot('loading_scanner', 200); // Stale stage.
      await Future<void>.delayed(const Duration(milliseconds: 300));
      status = snapshot('reading_pieces', 90); // Stale clock.
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(updates, hasLength(1));
      status = snapshot('preparing_board', 60000);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(updates.last.stage, BoardScanStage.preparingBoard);
      expect(updates.last.elapsedMs, 60000);
      result.complete({
        'placement': placement,
        'whiteAtBottom': true,
        'diagnostics': snapshot('reading_pieces', 60050),
      });
      await Future<void>.delayed(Duration.zero);
      expect((await reading).placement, placement);
      final count = polls;
      await Future<void>.delayed(const Duration(seconds: 1));
      expect(polls, count);
      final logs = await entries();
      expect(logs, contains('outcome=success code=none'));
      expect(logs, contains('previewMs=31'));
      expect(logs, contains('preparing_boardMs=40'));
      expect(logs, isNot(contains(secret)));
      expect(logs, isNot(contains(placement)));
    },
  );

  test('overlapping and late polls cannot update a completed scan', () async {
    final result = Completer<Map<String, Object>>();
    final poll = Completer<Object?>();
    addTearDown(() async {
      if (!poll.isCompleted) poll.complete(null);
      if (!result.isCompleted) {
        result.complete({'placement': placement, 'whiteAtBottom': true});
      }
    });
    var polls = 0, updates = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, (call) async {
          if (call.method == 'recognizeBoardScanImage') return result.future;
          if (call.method == 'boardScanProgress') {
            polls++;
            return poll.future;
          }
          return null;
        });
    final reading = const BoardScanner().recognize(
      image,
      onProgress: (_) => updates++,
    );
    await Future<void>.delayed(const Duration(milliseconds: 300));
    await Future<void>.delayed(const Duration(seconds: 2));
    expect(polls, 1);
    result.complete({'placement': placement, 'whiteAtBottom': true});
    await Future<void>.delayed(Duration.zero);
    expect((await reading).placement, placement);
    poll.complete(snapshot('reading_pieces', 1000));
    await Future<void>.delayed(Duration.zero);
    expect(updates, 0);
    await entries();
  });

  for (final badProgress in ['unavailable', 'malformed']) {
    test('$badProgress progress does not interrupt recognition', () async {
      final result = Completer<Map<String, Object>>();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, (call) async {
            if (call.method == 'recognizeBoardScanImage') return result.future;
            if (badProgress == 'unavailable') {
              throw PlatformException(code: secret, message: secret);
            }
            return {'stage': secret, 'durationMs': -1};
          });
      final reading = const BoardScanner().recognize(image);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      result.complete({'placement': placement, 'whiteAtBottom': true});
      await Future<void>.delayed(Duration.zero);
      expect((await reading).placement, placement);
      expect(await entries(), isNot(contains(secret)));
    });
  }

  for (final code in ['scan_read_failed', secret]) {
    test('failure diagnostics allowlist code and details: $code', () async {
      final result = Completer<Map<String, Object>>();
      var polls = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, (call) async {
            if (call.method == 'recognizeBoardScanImage') return result.future;
            polls++;
            return null;
          });
      final reading = const BoardScanner().recognize(image);
      final expected = expectLater(reading, throwsA(isA<PlatformException>()));
      result.completeError(
        PlatformException(
          code: code,
          message: secret,
          details: {...snapshot('preparing_board', 50000), 'failure': 'memory'},
        ),
      );
      await Future<void>.delayed(Duration.zero);
      await expected;
      await Future<void>.delayed(const Duration(seconds: 1));
      expect(polls, 0);
      final logs = await entries();
      expect(
        logs,
        contains('outcome=failed code=${code == secret ? 'platform' : code}'),
      );
      expect(logs, contains('failure=memory'));
      expect(logs, contains('stage=preparing_board'));
      expect(logs, isNot(contains(secret)));
      expect(logs, isNot(contains(placement)));
    });
  }

  test('malformed/oversized timing fields and unknown stages are rejected', () {
    for (final value in [
      null,
      {},
      {'stage': 'unknown', 'durationMs': 1},
      {'stage': 'reading_pieces', 'durationMs': '100'},
      {'stage': 'reading_pieces', 'durationMs': -1},
      {'stage': 'reading_pieces', 'durationMs': 604800001},
    ]) {
      expect(BoardScanProgress.parse(value), isNull);
    }
  });

  test(
    'image-source failures omit raw details; cancellation records no scan',
    () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, (call) async => null);
      expect(
        await BoardScanner(imagePicker: TestImagePicker(onPick: (_) => null))
            .pick(camera: true),
        isNull,
      );
      expect(await entries(), isNot(contains('board-scan')));
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, (call) async {
            if (call.method != 'prepareBoardScanImage') return null;
            throw PlatformException(
              code: 'scan_too_large',
              message: secret,
              details: {'uri': secret},
            );
          });
      await expectLater(
        BoardScanner(imagePicker: TestImagePicker()).pick(camera: false),
        throwsA(isA<PlatformException>()),
      );
      final logs = await entries();
      expect(logs, contains('board-scan-image-failed code=scan_too_large'));
      expect(logs, isNot(contains(secret)));
      await expectLater(
        BoardScanner(
          imagePicker: TestImagePicker(
            onPick: (_) =>
                throw PlatformException(code: secret, message: secret),
          ),
        ).pick(camera: true),
        throwsA(
          isA<PlatformException>().having(
            (error) => error.code,
            'bounded code',
            'scan_picker_unavailable',
          ),
        ),
      );
      final pickerLogs = await entries();
      expect(
        pickerLogs,
        contains('board-scan-image-failed code=scan_picker_unavailable'),
      );
      expect(pickerLogs, isNot(contains(secret)));
    },
  );

  for (final direction in [true, false, null, 'false', 0]) {
    test(
      'native viewing side is required and independent of placement ($direction)',
      () async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
              maiaEngineChannel,
              (call) async => {
                'placement': placement,
                'whiteAtBottom': direction,
              },
            );
        final reading = const BoardScanner().recognize(image);
        if (direction is bool) {
          final result = await reading;
          expect(result.placement, placement);
          expect(result.orientation, direction ? dc.Side.white : dc.Side.black);
        } else {
          await expectLater(reading, throwsFormatException);
        }
        final logs = await entries();
        expect(logs, isNot(contains(placement)));
        expect(logs, isNot(contains('whiteAtBottom')));
      },
    );
  }

  for (final inFlight in [false, true]) {
    test(
      'UI stop cancels polling without waiting for native completion (inFlight=$inFlight)',
      () async {
        final native = Completer<Map<String, Object>>();
        final uiClosed = Completer<void>();
        final poll = Completer<Object?>();
        var polls = 0, updates = 0;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(maiaEngineChannel, (call) async {
              if (call.method == 'recognizeBoardScanImage') {
                return native.future;
              }
              polls++;
              return inFlight ? poll.future : snapshot('finding_board', 30);
            });
        final reading = const BoardScanner().recognize(
          image,
          stopProgress: uiClosed.future,
          onProgress: (_) => updates++,
        );
        if (inFlight) {
          await Future<void>.delayed(const Duration(milliseconds: 300));
        }
        uiClosed.complete();
        await Future<void>.delayed(Duration.zero);
        final count = polls;
        await Future<void>.delayed(const Duration(milliseconds: 600));
        expect(native.isCompleted, isFalse);
        expect(polls, count);
        expect(updates, 0);
        if (inFlight) {
          poll.complete(snapshot('reading_pieces', 50));
          await Future<void>.delayed(Duration.zero);
          expect(updates, 0);
        }
        native.complete({'placement': placement, 'whiteAtBottom': true});
        expect(
          (await reading).placement,
          placement,
        ); // Native ownership still drains normally.
        await entries();
      },
    );
  }
}
