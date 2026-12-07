part of '../main.dart';

/// Android owns the scoped source file; Dart receives only a small JPEG preview.
class BoardScanImage {
  const BoardScanImage(this.token, this.preview, {this.preparationMs});
  final String token;
  final Uint8List preview;
  final int? preparationMs;
}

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

  static BoardScanProgress? parse(Object? value) {
    if (value is! Map) return null;
    final elapsed = _scanMilliseconds(value['durationMs']);
    if (elapsed == null) return null;
    for (final stage in BoardScanStage.values) {
      if (value['stage'] == stage.wireName) {
        return BoardScanProgress(stage, elapsed);
      }
    }
    return null;
  }
}

int? _scanMilliseconds(Object? value) =>
    value is int && value >= 0 && value <= 604800000 ? value : null;

String _scanErrorCode(String code) =>
    const [
      'scan_no_board',
      'scan_too_large',
      'scan_read_failed',
      'scan_stale',
      'scan_busy',
      'scan_picker_unavailable',
    ].contains(code)
    ? code
    : 'platform';

// Explicit allowlists keep arbitrary platform errors, image tokens, FEN and
// metadata out of the existing bounded, local diagnostics log.
String _scanDiagnostics(Object? value) {
  if (value is! Map) return '';
  final fields = <String>[];
  final progress = BoardScanProgress.parse(value);
  if (progress != null) {
    fields.add('stage=${progress.stage.wireName}');
    fields.add('nativeMs=${progress.elapsedMs}');
  }
  if (const [
    'none',
    'memory',
    'native',
    'input',
    'other',
  ].contains(value['failure'])) {
    fields.add('failure=${value['failure']}');
  }
  final timings = value['timings'];
  if (timings is Map) {
    for (final stage in BoardScanStage.values) {
      final ms = _scanMilliseconds(timings[stage.wireName]);
      if (ms != null) fields.add('${stage.wireName}Ms=$ms');
    }
  }
  return fields.join(' ');
}

/// Photo + read/error state. The route blocks outside taps, but allows Back.
class BoardScanDialog extends StatelessWidget {
  const BoardScanDialog({
    super.key,
    required this.image,
    required this.status,
    required this.failure,
  });
  final BoardScanImage image;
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
            child: Image.memory(
              image.preview,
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

  // Same bound and metadata choice as the pinned Lichess source.
  static const maxPictureSide = 1288.0;

  Future<BoardScanImage?> recover() async {
    try {
      final lost = await _picker.retrieveLostData();
      if (lost.exception != null || lost.files?.isNotEmpty != true) return null;
      return await _prepare(lost.files!.first);
    } catch (_) {
      // Owner decision #414: empty/failed recovery has no UI or new diagnostics.
      return null;
    }
  }

  Future<BoardScanImage?> pick({required bool camera}) async {
    if (await maiaEngineChannel.invokeMethod<bool>('boardScanBusy') == true) {
      throw PlatformException(code: 'scan_busy');
    }
    final XFile? photo;
    try {
      photo = await _picker.pickImage(
        source: camera ? ImageSource.camera : ImageSource.gallery,
        maxWidth: maxPictureSide,
        maxHeight: maxPictureSide,
        requestFullMetadata: false,
      );
    } on PlatformException {
      unawaited(
        AppDiagnostics.recordEvent(
          'board-scan-image-failed code=scan_picker_unavailable',
        ),
      );
      throw PlatformException(code: 'scan_picker_unavailable');
    }
    return photo == null ? null : _prepare(photo);
  }

  Future<BoardScanImage?> _prepare(XFile photo) async {
    final Map<String, dynamic>? value;
    try {
      value = await maiaEngineChannel.invokeMapMethod<String, dynamic>(
        'prepareBoardScanImage',
        {'path': photo.path},
      );
    } on PlatformException catch (error) {
      unawaited(
        AppDiagnostics.recordEvent(
          'board-scan-image-failed code=${_scanErrorCode(error.code)}',
        ),
      );
      rethrow;
    } on MissingPluginException {
      unawaited(
        AppDiagnostics.recordEvent('board-scan-image-failed code=unavailable'),
      );
      rethrow;
    }
    if (value == null) return null;
    final token = value['token'];
    final preview = value['preview'];
    if (token is! String ||
        preview is! Uint8List ||
        preview.length > 512 * 1024) {
      unawaited(
        AppDiagnostics.recordEvent(
          'board-scan-image-failed code=invalid_response',
        ),
      );
      throw const FormatException('Invalid scanner image response');
    }
    return BoardScanImage(
      token,
      preview,
      preparationMs: _scanMilliseconds(value['preparationMs']),
    );
  }

  Future<BoardScanReading> recognize(
    BoardScanImage image, {
    ValueChanged<BoardScanProgress>? onProgress,
    Future<void>? stopProgress,
  }) async {
    final timer = Stopwatch()..start();
    var active = true, polling = false, progressStopped = false;
    var stage = BoardScanStage.preparingPhoto;
    var elapsed = 0;
    Object? diagnostics;
    var outcome = 'failed';
    var code = 'other';
    unawaited(AppDiagnostics.recordEvent('board-scan-start'));
    final poller = Timer.periodic(const Duration(milliseconds: 250), (_) async {
      if (!active || progressStopped || polling) return;
      polling = true;
      try {
        final value = await maiaEngineChannel.invokeMethod<Object?>(
          'boardScanProgress',
          {'token': image.token},
        );
        if (!active || progressStopped) return;
        final next = BoardScanProgress.parse(value);
        if (next == null ||
            next.stage.index < stage.index ||
            next.elapsedMs < elapsed) {
          return;
        }
        if (stage != next.stage) {
          stage = next.stage;
          unawaited(
            AppDiagnostics.recordEvent(
              'board-scan-stage stage=${stage.wireName}',
            ),
          );
        }
        elapsed = next.elapsedMs;
        onProgress?.call(next);
      } catch (_) {
        // Missing/failed progress reporting must never fail recognition.
      } finally {
        polling = false;
      }
    });
    void stopPolling() {
      progressStopped = true;
      poller.cancel();
    }

    // Dismissing the UI stops observation, not native inference/ownership. A
    // late or absent native reply must not leave a periodic timer behind.
    if (stopProgress != null) {
      unawaited(
        stopProgress.then<void>(
          (_) => stopPolling(),
          onError: (Object _, StackTrace _) => stopPolling(),
        ),
      );
    }
    try {
      final value = await maiaEngineChannel.invokeMapMethod<String, dynamic>(
        'recognizeBoardScanImage',
        {'token': image.token},
      );
      diagnostics = value?['diagnostics'];
      final placement = value?['placement'];
      final whiteAtBottom = value?['whiteAtBottom'];
      if (placement is! String ||
          placement.contains(' ') ||
          whiteAtBottom is! bool) {
        throw const FormatException('Invalid scanner placement');
      }
      // Parse as an editable draft, permitting missing/extra kings for correction.
      BoardEditorDraft('$placement w - - 0 1');
      outcome = 'success';
      code = 'none';
      return BoardScanReading(
        placement,
        whiteAtBottom ? dc.Side.white : dc.Side.black,
      );
    } on PlatformException catch (error) {
      diagnostics = error.details;
      code = _scanErrorCode(error.code);
      rethrow;
    } on FormatException {
      code = 'invalid_response';
      rethrow;
    } finally {
      active = false;
      stopPolling();
      timer.stop();
      final preparation = _scanMilliseconds(image.preparationMs);
      unawaited(
        AppDiagnostics.recordEvent(
          'board-scan-complete outcome=$outcome code=$code durationMs=${timer.elapsedMilliseconds}'
          '${preparation == null ? '' : ' previewMs=$preparation'} '
          '${_scanDiagnostics(diagnostics)}',
        ),
      );
    }
  }

  Future<void> discard(BoardScanImage image) async {
    try {
      await maiaEngineChannel.invokeMethod<void>('discardBoardScanImage', {
        'token': image.token,
      });
    } on PlatformException {
      // Native finally/next startup also removes task-owned images.
    } on MissingPluginException {
      // A disposed platform engine has no image left for this Dart screen.
    }
  }
}
