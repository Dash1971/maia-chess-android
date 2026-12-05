# Stable 2.7 UI capture provenance — December 5, 2026

> **Gallery replaced after publication:** the owner selected product screens instead of Settings. [Current store gallery and capture provenance](20261205_stable_2_7_store_gallery.md). The six-slot table below records the initial release-tag gallery and remains historical.

These are **unmodified host-widget renders of the Stable promotion candidate**, not Android APK screenshots or installed release qualification. No pixel editing, simulated status bar or rebranding of a Preview image is used. Stable Home/About text is applied in source before capture. Shared widgets otherwise come from published Preview beta.9 source `c601bafb8cb0b53ab2dab6057b94a92744d41b0b`; the final promotion commit owns the exact capture inputs.

Existing opt-in capture hooks are reused: `home_layout_review_test.dart`, `settings_organization_test.dart`, `endgame_drill_render_test.dart` and `adaptive_layout_test.dart`. Flutter 3.47.8 and its cached Roboto/Material fonts plus the locked Cupertino/Lichess fonts render the actual production widgets. English, dark theme, normal text scale, phone portrait (390×844 or 412×892 at 2×), and landscape (844×390) are used. Each selected image was decoded and visually inspected for labels, branding, legibility, missing artwork and debug overlays.

Settings examples deliberately enable the optional second Maia and contain 24 synthetic sampling decisions; they do not depict fresh defaults. Sampling capture and second Maia default off. The Analysis fixture uses frozen engine results and Maia 1500/2400 to illustrate layout/arrows, not an inference or playing-strength measurement. The drill fixture is deterministic; no physical game or personal history is shown. Home depicts new-install defaults.

The first capture batch's adaptive fixture lacked the cached Cupertino font path and failed setup; only that fixture was rerun with the correct font link. The first Home render still showed Preview branding and was rejected; the source label and About name were then adapted to Stable and the canonical Home/appearance checks rerun. Failed captures are diagnostic history, not selected store media. No application timeouts or test assertions were weakened.

All old Fastlane gallery images are replaced by the six captures below. Historical screenshots and provenance remain in docs/history-linked records; they are not current 2.7 Settings/Home media. At the owner's request, README pairs the new Home image with the existing portrait Byrne–Fischer Analysis Board screenshot from Stable 2.2, explicitly dated in its caption. That older game example is reused unchanged; it is not a 2.7 capture or current Settings image. The gallery has no synthetic scanner elapsed-time demonstration.

| Store slot | Image | Description | SHA-256 |
| --- | --- | --- | --- |
| 1 | [20261205_stable_2_7_home.png](20261205_stable_2_7_home.png) | Home; default settings | `39e9d194de8b91e445f850a8eed2805cbab2dc9ef135c551904db63dfda390df` |
| 2 | [20261205_stable_2_7_game-settings.png](20261205_stable_2_7_game-settings.png) | Game settings; premove controls and clock tenths | `baf8fc4b6106bc0e85c29940e5ec6a3e86a5396aa2ea5f423d1764e72aa95749` |
| 3 | [20261205_stable_2_7_engine-settings.png](20261205_stable_2_7_engine-settings.png) | Engine settings; synthetic sampling data and optional second Maia enabled | `d45907353167effb4bddcd87b3efa1dcf612e4facd19e55eca6f96cc8a189a0e` |
| 4 | [20261205_stable_2_7_analysis-settings.png](20261205_stable_2_7_analysis-settings.png) | Analysis settings; optional second Maia enabled | `9baa432e0f4eb81be6cf0ba5e92ded39a48ca94f007803f3419620c7353bf25c` |
| 5 | [20261205_stable_2_7_drills.png](20261205_stable_2_7_drills.png) | Drill setup; deterministic position family | `156d4e9d5ed5ad704849d263ce796128843e05bbf40c396c981bd46b64ade213` |
| 6 | [20261205_stable_2_7_analysis.png](20261205_stable_2_7_analysis.png) | Landscape Analysis; frozen synthetic engine outputs | `fe26a2547127ed20147d0bfbc4f27c58527fa69faab18c816ab092f65f6aa6f0` |

Host images cover UI preparation only. Before release, the operator must inspect media against the qualified Stable APK and verify the actual store listing/download under the unchanged Stable procedure.
