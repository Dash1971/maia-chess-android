# Shared Stable and Preview build process

Build, CI, verification and cleanup improvements must be assessed in both
repositories in the same task. This is not authorization to promote app features
or publish another channel.

## Repository migration and branch gates

Source, development issues, feature PRs and current documentation now belong in
`Dash1971/maia-chess-android`. Feature work targets `preview`; Stable `main`
receives tested Preview code after explicit promotion approval. The separate
Preview repository retains its build-release feed and historical records. This
replaces the old two-repository app-development/promotion loop, not Preview
qualification or Stable release approval.

[Migration #139](https://github.com/Dash1971/maia-chess-android/issues/139) tracks
the branch/build/publication implementation and validation. Until that work is
reviewed and qualified, assess shared tooling still used by either release
process and retain applicable checks in both; do not duplicate app development.
Historical release procedures remain authoritative for their published sources.

### Current convergence choices

- Keep the canonical app/controller/native implementation. The retained Preview
  app tree differs in channel names, source URLs and old flavor gates; explicit
  canonical channels supersede those differences. Kotlin app sources agree.
  Migrate open candidate PRs individually with attribution, not a bulk merge of
  the historical Preview tree. The 2.9 renderer/runtime/filename changes remain
  separately reviewed app work.
- Keep canonical release-source/archive checks, localization context/CSV checks,
  dependency/provenance guards, bounded Android drivers, cleanup and independent
  reproduction helpers. The retained Preview tree has trimmed/older copies;
  deleting stronger canonical checks would lose required Stable safeguards.
  Its flavor-specific wrapper/cache/runtime defaults are historical; current
  Preview/Dev use the canonical channel builder and parameterized verifier.
- Keep canonical current feature/operator pages and their Stable-only F-Droid/
  store gates. Preview's concise topic pages, older layout and measurements stay
  available at their existing historical paths/tags. Feed READMEs and release
  instructions point current development to the canonical pages, rather than
  copying a second changing application/manual tree.
- New release tags in Preview/Dev preserve the exact qualified canonical commit.
  Existing feed `main`, tags, source and discussion history are not rewritten.
  No full historical merge is needed to build current canonical channels.
- Retain the established operator-led publication process and existing signing
  host. Current release instructions live here; the feed companions update
  routing documentation only. The proposed publisher is deferred; no new
  workflow permission, token or report system is introduced. Historical helper
  implementations remain with their tagged source.

See [Preview/Dev publication](PREVIEW_RELEASING.md) for the complete current
handoff. These source/tooling choices do not qualify an APK or remove a channel
gate; retain exact-source checks and record each companion's merge/CI state.

For this routing-only migration, the Preview #533 and Dev #2 companions link
the canonical runbook. Canonical channel command examples and convergence notes
apply to the new source tree; copying them into historical build helpers would
misdescribe older tags. No executable shared helper changes in this migration.
The historical files below remain authoritative for their tagged checkouts;
future changes to helpers still used on both sides retain the counterpart rule.

## Ownership

| Documentation | Authority | Other repository |
| --- | --- | --- |
| Stable releases and distribution status | Stable `docs/RELEASING.md`, Stable release pages and their distribution evidence | Link to Stable; do not claim that Preview publication updates Stable, F-Droid or Zapstore. |
| Preview/Dev releases and planned work | Canonical `preview` source/docs and issues; separate Preview/Dev release feeds | Preserve channel publication records and historical release procedures; keep Stable delivery distinct. |
| Build storage, operator setup and counterpart rules | Shared files below, maintained together | Keep complete synchronized local copies so a checked-out release remains usable. |
| Feature behavior | Canonical `preview` owns upcoming changes; Stable `main` owns approved promotions | Promote tested changes between branches, with explicit approval; preserve historical source and channel/version differences. |
| Historical qualification, proposals and decisions | The dated source record | Link to its immutable source or retained record; do not rewrite it as current acceptance. |

## Counterpart review

1. Inspect the counterpart's current branch before changing shared mechanics.
2. Port applicable changes in a linked companion PR, keeping shared helpers
   identical. Run relevant checks in both repositories.
3. Record each companion and a concrete reason for any intentional difference.
   A pending app promotion does not replace a tooling port that already applies.
4. Report each PR's CI and merge status separately. Preserve channel-specific
   source, signing, model and publication requirements.

The following operator files are shared verbatim:

- `tool/ci_changes.py`
- `tool/ci_changes_test.py`
- `tool/review_chess_upstream.py`
- `tool/review_chess_upstream_test.py`
- `docs/CHESS_UPSTREAM_REVIEW.md`
- `tool/requirements-release-test.txt`
- `tool/setup_release_tests.py`
- `tool/release_test_preflight.py`
- `tool/release_test_setup_test.py`
- `tool/android_release_ui.py`
- `tool/hardening/android_release/FastDump.java`
- `docs/RELEASE_TEST_SETUP.md`
- `tool/pgn_android_manifest_test.py`
- `tool/build_workspace.py`
- `tool/build_workspace_test.py`
- `docs/BUILD_WORKSPACE.md`
- `docs/SHARED_BUILD_PROCESS.md`

Compare these files before submitting a change. Apply common safeguards to the
existing wrappers; do not replace a channel's wrapper with another channel's.
Both CI suites discover the shared Python tests through `*_test.py`.

The shared PGN manifest regression covers the in-app-only PGN policy in Stable 2.7 and current Preview; earlier Stable 2.6 retains its older routing. It runs through normal Python test discovery.

## Lichess source tracking

Follow the [offline-core provenance inventory](../lib/src/lichess/UPSTREAM.md)
when copying, porting or syncing Lichess code. Review upstream changes alongside
the channel's dependency audit and retain dated taken/declined decisions. Port
applicable shared fixes with linked companion PRs; document inventory differences
while feature promotions are pending. This does not change channel release gates.

## Documentation paths and promotion sync

Before freezing a promotion, compare every affected feature page with its
counterpart. Synchronize current behavior, storage/recovery contracts, architecture,
credits and limits in both repositories. Retain separate channel identities,
Dev-only behavior and artifact-specific qualification. After publication, update
release-status wording and link the actual release evidence in both copies.

Stable groups localization docs and older verification records in subfolders and
names its continuation guide `ELECTRONIC_BOARD_CONTINUATION.md`. Preview keeps
its existing paths. These layout differences are intentional; retain forwarding
stubs and public anchors, and adjust links when copying shared content.

Repository homepage/topics were deferred outside the earlier cleanup scope,
not rejected as a project policy. They remain optional and unchanged.

Stable retains its dependency/security, canonical F-Droid and Zapstore gates.
Preview retains full exact-source qualification; Dev retains its lighter
procedure and separate identity. For the 2.6 board policy, Chessnut and Grand
Kingdom are supported while Pegasus is withdrawn; this does not retroactively
change older published APKs. Automatic diagnostics remain Dev-only. Preserve
channel identities and fail-closed packaging checks when synchronizing tooling.

## CI dependency rate limits

Gradle-resolving CI jobs restore the existing pinned setup-java action’s Gradle cache, keyed by Android build scripts/wrapper and the Pub lockfile. Cache reuse does not change dependency versions, source guards or independent reproduction. The shared `tool/run_ci_gradle.py` retries only a failed Gradle dependency-resolution section containing HTTP429, at most three identical commands with30/60-second delays. Successful commands and compile/source/security failures are not retried. Per-attempt logs and exit status remain release/audit evidence. No mirror, lock refresh, signing change or app promotion is added. The cold-cache first run still depends on upstream availability.

## Documentation-only CI

PRs and main pushes that change only `README.md`, `CONTRIBUTING.md`,
`SECURITY.md`, `PRIVACY.md`, `REPRODUCIBLE_BUILDS.md`, `MODEL_PROVENANCE.md`
or Markdown beneath `docs/` run the existing documentation-link checks and the
CI routing tests, without installing Flutter or resolving Android dependencies.
`AGENTS.md`, images, store metadata, app assets, tooling, workflows and unknown
paths retain full checks. In particular, `THIRD_PARTY_NOTICES.md` is bundled in
the APK and is not treated as documentation-only. Any allowlisted document or
directory referenced by the app manifest also retains full checks.

The shared classifier reads the complete Git diff, including deletions and both
sides of renames. Symlinks/executable files, empty or unavailable comparisons,
unexpected merge parents and malformed events cannot enable the fast path.
PRs compare the validated merge commit to its base; multi-commit pushes fetch a
missing comparison commit when necessary. Manual workflows always run full
checks, including each channel's existing release jobs when requested.

The existing `test` status remains an always-run gate: documentation failures,
classification-job failures and required app-test failures/cancellations cannot
turn into a green check merely because another job was skipped. Stable retains
its separate dependency audit for every non-documentation run. No release or
publication gate is removed, and Android APK builds remain manual-only.

## Android dependency cache

Checks calls the reusable `Android dependency cache` workflow before release
Maven auditing or APK building. One warmer resolves release artifacts and saves
the cache only on success. Consumers wait for that job and restore read-only.
GitHub scopes PR caches to the PR merge ref, so they cannot overwrite main's
cache; main produces the cache reusable by future branches. A read-only PR
warmup previously discarded its downloads and ran concurrently with consumers.
The single writer and explicit job dependencies prevent that cold-download race.

The fingerprint covers Android build scripts, Gradle properties/wrapper, the Pub
lockfile, Flutter pin and shared warming script. Cache eviction or a new
fingerprint still requires a cold download; the existing bounded HTTP429 retries
retain diagnostics and fail when exhausted. A cache is an optimization, never a
release/security gate or proof of reproducibility. If warming fails, inspect its
logs and rerun it on `main` after upstream recovers. Canonical APK builds remain
manual and pinned to the exact reviewed source; independent reproduction and
all channel-specific publication checks still apply. No Maven mirror or version
refresh is introduced.

See [GitHub cache scope](https://docs.github.com/en/actions/reference/workflows-and-actions/dependency-caching#restrictions-for-accessing-a-cache).
