import 'dart:convert';
import 'dart:io';

import 'package:file/memory.dart';
import 'package:maia_chess/main.dart';

const _storageRoot = '/maia-widget-session-storage';

/// Widgets exercise the production repository transactions without real-time
/// file/isolate waits. Disk, interrupted-write and migration suites retain their
/// own real temporary directories; assets and all other paths use the host disk.
final class SessionStorageIo extends IOOverrides {
  MemoryFileSystem _files = MemoryFileSystem.test();

  void reset() {
    _files = MemoryFileSystem.test();
    SessionRepository.resetTestDatabases();
    ActiveSessionStore.setTestRepository(
      SessionRepository.forTesting(
        Directory('$_storageRoot/sessions'),
        inMemory: true,
      ),
      drillRepository: SessionRepository.forTesting(
        Directory('$_storageRoot/endgame-drills'),
        inMemory: true,
      ),
    );
  }

  @override
  File createFile(String path) =>
      path == _storageRoot || path.startsWith('$_storageRoot/')
      ? _files.file(path)
      : super.createFile(path);

  @override
  Directory createDirectory(String path) =>
      path == _storageRoot || path.startsWith('$_storageRoot/')
      ? _files.directory(path)
      : super.createDirectory(path);
}

Future<void> seedDrillCheckpoint(Map<String, dynamic> data) async {
  final file = File('$_storageRoot/endgame-drills/active.json');
  await file.parent.create(recursive: true);
  await file.writeAsString(
    jsonEncode({
      'version': 1,
      'id': 'drill-fixture',
      'updatedAt': '2026-12-03T00:00:00Z',
      'data': data,
    }),
  );
}
