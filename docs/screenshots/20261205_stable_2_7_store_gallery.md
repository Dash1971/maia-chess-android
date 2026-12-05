# Stable 2.7 product screenshots — December 5, 2026

At the owner’s request, the current store gallery shows Home, a horizontal Analysis Board, a normal game, the scanner result and endgame drills. Settings screenshots are removed from the gallery. This is a post-publication listing change; it does not move `v2.7.0` or replace its APK. The README still pairs Home with the requested historical portrait Fischer example.

Play and the scanner result are unmodified Android screenshots from the published production-signed Stable 2.7.0/code85 APK, SHA-256 `11acebba73ce905acb5cbe5c7fcdfff6737edf3757aedcfb1b7b3169efe3a145`, source `c9888f94378178f9b03c4708252b6065c010cbb8`. The task-owned ARM64 API36 emulator uses 412×892, dark theme, Brown/Cburnett, with coordinates off. Play shows three actual moves and real Maia1500 replies, with Unlimited time. The scanner result comes from the pinned generated book-photo fixture of [Open Board Scanner](https://github.com/Dash1971/open-board-scanner/blob/5c2b9bea9788ba8b8daeb48d22b98c665c34f4ef/docs/integration/book-photo.png), through the actual system Photo Picker and native scanner into Board Editor. No personal game/photo is used. No image pixels, labels or status bar are edited.

Home, landscape Analysis and drill setup reuse the current production-widget renders described in [the initial capture record](20261205_stable_2_7_provenance.md). Analysis has frozen illustrative engine outputs and Maia1500/2400 arrows; these are layout examples, not new numerical benchmarks. Earlier in-flight scanner captures included picker/fade transitions and were rejected; the selected image shows the completed real scanner handoff.

| Slot | Image | Size | SHA-256 |
| --- | --- | --- | --- |
| 1 | [Home](20261205_stable_2_7_home.png) | 390×844; 38559 bytes | `39e9d194de8b91e445f850a8eed2805cbab2dc9ef135c551904db63dfda390df` |
| 2 | [Landscape Analysis Board](20261205_stable_2_7_analysis.png) | 844×390; 82191 bytes | `fe26a2547127ed20147d0bfbc4f27c58527fa69faab18c816ab092f65f6aa6f0` |
| 3 | [Normal Play versus real Maia](20261205_stable_2_7_play.png) | 412×892; 53593 bytes | `96284814046fbae772a4fd8ba1e9e7b6148f88cb577c21a88a31485bc9281b95` |
| 4 | [Scanner result in Board Editor](20261205_stable_2_7_scanner.png) | 412×892; 51692 bytes | `2b04dc523ff71e16b7d90fb2137881c9f66907233c290930a6b91d7f3d48700e` |
| 5 | [Endgame drills](20261205_stable_2_7_drills.png) | 390×844; 40216 bytes | `156d4e9d5ed5ad704849d263ce796128843e05bbf40c396c981bd46b64ade213` |

Zapstore references verified immutable URLs for this gallery. F-Droid’s Fastlane files contain the same ordered images. Its public gallery follows the latest release it imports; a post-release main-branch image change alone does not alter the immutable 2.7.0 source tag or guarantee a live F-Droid update. See [F-Droid’s metadata policy](https://f-droid.org/en/docs/All_About_Descriptions_Graphics_and_Screenshots/).
