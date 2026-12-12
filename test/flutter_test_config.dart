import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'fixtures/session_storage.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  VisibilityDetectorController.instance.updateInterval = Duration.zero;
  // Saved games use SQLite in the same isolate, so widget tests need no waits.
  databaseFactory = databaseFactoryFfiNoIsolate;
  final storage = SessionStorageIo();
  final previous = IOOverrides.current;
  // runAsync leaves the widget-test zone; keep this isolate's path-scoped
  // storage override active there too. All other paths still use the host disk.
  IOOverrides.global = storage;
  setUp(storage.reset);
  tearDownAll(() => IOOverrides.global = previous);
  try {
    await testMain();
  } catch (_) {
    IOOverrides.global = previous;
    rethrow;
  }
}
