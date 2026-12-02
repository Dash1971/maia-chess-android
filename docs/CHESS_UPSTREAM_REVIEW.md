# Chess dependency review before builds

Both canonical `tool/build_android_release.sh` wrappers automatically review
Chessground and dartchess after disk preflight and before Flutter preparation.
The standard-library helper reads the vendored Chessground version and locked
dartchess version, queries official Pub stable releases (ignoring prereleases
and retractions), and resolves Lichess Mobile main to an exact commit before
reading its declared dependency constraints. Those constraints are compared as
minimum versions; this does not claim to resolve Lichess's dependency lockfile.
The receipt records dates, published/SDK metadata, source hashes and changelog
links in ignored `release-checks/chess-upstream-review.json`, outside APK inputs.

A live review reports `CURRENT`, `PRERELEASE` or `OUTDATED` per package. Behind
pins do not block ordinary source builds or trigger automatic upgrades. An
unavailable, malformed or unsupported official source fails explicitly; it is
never reported as current. Review the linked release/changelog and compatibility
changes before deciding to upgrade or defer. This covers these two chess
packages, not the complete security/dependency audit or offline-core file sync.

## New release qualification

Manual Android CI performs a fresh review with `--require-decisions` before
installing build tools, then the wrapper reuses that exact receipt. Enter the
workflow inputs `chessground_rationale` and `dartchess_rationale` only for packages
that are behind. Each must explain the concrete upgrade/deferral decision for
this candidate; no rationale is required for current pins. Local equivalent:

```sh
MAIA_CHESSGROUND_RATIONALE='Inspected changelog; concrete reason for this candidate' \
MAIA_DARTCHESS_RATIONALE='Inspected changelog; concrete reason for this candidate' \
python3 tool/review_chess_upstream.py --require-decisions
```

Keep the receipt with the exact-source CI evidence. Immediately before a new
Preview publication, validate its source binding, age (at most 24 hours) and
required decisions:

```sh
python3 tool/review_chess_upstream.py --validate-publication /absolute/evidence/chess-upstream-review.json
```

Stable's `qualify_release.py` requires this receipt as the manifest's
`chess_upstream_review` file and applies the same publication check against
immutable candidate Git inputs. A stale review requires a new live review and
updated evidence, not a changed APK. Receipt files are operator evidence, not
cryptographic attestations of a human decision or broader security approval.

## Independent or historical reproduction

A clean checkout of the exact reviewed commit can reuse a complete, retained
live receipt without network access, regardless of its age:

```sh
MAIA_CHESS_REVIEW_RECEIPT=/absolute/evidence/chess-upstream-review.json \
  tool/build_android_release.sh
# Or validate the evidence alone:
python3 tool/review_chess_upstream.py --reproduce /absolute/evidence/chess-upstream-review.json
```

The helper verifies the commit, clean source, actual pins and dependency-input
hashes and prints `HISTORICAL REPRODUCTION`; it never relabels this as a fresh
review. Missing, incomplete or mismatched evidence fails. This route cannot
satisfy `--require-decisions` or fresh publication qualification. A newly reviewed
candidate's independent rebuild can reuse CI's receipt without another network
query or any APK differences. Older source commits retain their own tooling.

No latest-version resolution enters Gradle, Pub resolution, compilation or APK
payloads. The pinned canonical Linux and independent Linux processes remain;
Mac builds use the same supported wrapper without an additional permission gate.
F-Droid's inherited recipe invokes Flutter directly and stays frozen: this
operator review does not modify that recipe or its locked dependencies. Keep
all channel-specific release, model, signing, F-Droid and Zapstore gates.
