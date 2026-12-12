import 'package:maia_chess/main.dart';

/// A Recent Games export as one string: every file, in order.
Future<String> exportRecentPgn(
  List<String> ids,
  Future<String?> Function(String id) read, {
  bool includeAnalysis = true,
}) async => (await RecentGamesPgn.exportParts(
  ids,
  read,
  includeAnalysis: includeAnalysis,
).toList()).join();

/// The files of a Recent Games export.
Future<List<String>> exportRecentFiles(
  List<String> ids,
  Future<String?> Function(String id) read,
) => RecentGamesPgn.exportParts(ids, read).toList();
