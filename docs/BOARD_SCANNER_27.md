> **Stable 2.7.1 released, December 7, 2026:** [download and release notes](https://github.com/Dash1971/maia-chess-android/releases/tag/v2.7.1) · [qualification and distribution](release-notes/v2.7.1-verification.md). The current feature behavior below ships in Stable 2.7. Dated Preview development and verification records retain their original sources, outcomes and limits.

<a id="offline-board-scanning--preview-27-candidate"></a>

# Offline board scanning — implementation record

Published in [2.7.0-beta.1](https://github.com/Dash1971/maia-chess-android-preview/releases/tag/v2.7.0-beta.1). [Release qualification and limits](https://github.com/Dash1971/maia-chess-android-preview/blob/c601bafb8cb0b53ab2dab6057b94a92744d41b0b/docs/releases/preview-2.7.0-beta.1.md) records installed ARM64 checks and maintainer authorization. [Stable inclusion decision](decisions/2026-11-30-board-scanner-stable.md).

Photo recovery ships in Stable 2.7.1, following Preview beta.10. The current user workflow is in [the user guide](USER_GUIDE.md#scan-a-board); dated Preview notes below record its development. Recovery is specified in [D69](LICHESS_DIFFERENCES.md#scanner-photo-recovery--preview-28-draft).

In Board Editor, tap the outlined camera beside Share, then **Take a photo** or
**Choose a photo**. Recognition reads the image locally and loads the pieces into
the existing editor. Correct pieces there, set position details through the
existing controls, then use Analysis Board or Continue from here.

In beta.5, tap **Home → Scan board** directly. Beta.4 uses the bottom-right three-dot menu.
It opens the same photo choices and editor flow. Canceling the source chooser
or external picker returns Home without replacing an active game. Recognition
failure leaves the editor open for correction or retry. The beta.5 footer keeps Settings on the left and Bluetooth on the right, with direct [Endgame drills](ENDGAME_DRILLS_27.md) and scanner shortcuts above it. See [Home layout](HOME_LAYOUT_27.md); beta.5 is published.

This follows Lichess Mobile's [Board Editor camera placement](https://github.com/lichess-org/mobile/blob/378270dcf71b654cffe8a891a41acd0334507416/lib/src/view/board_editor/board_editor_screen.dart)
and [photo-source flow](https://github.com/lichess-org/mobile/blob/378270dcf71b654cffe8a891a41acd0334507416/lib/src/view/board_editor/board_from_image.dart).
The Home shortcut is an additional entry into the Lichess-style editor flow.
Android supplies the camera and image source. Published beta.5 uses the document
picker; the published beta.6 reference audit below aligns the gallery flow.

The input supplies piece placement only. Published beta.5 resets the draft to
White to move, no castling rights or en-passant square, and counters 0/1. The
follow-up below preserves the editor settings to match Lichess. These details
remain editable. Scanning changes only the editor's draft;
existing game/analysis storage is untouched until the normal editor action.
Cancellation, failed recognition and malformed results preserve the previous
draft. Invalid chess positions remain editable and use the existing validation
before analysis or play.

<a id="progress-and-local-diagnostics--draft-follow-up"></a>

## Progress and local diagnostics — published in beta.6

Implemented in merged source after [Home follow-up #304](https://github.com/Dash1971/maia-chess-android-preview/pull/304). Published in beta.6 after exact-source qualification. This is not included in beta.5.

Recognition shows **Preparing photo**, **Loading scanner**, **Finding board**,
**Preparing board**, and **Reading pieces** at actual native pipeline boundaries.
The bar counts completed stages; it does not estimate the fraction of time left.
Native status is sampled at most once every 250 ms, with one request in flight.
Fast stages can finish between samples; their timings still appear in the final
summary. Elapsed recognition time and a message after 15 seconds reassure users
while a long stage runs. All labels and the bar's accessibility value are
localized. The preview shrinks in landscape, and the dialog scrolls for large text.
Missing or late status responses cannot fail recognition or update a completed
scan. Polling also stops on Back or editor disposal, independently of the native reply. There is no additional confirmation screen.

Compact diagnostics remain on the device in the existing log (14 days, 40
entries, 8,000 characters per entry, 128,000 total), shared only through the
existing explicit Copy diagnostics action. A scan records a start marker,
observed stage transitions, and one terminal summary with total/per-stage
milliseconds, success/failure, and fixed error/failure categories. Native
failure categories distinguish memory, native linkage, input and other failures.
Successful image preparation also supplies preview-preparation milliseconds;
time spent choosing/taking the photo is excluded. Source/picker failures record
only a fixed error code. Timings cover preparation, model verification/session
creation, board finding, perspective preparation, piece reading and final cleanup;
they are elapsed durations, not CPU/peak-memory measurements.

Only allowlisted stage names, numeric durations and fixed outcomes/codes enter
the scanner log. No photo/preview bytes, image tokens, file paths/URIs, EXIF,
recognized pieces/FEN, confidence/corner data, raw exception text or stacks are
recorded. No image is retained for diagnostics and nothing is uploaded. A killed
process may leave only its start/last observed stage; it cannot write a terminal
summary after termination. Automatic detailed Dev tracing is unchanged.

The same follow-up matches Lichess's placement-only scan handoff: it preserves
side to move, selected castling rights, en-passant selection and move counters. Copy/Share
retain that raw selection; analysis/play use the legal position’s normalized
en-passant field, as Lichess does for its analysis PGN.
A fresh Home/editor starts with White to move and default castling selections;
FEN export includes a selected right only when the corresponding king and rook
occupy their starting squares. Previously disabled rights stay disabled. A photo
cannot establish whether those pieces moved earlier, so users should check the
settings before analysis/play. Invalid/incomplete readings remain editable.

Reference checked December 2, 2026: Lichess Mobile
[`e9edf90b`](https://github.com/lichess-org/mobile/blob/e9edf90b4b8fc6d29398ffc02cc5a3ca55900b8c/lib/src/view/board_editor/board_editor_screen.dart#L60-L67)
passes the scan placement to
[`loadFen`](https://github.com/lichess-org/mobile/blob/e9edf90b4b8fc6d29398ffc02cc5a3ca55900b8c/lib/src/model/board_editor/board_editor_controller.dart#L93-L113),
which preserves existing editor metadata for placement-only input and filters
exported castling rights by piece positions. This replaces Mobile Maia's beta.5
reset policy; the historical qualification records below retain their original scope.

<a id="lichess-reference-audit--draft-follow-up"></a>

### Lichess reference audit — published in beta.6

The [full implementation comparison](BOARD_SCANNER_LICHESS_AUDIT.md) and
[hashed source manifest](lichess-board-scanner-reference.json) pin the reader,
dialog, editor, analysis handoff, upstream tests and Android gallery dependency.
Following that review, #305 also preserves the detected viewing side through
editor and Analysis Board, keeps the photo/error dialog until Close or Back,
allows Back to dismiss a read without applying late results, and uses the
reference's Android gallery policy. Rounded previews match the reference.
Full-FEN initialization now drops missing-rook castling rights before a later
placement-only scan preserves selections. A scan still does not infer playing
history, the side to move or move counters.

Outside taps do not dismiss recognition. After Back, native work finishes and
cleans up without changing the editor; the camera stays unavailable until that
single worker releases its resources. Existing manual editing remains available.
Re-entry from Home while an earlier job is active explains that the previous
scan is still finishing; it does not report a read failure for a new photo.
A failure before a photo dialog exists keeps the localized source-error snackbar.
Model choice, bounded image pipeline, offline bundled delivery, session teardown,
progress feedback, privacy limits and Maia continuation remain explicit,
documented differences. No model, inference or geometry algorithm was changed.

The [PR feedback follow-up](BOARD_SCANNER_LICHESS_AUDIT.md#pr-feedback-follow-up--december-2-2026)
also confirms that manual flips carry into analysis without scanning, reports
busy re-entry separately from a read failure, and stops progress polling on
Back/dispose without waiting for native completion. The pinned Lichess PGN
handoff uses normalized `position.fen`: Maia now follows that boundary for
en passant while keeping the raw selection for Copy/Share.

### Follow-up validation — December 2, 2026

322 focused Flutter host tests passed, including the PR feedback regressions,
raw-editor versus normalized analysis/play en-passant handling, busy Home
re-entry/retry, stopping polling before native completion, both viewing sides, scanner
error/dismissal and analysis handoffs, and every progress stage in all ten
languages at 200% text on compact phone, landscape and tablet layouts with
accessibility enabled. They cover castling/metadata preservation, failure/retry,
late disposal, bounded polling and diagnostic allowlists, plus editor/Home and
localization regressions. Static analysis, formatting, localization/terminology
contracts (556 messages per catalog) and 14 asset/catalog Python tests pass.

69 JVM checks passed for native audit source `0df5c47` on Linux using the existing JDK/Kotlin cache (native code is unchanged by the Dart-only PR-feedback fixes): 17 timing and
failure-boundary checks, 22 image-adapter checks with explicit Android/inference
substitutes, and 30 production-core checks using ONNX Runtime 1.24.3 and the
three pinned generated fixtures. Placements, orientations and the existing
corner tolerances are unchanged; the actual core reports stages in order.

One opt-in Flutter render test captured and visually checked the actual dialog
at three sizes in reading and failure states (six images), with a synthetic
preview and injected elapsed time. These are
host renders, not Android screenshots or a measured 47-second scan:

[Phone](images/scanner-progress/progress-390-844.png) ·
[Landscape](images/scanner-progress/progress-844-390.png) ·
[Tablet](images/scanner-progress/progress-1024-768.png)

Failure states: [Phone](images/scanner-progress/failure-390-844.png) ·
[Landscape](images/scanner-progress/failure-844-390.png) ·
[Tablet](images/scanner-progress/failure-1024-768.png)

No APK build, installed Android qualification or physical-phone latency/peak-memory
measurement was performed for this draft. The underlying image-processing work
is unchanged; the cause of the reported Pixel delay is still unconfirmed.
Stable main has no scanner, so no Stable companion or shared-tooling port applies.

## Model and scope

Uses Open Board Scanner's two INT8 models from
[models-v4](https://github.com/Dash1971/open-board-scanner/releases/tag/models-v4),
with the reference pipeline pinned to
[`5c2b9bea9788ba8b8daeb48d22b98c665c34f4ef`](https://github.com/Dash1971/open-board-scanner/tree/5c2b9bea9788ba8b8daeb48d22b98c665c34f4ef).
The Kotlin port uses the existing ONNX Runtime dependency, two finder passes,
perspective correction and four reader orientations. No additional native
inference or image-processing library is introduced.

| Asset | Bytes | SHA-256 |
| --- | ---: | --- |
| `boardfinder-v1-int8.onnx` | 1,428,260 | `92df98ca72bf8c9c67196a134188b3cc005681d35262724172ba61f705625f4f` |
| `boardnet-v7-int8.onnx` | 2,030,975 | `b33235d84673b3f35e75edf8a307a073926d57e971b46785cc4fd0435f55139d` |

Total model payload: **3,459,235 bytes**, about 3.5 MB. The published universal APK is 460,029,507 bytes. Installed ARM64 integration and post-check PSS observations are recorded in the release evidence; physical lower-end latency and peak memory remain unmeasured. The supported target is screenshots
and photographs of printed two-dimensional diagrams, not physical 3D boards.
Dense pages may select the wrong diagram; select a tighter source image and retry.
Automatic orientation is fallible. Use the editor menu’s **Rotate position 180°**
to correct an upside-down placement. This preserves piece colors, side to move
and counters, clears castling/en-passant metadata, and leaves the view unchanged.
The toolbar’s Flip board still changes only the view.
Blank/near-uniform inputs are rejected before inference.

BoardNet v7 replaces v4 without changing the finder, model interface or Kotlin
pipeline. Upstream's evaluation reports these exact-board results:

| Test | Boards | v4 | v7 | Scope |
| --- | ---: | ---: | ---: | --- |
| Books never trained on | 454 | 403 | 448 | Board outline supplied |
| New books, held-back pages | 748 | 484 | 714 | Board outline supplied; other pages trained on |
| Earlier books, held-back pages | 228 | 133 | 210 | Board outline supplied; other pages trained on |
| Gutenberg's *Chess Strategy* | 166 | 3 | 165 | Whole image; manually transcribed positions |
| Clean Lichess piece sets | 1,650 | 1,547 | 1,622 | Rendered boards |

These are upstream results, not a new Mobile Maia accuracy benchmark. The
outline-supplied book tests do not measure automatic board detection. See the
[pinned upstream report](https://github.com/Dash1971/open-board-scanner/blob/5c2b9bea9788ba8b8daeb48d22b98c665c34f4ef/REPORT.md).

Limits retained for v7:

- The unseen-book test is mostly ordinary modern print; unfamiliar unusual
  styles remain unmeasured. Some historical engraved styles still read poorly.
- Marked diagrams remain weak: v7 reads 79 of 91 in the marked sets, versus
  v4's 39. This is a selected upstream test, not general accuracy.
- Printed diagrams using letters instead of piece symbols were excluded and
  are unmeasured. This differs from the rendered Lichess `letter` piece set.
- A page with several diagrams produces one board; orientation can still need
  correction with **Rotate position 180°**.
- Against v6, the older Wikisource and Archive tests lose two boards and one
  board respectively. Improvement is not universal.
- Physical-phone speed and peak-memory measurements remain follow-up work.

The publisher licenses the code and weights under AGPL-3.0-only. Its
[model notice](../assets/board_scanner/MODEL-LICENSE.md) discloses noncommercial
training artwork, copyrighted diagram photos and scans, app screenshots, artwork
of unstated terms, and publisher/teacher PDFs. The v7 notice adds 105 books and
magazines, including 23 free PDFs, some marked all rights reserved or for
noncommercial use. The [Stable 2.7 inclusion decision](decisions/2026-11-30-board-scanner-stable.md)
records Mobile Maia’s assessment of this disclosed basis. Training images and
intermediate training checkpoints are excluded from Mobile Maia’s repository
and APK. The original withdrawn scanner/model and Pegasus remain withdrawn.
Stable 2.6 is unchanged.

## Image handling

No new permissions or network calls. Images use scoped URI grants and private
temporary files, never gallery insertion, diagnostic capture or upload. Inputs
are limited to 16 MiB, decoded to at most 1600 pixels on the longer side, and
EXIF orientation is applied. Only a small re-encoded preview crosses to Flutter.
Private temporary files are deleted after success, failure or cancellation; abandoned private files are cleaned at startup. External-camera grants are explicitly revoked. Selected-image access remains scoped; no persistable grant is taken. If Android recreates the activity
during camera capture, a stale result is discarded rather than replacing a draft.
Inference sessions close after each scan instead of remaining loaded alongside Maia.
Both preparation and inference return an error and release their image/busy state
after memory exhaustion or native-link errors, allowing a retry without changing
the draft. Fatal VM/thread errors still propagate. This is best-effort recovery;
it cannot protect against Android killing the whole process.
Stale-result discard is covered by JVM regression checks. Actual process death while the external camera is open remains follow-up device coverage; it is not claimed as passed by this release.

<a id="verification"></a>

## Published APK qualification

The production-signed APK matched three pinned generated fixtures and an EXIF6 JPEG derivative. Installed checks covered manual correction, position rotation versus view flip, exact-FEN Analysis handoff, provider cancellation, rejection/retry and temporary-file cleanup. A fresh Home entry preserved three archived PGNs and the independent drill checkpoint. The permission set matches beta.13, with no added camera/media/storage/Internet permission. Camera cancellation or an unavailable-source response was checked; physical-camera recognition and broad device/accuracy acceptance remain separate. See the [release record](https://github.com/Dash1971/maia-chess-android-preview/blob/c601bafb8cb0b53ab2dab6057b94a92744d41b0b/docs/releases/preview-2.7.0-beta.1.md).

## Historical authoring checks

The dated results below predate official qualification and retain their original scope.

November 29 v7 upgrade: **107 focused Flutter host tests passed** (scanner,
Board Editor, Home menu and localization). Static analysis is clean; localization
and terminology contracts pass for 484 messages in ten catalogs. Both asset
checks pass, including exact model hashes/runtime filenames and rejection of a
superseded extra reader. **55 JVM checks passed** on the existing Linux/JDK host:
27 production-core checks with v7 and the three pinned integration fixtures,
11 failure-boundary checks and 17 image-adapter checks with platform substitutes.
All three placements and orientations match the upstream reference. Maximum
corner-coordinate difference is 1.44 pixels, within the existing two-pixel
assertion; no tolerance was widened. The reference pipeline/geometry sources are
byte-identical to the earlier pin. These are integration checks, not a new
accuracy benchmark or Android qualification. No Android builds, Actions or LFS
downloads were run. The PR remains draft.

November 28 review fixes: **97 focused Flutter host tests passed**, including
rotation in both board views, retry after preparation/recognition failures, and
all ten languages at compact/landscape/tablet sizes with 200% text. Static analysis
is clean; localization contracts cover 483 messages. **28 JVM checks passed**:
11 failure-boundary checks and 17 production image-adapter cases using explicit
platform/inference substitutes. These inject memory/native-link errors during
decode, EXIF/rotation, preview generation, pixel extraction and inference, then
verify file release, a single callback and successful retry. The same memory-error
regression fails on the original PR head because no callback arrives. Restored
camera-result discard is also covered on the JVM; real Android process-death
behavior remains part of installed qualification.

November 26 host validation: **1,652 tests passed**, including 40 new scanner cases; final focused scanner/editor checks: **68 passed**. Flutter analysis reports no issues. Production Kotlin checks: **27 passed**; the Android image-source adapter also passes a host JVM source type check. These checks do not replace installed Android tests.

- `test/board_scan_test.dart`: photo/camera choices, direct editor return,
  cancellation, late disposal, error preservation, FEN metadata reset, scoped
  platform responses, and all ten languages at phone portrait/landscape and
  tablet sizes with 200% text.
- `android/native_test/BoardScanCoreTest.kt`: production Kotlin geometry,
  decoding/orientation and blank-input regressions. With the desktop ONNX Runtime
  and upstream generated integration fixtures, the production core gives the exact
  reference placement and orientation for all three images; corners differ by less
  than one pixel. These are integration fixtures, not a fresh accuracy holdout.
- `tool/board_scanner_assets_test.py`: exact bundled/runtime model pins, license
  notice, scoped provider path and absence of broad image/camera/network permissions.

Official APK/ARM64 qualification is recorded above. Physical-camera, camera process-death and lower-end/peak-resource follow-up remain open; generated fixtures do not establish independent accuracy.

Related: [#179](https://github.com/Dash1971/maia-chess-android-preview/issues/179).

Run the JVM checks with the existing cached Kotlin compiler, an installed JDK,
and the official desktop ONNX Runtime 1.24.3 JAR (not the Android AAR):

```sh
python3 tool/run_board_scan_jvm.py --java "$JAVA_HOME/bin/java" \
  --runtime /path/to/onnxruntime-1.24.3.jar --scratch /path/to/owned/bulk \
  --fixtures /path/to/upstream/docs/integration
```

Use `--work-only` without `--runtime` to run the preparation/inference failure
and retry regressions without ONNX Runtime.

The helper makes no downloads and requires a scratch directory initialized with
`tool/build_workspace.py`. Omit `--fixtures` for the synthetic decoder/geometry
checks. The fixture images stay in scratch; no research photo dataset is copied
into this application repository. This feature and its checks are Preview-only;
shared release/build/cleanup helpers and Stable source are unchanged.

## Beta.6 installed qualification

The actual signed beta.5 upgrade retained games, preferences and the played drill. On an API 36 ARM64 emulator, the real Photo Picker and its selected-URI grants delivered all three pinned generated images to the production pipeline; canonical positions and viewing-side/analysis handoff matched. Native stage timings and privacy allowlists were checked, scoped image files were released, and the blank image kept its photo/error dialog until Close without changing the draft. Raw en-passant selection and manual flip were checked through the editor; analysis normalized the stale target. Existing archives and the drill were preserved. See [release evidence](https://github.com/Dash1971/maia-chess-android-preview/blob/c601bafb8cb0b53ab2dab6057b94a92744d41b0b/docs/releases/preview-2.7.0-beta.6.md). Physical camera/OEM providers and Pixel speed/peak memory remain unmeasured; host/JVM cancellation and fallback checks retain their stated scope.
