part of '../main.dart';

/// Canonical placement and viewing side are independent, as in Lichess BoardRead.
class BoardScanReading {
  const BoardScanReading(this.placement, this.orientation);
  final String placement;
  final dc.Side orientation;
}

enum BoardScanStage {
  preparingPhoto('preparing_photo'),
  loadingScanner('loading_scanner'),
  findingBoard('finding_board'),
  preparingBoard('preparing_board'),
  readingPieces('reading_pieces');

  const BoardScanStage(this.wireName);
  final String wireName;

  String label(AppLocalizations strings) => switch (this) {
    preparingPhoto => strings.scanPreparingPhoto,
    loadingScanner => strings.scanLoadingScanner,
    findingBoard => strings.scanFindingBoard,
    preparingBoard => strings.scanPreparingBoard,
    readingPieces => strings.scanReadingPieces,
  };
}

class BoardScanProgress {
  const BoardScanProgress(this.stage, this.elapsedMs);
  final BoardScanStage stage;
  final int elapsedMs;
}

/// Photo + read/error state. The route blocks outside taps, but allows Back.
class BoardScanDialog extends StatelessWidget {
  const BoardScanDialog({
    super.key,
    required this.image,
    required this.status,
    required this.failure,
  });
  final File image;
  final ValueListenable<BoardScanProgress> status;
  final ValueListenable<String?> failure;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String?>(
    valueListenable: failure,
    builder: (context, message, _) => AlertDialog(
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.file(
              image,
              cacheWidth: 240,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
              height: MediaQuery.sizeOf(context).height < 500 ? 72 : 160,
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(height: 16),
          if (message != null)
            Semantics(
              liveRegion: true,
              child: Text(message, textAlign: TextAlign.center),
            )
          else ...[
            Text(l10n(context).scanReadingBoard),
            const SizedBox(height: 12),
            ValueListenableBuilder<BoardScanProgress>(
              valueListenable: status,
              builder: (context, value, _) {
                final strings = l10n(context);
                final step = strings.scanStageProgress(
                  value.stage.index + 1,
                  BoardScanStage.values.length,
                );
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      label: value.stage.label(strings),
                      value: step,
                      child: ExcludeSemantics(
                        child: LinearProgressIndicator(
                          value:
                              value.stage.index / BoardScanStage.values.length,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        value.stage.label(strings),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    Text(step, textAlign: TextAlign.center),
                    Text(
                      strings.scanElapsed(value.elapsedMs ~/ 1000),
                      textAlign: TextAlign.center,
                    ),
                    if (value.elapsedMs >= 15000) ...[
                      const SizedBox(height: 8),
                      Text(
                        strings.scanStillProcessing,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ],
                );
              },
            ),
          ],
        ],
      ),
      actions: message == null
          ? null
          : [
              TextButton(
                key: const ValueKey('scan-error-close'),
                onPressed: () => Navigator.pop(context),
                child: Text(l10n(context).close),
              ),
            ],
    ),
  );
}

class BoardScanner {
  const BoardScanner({this.imagePicker});
  final ImagePicker? imagePicker;
  ImagePicker get _picker => imagePicker ?? ImagePicker();
  static const maxPictureSide = 1288.0;
  static bool _picking = false, _reading = false;
  bool get busy => _picking || _reading;

  Future<File?> recover() async {
    try {
      final lost = await _picker.retrieveLostData();
      if (lost.exception != null || lost.files?.isNotEmpty != true) return null;
      return File(lost.files!.first.path);
    } catch (_) {
      // D69: empty/failed recovery has no UI or new diagnostics.
      return null;
    }
  }

  Future<File?> pick({required bool camera}) async {
    if (busy) return null;
    _picking = true;
    try {
      final photo = await _picker.pickImage(
        source: camera ? ImageSource.camera : ImageSource.gallery,
        maxWidth: maxPictureSide,
        maxHeight: maxPictureSide,
        requestFullMetadata: false,
      );
      return photo == null ? null : File(photo.path);
    } on PlatformException {
      throw PlatformException(code: 'scan_picker_unavailable');
    } finally {
      _picking = false;
    }
  }

  Future<BoardScanReading> recognize(
    File image, {
    ValueChanged<BoardScanProgress>? onProgress,
    Future<void>? stopProgress,
  }) async {
    _reading = true;
    final elapsed = Stopwatch()..start();
    var stage = BoardScanStage.preparingPhoto;
    var observing = true;
    void update() {
      if (observing) {
        onProgress?.call(BoardScanProgress(stage, elapsed.elapsedMilliseconds));
      }
    }

    maiaEngineChannel.setMethodCallHandler((call) async {
      if (call.method == 'boardScanStage') {
        for (final next in BoardScanStage.values) {
          if (next.wireName == call.arguments) {
            stage = next;
            update();
            break;
          }
        }
      }
    });
    final ticker = Timer.periodic(
      const Duration(milliseconds: 250),
      (_) => update(),
    );
    if (stopProgress != null) {
      unawaited(
        stopProgress.then<void>(
          (_) {
            observing = false;
            ticker.cancel();
          },
          onError: (Object _, StackTrace _) {
            observing = false;
            ticker.cancel();
          },
        ),
      );
    }
    var outcome = 'failed';
    try {
      final value = await maiaEngineChannel.invokeMapMethod<String, dynamic>(
        'scanBoard',
        {'path': image.path},
      );
      final placement = value?['placement'];
      final whiteAtBottom = value?['whiteAtBottom'];
      if (placement is! String ||
          placement.contains(' ') ||
          whiteAtBottom is! bool) {
        throw const FormatException('Invalid scanner placement');
      }
      BoardEditorDraft('$placement w - - 0 1');
      outcome = 'success';
      return BoardScanReading(
        placement,
        whiteAtBottom ? dc.Side.white : dc.Side.black,
      );
    } finally {
      ticker.cancel();
      elapsed.stop();
      _reading = false;
      maiaEngineChannel.setMethodCallHandler(null);
      unawaited(
        AppDiagnostics.recordEvent(
          'board-scan-complete outcome=$outcome durationMs=${elapsed.elapsedMilliseconds}',
        ),
      );
    }
  }

  Future<void> discard(File image) async {
    // Also covers a picked/recovered file when its route was disposed before scanning.
    try {
      image.deleteSync();
    } on FileSystemException {
      // Native recognition already deletes its source before replying.
    }
  }
}
