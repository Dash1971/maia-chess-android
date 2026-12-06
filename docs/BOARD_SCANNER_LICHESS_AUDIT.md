# Lichess board-scanner implementation comparison

Reviewed December 2, 2026, against Lichess Mobile
[`e9edf90b4b8fc6d29398ffc02cc5a3ca55900b8c`](https://github.com/lichess-org/mobile/tree/e9edf90b4b8fc6d29398ffc02cc5a3ca55900b8c).
This is the upstream main commit observed during the review. Paths, dependency
pins and SHA-256 values are in [the reference manifest](lichess-board-scanner-reference.json).
The corrections below are implemented in merged **Preview PR #305**, following
[#304](https://github.com/Dash1971/maia-chess-android-preview/pull/304).
Published in [Preview 2.7.0-beta.6](https://github.com/Dash1971/maia-chess-android-preview/blob/c601bafb8cb0b53ab2dab6057b94a92744d41b0b/docs/releases/preview-2.7.0-beta.6.md) after exact-source qualification. Stable promotion remains separate; beta.5 retains its older behavior.

<a id="preview-28-draft--photo-recovery-414"></a>

## Preview beta.10 candidate — photo recovery (#414)

See [D69](LICHESS_DIFFERENCES.md#scanner-photo-recovery--preview-28-draft)
for the approved recovery difference and [third-party notices](../THIRD_PARTY_NOTICES.md#flutter-image_picker-preview-28-draft)
for picker pins and licensing. The source/dialog/editor handoff comparison below still applies.

## Source follow-up after beta.7

[Change D in the December 4 owner plan](https://github.com/Dash1971/maia-chess-android-preview/issues/394)
supersedes #373's en-passant clearing after placement/turn changes. Preview source
again retains the raw selection on scans, manual edits and side changes, matching
the pinned Lichess editor. Analysis/play still use dartchess's normalized position,
which drops inapplicable targets. The editor UI, other metadata and orientation
are unchanged. This source correction is not yet published.

## What was studied

The review follows the whole source path rather than just the camera button:

- [Photo choice and recognition dialog][dialog]: camera/gallery selection,
  bounded input, model readiness/download, reading, failure, Close and dismissal.
- [Reader and model service][reader]: hashing, lazy session ownership, decoding,
  image tensor preparation, output validation, canonical placement and orientation.
- [Editor screen and analysis navigation][screen], [controller][controller] and
  [filters][filters]: placement-only versus full-FEN loading, castling selection,
  side to move, en passant, counters, view orientation and editable invalid positions.
- [Platform dialog][platform], the upstream
  [reader tests][reader-tests], [controller tests][controller-tests] and
  [editor tests][editor-tests]. Those tests cover their stated contracts; they
  are not evidence of an installed camera or process-death test.
- Lichess's locked `image_picker_android 0.8.13+25`, including its pinned
  [gallery intent selection][picker] and [API-36 compatibility rule][picker-utils].
  Mobile Maia's chosen Open Board Scanner [placement/orientation contract][pipeline]
  was checked separately before connecting its existing orientation result.

## Findings and decisions

| Area | Lichess behavior | Mobile Maia result |
| --- | --- | --- |
| Entry and source sheet | Camera beside Share; Take a photo / Choose a photo. | Aligned. Home Scan board is an additional approved entry into the same editor flow. |
| Gallery | The locked Android plugin uses Photo Picker on API 36+, default image `ACTION_GET_CONTENT` below it. | Fixed: replaced document-only `ACTION_OPEN_DOCUMENT` with that gallery policy. A missing/broken Photo Picker falls back to image providers. Single selected URI, temporary read access and no new permissions. |
| Canonical placement and viewing side | Reader returns both; editor loads placement and sets the returned orientation. | Fixed: native `whiteAtBottom` now crosses the bridge and selects White/Black at the bottom. It changes the view, not FEN square coordinates, colors, or side to move. The old bridge discarded this result. |
| Editor → analysis | Passes editor orientation along with the position. | Fixed: both Home-scanner and analysis-editor returns carry FEN plus viewing side into Analysis Board. No second 180° placement transformation is applied. This includes manual flips without scanning, explicitly accepted by the owner on December 2, 2026. |
| Placement-only metadata | Keeps side to move, castling selections, en-passant target and counters; analysis uses `position.fen` rather than the raw editor FEN. | Placement-only scans, manual edits and side changes retain the raw EP selection. Analysis/play normalize EP through the legal position, matching the upstream PGN handoff. The #394 owner plan supersedes #373 clearing. Explicitly disabled castling rights remain disabled. |
| Full-FEN castling initialization | Derives selected rights with `Castles.fromSetup`, dropping rights for absent rooks while allowing illegal drafts. | Fixed in this audit: use the same constructor. Otherwise an impossible selected right could reappear when a later scan supplied the rook. A dedicated regression mirrors upstream's missing-rook/illegal-draft cases. |
| Editing and validation | Reads directly into the existing editor; incomplete/illegal positions can be corrected; analysis requires a usable position. | Same scan acceptance/handoff contract for standard chess. No added review checkbox, confirmation step, automatic side-to-move inference or auto-play. Maia's existing engine limits remain. See the adjacent editor UI differences below. |
| Recognition errors | Keeps photo and error in the dialog until Close or Back. | Fixed: errors no longer disappear into a short snackbar. Existing localized no-board/size/read messages remain more specific than upstream's generic read error. |
| Dismissal | Outside taps blocked; no extra Back blocker in the read dialog. Disposed dialogs do not deliver a late result. | Fixed: Back dismisses; late success, failure and status updates cannot overwrite or cover the editor. Progress polling stops when the dialog closes or editor is disposed. The current native job finishes and releases its resources; the camera stays disabled until that single job drains. A fresh editor re-entry reports that the previous scan is still finishing instead of blaming a new photo. This retained single-job limit avoids overlapping native image/model allocations. |
| Source failure/cancel | Picker cancellation does not replace the draft; picker exceptions are logged. | Cancellation aligned. A localized source-error snackbar is retained as useful feedback when no photo dialog exists. No raw picker error enters our diagnostics. |
| Preview/layout | Rounded photo, 160 px high, above recognition state; Android Material dialog. | Rounded 8 px preview now matches. Scrollable content and a 72 px landscape preview are retained for large text/small screens. All messages are localized. |
| Progress | Spinner for recognition; a percentage for model download only. | Intentional, owner-requested addition: actual stage count, elapsed time and reassurance. The bar is not an estimate of remaining time. |
| Engine/model distribution | ChessQueries Lite v6 INT8, about 34 MiB, downloaded on first use after consent. | Intentional: the separately accepted Open Board Scanner finder/reader models, about 3.5 MB, stay bundled and offline. No new download screen, permission or model substitution. See the existing [inclusion decision](decisions/2026-11-30-board-scanner-stable.md). |
| Image pipeline | Picker bounds 1288 px, engine resize to 644 square, tensor math in an isolate; assumes a board-only image. | Intentional model-specific difference: bounded Android decode to ≤1600 px, two finder passes, perspective correction and four reader orientations on a native worker. Keep the qualified model's geometry/input contract. These different workloads can affect latency; this review does not establish the cause of the Pixel delay. |
| Session lifetime | Lazily loads a reader session and retains it while the editor watches the auto-disposed provider. | Intentional existing policy: close scanner sessions after each scan instead of retaining them alongside Maia. Repeated startup cost is now measurable. Caching or preprocessing optimization needs phone timing/memory evidence; neither is claimed here. |
| Privacy and recovery | Upstream fine logging includes placement/orientation; generic warnings can include raw errors/stacks. | Intentional, owner-requested difference: fixed stage/outcome/failure categories and durations only, in bounded local diagnostics. No photo, FEN, orientation, token, URI, EXIF or raw error data. Private-image cleanup, EXIF orientation handling and memory/native-error recovery remain. Recovery follows [D69](LICHESS_DIFFERENCES.md#scanner-photo-recovery--preview-28-draft). |
| Position rotation / continuation | Ordinary view flip; Lichess-specific variants and play destinations. | Retain Maia's existing Rotate position 180° correction separately from view flip, and the shared Maia/electronic-board continuation flow. Those product capabilities are not replaced by Lichess's variants/challenges. |

## Adjacent editor parity gaps

The general Board Editor also differs from the current upstream screen. These
pre-existing controls are outside the photo-reading implementation and are
recorded here so that “matching the scan handoff” does not imply complete editor
UI parity:

- Lichess disables analysis/continuation for an unusable position. Maia leaves
  the actions tappable and shows its localized validation explanation; invalid
  positions still cannot reach an engine or game. Existing safety regressions
  exercise that feedback path.
- Lichess uses castling choice chips and derives possible en-passant choices
  from pieces/side to move. Maia uses castling checkboxes and an explicit
  advanced FEN panel with en-passant targets and move counters. The scan preserves side, castling selections, counters and raw EP. As in
  Lichess's PGN handoff, analysis/play use a normalized
  en-passant field; the raw Copy/Share FEN does not establish last-move history.
- Maia's Share FEN / Copy FEN sheet, extra position-rotation correction, standard
  chess scope and Maia/electronic-board continuation destinations remain its
  established manual-editor features.

These are recorded parity gaps, not approved exceptions merely because they
already exist. The owner's default is to match Lichess behavior unless an
explicit design decision records a departure. These broader editor UI items
remain for alignment or an explicit design decision; this scanner review does
not approve them. Preserve the existing unsafe-position guards and verify the
whole editor flow when aligning its controls.

## PR feedback follow-up — December 2, 2026

[Review of 0df5c47](https://github.com/Dash1971/maia-chess-android-preview/pull/305#issuecomment-7334081601)
identified busy re-entry feedback, stale en passant reaching Maia, and polling
continuing after dismissal. The fixes add a localized busy-specific message,
stop only the UI polling on Back/dispose (native ownership still drains), and
match Lichess's existing normalization boundary: preserve raw editor metadata,
then use the legal position's en-passant field for analysis/play. The pinned
controller was re-fetched and its manifest hash verified; its `pgn` getter puts
`position.fen` in the analysis FEN header. No blanket metadata reset or broader
Copy/Share behavior change was introduced.

The regression reproduces a phantom `exd6` with the real `chess.dart` Maia move
generator when the allegedly captured pawn is absent, then verifies the editor
handoff excludes it. Other cases keep legal captures for either side and omit
pinned, wrong-side or unavailable captures. Raw metadata and incomplete-draft
editing remain available. Lifecycle tests leave native replies pending while
checking that polling stops on Back/dispose and late in-flight status is ignored.
Re-entry is exercised through Home, with successful retry after native release.
The review's manual-flip note is an accepted behavior, including the non-scan
editor flow; it is not a regression to undo.

## Verification limits and maintenance

The scan UI, parsing bridge and editor/analysis handoffs have focused regression
coverage, including both viewing sides, all ten languages at 200% text, error
Close/Back and late results after dismissal. For the beta.10 candidate the plugin owns gallery intents; explicit JVM Android substitutes check only our retained preparation/inference worker; generated fixtures exercise
the real Kotlin geometry/model pipeline. Counts and final checks are recorded
in [the scanner guide](BOARD_SCANNER_27.md#lichess-reference-audit--draft-follow-up).

This was a source comparison and host/JVM verification, not an installed
Lichess-versus-Maia camera comparison, Android Photo Picker smoke test, physical
Pixel latency measurement or peak-memory benchmark. Model accuracy, camera
process-death behavior and device-specific provider behavior keep their existing
qualification limits. No app build, merge or release is implied.

Use this pin as the review baseline for future scanner changes: compare the
source sheet, both reader outputs, full/partial FEN semantics, failure and Back
paths, analysis orientation and ownership/cleanup before calling a flow
Lichess-compatible. Record intentional departures here. Stable currently has no
scanner; no shared build/verification helper changed or Stable companion applies.

[dialog]: https://github.com/lichess-org/mobile/blob/e9edf90b4b8fc6d29398ffc02cc5a3ca55900b8c/lib/src/view/board_editor/board_from_image.dart
[reader]: https://github.com/lichess-org/mobile/blob/e9edf90b4b8fc6d29398ffc02cc5a3ca55900b8c/lib/src/model/board_editor/board_vision.dart
[screen]: https://github.com/lichess-org/mobile/blob/e9edf90b4b8fc6d29398ffc02cc5a3ca55900b8c/lib/src/view/board_editor/board_editor_screen.dart
[controller]: https://github.com/lichess-org/mobile/blob/e9edf90b4b8fc6d29398ffc02cc5a3ca55900b8c/lib/src/model/board_editor/board_editor_controller.dart
[filters]: https://github.com/lichess-org/mobile/blob/e9edf90b4b8fc6d29398ffc02cc5a3ca55900b8c/lib/src/view/board_editor/board_editor_filters.dart
[platform]: https://github.com/lichess-org/mobile/blob/e9edf90b4b8fc6d29398ffc02cc5a3ca55900b8c/lib/src/widgets/platform_alert_dialog.dart
[reader-tests]: https://github.com/lichess-org/mobile/blob/e9edf90b4b8fc6d29398ffc02cc5a3ca55900b8c/test/model/board_editor/board_vision_test.dart
[controller-tests]: https://github.com/lichess-org/mobile/blob/e9edf90b4b8fc6d29398ffc02cc5a3ca55900b8c/test/model/board_editor/board_editor_controller_test.dart
[editor-tests]: https://github.com/lichess-org/mobile/blob/e9edf90b4b8fc6d29398ffc02cc5a3ca55900b8c/test/view/board_editor/board_editor_screen_test.dart
[picker]: https://github.com/flutter/packages/blob/72fcf09ad26494caf6c4a94e16898ad6b7b31d23/packages/image_picker/image_picker_android/android/src/main/java/io/flutter/plugins/imagepicker/ImagePickerDelegate.java
[picker-utils]: https://github.com/flutter/packages/blob/72fcf09ad26494caf6c4a94e16898ad6b7b31d23/packages/image_picker/image_picker_android/android/src/main/java/io/flutter/plugins/imagepicker/ImagePickerUtils.java
[pipeline]: https://github.com/Dash1971/open-board-scanner/blob/5c2b9bea9788ba8b8daeb48d22b98c665c34f4ef/boardscan/pipeline.py
