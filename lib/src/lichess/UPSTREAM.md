# Lichess source

Baseline: Lichess Mobile [`d675ab834b246d1fffdb8b4e7ee770738929533d`](https://github.com/lichess-org/mobile/tree/d675ab834b246d1fffdb8b4e7ee770738929533d).

Imported/adapted code is from [Lichess Mobile](https://github.com/lichess-org/mobile)
commit d675ab834b246d1fffdb8b4e7ee770738929533d, except FocusDetector at
9fb391283c8ecea3588d1c9d83efebef20a84d5e and YesNoDialog, the filter chips
(widgets/filter.dart with BottomSheetScrollableContainer) and the settings rows
(widgets/settings.dart: SettingsListTile, showChoicePicker, ListSection) at
08d3fda1828bc35ac4c0544214505d30ae16b3bb, SwitchSettingTile and SliderSettingsTile
(same file) and the speed rule with its icons (model/common/speed.dart) at
6970e8f4b27f82092332677a5444f7b54a60407f, and the inline move list
(widgets/move_list.dart with its Debouncer and textShade helpers) at
941aa2c142d2232156a86ef9b10008c15af02944. Copyright Lichess contributors;
GPL-3.0, with the complete [license](LICENSE) bundled in the app.

The copies comprise notation/castling helpers, mutable node/path and move types,
clock display/kernel, PGN annotation symbols, FocusDetector, YesNoDialog,
filter chips (Android Material chips only), settings rows (Android only), the
speed of a time control with its icon (Speed.fromTimeIncrement and SpeedIcon)
and the inline move list (letter notation only; numbering continues from a set-up
position; scrolling stays inside the strip and returns to the start at ply 0). Local adaptations
remove online/provider dependencies and unused APIs, preserve Maia UI/clock and
recorded-game boundaries, keep distinct node IDs/annotations, and add precise
local clock checkpoints. Generated uci/san_move parts accompany their types.
The public PGN parser is the dartchess dependency in pubspec.lock; Maia's framing,
resource bounds and model/SAN handoffs are app-owned.

Source credits, pins and component terms are in
[THIRD_PARTY_NOTICES.md](../../../THIRD_PARTY_NOTICES.md); current ownership is in
[Architecture](../../../docs/ARCHITECTURE.md). Preserve code-header notices when
updating these copies. Maia's GameController is local code, not an imported
Lichess controller. The vendored Chessground package retains its own license and
bundled artwork notices.

## Release-cycle sync

Alongside each Preview release cycle's dependency review, resolve upstream main
to a full commit and compare **every inventoried file** with its recorded source.
Use dated primary-source links and a real diff, including relevant dependencies,
generated parts, licenses and tests. Record the inspected upstream commit,
changes taken or declined/deferred with reasons, local adaptations and validation
in the release evidence. Update inventory pins/hashes only for changes actually
applied. If the inventory is empty or a file is unchanged, say so explicitly;
neither observation proves uninspected offline-core features are aligned.

A Stable promotion verifies the carried sync evidence and reviews its own
inventory against current upstream alongside its dependency audit. Assess and
port applicable shared fixes with a linked companion PR. The initial manifest is
shared; later inventories may differ while feature promotions are pending.
Record those differences rather than claiming the channels run identical code.
Dev retains its existing lighter release procedure. These reviews do not replace
any exact-source, reproduction, signing, store or published-download gates.


<a id="preview-package-pins"></a>
Package pins are recorded in the promoted pubspec.lock; Stable release review follows the release-cycle process above.
