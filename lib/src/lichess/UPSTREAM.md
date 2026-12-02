# Lichess offline-core provenance

Plan: [Preview #327][plan]. Baseline: Lichess Mobile
[`d675ab834b246d1fffdb8b4e7ee770738929533d`][baseline]. This is the planned
import pin, not a claim that Maia already runs this upstream code.

## Production inventory

**Empty: no production files have been copied or ported into this directory.**
This groundwork changes no runtime code or dependencies. Existing Maia code
outside this directory is not retroactively classified as an upstream copy.

As files land, keep upstream paths/names under `lib/src/lichess/` (for example,
upstream `lib/src/model/common/node.dart` becomes
`lib/src/lichess/model/common/node.dart`). Record each file below in the PR that
introduces or updates it:

| Local path | Kind | Upstream path / full commit / SHA-256 | Local changes, rationale and decision IDs | Dependencies / generated parts | Notices |
| --- | --- | --- | --- | --- | --- |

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
