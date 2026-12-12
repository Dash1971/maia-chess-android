part of '../main.dart';

class ActiveSessionStore {
  static Future<SessionRepository>? _repository;
  static SessionRepository? _testRepository;
  static SessionRepository? _testDrillRepository;

  static Future<bool> takeUnreadableNotice() async =>
      (await repository).takeUnreadableNotice();

  static Future<void> showUnreadableNotice(BuildContext context) async {
    final updateFailed = (await repository).takeUpdateFailedNotice();
    final setAside = (await repository).takeSetAsideNotice();
    final unreadable = await takeUnreadableNotice();
    if (!context.mounted) return;
    if (updateFailed || setAside) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            updateFailed
                ? l10n(context).savedGamesUpdateFailed
                : l10n(context).savedGamesSetAside,
          ),
          showCloseIcon: true,
        ),
      );
    }
    if (unreadable) showPreservedDataNotice(context);
  }

  /// Shows "Updating your saved games…" while the one-time move of old saved
  /// games takes longer than a second. Call the result when Home is ready.
  static VoidCallback showWhileUpdating(BuildContext context) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return () {};
    final text = l10n(context).savedGamesUpdating;
    ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? shown;
    void update() {
      if (SessionRepository.updatingSavedGames.value) {
        shown ??= messenger.showSnackBar(
          SnackBar(content: Text(text), duration: const Duration(days: 1)),
        );
      } else {
        shown?.close();
        shown = null;
      }
    }

    SessionRepository.updatingSavedGames.addListener(update);
    update();
    return () {
      SessionRepository.updatingSavedGames.removeListener(update);
      shown?.close();
      shown = null;
    };
  }

  static void showPreservedDataNotice(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n(context).savedGameVersionUnsupported),
            showCloseIcon: true,
          ),
        );
      }
    });
  }

  /// Debug-only override for exercising real file storage in host tests.
  @visibleForTesting
  static void setTestRepository(
    SessionRepository? store, {
    SessionRepository? drillRepository,
  }) {
    assert(() {
      _testRepository = store;
      _testDrillRepository = drillRepository;
      return true;
    }());
  }

  static Future<SessionRepository> get repository => _testRepository != null
      ? Future.value(_testRepository!)
      : _repository ??= () async {
          final path = await maiaEngineChannel.invokeMethod<String>(
            'dataDirectory',
          );
          if (path == null) {
            throw const FileSystemException('Session storage unavailable');
          }
          return SessionRepository(Directory('$path/sessions'));
        }();

  static Future<void> startNew({DateTime? gameStartedAt}) async {
    await (await repository).startNew(gameStartedAt: gameStartedAt);
  }

  static Future<void> discardActive({bool keepArchive = false}) async {
    await (await repository).discardActive(keepArchive: keepArchive);
  }

  static Future<List<RecentSession>> recent() async =>
      (await repository).recent();

  static Future<RecentPage> recentPage({
    RecentCursor? after,
    RecentFilter filter = const RecentFilter(),
    int max = 20,
  }) async =>
      (await repository).recentPage(after: after, filter: filter, max: max);

  static Future<List<String>> recentIds({
    RecentFilter filter = const RecentFilter(),
  }) async => (await repository).recentIds(filter: filter);

  static Future<RecentSession?> recentGame(String id) async =>
      (await repository).recentGame(id);

  static Future<List<String>> sortRecentIds(Iterable<String> ids) async =>
      (await repository).sortRecentIds(ids);

  static Future<void> prepareHome() async {
    await (await repository).prepareHome();
  }

  static Future<Map<String, dynamic>?> open(String id) async {
    final saved = await (await repository).open(id);
    return saved;
  }

  static Future<void> saveImportedAnnotations(
    String id,
    NativeTree tree,
  ) async => (await repository).saveImportedAnnotations(id, tree);

  static Future<void> delete(String id) async => (await repository).delete(id);
  static Future<void> deleteMany(Iterable<String> ids) async =>
      (await repository).deleteMany(ids);

  static Future<String?> readPgnForExport(String id) async =>
      (await repository).readPgnForExport(id);

  static Future<Future<String?> Function(String id)> exportReader(
    List<String> ids,
  ) async => (await repository).exportReader(ids);

  static Future<PgnImportResult> importCollection(
    PgnCollection collection, {
    void Function(PgnImportProgress)? onProgress,
    bool Function()? isCanceled,
    VoidCallback? onWriting,
  }) async => (await repository).importCollection(
    collection,
    onProgress: onProgress,
    isCanceled: isCanceled,
    onWriting: onWriting,
  );

  static Future<void> save(Map<String, Object?> value) async {
    await (await repository).save({'schema': 1, ...value});
  }

  /// A confirmed child game owns the active slot until it returns to its source.
  static Future<Future<void> Function()> preserveCheckpoint() async {
    return (await repository).preserveCheckpoint();
  }

  static Future<void> clear() => startNew();
}
