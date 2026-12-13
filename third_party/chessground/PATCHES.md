# Mobile Maia's filtered Chessground 11.1.1 package

Upstream: https://github.com/lichess-org/flutter-chessground
Tag v11.1.1, commit d1289c49ad24dadf88cbd5a8bc8cf838308ab547.

The `lib/` renderer and included artwork are byte-identical to that commit. The
manifest in `../../docs/board-style-assets.json` records their upstream Git blobs
and SHA-256 hashes. There are no local renderer behavior patches.

Local changes: `pubspec.yaml` declares only the 16 previously approved piece
directories and board textures; example, tests, Swift and development files are
not vendored. Artwork notices/license texts and this explanation are added.
Unavailable enum values in upstream source are never exposed by Mobile Maia's
explicit PieceDesign allowlist. They have no corresponding bundled assets. This
includes the newly added Şahî Ivory Brown set, which awaits a separate rights
review; this library upgrade does not expand the artwork selection.

The 10.1.1 to 11.1.0 upgrade retains all approved artwork and notices unchanged.
Upstream adds CustomShape, background-only brightness/contrast/hue filtering and
border styling, and uses dartchess 0.15.0. Mobile Maia uses neutral filter defaults
and retains its own approved analysis-arrow overlays. See
`../../docs/CHESS_LIBRARIES_27.md` for source and verification scope.

When updating, repeat the provenance/rights audit, preserve license notices,
update the recorded hashes, then run `python3 tool/check_board_style_assets.py`
from the app root, widget/input checks, and the APK form of the same checker.
Do not restore `assets/piece_sets/` wholesale or enumerate all PieceSet values.

The 11.1.1 upgrade fixes selection when dragging a second friendly piece with
move-on-release enabled. Approved artwork and notices are unchanged. Mobile
Maia keeps the upstream moveOnRelease=false default. See canonical issue #159.
