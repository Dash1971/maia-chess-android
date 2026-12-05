> **Stable 2.7.0 released, December 5, 2026:** [download and release notes](https://github.com/Dash1971/maia-chess-android/releases/tag/v2.7.0) · [qualification and distribution](release-notes/v2.7.0-verification.md). The current feature behavior below ships in Stable 2.7. Dated Preview development and verification records retain their original sources, outcomes and limits.

<a id="home-layout--preview-27-follow-up"></a>

# Home layout — Mobile Maia 2.7

Implemented in [PR #300](https://github.com/Dash1971/maia-chess-android-preview/pull/300).
Published in [Preview 2.7.0-beta.5](https://github.com/Dash1971/maia-chess-android-preview/releases/tag/v2.7.0-beta.5) after exact-source qualification and installed production-APK checks. Beta.4 and PR #297 did not include this layout.

- The play card contains side, rating, time control and Play.
- Analysis Board and Recent games are full-width actions outside the play card.
- Endgame drills and Scan board share a smaller row, stacking for narrow layouts
  or large text. Labels wrap and use existing ten-language translations.
- Settings and Bluetooth are 56 dp icon buttons with accessible tooltips.
  Connected boards use the accent color and a connected dot.
- Landscape retains two columns. Short landscape phones keep Play at the
  bottom of the play card. Taller layouts, including tablets, top-align the
  columns and keep the card at content height, with Play just below time control.
  Right-side shortcuts scroll above the fixed footer.
- Bluetooth opens a scrollable native bottom sheet. **Connect board** starts the
  existing discovery/connection flow; the separate board-mode switch is removed.
  **Disconnect** restores on-screen play and the preferred time control.
- Unexpected connection loss keeps board mode active and offers **Connect board**
  again. **Choose another board** remains available whenever board mode is active,
  including while connecting or after failure, and starts a fresh discovery.
  **Play in app** also restores on-screen play, including during discovery.
- When board mode prevents Play, a tappable status beneath Play opens the sheet.
  It distinguishes connection status, required physical-position confirmation and
  an incorrect/missing starting position. Play's existing safety checks remain.
- The sheet retains board selection, readiness, battery, Chessnut sounds and
  required motor setup confirmation. Live events refresh the sheet. Existing
  connection/protocol handlers and all ten catalogs' current labels are reused.

Drill entry, scanner entry, Recent games, settings and game launch use their
existing handlers. Gameplay, custom time controls and storage safeguards remain.

This layout is included in Stable 2.7. Earlier Stable 2.6 has no drills/scanner shortcuts. Shared build tooling is unchanged.

<a id="one-tap-dismissal--draft-follow-up"></a>

## One-tap dismissal — published in beta.6

Published in Preview beta.6; not included in beta.5.
When a board is unavailable, a 48 dp close button beside the Home status returns
straight to on-screen play. It uses the existing **Play in app** label for its
tooltip/accessibility and the existing board-mode handler. The message disappears,
Play becomes available when otherwise ready, and the preferred time control is
restored. Tapping the status still opens board setup. Connected-board setup
confirmation and starting-position checks remain unchanged; they have no close
shortcut. Saved games are retained.

The following host-widget renders show the approved action before and after one
tap. These are the original authoring renders from before Android qualification; installed beta.6 verification is recorded below.

![Disconnected board on portrait Home](images/home-board-dismiss-27/disconnected-390-844.png)

![On-screen play restored in portrait](images/home-board-dismiss-27/on-screen-390-844.png)

![Disconnected board on landscape Home](images/home-board-dismiss-27/disconnected-844-390.png)

![On-screen play restored in landscape](images/home-board-dismiss-27/on-screen-844-390.png)

![Disconnected board on tablet Home](images/home-board-dismiss-27/disconnected-1024-768.png)

![On-screen play restored on tablet](images/home-board-dismiss-27/on-screen-1024-768.png)

## Actual Flutter renders

Host-only widget renders from this PR; not Android APK screenshots.

![Portrait Home](images/home-layout-27/home-390-844.png)

![Landscape Home](images/home-layout-27/home-844-390.png)

![Tablet Home](images/home-layout-27/home-1024-768.png)

## Actual connection-sheet renders

The same host widgets, with no board connected. Connect starts discovery; the
sheet has no board-mode switch.

![Portrait board connection](images/home-layout-27/board-connect-390-844.png)

![Landscape board connection](images/home-layout-27/board-connect-844-390.png)

![Tablet board connection](images/home-layout-27/board-connect-1024-768.png)

Installed production-signed checks covered portrait, landscape, tablet and large text; direct Analysis, Recent games, drill/scanner entry, Settings and Bluetooth discovery/on-screen recovery. The screenshots above remain author host renders. See [release evidence](https://github.com/Dash1971/maia-chess-android-preview/blob/c601bafb8cb0b53ab2dab6057b94a92744d41b0b/docs/releases/preview-2.7.0-beta.5.md); physical BLE acceptance is separate.

The one-tap action was checked in the production-signed beta.6: it cleared the disconnected/discovery state, restored the preferred 5+3 clock, enabled Start and preserved existing archives. This emulator check does not claim new physical-board acceptance.
