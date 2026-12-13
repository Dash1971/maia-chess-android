# Mobile Maia

**By Maia fans, for Maia fans.** Free, open-source Android chess with Maia-3 79M
and Stockfish running locally. No account, ads, subscriptions or Internet
connection is needed to play or analyze. Choose a Maia rating from 600 to 2600,
explore human move probabilities, and review complete games without daily limits.

## Source, branches and releases

This is the canonical repository for Mobile Maia code, issues, pull requests and
current documentation across channels. Develop features and fixes on the
`preview` branch. Stable `main` receives tested Preview code only after promotion
approval; a feature PR or Preview build does not authorize a Stable release.

Historically, the [Preview repository](https://github.com/Dash1971/maia-chess-android-preview)
hosted upcoming development, issues and PRs, with reviewed changes promoted here.
It now serves Preview build releases and preserves its historical source and
discussions. [Report issues here](https://github.com/Dash1971/maia-chess-android/issues),
including bugs in Preview builds. Existing Preview download and Obtainium URLs
stay the same, and Stable, Preview and Dev keep separate app identities and data.

The [repository migration](https://github.com/Dash1971/maia-chess-android/issues/139)
tracks branch/build/publication setup and its validation. The branch name alone
does not select Preview packaging: the canonical unflavored build still uses
Stable's identity until channel-build changes are reviewed and qualified. These
documentation changes do not qualify a new build or change a published tag, APK
or update feed.

<p align="center">
  <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/4.png" width="360" alt="Stable 2.8 Recent games with start times, openings and speed icons">
  <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/1.png" width="360" alt="Stable 2.8 Analysis Board with Stockfish and Maia arrows and Brilliant annotations">
  <br><sub>Stable 2.8 Recent games (left) and Analysis Board with Byrne–Fischer, 1956 (right). Current-widget captures; see the <a href="docs/screenshots/20261212_stable_2_8_gallery.md">gallery provenance</a>.</sub>
</p>

## Download and install

Stable **2.8.0** is available: larger Recent-game libraries, Book markers,
expanded computer analysis, easier PGN handling and reorganized settings.

[Release notes](https://github.com/Dash1971/maia-chess-android/releases/tag/v2.8.0) · [Verification and store status](docs/release-notes/v2.8.0-verification.md).

[<img src="https://f-droid.org/badge/get-it-on.svg" alt="Get it on F-Droid" height="80">](https://f-droid.org/packages/com.dash1971.maia_chess/)

- [F-Droid](https://f-droid.org/packages/com.dash1971.maia_chess/) — updates follow its separate reproducible-build process.
- [Latest Stable APK](https://github.com/Dash1971/maia-chess-android/releases/latest) — direct download.
- [Obtainium setup](docs/USER_GUIDE.md#install-and-update-with-obtainium) — updates from GitHub releases.
- [Zapstore](https://zapstore.dev/apps/com.dash1971.maia_chess) — developer-published Stable APK.
- [Verify your download and troubleshoot installation](docs/VERIFY_DOWNLOAD.md).

[Preview](https://github.com/Dash1971/maia-chess-android-preview) has a separate
gold icon and package and can be installed alongside Stable's blue-icon app.
[Play in a browser](https://mobilemaia.org/play/) using the smaller Maia-3 5M
model; the [browser guide](https://github.com/Dash1971/mobilemaia.org#readme)
explains installation and optional offline saving.

## Contents

[Features](#feature-guide) · [Mobile Maia 2.8](#mobile-maia-28) ·
[User guide](docs/USER_GUIDE.md) · [Electronic boards](#electronic-board-support) ·
[Contributing](#support-and-contributing) · [Build](#build) ·
[Credits](#credits-and-attributions) · [Documentation](docs/README.md)

## Feature guide

Mobile Maia 2.8 adds [paged Recent games and PGN collections](docs/PGN_AND_RECENT_GAMES.md), [Book markers and expanded computer analysis](docs/ANALYSIS_AND_REVIEW.md), [reorganized settings](docs/MAIA_SETTINGS.md), and [improved draw claims and position input](docs/PLAY_AND_CLOCKS.md). Stable 2.8.0 is published on GitHub and Zapstore; F-Droid catalog publication follows its upstream build process.

Endgame drills, offline board scanning, editable PGN annotations and tappable Stockfish lines remain available. Launch opens Home; standalone Analysis is kept in memory, while saved-game review retains your edits.

- Play Maia with configurable ratings, move variety, human timing, clocks, takebacks and multiple premoves.
- Compare Maia's human move probabilities with Stockfish's best moves and review complete games with evaluation graphs and move-quality markings.
- Edit positions, explore variations, and continue from a chosen position.
- Choose themes, boards, piece sets and playing aids in ten interface languages.
- Play on supported electronic boards; see [support and testing coverage](#electronic-board-support).

The [user guide](docs/USER_GUIDE.md) explains each workflow, defaults and limits,
with screenshots. [Privacy and permissions](PRIVACY.md) explains local storage,
Bluetooth and Android backup; [release notes](docs/release-notes/README.md)
record version-specific changes.

<a id="planned-mobile-maia-26"></a>
<a id="mobile-maia-26"></a>

<a id="mobile-maia-27"></a>

<a id="mobile-maia-28-candidate"></a>

## Mobile Maia 2.8

See the [2.8 release notes](docs/release-notes/v2.8.0.md), [analysis guide](docs/ANALYSIS_AND_REVIEW.md), [Recent games guide](docs/PGN_AND_RECENT_GAMES.md) and [seven store screenshots](docs/screenshots/20261212_stable_2_8_gallery.md). Stable 2.8.0 is published. The production-signed 2.7.1 → 2.8.0 migration test passed; export PGNs before upgrading if you are concerned about the small chance of data loss.

These established capabilities from 2.7 remain available:

- A cleaner Home layout.
- Endgame drills against Maia, including checkmates, pawn endings, and Lucena and Philidor rook endings. Practice premoves and converting under time pressure.
- Open Board Scanner for offline 2D diagram scanning into Board Editor.
- Updated Brilliant-move classification with Open Brilly Finder.
- Open a chosen game from a multi-game PGN in Analysis Board.
- Updated translations, clocks, draw claims and board guidance, plus bug fixes and stability improvements.
- PGN imports remain available inside the app; Android “Open with” and sharing files into the app are removed.

See the [2.7 release notes](docs/release-notes/v2.7.0.md) and
[user guide](docs/USER_GUIDE.md). Earlier changes remain in the
[2.6 release notes](docs/release-notes/v2.6.0.md).
Downloads are listed on the [published release page](https://github.com/Dash1971/maia-chess-android/releases/latest).

## Why the 79M model?

We bundle Maia-3 79M for its human-move prediction accuracy, accepting the larger
download. See the [model provenance](MODEL_PROVENANCE.md),
[research](https://arxiv.org/html/2605.19091v1#S4.T1) and
[settings guide](https://github.com/Dash1971/mobile-maia-research/blob/main/guides/choosing-maia-settings/README.md).

## Community

Join the [Mobile Maia forum on Mute Chess](https://mutechess.org/forum/mobile-maia)
for settings, games and testing discussions. Use [this repository's issue tracker](https://github.com/Dash1971/maia-chess-android/issues)
for bugs and feature requests in any channel.

## Support and contributing

Start with [Contributing](CONTRIBUTING.md), [Security](SECURITY.md),
[Privacy](PRIVACY.md) and the [documentation index](docs/README.md).
Feature PRs target the `preview` branch here; Stable `main` receives tested,
promotion-approved changes. Include the app and
Android versions, device and reproduction steps in bug reports. Use private
vulnerability reporting for security issues.

## Build

Follow [Build your own Stable APK](docs/BUILD_YOUR_OWN_APK.md) for step-by-step
instructions: install the tools, download the source and models, build, sign
with your own key, and install the APK on your phone.

[Contributing](CONTRIBUTING.md) covers development and debug runs.
[Reproducible builds](REPRODUCIBLE_BUILDS.md) and the
[release procedure](docs/RELEASING.md) are separate maintainer references.

## Re-export Maia-3

Follow the pinned [model provenance and re-export procedure](MODEL_PROVENANCE.md).
Re-export is separate from ordinary app builds.

## Electronic-board support

Mobile Maia 2.8 electronic-board support:

| Board | Support | Hardware testing | Notes |
| --- | --- | --- | --- |
| Chessnut Air | Supported | Fully tested | Piece recognition and LED guidance. |
| Chessnut Go | Supported | Fully tested | Piece recognition and LED guidance. |
| Chessnut Pro | Supported | Not fully tested | Uses the shared Chessnut protocol; further device testing is welcome. |
| Square Off Grand Kingdom | Supported | Passed user acceptance testing | Untimed games from the standard position; assisted Maia promotion. |
| DGT Pegasus | Not supported | — | Prototype withdrawn because initialization licensing and downstream redistribution permission remain unresolved. |

The [support decision](docs/decisions/2026-11-22-electronic-board-support.md)
records the Pegasus withdrawal. The uncertainty concerns initialization
permission, not the GPL-licensed MoveAPiece protocol code. Older Dev APKs may
contain the retired prototype. Stable excludes it.

Board owners and manufacturers are welcome to
[contact us through an issue](https://github.com/Dash1971/maia-chess-android/issues/new)
to help test devices, document protocols, and expand supported models. The
[board testing guide](docs/ELECTRONIC_BOARD_DEV.md) describes the supported
workflows and the [Grand Kingdom acceptance record](docs/ELECTRONIC_BOARD_GRAND_KINGDOM_26.md)
records its passed user acceptance testing, source feedback and operating limits.

## Credits and attributions

Mobile Maia uses the
[Maia-3 project](https://github.com/CSSLab/maia3) and its 79M model. Maia-3 was
created by the University of Toronto Computational Social Science Lab to model
human chess move choices at different rating levels.

The board interface is provided by
[Lichess Flutter Chessground](https://github.com/lichess-org/flutter-chessground),
including the default Lichess brown theme and Cburnett pieces. Local Stockfish
support uses
[Lichess multistockfish](https://github.com/lichess-org/dart-multistockfish).
Opening names and ECO codes come from the CC0
[Lichess chess-openings dataset](https://github.com/lichess-org/chess-openings),
pinned to the source revision recorded in
[`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md). Mobile Maia also includes copied and adapted
[Lichess Mobile](https://github.com/lichess-org/mobile) code under GPL-3.0,
including pause/resume focus handling, clocks, move-tree helpers and annotation
symbols in [`lib/src/lichess/`](lib/src/lichess/UPSTREAM.md). Analysis Board
interactions also follow the Lichess Mobile experience. Mobile Maia is not
affiliated with Lichess.

Chessnut support uses Chessnut's
[published e-board API](https://github.com/chessnutech/Chessnut_eBoards) and
MIT-licensed [EasyLinkSDK](https://github.com/chessnutech/EasyLinkSDK), and was
cross-checked against Roberto Marabini's GPL-3.0
[chessnutair](https://github.com/rmarabini/chessnutair) reference
implementation. Mobile Maia's Bluetooth transport uses Android's native BLE
APIs. Protocol sources, copyright notices, license terms, and adaptation
details are recorded in [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).

Grand Kingdom protocol support references
[square-off-remote](https://github.com/greghope667/square-off-remote), the
GPL-3.0-or-later Grand Kingdom implementation by
[greghope667](https://github.com/greghope667). See our
[protocol notes](docs/ELECTRONIC_BOARD_NATIVE_PROTOCOL.md) for the pinned source
and implementation details.

Game Review's move-classification and sacrifice-detection heuristics are
adapted and translated to Dart from
[En Croissant](https://github.com/franciscoBSalgueiro/en-croissant), the
open-source chess GUI by Francisco Salgueiro and contributors. Mobile Maia
retains those rules for other move grades. Brilliant moves use
[Open Brilly Finder](https://github.com/Dash1971/open-brilly-finder), with Dart
feature extraction and background model inference under AGPL-3.0-only. The pinned
upstream revisions and license details are recorded in
[`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).

Offline diagram recognition uses
[Open Board Scanner](https://github.com/Dash1971/open-board-scanner), including
adapted scanning code and bundled recognition models under AGPL-3.0-only.
The [scanner guide](docs/BOARD_SCANNER_27.md) records model sources, training
disclosures and recognition limits.

The double-press NEW GAME Chessnut e-board behavior was inspired by [MoveAPiece](https://github.com/egdels/moveapiece) by [egdels](https://github.com/egdels).

The **Max variety in opening** idea is credited to
[Maia3-tauri](https://github.com/outusuke/maia3-tauri) by outusuke. This is an
idea attribution; no Maia3-tauri source code is incorporated for this feature.

## Licensing

Copyright (c) 2026 Dash. Original application code in this repository is
licensed under the [GNU Affero General Public License v3.0 only](LICENSE)
(`AGPL-3.0-only`). Contributions are accepted under the same license.

Mobile Maia as a combined application is distributed under AGPL-3.0-only.
Individual third-party components retain their respective copyright notices
and licenses, notably Maia-3 (AGPL-3.0), Stockfish/multistockfish (GPL-3.0),
dartchess (GPL-3.0), Lichess Mobile (GPL-3.0), adapted En Croissant code
(GPL-3.0), Open Board Scanner (AGPL-3.0-only), and Open Brilly Finder
(AGPL-3.0-only). See
[`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).

This is an independent community project and is not an official Maia Chess,
University of Toronto CSSLab, Stockfish, Lichess, or En Croissant application.

<details>
<summary>Links to moved guide sections</summary>

<a id="mobile-maia-25"></a><a href="docs/release-notes/v2.5.0.md">Mobile Maia 2.5</a><br>

<a id="choose-a-game-or-analysis-workflow"></a><a href="docs/USER_GUIDE.md#choose-a-game-or-analysis-workflow">Choose a game or analysis workflow</a><br>

<a id="time-controls"></a><a href="docs/USER_GUIDE.md#time-controls">Time controls</a><br>

<a id="human-move-timing"></a><a href="docs/USER_GUIDE.md#human-move-timing">Human move timing</a><br>

<a id="interface-language"></a><a href="docs/USER_GUIDE.md#interface-language">Interface language</a><br>

<a id="appearance"></a><a href="docs/USER_GUIDE.md#appearance">Appearance</a><br>

<a id="board-designs-and-playing-aids"></a><a href="docs/USER_GUIDE.md#board-designs-and-playing-aids">Board designs and playing aids</a><br>

<a id="advanced-play-and-review-settings"></a><a href="docs/USER_GUIDE.md#advanced-play-and-review-settings">Advanced play and review settings</a><br>

<a id="maia-sampling-and-help"></a><a href="docs/USER_GUIDE.md#maia-sampling-and-help">Maia sampling and help</a><br>

<a id="max-variety-in-opening"></a><a href="docs/USER_GUIDE.md#max-variety-in-opening">Max variety in opening</a><br>

<a id="optional-move-history-input"></a><a href="docs/USER_GUIDE.md#optional-move-history-input">Optional move-history input</a><br>

<a id="save-maia-sampling-data"></a><a href="docs/USER_GUIDE.md#save-maia-sampling-data">Save Maia sampling data</a><br>

<a id="play-against-a-human-like-opponent"></a><a href="docs/USER_GUIDE.md#play-against-a-human-like-opponent">Play against a human-like opponent</a><br>

<a id="game-sounds-and-touch-feedback"></a><a href="docs/USER_GUIDE.md#game-sounds-and-touch-feedback">Game sounds and touch feedback</a><br>

<a id="multiple-premoves"></a><a href="docs/USER_GUIDE.md#multiple-premoves">Multiple premoves</a><br>

<a id="navigation-takebacks-resignation-and-draw-offers"></a><a href="docs/USER_GUIDE.md#navigation-takebacks-resignation-and-draw-offers">Navigation, takebacks, resignation, and draw offers</a><br>

<a id="game-completion-and-rematches"></a><a href="docs/USER_GUIDE.md#game-completion-and-rematches">Game completion and rematches</a><br>

<a id="chessnut-electronic-board-play"></a><a href="docs/USER_GUIDE.md#chessnut-electronic-board-play">Chessnut electronic-board play</a><br>

<a id="analysis-board"></a><a href="docs/USER_GUIDE.md#analysis-board">Analysis Board</a><br>

<a id="optional-maia-score"></a><a href="docs/USER_GUIDE.md#optional-maia-score">Optional Maia score</a><br>

<a id="move-list-opening-names-and-engine-lines"></a><a href="docs/USER_GUIDE.md#move-list-opening-names-and-engine-lines">Move list, opening names, and engine lines</a><br>

<a id="why-stockfish-19-light"></a><a href="docs/USER_GUIDE.md#why-stockfish-19-light">Why Stockfish 19 Light?</a><br>

<a id="load-edit-continue-and-clear-positions"></a><a href="docs/USER_GUIDE.md#load-edit-continue-and-clear-positions">Load, edit, continue, and clear positions</a><br>

<a id="save-and-share-analysis"></a><a href="docs/USER_GUIDE.md#save-and-share-analysis">Save and share analysis</a><br>

<a id="build-and-edit-variations"></a><a href="docs/USER_GUIDE.md#build-and-edit-variations">Build and edit variations</a><br>

<a id="full-game-computer-analysis"></a><a href="docs/USER_GUIDE.md#full-game-computer-analysis">Full-game computer analysis</a><br>

<a id="saved-evaluations-and-move-markings"></a><a href="docs/USER_GUIDE.md#saved-evaluations-and-move-markings">Saved evaluations and move markings</a><br>

<a id="accuracy-and-game-phases"></a><a href="docs/USER_GUIDE.md#accuracy-and-game-phases">Accuracy and game phases</a><br>

<a id="evaluation-graph-and-move-navigation"></a><a href="docs/USER_GUIDE.md#evaluation-graph-and-move-navigation">Evaluation graph and move navigation</a><br>

<a id="move-classifications"></a><a href="docs/USER_GUIDE.md#move-classifications">Move classifications</a><br>

<a id="recent-games-and-pgn-files"></a><a href="docs/USER_GUIDE.md#recent-games-and-pgn-files">Recent games and PGN files</a><br>

<a id="about-privacy-and-licences"></a><a href="docs/USER_GUIDE.md#about-privacy-and-licences">About, privacy, and licenses</a><br>

<a id="availability-and-forks"></a><a href="docs/USER_GUIDE.md#availability-and-forks">Availability and forks</a><br>

<a id="will-mobile-maia-be-available-on-google-play-or-iphone"></a><a href="docs/USER_GUIDE.md#will-mobile-maia-be-available-on-google-play-or-iphone">Will Mobile Maia be available on Google Play or iPhone?</a><br>

<a id="what-about-forks-published-in-app-stores"></a><a href="docs/USER_GUIDE.md#what-about-forks-published-in-app-stores">What about forks published in app stores?</a><br>

<a id="install-and-update-with-f-droid"></a><a href="docs/USER_GUIDE.md#install-and-update-with-f-droid">Install and update with F-Droid</a><br>

<a id="install-and-update-with-obtainium"></a><a href="docs/USER_GUIDE.md#install-and-update-with-obtainium">Install and update with Obtainium</a><br>

<a id="install-and-update-with-zapstore"></a><a href="docs/USER_GUIDE.md#install-and-update-with-zapstore">Install and update with Zapstore</a><br>

</details>
