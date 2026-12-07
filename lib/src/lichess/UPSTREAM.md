# Lichess offline-core provenance

Plan: [Preview #327][plan]. Baseline: Lichess Mobile
[`d675ab834b246d1fffdb8b4e7ee770738929533d`][baseline]. The inventory records
only code actually imported; other planned ports are not claimed complete.

Selected behavior/ownership is consolidated in [the architecture map](../../../docs/ARCHITECTURE.md);
saved-data scope is in [the storage contract](../../../docs/session-storage.md).
This file remains the source/license/dependency record.

## Preview package pins

These are the Preview 2.7 pins at this source, not Stable 2.6 promotion or a claim
that all future upstream assets/dependencies are approved. Artwork allowlists,
[packaged checks](../../../docs/BOARD_PREFERENCES.md#asset-audit-and-packaging)
and existing notices remain mandatory; renderer source matches upstream blobs.

| Primary source | Exact source / official archive SHA-256 |
| --- | --- |
| [Chessground11.1.0](https://pub.dev/packages/chessground/versions/11.1.0) | Tag v11.1.0 `6acd24eeec642c146a26b414ecb9211008ddf6a2`; archive `5e5dd75413f683c2969be9352f9874280f685e11fb850baf5b59f8b5b330ca32`. |
| [dartchess0.15.0](https://pub.dev/packages/dartchess/versions/0.15.0) | Archive `7f3a8bea6256441779718449f813a4f877592cc7186a938a16dca76a245e8dcd`; actual lockfile remains authoritative. |

## Production inventory

The inventory below contains copied notation helpers, mutable node/path/move
types, stateless clock display and the app-maintained local clock port. Maia's
GameController and its command/board/reset/drill parts are local code under
`lib/src/`, not an upstream controller copy or port. Maia's model/SAN boundary
(`lib/src/standard_chess.dart`) and adjudication (`lib/src/offline_rules.dart`)
are also app-owned code outside this directory. No provider/storage framework is
imported with the clock.
Public PGN parsing uses the installed dartchess dependency; its source reference
and temporary Maia framing are documented separately below.

As files land, keep upstream paths/names under `lib/src/lichess/` (for example,
upstream `lib/src/model/common/node.dart` becomes
`lib/src/lichess/model/common/node.dart`). Record each file below in the PR that
introduces or updates it:

| Local path | Kind | Upstream path / full commit / SHA-256 | Local changes, rationale and decision IDs | Dependencies / generated parts | Notices |
| --- | --- | --- | --- | --- | --- |
| `widgets/clock.dart` | adapted | [widgets/clock.dart](https://github.com/lichess-org/mobile/blob/d675ab834b246d1fffdb8b4e7ee770738929533d/lib/src/widgets/clock.dart), full pin above; SHA-256 `f6e99d9880240aae635da18eedf7c4f9aa5baa8f7930af3e41bc2346328711ca` | `Clock`/`ClockStyle` only; adaptations below. Replaces GamePage's hard-coded clock tile/formatter while preserving the established player rows (D48). | Flutter Material; no generated source, timer or package dependency added. | Lichess contributors, GPL-3.0; [LICENSE](LICENSE), app third-party notice. |
| `model/common/chess.dart` | adapted (verbatim excerpt) | [model/common/chess.dart#L59-L81](https://github.com/lichess-org/mobile/blob/d675ab834b246d1fffdb8b4e7ee770738929533d/lib/src/model/common/chess.dart#L59-L81), full pin above; full-file SHA-256 `06f32c7926b818989fed7b624ae5b38fdef75b91475ae11a9d5c67014ad346eb`; excerpt SHA-256 `0c12355b80273c1736bcd9b2b28bc243af08fbcbc662192c1ba77b1f5a448047` | Lines 59–81 copied byte-for-byte: `altCastles`, `kingTakesRookCastles`, `normalizeUci`, `isPromotionPawnMove`, `fenToEpd`. Only an import/notice wrapper is added; unused variant/model/localization/Freezed sections are omitted. Maia model notation and legal promotion expansion use these helpers; those app-owned boundaries are not attributed as upstream code. D48 gestures remain. | `dartchess` only; no generated parts. | Lichess contributors, GPL-3.0; [pinned license][license], app third-party notice. |
| `widgets/pgn_annotations.dart` | adapted slice | [widgets/pgn.dart](https://github.com/lichess-org/mobile/blob/d675ab834b246d1fffdb8b4e7ee770738929533d/lib/src/widgets/pgn.dart), full pin above; SHA-256 `61fe06bac99a0859a8702d21c74f0080cc861d0b3f4cc6038f3bf3962184cb09` | Copy the canonical NAG symbols and `moveAnnotationChar` behavior, including empty display for unknown codes. Remove color records, board annotations and unrelated renderer dependencies; existing Maia classifications/colors remain. The full source is byte-identical at observed main `f480b38928103f3ba6d5679e34cf544093e42963`. Local notation glue in `review.dart` reads native text comments before/after moves; it is Maia UI code, not a copied renderer. | Pure Dart; no dependencies or generated output. | Lichess contributors, GPL-3.0; bundled `LICENSE` and third-party notice. |
| `model/common/node.dart` | adapted | [model/common/node.dart](https://github.com/lichess-org/mobile/blob/d675ab834b246d1fffdb8b4e7ee770738929533d/lib/src/model/common/node.dart), full pin above; SHA-256 `5a07319c3efa9de2cc23195eb2cca17c0d87d9d34a912fe9b5c832b58e976b76` | Retains mutable tree/path insertion, traversal, normalization, deletion, promotion and annotated PGN export. Removes unused ViewNode/ViewRoot/ViewBranch/PgnTreeNotifier and makeLinePgn APIs; removes client eval/opening fields, attachments and live-eval injection into recorded PGN (D15 recorded-analysis semantics). Invalid-move diagnostics omit game content. Metadata-only comments merge by complete native makeComment value, preserving different eval/clock tags rather than conflating null prose. Reproduced upstream addChild sparse-ID collision after middle-duplicate deletion: retry the existing native disambiguator until its ID is unused, preserving distinct annotations and source restoration. Adds the pure-Dart localClockCheckpoint adjunct on root/branches for exact historical pairs, explicit unknown and absence; native merge fills only absence. NativeTree.copy transfers it through the existing corresponding-child traversal, without inferring it from PGN clocks or refunding live undo. Imports/header/format adjusted. Existing panes and D01/D48 remain; native recorded-path boundary and D50 conversion are small Maia code outside this directory. | `dartchess`, `collection`, `fast_immutable_collections`, `logging`; local `uci.dart` and `san_move.dart`. No generated node view. | Lichess contributors, GPL-3.0; bundled `LICENSE`, third-party notice and About registration. |
| `model/common/uci.dart` | adapted | [model/common/uci.dart](https://github.com/lichess-org/mobile/blob/d675ab834b246d1fffdb8b4e7ee770738929533d/lib/src/model/common/uci.dart), full pin above; SHA-256 `3bae315c7f6829de013bba209d157871cc6fb47c294c11cb07b1e505849772da` | Native base pair encoding and path operations retained. Local Maia bug fix for reproduced duplicate 25 basePair decoding failure and duplicate 32 UTF-16 overflow: duplicate IDs use two non-surrogate BMP units encoding index plus original move bytes, exact base recovery, and a checked capacity of 184,900 above the 20,000-node import limit. No API/schema change or reader for unreleased old native IDs. Local imports/header/format; unused JSON factories and copyWith/map/when generation disabled through supported Freezed options. Pair's concise toString is retained. Native live IDs remain internal; tree-version2 wire paths use child ordinals, so future codec corrections do not require persisted-ID migration. No reader for unreleased tree-version1 IDs. | `dartchess`, `freezed_annotation`, local native node/move types; generated `uci.freezed.dart`. | Same bundled GPL-3.0 attribution. |
| `model/common/san_move.dart` | adapted slice | [model/common/chess.dart](https://github.com/lichess-org/mobile/blob/d675ab834b246d1fffdb8b4e7ee770738929533d/lib/src/model/common/chess.dart), full pin above; SHA-256 `06f32c7926b818989fed7b624ae5b38fdef75b91475ae11a9d5c67014ad346eb` | Only SanMove and the UCIMove alias are copied; native Node imports kingTakesRookCastles from the shared upstream common/chess.dart excerpt. File/part renamed to preserve #316's small existing chess boundary. Variant-dependent methods, general converters, opening/variant/UI/Pick types are unused and excluded. No normalization shim replaces native tree behavior. Supported Freezed options disable unused copyWith/JSON/map/when APIs. | `dartchess`, `freezed_annotation`; generated `san_move.freezed.dart`. | Same bundled GPL-3.0 attribution. |
| `model/common/{uci,san_move}.freezed.dart` | generated | Inputs are the two adapted files above, not copied upstream generated output. | Official Freezed 4.0.3 output; 224 physical lines combined. No handwritten immutable model or edited generated algorithm. build.yaml limits generation to those inputs. | `build_runner` 2.17.1, `freezed` 4.0.3, `freezed_annotation` 3.1.0, shared Dart 3.13.7. Reproduce with `flutter pub get --offline --enforce-lockfile` and `flutter pub run build_runner build` using the shared SDK/workspace procedure. | Same source provenance; generated-file markers preserved. |
| `utils/focus_detector.dart` | copied, constructor syntax adapted | [utils/focus_detector.dart](https://github.com/lichess-org/mobile/blob/9fb391283c8ecea3588d1c9d83efebef20a84d5e/lib/src/utils/focus_detector.dart), full pin `9fb391283c8ecea3588d1c9d83efebef20a84d5e` | Constructor header adapted for Dart 3.13 plus local lint annotation; state/callback logic unchanged. Replaces local route/lifecycle gates for games and drills under #394. | Flutter widgets, `visibility_detector` 0.4.0+2; no generated code. | Lichess contributors, GPL-3.0; existing pinned license. |
| `model/common/local_game_clock.dart` | ported, app-maintained | [model/common/local_game_clock.dart](https://github.com/lichess-org/mobile/blob/d675ab834b246d1fffdb8b4e7ee770738929533d/lib/src/model/common/local_game_clock.dart), full pin above; SHA-256 `8585139f05b6abbf8306b959f5a8ef74bd06d3a47f8db2a243db12945bd001b1` | Retains actual Duration elapsed-flush/reset, one stopwatch, 100 ms timer, switch/pause/resume structure. Replace Notifier/Freezed state with existing ClockSnapshot/ValueNotifier. Add D10 drill first-move inspection, D04 optional fixed charge before flag adjudication, precise historical pairs and terminal snapshot admission. No fresh-watch accounting algorithm or normal-clock legacy phase reader. [Full flow and mapping](../../../docs/ARCHITECTURE.md#game-ownership-and-lifecycle). | Flutter foundation, dartchess, Dart async/math; no generated code/new package. | Lichess contributors, GPL-3.0; pinned license and existing About registration. |

### Local controller behavior reference

`lib/src/game_controller.dart` is Maia's own ChangeNotifier extraction, with local
command/board/reset/drill parts. It is not imported production code and is not
included in the inventory above. The [pinned upstream offline controller](https://github.com/lichess-org/mobile/blob/d675ab834b246d1fffdb8b4e7ee770738929533d/lib/src/model/offline_computer/offline_computer_game_controller.dart)
(full-file SHA-256 `3119b3267491912b1a02a58b2f6e3c58dfe34804c7dc4e8e1ce0085c55aecfe5`)
is a behavior reference for the complete start/load/move/undo/focus flow. The
[comparison guide](../../../docs/ARCHITECTURE.md#game-ownership-and-lifecycle) records those choices.
Only LocalGameClock retains a ported implementation kernel here. Both the local
controller and that clock remain fully included in maintained source totals.

### Mutable-tree slice and validation

Direct graph: Node → dartchess/collection/FIC/logging + UCI/SanMove;
UCI → dartchess/Freezed + Node/SanMove; SanMove → dartchess/Freezed.
There is no copied eval.dart, opening/variant/UI-common graph, Firebase, Riverpod,
or JSON serializer. The three immutable value types still use official Freezed.

The pinned upstream `node_test.dart` has 888 lines and includes removed
ViewNode/client-eval APIs. Its former 802-line local adaptation duplicated native
import, traversal, mutation and save/restore contracts. The local file now retains
a focused adapted subset: surviving disambiguated-child insertion, merge of an
existing continuation with an imported sideline/clock, and standard-castling
normalization (both colors/sides plus non-king/occupied-rook exclusions). It is
neither a verbatim copy nor the complete upstream test suite. No runtime API or
dependency was added to make upstream-only cases compile.

Canonical Maia coverage remains in `lichess_node_maia_contract_test.dart`
(metadata-only merge and annotated import/promote/delete),
`native_node_identity_test.dart` (20,000-node ID range and 26/33 identical
contexts through copy/disk restore), `native_clock_checkpoint_test.dart`
(paired/unknown/absent readings and source context), `native_tree_limits_test.dart`
(admission/ordinal wire validation), and the variation navigation/editing suites
(D01 and actual save/restore/handoffs). The upstream suite remains the reference
for unused copied bulk/update/user-added APIs, not a separate Maia product
contract. All retained adapted and local test lines count as maintained source.
See [the migration contract](../../../docs/ARCHITECTURE.md#native-tree-and-analysis-handoffs).

| Adapted upstream test | Pinned source | Sync boundary |
| --- | --- | --- |
| [`test/lichess_node_upstream_test.dart`](../../../test/lichess_node_upstream_test.dart) | [`test/model/common/node_test.dart`](https://github.com/lichess-org/mobile/blob/d675ab834b246d1fffdb8b4e7ee770738929533d/test/model/common/node_test.dart); Git blob `b9d5963b868ec64094d69d9c65957cf0978bc01c`, SHA-256 `74bd6c56938b23219757ed8386509fb24471e0a61279478fde50a72dc83cfa5a`; Lichess contributors, GPL-3.0. | Review the focused retained contracts with `model/common/node.dart` and the canonical Maia suites above; do not claim whole-suite equivalence. Preserve local metadata/ID/clock adaptations. |

Use **verbatim** for unchanged source bytes, **adapted** for a copied file with
small marked Maia changes, or **ported** only when the implementation follows
the upstream file’s actual structure and helpers and its dependencies prevent a
direct copy. Identify wholly Maia-authored implementations as **local**, keep
them outside the copied-code inventory, and reference their behavioral comparison
separately; an upstream hash must not imply that unrelated local code was copied. Link the exact
upstream source and reviewable local diff; list every departure and its reason.
Keep the upstream copyright/license notices and record any relocated notice.
Identify direct dependencies and any generated parts, their source inputs and
generation command; distinguish generated output from maintained source.

Prefer a verbatim copy or a small port over another independent implementation.
Each migration must identify and remove the custom counterpart it replaces;
report maintained/generated/copied code separately so the maintenance reduction
is reviewable. Do not add a second controller, parser, tree or generic adapter
layer merely to preserve the old architecture. Follow [the parity decisions][parity]
and [owner-decision register PR #328][decisions], including retained navigation
and concrete saved-data choices, before implementing a migration. The plan does
not approve replacing hold-arrow variation escape or silently choosing migration,
dropped compatibility or a data reset.

### Explicit draw-policy adaptation

The pinned repetition condition compares only `board` and uses `== 3`; it is
not copied. D47 includes turn, castling and legally available en passant in
identity, retains eligibility at >=3, and uses mandatory fivefold/75-move endings
with mate precedence. Actual surviving played FENs supply occurrences; an
arbitrary starting FEN and Maia's neural-history prefix invent no earlier ones.
See [the migration contract](../../../docs/ARCHITECTURE.md#rules-and-model-boundaries) for claim,
restore, UCI, probability and captured-order boundaries. This is Maia policy in `lib/src/offline_rules.dart`, using native Position
outcomes and `zobristHash()` with legal EP. It is not presented as copied
Lichess adjudication. No independent chess engine or compatibility facade remains.

### Clock source boundary and adaptations

All inputs below are from the same full baseline commit. The complete upstream
clock file (including the unused countdown builder) was also inspected at
`f480b38928103f3ba6d5679e34cf544093e42963`: byte-identical to the baseline.
`widgets/clock.dart` keeps the display algorithm and themed style structure; its
formatting follows this repository's formatter. It does not import a second
countdown/lifecycle implementation.

- Replace `material_ui`/app imports with Flutter Material and map upstream's
  semantic emergency red to Maia's theme `ColorScheme.error`. No theme framework
  or account settings controller is imported.
- Keep the existing player-row padding, 20-point bold main digits via two small
  style parameters. The widget retains upstream's scale-down, tabular digits,
  one-line display and maximum text scale 1.94. Overall row composition stays.
- Inline the upstream short-screen calculation and its two constants, and the
  display-only `ClockTenths` enum without online-account serialization.
- Guard paused hundredths with `showTenths`: upstream otherwise displays an
  extra hundredths digit even under the explicit Never setting. A regression
  verifies that Never actually hides fractional seconds.
- Expose the offline screen's 12.5% initial-time rule as a pure helper. Each drill
  side uses its own approved initial allowance, including Maia's extra 30s.
  The standalone clock-display port preserved its then-existing GamePage time
  accounting. The combined controller source now owns the one clock/history
  lifetime and uses the actual upstream Duration flush/reset kernel at 100 ms.
  Ordinary free-first/no-first-increment, no-refund live undo and exact saved-pair
  loading follow the complete pinned flow. Under #394, drills share first-move
  activation without increment and automatic focus resume; D10 inspection and
  D04 fixed premove cost remain narrow adaptations. Human move-delay distributions stay unchanged. See the
  [controller comparison](../../../docs/ARCHITECTURE.md#game-ownership-and-lifecycle).

| Supporting source slice | Full upstream file SHA-256 |
| --- | --- |
| `lib/src/constants.dart`: text-scale/bottom-bar/short-screen constants | `bf39386b4d054d3a407edfe17b990ee18a072c259c7f878084b40363cc29d04e` |
| `lib/src/utils/screen.dart`: `isShortVerticalScreen` calculation | `d813ef04e56fb70b1b6ab57b257c5a0d2c3654265c7ff5feffd0e2024fb78562` |
| `lib/src/model/account/account_pref_types.dart`: ClockTenths names/default | `d4bba1dfcb06413a734a9591d23aefe80da94cc81ebf376446103ceca3369036` |
| `lib/src/model/common/local_game_clock.dart`: 100 ms display reference and ported clock kernel | `8585139f05b6abbf8306b959f5a8ef74bd06d3a47f8db2a243db12945bd001b1` |

The low-time call site is pinned at
[`offline_computer_game_screen.dart` lines 576–586](https://github.com/lichess-org/mobile/blob/d675ab834b246d1fffdb8b4e7ee770738929533d/lib/src/view/offline_computer/offline_computer_game_screen.dart#L576-L586).
New equivalent labels come from the recorded terminology catalog pin, by key.

## Local Stockfish handoff

The first-PV-move tap in [`../review.dart`](../review.dart) is local Maia glue,
following the [pinned Lichess engine-line behavior](https://github.com/lichess-org/mobile/blob/d675ab834b246d1fffdb8b4e7ee770738929533d/lib/src/view/engine/engine_lines.dart).
The inspected reference SHA-256 is
`cb0643dd60336ec7007ddc281d073317801f8d32e6131e05569f6950e176b040`;
this identifies the behavior reference, not copied or ported production code.
No engine widget or controller is copied for this handoff.

Owner D55 limits the action to the first PV move through the existing legal
board/native-tree handler. Local source/evaluator, path, FEN and navigation guards
reject stale actions/results, and master assistance still gates the action
(D06). Existing row geometry, line count, search budgets, Maia behavior and hold
navigation remain (D01/D48). This local glue is outside the copied-code inventory
and its per-file upstream sync comparison.

### Public PGN API dependency and temporary Maia framing

PGN parsing uses the installed **dartchess 0.15.0 public APIs**, independently of
this copied-code inventory. The inspected dependency source is
[`lib/src/pgn.dart`](https://github.com/lichess-org/dartchess/blob/a95e0bc430e81e352bd368eb105838278f313515/lib/src/pgn.dart),
commit `a95e0bc430e81e352bd368eb105838278f313515`, full-file SHA-256
`7e4fe80dbea08768dd4960f3dc8047f0359d058700cb79fada6a4d78c9b05102`.
It remains the API reference, not a claim that a private parser is imported.
The dependency's GPL-3.0 license and About attribution remain.

The previous 389-line private parser fork is **deleted** following
[review](https://github.com/Dash1971/maia-chess-android-preview/pull/340#issuecomment-7354705919).
Its [dated source at 3ba5530](https://github.com/Dash1971/maia-chess-android-preview/blob/3ba5530cad4397a757acd88872a013758190b83b/lib/src/lichess/model/common/pgn.dart)
and full-source comparison remain historical evidence only.

`lib/src/pgn_parser.dart`, outside `lichess/`, is entirely app-owned. It uses
native lazy headers/raw records and public `parsePgn` with empty headers where
D44 requires missing historical metadata to remain missing. Its temporary
boundary adapter repairs the native header-in-comment split, headerless result
boundaries and bare-draw Result defect. It copies no SAN, NAG, comment parser or
AST. Native grammar is lenient; legality/FEN checks, 5 MiB input preflight,
64-level resource bounds and post-parse node counting before position-tree
construction are separate; the native AST has already been allocated.
D44 raw archive/duplicate identity and honest progress remain.

Owner-authorized upstream reports are posted:
[comment-header splitting #64](https://github.com/lichess-org/dartchess/issues/64),
[headerless-record contract #65](https://github.com/lichess-org/dartchess/issues/65),
and [bare-draw Result #66](https://github.com/lichess-org/dartchess/issues/66).
The quadratic comment-slicing defect is tracked in
[slow comment parsing #67](https://github.com/lichess-org/dartchess/issues/67).
The one-character Result correction has a
[draft upstream PR #68](https://github.com/lichess-org/dartchess/pull/68).
The local #66 workaround stays until a released fix is adopted; the dependency
pin is unchanged. Cancelable import workers replace local comment quotas.
Remove the temporary adapter when a released public API passes those framing/
result cases, raw-source/identity regressions and the complete chooser/selected
Analysis/atomic Recent flow. See
[the PGN API contract](../../../docs/ARCHITECTURE.md#pgn-entry-and-resource-boundaries) for boundaries and counts.
No new dependency, generated source, schema or build helper is introduced.

## Licensing and dependency boundary

Lichess Mobile publishes [GPL-3.0 license terms at the pinned source][license].
Preserve applicable source notices and attribution when copying or adapting;
record the exact source/license for each file. Maia remains AGPL-3.0-only.
This code-tracking plan does not approve importing every upstream asset, model,
service or dependency. Maia's offline and channel policies still apply. #327
accepts small pure-Dart dependencies needed for verbatim copies; Riverpod is a
separate controller-design decision, not part of this groundwork.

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

## Complete imported-source comparison — 2 December 2026 (UTC)

The [dated comparison](../../../docs/lichess-offline-sync-2026-12-02.json)
records full SHA-256 hashes for every source backing this inventory, including
the shared chess/SanMove helpers, tree, paths, clock and annotation symbols.
All imported Mobile source files are byte-identical between the baseline and
observed main `f480b38928103f3ba6d5679e34cf544093e42963`; no upstream delta was
available to apply. The independently pinned dartchess PGN source also equals
its resolved current main `a95e0bc430e81e352bd368eb105838278f313515`.

Supporting clock/controller sources and the license were compared too. The only
support-file changes are websocket host defaults/documentation in constants
and the app version, notification and multistockfish entries in upstream's
pubspec. Clock constants and dependencies needed by the imported slices are
unchanged. Online websocket/notification code is outside Maia's offline scope;
Maia already resolves multistockfish 0.7.1 against upstream's 0.7.0 constraint.
Pins and documented local corrections remain. This verifies current inventoried
sources, not unported features, transitive dependencies, controller completion
or release acceptance. Regenerated native value types need their own exact-source
check. Stable's pending app promotion carries its separate inventory review.

## Bootstrap comparison — 2 December 2026 (UTC)

Inspected [upstream main `f480b38928103f3ba6d5679e34cf544093e42963`][observed],
resolved from GitHub's primary commit endpoint, and compared only
[`lib/src/model/common/node.dart` at the baseline][node-baseline] with
[that file at the observed main][node-observed]. Both UTF-8 responses are
25,744 bytes and byte-identical:

- SHA-256: `5a07319c3efa9de2cc23195eb2cca17c0d87d9d34a912fe9b5c832b58e976b76`
- Git blob SHA-1: `4f069206c5c879e9a25bc414f9991e976690decf`

Direct imports inspected: `collection`, `dartchess`,
`fast_immutable_collections`, `freezed_annotation`, `logging`, and upstream
`common/chess.dart`, `common/eval.dart`, `common/uci.dart`; generated part:
`node.freezed.dart`. This is not a transitive dependency or compatibility audit.
The pinned upstream `LICENSE` was also inspected for GPL-3.0 terms.

**Disposition:** no delta in this one file; no source, dependency or fix applied.
The planned import pin remains unchanged. This is a bounded bootstrap comparison,
not a completed offline-core sync, proof of feature parity or permission to merge
later migrations without their own review. Only source URLs, hashes and this
result are retained; no upstream checkout, model or source archive was created.

[plan]: https://github.com/Dash1971/maia-chess-android-preview/issues/327
[baseline]: https://github.com/lichess-org/mobile/tree/d675ab834b246d1fffdb8b4e7ee770738929533d
[parity]: https://github.com/Dash1971/maia-chess-android-preview/issues/324
[decisions]: https://github.com/Dash1971/maia-chess-android-preview/pull/328
[license]: https://github.com/lichess-org/mobile/blob/d675ab834b246d1fffdb8b4e7ee770738929533d/LICENSE
[observed]: https://github.com/lichess-org/mobile/commit/f480b38928103f3ba6d5679e34cf544093e42963
[node-baseline]: https://github.com/lichess-org/mobile/blob/d675ab834b246d1fffdb8b4e7ee770738929533d/lib/src/model/common/node.dart
[node-observed]: https://github.com/lichess-org/mobile/blob/f480b38928103f3ba6d5679e34cf544093e42963/lib/src/model/common/node.dart

## Preview beta.7 release-cycle review — December 3, 2026

Resolved current Mobile main to `4249baa8954f0c75cbcbc7909f6e9d8b647d3c0f` and freshly compared all 13 recorded inventory/support files. Imported source, adapted tests, clock/controller references and license are unchanged from the complete December 2 comparison. Only the upstream pubspec changes its app version and adds Objective-C/websocket dependencies outside these imported offline slices. No source/pin change applies; preserve the documented local adaptations. The release evidence retains source hashes and the actual diff. This is inventory sync, not whole-app parity or Stable promotion.

## Preview beta.8 release-cycle review — December 4, 2026

Fresh comparison resolved Mobile main to `4249baa8954f0c75cbcbc7909f6e9d8b647d3c0f` and covered all 15 inventoried/support/reference files. Imported code, tests, license and needed clock dependencies remain unchanged; only upstream online websocket and application/dependency pubspec deltas remain outside the imported slices. No code/pin update applies. Parser source and dependency/advisory decisions are in the [beta.8 review](https://github.com/Dash1971/maia-chess-android-preview/blob/c601bafb8cb0b53ab2dab6057b94a92744d41b0b/docs/releases/preview-2.7.0-beta.8-upstream.md); raw hashes/diffs remain compact release evidence. App changes remain Preview-first until planned Stable promotion.

## Preview beta.9 release-cycle review — December 5, 2026

Freshly compared all 15 inventoried/support/reference paths with current Mobile main `9fb391283c8ecea3588d1c9d83efebef20a84d5e`. Imported source/tests, focus/clock references and license remain unchanged; only online websocket constants and upstream app/dependency pubspec differences are outside these offline slices. No code/pin update applies. See the [beta.9 review](https://github.com/Dash1971/maia-chess-android-preview/blob/c601bafb8cb0b53ab2dab6057b94a92744d41b0b/docs/releases/preview-2.7.0-beta.9-upstream.md). This does not promote Stable or replace full exact-source qualification.

## Stable 2.7.1 preparation review — December 7, 2026

Carries Preview beta.10’s fresh comparison of all 15 inventoried/support/test/
reference paths with Mobile main `47fb7fcf8f8b2c40243d6a60097f402a9db413d3`.
Imported code, tests, focus/clock references and license remain unchanged; only
online websocket and upstream app/dependency metadata deltas are outside these
slices. No pin/code update applies. [Dependency review](../../../docs/dependency-review-2.7.1.md).
Refresh review and exact-source qualification before Stable publication.
