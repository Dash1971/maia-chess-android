# Stable 2.7 feature screenshots — December 5, 2026

The owner selected the features that distinguish Mobile Maia: a Brilliant move, multiple colored analysis arrows, queued premoves, checkmate drills and offline board scanning. Home is the last image. There are no Settings screenshots in the gallery. The same ordered files are supplied through Fastlane for F-Droid and immutable public URLs for Zapstore. This post-publication listing update does not move `v2.7.0` or replace its APK. README retains the requested historical portrait Fischer image beside Home.

Four images are unmodified native Android captures from the published Stable 2.7.0/code85 APK, SHA-256 `11acebba73ce905acb5cbe5c7fcdfff6737edf3757aedcfb1b7b3169efe3a145`, app source `c9888f94378178f9b03c4708252b6065c010cbb8`, on the owned ARM64 API36 emulator at 412×892. They use dark theme, Brown/Cburnett and coordinates off. No pixels, annotations, elapsed times or Android status bars are edited.

- **Brilliant:** the canonical Byrne–Fischer 1956 game was imported without awards. Real Stockfish and Open Brilly Finder analyzed all 82 plies in the published APK. The selected move is 17…Be6!!; its exported PGN independently parses with NAG3. Both the board badge and selected move are visible. No award was injected.
- **Premoves:** a normal game against real Maia1500 shows three queued board inputs: g1–f3, f1–c4 and d2–d3. Ordinary premove/human-timing preferences were configured on the disposable emulator. No engine response was mocked, paused artificially or replaced. Capture-driver attempts with an outdated board rectangle were rejected; the selected frame and XML visibly contain all three premoves.
- **Checkmate drill:** a real Queen vs. king drill, pawns off, ten seconds for the player and forty seconds for Maia. This is the real pre-move state, so the clocks have not started.
- **Scanner:** the real system Photo Picker supplies the pinned generated [book-photo fixture](https://github.com/Dash1971/open-board-scanner/blob/5c2b9bea9788ba8b8daeb48d22b98c665c34f4ef/docs/integration/book-photo.png). The screenshot shows the actual native pipeline’s photo/progress dialog. System animations were disabled on the capture emulator to avoid recording a picker/fade transition. The processing stage and zero-second elapsed display are real; no delay was added. The scanner’s successful Board Editor handoff was also checked. No personal photo is used.

Landscape Analysis and Home reuse the current production-widget renders documented in the [initial capture record](20261205_stable_2_7_provenance.md). Analysis shows actual UI with illustrative frozen engine outputs, Maia1500/2400 and multiple colored arrows; it is not a new numerical benchmark.

| Slot | Image | Size | SHA-256 |
| --- | --- | --- | --- |
| 1 | [Brilliant move: Fischer 17…Be6!!](20261205_stable_2_7_brilliant.png) | 412×892; 73218 bytes | `b43de0c61e2992be303680f23335388d8bd69aaca476d73eaf2b5ce68ba569bf` |
| 2 | [Multiple colored arrows in landscape Analysis](20261205_stable_2_7_analysis.png) | 844×390; 82191 bytes | `fe26a2547127ed20147d0bfbc4f27c58527fa69faab18c816ab092f65f6aa6f0` |
| 3 | [Normal Play with three queued premoves](20261205_stable_2_7_premoves.png) | 412×892; 56390 bytes | `ae5c16066809b89d7d2e8bb14a833e0c3a35f413bc4bdef5679696aa6b8816a6` |
| 4 | [Ten-second queen checkmate drill](20261205_stable_2_7_checkmate_drill.png) | 412×892; 30139 bytes | `a966d06ce17ed959f954724ef431b44a4327ea897568752c1390848c209c9cd0` |
| 5 | [Offline board scanner reading a photo](20261205_stable_2_7_scanner_progress.png) | 412×892; 77651 bytes | `df80df9abd76dabf269ee47771ca63bbd650636d30f7b60fe45061bd63601499` |
| 6 | [Home](20261205_stable_2_7_home.png) | 390×844; 38559 bytes | `39e9d194de8b91e445f850a8eed2805cbab2dc9ef135c551904db63dfda390df` |

Each selected PNG was decoded and visually inspected and is below 500,000 bytes. Rejected capture transitions remain operator diagnostics, not store media.

**F-Droid delivery:** these Fastlane files are ready in the source repository. F-Droid [only reads metadata from the latest release it imports](https://f-droid.org/en/docs/All_About_Descriptions_Graphics_and_Screenshots/). A post-release main-branch screenshot commit alone does not change its live gallery or the immutable 2.7.0 tag. Its public delivery status is reported separately.
