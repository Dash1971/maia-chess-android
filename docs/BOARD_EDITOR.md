> **Stable 2.7.0 released, December 5, 2026:** [download and release notes](https://github.com/Dash1971/maia-chess-android/releases/tag/v2.7.0) · [qualification and distribution](release-notes/v2.7.0-verification.md). The current feature behavior below ships in Stable 2.7. Dated Preview development and verification records retain their original sources, outcomes and limits.

# Board editor

<a id="preview-board-editor-189"></a>

**Status:** shipped in Stable 2.5.0 and later, and in Preview. This page describes the feature; dated qualification remains in the release records.

Stable 2.7 and current Preview include the offline scanner described below. Earlier Stable 2.6 has the manual editor without scanning. The original Preview work is recorded in
[Preview #189](https://github.com/Dash1971/maia-chess-android-preview/issues/189).

The interaction/layout reference is Lichess mobile v0.30.1, commit
`243b19b532c86101a389072becce60e51c71bbd0`, files:
`lib/src/view/board_editor/board_editor_screen.dart` and
`lib/src/model/board_editor/board_editor_controller.dart`. The requester's three
reference images are attached to issue [#189](https://github.com/Dash1971/maia-chess-android-preview/issues/189). The original renderer was the filtered Chessground 10.1.1 supplied by [#190](https://github.com/Dash1971/maia-chess-android-preview/issues/190).

Published Stable 2.7/2.8 use Chessground 11.1.0. The canonical 2.9 Preview
source uses 11.1.1 with the same approved artwork filtering; see
[#159](https://github.com/Dash1971/maia-chess-android/issues/159).

The portrait editor puts black and white graphical palettes above/below the board
and swaps their order on flip. Each has hand/move, six pieces and erase. Selected
piece taps repeatedly place/remove that exact piece, matching upstream; palette
pieces can also be dragged onto the board. A palette drag returns to hand mode.
Existing pieces can be dragged, moved by two taps, or discarded off-board. Erase
mode supports touch/pan deletion. Unpainted, labeled square semantics add an
accessible editing path without intercepting pointer dragging.

At 320 px, palettes wrap to two rows to preserve 44 px targets. Landscape uses a
large board beside the palettes/actions; the position controls are in a scrollable
sheet, not a permanent form squeezing the board. Four independent castling rights,
side to move, en-passant target and FEN counters remain editable. Counters,
side/castling selections and raw en-passant selection survive placement edits
and view flips. Changing the side to move also retains the raw
en-passant selection, matching Lichess. As upstream, exported castling rights
are filtered to king/rook starting-square availability.

Board-only FEN loading preserves the side, castling selections, en-passant
selection and counters. Full FEN loading updates all six fields atomically. Malformed/variant FEN is rejected without replacing the draft. Missing
or duplicate kings remain editable, while Analysis and Continue validate through
Dartchess and the existing AnalysisSession validator. Published versions through
Preview beta.6 replace the parent analysis with a valid Analysis result; the
Preview beta.7 navigation correction below preserves that parent. Continue uses the existing side/rating/time-control
dialog and GamePage callback, leaving the editor/parent unchanged if canceled.
No e-board adapter, connection owner or synchronization policy is replaced. For Chessnut connection and setup from a chosen position, see
[Continue from here on an electronic board](CONTINUATION_ELECTRONIC_BOARD.md).
[Physical-board editing (#39)](https://github.com/Dash1971/maia-chess-android-preview/issues/39)
was closed as not planned.

The released menu contains Starting position, Load FEN, Continue from here and Clear board.
Preview 2.7 adds Rotate position 180°: it changes piece placement while
retaining colors, side to move and counters, and clears castling/en-passant metadata.
Flip board changes only the view.
The toolbar has menu, flip, Analysis and position settings. Sharing uses Android's
plain-text chooser; copying works offline and is also the fallback when a native
share handler is unavailable. Neither action sends to a recipient automatically.
Variant and Challenge from position are absent. The old camera/screenshot prototype was shelved after the
[offline model investigation](https://github.com/Dash1971/mobile-maia-research/blob/main/studies/offline-board-recognition-2026-11-13/REPORT.md).
Manual editing, FEN loading, Analysis and Continue from here retain their normal
position validation and selected board/piece designs and aid preferences.

New tool/share terms reuse the pinned Lichess terminology with explicit editor/FEN
adaptations. Remaining new labels are translated in all ten languages and still
need native-speaker review. The metadata sheet owns its controllers through the
route's reverse transition, preventing disposed-controller errors on dismissal.

Stable 2.6 keeps the manual editor and removes the disabled camera placeholder.
See the [channel release procedure](RELEASING.md) for publication checks; earlier
Preview evidence applies only to its recorded artifacts.

## Image scanning status

The former Preview camera/image prototype was withdrawn in 2.6.0-beta.3. The manual editor and FEN import remain available. [Preview 2.7 beta.1](BOARD_SCANNER_27.md) adds Open Board Scanner with Home and Lichess-style Board Editor camera entry points after installed Android qualification. The scanner is included in Stable 2.7 on its [accepted disclosed basis](decisions/2026-11-30-board-scanner-stable.md); see the [roadmap](stable-2.7-preparation.md#deferred-bugs-and-enhancements) and [historical prototype](BOARD_IMAGE_IMPORT.md).


The [scanner reference audit](BOARD_SCANNER_LICHESS_AUDIT.md) records the
Lichess partial/full-FEN distinction and preserves the detected viewing side
through Analysis Board. Full-FEN loading derives castling selections with
`Castles.fromSetup`; placement-only scans keep those selections, filtered on
export by the king/rook starting squares. The scan failure dialog keeps its
photo until Close/Back, and Back during recognition discards late results.
These scanner/editor corrections were published in Preview beta.6 and carry forward in beta.7; Stable 2.6 remains unchanged.


In Preview beta.6 and later, **manual** view flips also carry into Analysis Board when no scan
was used; this is accepted Lichess parity. Copy/Share preserve the current editor metadata, including the raw en-passant
selection. Analysis/play instead normalize the en-passant field through the
legal position, matching Lichess's PGN handoff. This prevents stale targets from
creating phantom Maia captures while preserving valid en-passant captures and
while full-FEN loading still accepts an explicit en-passant target in the editor.

<a id="draft-analysis-navigation-correction"></a>

## Preview beta.7 analysis navigation correction

Preview beta.7 follows [Lichess Mobile v0.31.10](https://github.com/lichess-org/mobile/blob/d675ab834b246d1fffdb8b4e7ee770738929533d/lib/src/view/board_editor/board_editor_screen.dart#L405):
Analysis opens a separate analysis screen above the editor. Back, including
Android system Back, returns to the same editor draft and selected tools;
another Back returns to the original analysis tree, position and orientation.
Opening the editor also preserves the analysis board's viewing side. Manual
view flips and scanner-detected orientation continue into the child analysis.
The Home scanner uses the same editor-to-analysis navigation.

The child uses the existing Maia/Stockfish settings and validation. An edited
position starts its own move history; it cannot inherit a sequence invalidated
by manual editing. The source analysis does not receive child moves or PGN
annotations. Its checkpoint is restored on return, with save failures reported.
Leaving the entire route stack for Home cannot resurrect an older checkpoint.
Analysis, the navigation stack and unconfirmed editor drafts remain in memory. Closing Analysis discards them; saved-game Review retains its source game. See [startup and storage](session-storage.md).
Continue from here and electronic-board handoffs retain their existing behavior.

This behavior is included in Stable 2.7 and was first published in Preview beta.7.


In Preview beta.7, full-FEN loading rejects effective retained
castling rights that require a nonstandard king or rook home. Native cleanup of
impossible stale rights is preserved, and no-rights custom positions remain
editable. A rejected load leaves the previous draft unchanged; it does not
silently clear supported metadata. See [the exact boundary](DARTCHESS_MIGRATION.md#standard-only-castling-boundary).

<a id="preview-source-correction-after-beta7-stale-en-passant"></a>

## Preview source alignment: en passant

[Change D in the December 4 owner plan](https://github.com/Dash1971/maia-chess-android-preview/issues/394)
supersedes #373's clearing of the en-passant selection after placement edits,
scans and side changes. Preview source now retains that raw selection like the
[pinned Lichess controller](https://github.com/lichess-org/mobile/blob/d675ab834b246d1fffdb8b4e7ee770738929533d/lib/src/model/board_editor/board_editor_controller.dart).
Analysis/play still use dartchess's normalized legal position: valid captures
remain available, and inapplicable targets cannot create phantom captures.
Clear board and Rotate position 180° still clear their old metadata.
This correction is not yet published; Stable promotion remains separate.
