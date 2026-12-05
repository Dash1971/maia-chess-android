# Chess dependency review before builds

Both canonical wrappers review Chessground and dartchess after disk preflight,
before Flutter preparation. The compatibility target is the exact Lichess commit
in `lib/src/lichess/UPSTREAM.md`. Official Pub latest stable releases and resolved
current Lichess main are also inspected; main is an observation, not a claim that
its code has been adopted. Prereleases and retracted Pub releases are excluded.
The dated receipt records actual vendored/locked pins, published/SDK metadata,
source hashes and changelog links in ignored `release-checks/`, outside APK inputs.

Use the existing pinned [operator environment](RELEASE_TEST_SETUP.md), including
PyYAML 6.0.2. Activate it or set `MAIA_OPERATOR_PYTHON` to its Python executable.
The wrapper never installs Python packages. Missing tools, unreachable official
sources, malformed metadata or unsupported pinned constraints produce an explicit
`UNAVAILABLE` warning receipt; ordinary builds continue. `OUTDATED` is explicit
and also permits ordinary builds. Neither result triggers automatic upgrades or
claims that the pins are current. Review both compatibility and latest changes.

An unavailable current-main observation is recorded separately and warns without
invalidating a completed pinned-compatibility/Pub review. Pinned-source and Pub
failures still make release evidence unavailable. The required offline-core sync
review remains a separate release gate; an optional-observation warning does not
waive that review or claim that current upstream code was adopted.

## New release qualification

Manual Android CI installs the existing pinned operator requirements, performs
`--require-decisions`, then hands that exact receipt to the wrapper. Enter
`chessground_rationale` / `dartchess_rationale` only for behind packages. Explain
the concrete upgrade/deferral decision for that candidate; current pins need no
fabricated rationale. Local equivalent, using the operator Python:

```sh
MAIA_CHESSGROUND_RATIONALE='Inspected changelog; concrete candidate decision' \
MAIA_DARTCHESS_RATIONALE='Inspected changelog; concrete candidate decision' \
  "$MAIA_OPERATOR_PYTHON" tool/review_chess_upstream.py --require-decisions
```

Both explicit release-decision and publication checks reject incomplete or
unavailable reviews. Immediately before a new Preview publication, validate the
exact clean source, baseline/pin input hashes, age (at most 24 hours) and required
deferrals:

```sh
"$MAIA_OPERATOR_PYTHON" tool/review_chess_upstream.py \
  --validate-publication /absolute/evidence/chess-upstream-review.json
```

Stable 2.7 retains the automatic review already shipped in Preview, alongside its existing manual dependency/security review. It does not add a separate `chess_upstream_review` input or 24-hour chess-receipt gate to `qualify_release.py`. Any extra Stable gate is deferred. Preview keeps its existing publication validation above. Receipts are source-bound evidence, not cryptographic attestations of human approval or a complete security audit.

## Independent or historical reproduction

A clean checkout of the exact reviewed commit can reuse a complete retained
live receipt without network access, regardless of age:

```sh
MAIA_CHESS_REVIEW_RECEIPT=/absolute/evidence/chess-upstream-review.json \
  tool/build_android_release.sh
```

The wrapper validates the receipt and prints `HISTORICAL REPRODUCTION`; it never
claims a fresh review. Missing, incomplete or mismatched reproduction evidence
fails. This cannot satisfy new-release qualification. An independent rebuild of
an already-reviewed candidate can reuse CI evidence without network/APK changes.

No latest resolution enters Gradle, Pub resolution, compilation or APK payloads.
Canonical Linux and independent Linux builds, supported Mac builds, channel
identities and release/model/signing/F-Droid/Zapstore gates remain. F-Droid's
frozen direct-Flutter recipe is unchanged. This check supplements the complete
security/dependency audit and per-release offline-core sync.
