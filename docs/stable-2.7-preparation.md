# Stable 2.7 promotion readiness

> **Published outcome, December 5, 2026:** Stable 2.7.0 / code 85 is released from `c9888f94378178f9b03c4708252b6065c010cbb8`. See [qualification and actual distribution](release-notes/v2.7.0-verification.md). The earlier preparation and unperformed-gate statements below are historical snapshots; they do not describe the final release state.

## Historical preparation snapshot

Preparation snapshot, **December 5, 2026**. Candidate **2.7.0 / code 85** on
`codex/stable-2.7-promotion`, based on Stable main
`892c638ce36a8bcf3e2000704876315cf1db6ece`. Published Stable remains
**2.6.0 / code 84**. **Do not merge, tag or publish this preparation.**

This is a readiness report, not a qualification receipt. The authoritative
[Stable release procedure](RELEASING.md) remains the release gate.

## Owner documentation review — December 5, 2026

**Current scope:** the code and review APK preparation are complete. Only the
owner's documentation review remains in this preparation task. Standard release
tests and qualification will run as part of the normal, separately authorized
build and publish cycle. No merge or publication is authorized here.

The review APK from `429c2945fa3244c7b3fc4418d02216e3b3a4da20` passed the
canonical Linux build, independent F-Droid reproduction/scans and combined gate.
Both unsigned outputs have SHA-256
`458a27809aee8757a61e4fe6231418d3ba3de64ef908b70345ac79cc6e4d0354`.
The signed review APK has SHA-256
`66dab7b1bcad35aeaa5a731b7f209b84e72f5ff45b918576fd1d0a021af8a816`.
Three canonical upgrade fixtures and an actual production-signed Stable 2.6 →
2.7 installation passed on the owned ARM64 emulator, preserving saved games,
preferences and unopened archives. The [promotion PR](https://github.com/Dash1971/maia-chess-android/pull/122)
records CI, artifact provenance and cleanup. The original snapshot below retains
its historical scope; its unperformed-build/upgrade statements describe the
earlier preparation, not the current review APK. No additional test results are
claimed by this documentation update.

The owner's edited Pages copy has been reconciled into release notes, README,
user guide and both store descriptions. Credits now identify copied/adapted
Lichess Mobile GPL-3.0 source, Open Board Scanner and Open Brilly Finder. Store
wording is shortened; release-facing candidate wording is removed without
claiming a public 2.7 download. Public legacy README anchors are preserved. In-app About-credit clarity is
tracked separately for 2.8 in [Preview #413](https://github.com/Dash1971/maia-chess-android-preview/issues/413).

## Selected Preview source

- Starting publication: [Preview v2.7.0-beta.9](https://github.com/Dash1971/maia-chess-android-preview/releases/tag/v2.7.0-beta.9), exact APK/app source
  `c601bafb8cb0b53ab2dab6057b94a92744d41b0b`.
- Inspected subsequent main commits: `93e3c84a` merges release PR #408;
  `763aaae3` records publication, behavior and cleanup; `249c7fb3` merges #409.
  No subsequent runtime, native, dependency or app-test changes are present.
- Select **the published source**, rather than introducing publication-status
  commits as app changes. Later publication receipts are linked as evidence.
  No unmerged Preview feature branch is selected.
- Carry runtime, native sources, bundled classifier/scanner, dependency lock,
  renderer and canonical tests together. The application delta is the reviewed
  2.7 promotion, not a series of parallel Stable feature fixes.
- [Published Preview qualification](https://github.com/Dash1971/maia-chess-android-preview/blob/249c7fb3/docs/releases/preview-2.7.0-beta.9.md)
  records Linux reproduction, real 79M native checks, signed beta.8 upgrade,
  saved-game fixtures and installed feature flows. It is historical context;
  it does **not** qualify this differently packaged Stable source.

## Stable boundaries

Retain unflavored `com.dash1971.maia_chess`, Mobile Maia name, blue launcher,
existing signing configuration/certificate, universal armeabi-v7a/arm64-v8a/x86_64,
and exact 79M model hash
`3454b03ae78baa64a87b345fdb1a457265d912caec531039b074f07eda0d8010`.
No Preview/Dev flavor, 5M shortcut or development signer is adopted. Android
Gradle identity/signing/model configuration and launcher resources remain those
of Stable main. Native inference qualification permits only Stable packaging
and requires the full 79M numerical references.

Preserve the canonical Linux wrapper, committed-source/Fastlane gate, reviewed
Gradle pin, dependency/OSV audit, F-Droid recipe/scanners/independent reproduction,
exact-source qualification, established signer, signed-upgrade/native checks,
public-download verification and mandatory Zapstore follow-up. The current CI
Gradle cache and bounded HTTP429 retries from merged Stable #121 are retained.
No F-Droid canonical recipe, store submission or repository permission changes
are made by preparation.

Grand Kingdom remains supported with **passed user acceptance**, standard setup,
assisted promotion, session motor guards and phone recovery. Chessnut Air/Go
are tested; Pro remains supported with further hardware testing welcome.
Pegasus stays withdrawn. Automatic detailed diagnostics remain Dev-only.

## Behavior and documentation

The [decision register](LICHESS_DIFFERENCES.md) is required reading. Preserve
D01 holds/endpoint reveal, fixed analysis panes, dual Maia, sampling/expected-score
semantics, filtered artwork, offline behavior and current hardware policy.
Carry the explicit later decisions, including D61 best-effort ordinary exits,
D62 Lichess focus handling, D63/D67 memory-only Analysis, D64 played-line protection,
D65 unknown-format preservation, D66 resource limits and D68 PGN decoding.
The scanner's [Stable inclusion decision](decisions/2026-11-30-board-scanner-stable.md)
accepts its disclosed training basis; an earlier experimental label or missing
physical benchmark is not a newly invented approval gate.

[Fresh dependency/upstream review](dependency-review-2.7.0.md), README/user guide, feature/storage/architecture references, upstream inventory,
credits/privacy/model notices, release notes, Fastlane code-85 changelog and
Zapstore Markdown describe the same candidate. Download URLs continue to point
to the actually published Stable release. Existing public anchors and Stable's
localization/continuation paths are preserved. Preview qualification and original
proposal measurements remain dated evidence, not current Stable acceptance.

[Screenshot provenance](screenshots/20261205_stable_2_7_provenance.md) identifies
current host-widget captures and their synthetic-data limits. Host renders do
not establish Android APK, engine, physical-board or camera acceptance.

## Open Stable PR overlap audit

All **19** open Stable PRs were inspected on December 5, including their head/base,
description and changed paths, against the selected Preview source. None was merged, rebased or replayed as a patch series. At the owner's subsequent request to clean up PRs, all 19 original PRs were closed as superseded or unnecessary standalone work. The promotion is the only open Stable PR. Original branch heads are preserved at non-release archive tags. Disposition:

| Stable PR | Overlap and promotion treatment |
| --- | --- |
| [#97](https://github.com/Dash1971/maia-chess-android/pull/97) | Stockfish output-race package upgrade and exact NNUE guard are already in beta.9. Carry Preview lock/notices/guard; supersede duplicate draft after promotion review. |
| [#102](https://github.com/Dash1971/maia-chess-android/pull/102) | Ten-language scrub is followed by newer Preview terminology work. Carry latest catalogs/generated code/references, adjusting Stable documentation paths; do not replay older ARBs over them. |
| [#103](https://github.com/Dash1971/maia-chess-android/pull/103) | Carry the completed Preview provenance inventory, not its earlier empty bootstrap inventory. Adopt the additive Stable release-sync rules without replacing Stable gates. |
| [#104](https://github.com/Dash1971/maia-chess-android/pull/104) | Superseded Korean guidance correction is represented in the newer terminology guide. Preserve its historical meaning; no replay. |
| [#105](https://github.com/Dash1971/maia-chess-android/pull/105) | Carry the current register through D68 and its later supersessions, not the older D01–D58 draft. Make it required reading in Stable AGENTS/index. |
| [#106](https://github.com/Dash1971/maia-chess-android/pull/106) | Closed: retain the automatic review already published in Preview under D49, preserving current Stable cache/retry mechanics. Its extra Stable-only fresh-receipt qualification gate is excluded from 2.7 and can be revisited later. |
| [#107](https://github.com/Dash1971/maia-chess-android/pull/107) | Preview already carries US English app/native/test changes. Apply current feature docs; retain public legacy-spelling anchors and dated source quotations. Stable-only process prose is reviewed separately. |
| [#108](https://github.com/Dash1971/maia-chess-android/pull/108) | Closed as superseded: independent legal-EP fixture/generator and the 2.7 test that reads the new value are carried together. Stable 2.6 does not consume the added field; no separate tooling merge is needed. |
| [#110](https://github.com/Dash1971/maia-chess-android/pull/110) | Offline mapped terminology-refresh tool/tests are already in beta.9; carry the shared helper exactly. Stable keeps its localization layout. |
| [#111](https://github.com/Dash1971/maia-chess-android/pull/111) | Newer Preview catalogs, pruned APIs and dated coverage CSV supersede this Stable app draft. Keep snapshot status; no new per-release CSV obligation. |
| [#112](https://github.com/Dash1971/maia-chess-android/pull/112) | Shared clipboard helper is already in Preview's current PGN/editor/Review paths. Carry current call sites; do not restore old tree paths. |
| [#113](https://github.com/Dash1971/maia-chess-android/pull/113) | Unused Maia review helper is already absent in beta.9. No replay. |
| [#114](https://github.com/Dash1971/maia-chess-android/pull/114) | Unused classifier forwarding API is already absent; current benchmark uses the surviving worker API. No replay. |
| [#115](https://github.com/Dash1971/maia-chess-android/pull/115) | D59 e-board threefold decision is in the current register and implementation. Do not overwrite newer wording with the historical standalone decision patch. |
| [#116](https://github.com/Dash1971/maia-chess-android/pull/116) | Preview has later canonical test consolidation and native tree/clock/controller coverage. Carry it as a whole; avoid reintroducing tests of retired Stable implementation. |
| [#117](https://github.com/Dash1971/maia-chess-android/pull/117) | D15 complete-only classification replacement and D60 saved-clock decisions are already carried; current startup is additionally superseded by Home-first policy. |
| [#118](https://github.com/Dash1971/maia-chess-android/pull/118) | Preview's current board/PGN fixtures and canonical survivors supersede the Stable 2.6-specific consolidation. Do not replay old exporter assertions against removed code. |
| [#119](https://github.com/Dash1971/maia-chess-android/pull/119) | D61 has an explicit December 5 supersession. Carry current best-effort ordinary Home/Back policy; do not reintroduce the earlier Home save-success gate. |
| [#120](https://github.com/Dash1971/maia-chess-android/pull/120) | Adopt canonical PGN/clock comparison with the promoted native recorded-path/result semantics. Preserve Stable's legacy-data checks and update the existing verifier for Home → Recent reopening. |

Closed after overlap/review: #97, #102-#108, #110-#119.
#120 was initially retained for current Stable use, then closed after the final review confirmed that its complete helper, call sites and both regression files are already carried in #122. No separate tooling merge remains necessary for this promotion. No merges were performed.
The shared verification/documentation companion is
[Preview #412](https://github.com/Dash1971/maia-chess-android-preview/pull/412),
head `d8f216f60fa05a25d726b30446603e4c4f6717db`. It is **draft and unmerged**,
separate from this [Stable promotion #122](https://github.com/Dash1971/maia-chess-android/pull/122),
also draft/unmerged. All 15 declared shared operator files are byte-identical.
The remaining Stable-only audit/source/qualification/signing helpers have no
Preview counterpart because they enforce Stable's distinct distribution gates.
Common upgrade semantics/UI helpers are aligned; Stable retains its existing
optional legacy-variation fixture checks. No source change applies to Preview
for Stable's renderer allowlist pin or unflavored packaging regression.

## Genuine release blockers

No new app defect has been demonstrated by preparation checks. The following are
real **publication blockers**, not permission to waive gates:

1. Promotion review and approval to merge are outstanding. The source is not frozen.
2. Fresh exact-source Stable CI/security/Maven advisory evidence and final upstream
   inventory review must pass on the eventual frozen commit.
3. Canonical GitHub Linux APK and independent canonical F-Droid Linux build/scans
   must pass and match byte for byte; packaging/model/permissions/ABI/alignment
   checks must pass before the established host signs that artifact.
4. Real full-79M native tests, changed-feature/flow checks and signed **Stable 2.6 →
   2.7** upgrade/data preservation remain unperformed. Preview-to-Stable installs
   have different app IDs and cannot establish that compatibility. The updated
   verifier's unit checks do not constitute installed upgrade qualification.
5. Combined qualification, public GitHub download, Zapstore media/listing/advertised
   download and F-Droid detection/request/build/catalog checks await a separately
   authorized publication. Cleanup follows actual operations under the release guide.

Before the first tooling run passed, Stable's dependency-audit allowlist still
expected Chessground 10.1.1; preparation updates that exact pin to the reviewed
11.1.0 source and retains asset/source/license corruption regressions. Broken
cross-channel documentation links were also repaired. Original failures are
retained in task evidence, never reassigned to later source.

## Deferred bugs and enhancements

These remain visible and separate from release qualification:

- [#405](https://github.com/Dash1971/maia-chess-android-preview/issues/405): owner-reviewed minor items, explicitly no showstopper. Resumed first moves without increment and running root clocks after takeback match the cited Lichess flow; no upstream change is invented. Empty Incomplete entries, a no-op Make main line action on protected Review and premove-penalty claim-dialog timing remain disclosed. Engine-off stopping analysis is expected; Run remains available.
- [#406](https://github.com/Dash1971/maia-chess-android-preview/issues/406): movetext-only imported results can display Completed instead of the result. Bounded bug, explicitly deferred by #394.
- [#407](https://github.com/Dash1971/maia-chess-android-preview/issues/407): semicolon explanations survive raw import but can be lost during serializer-based edited save/export. **Known content-preservation limitation**, explicitly deferred by #394; ordinary brace-comment coverage is not a pass for this case.
- [#367](https://github.com/Dash1971/maia-chess-android-preview/issues/367): existing Chessnut king-first castling false-alert report; source path identified, hardware trace/automated reproduction still pending. Not claimed fixed or physically reaccepted.
- [#395](https://github.com/Dash1971/maia-chess-android-preview/issues/395): Stockfish history-aware requests/cache identity remain a separate enhancement; repetition-aware evaluation is limited, without changing gameplay adjudication.
- [#320](https://github.com/Dash1971/maia-chess-android-preview/issues/320): remove the temporary PGN framing adapter only after a released upstream API passes existing cases. [#77](https://github.com/Dash1971/maia-chess-android-preview/issues/77) owns explicit legacy-reader retirement decisions.
- [#410](https://github.com/Dash1971/maia-chess-android-preview/issues/410) reimported native-game result colors, Opening Trainer, hints, book labels, RTL languages, GPU/style work and broader engine settings are future enhancements. No implementation is included here.
- D52 retains ARM32 for 2.7. D53 excludes mistake practice; D54 declines extra visibility controls. The #324 reduction targets and plugin refactors do not become release gates without a concrete defect/approved scope change.

Physical camera/OEM behavior, broad photo accuracy, Pixel latency/peak memory and
native-speaker certification remain measurement limits. Do not relabel unperformed
checks as passed or reopen Grand Kingdom's completed user acceptance.

## Preparation verification and storage

- Analyzer: passed on promoted app source.
- Full canonical Flutter host suite: **3,072 passed, one existing skip**.
- Initial Stable Python verification suite: **223 passed**; after removing the extra gate, the relevant final suite result is recorded in the PR; Preview companion suite: **167 passed**.
- Localization/terminology: **543 messages in ten catalogs**; artwork, Gradle pin, Fastlane source and Zapstore conversion checks pass.
- Expanded existing corpora: **3,000 chess positions** and **512 variation trees, four round trips each**, pass.
- Stable identity/Home/appearance capture checks: **85 passed**. Host rendering environment failures remain separate diagnostics.
- Final PR CI, source-bound review and checked cleanup receipts are recorded below.
- No release APK build, signing, tag or store publication is performed in this task.

Mac starting free space: approximately **37 GiB**. Budget: at most **3 GiB** for
host tests, pinned operator environment and captures, plus **10 GiB reserve**.
Reuse the existing shared Flutter 3.47.8 installation and caches.
One checked task-owned scratch directory holds disposable output; compact
evidence is separate. No emulator, signing material, SDK copy or full model archive
is created. Final checked cleanup must remove task-owned intermediates/scratch,
retain diagnostic hashes/results and record before/after space before handoff.

## Source comparison and CI receipts

The source-count table below records the initial promotion at `27a3d467`, before the later review removed the proposed extra Stable qualification wiring. It is a dated measurement, not a claim that those removed lines remain.

Every application Dart blob matches the selected published Preview source except
the Stable name/source URL substitutions in `lib/main.dart` and `lib/src/play.dart`.
The complete dependency lock and vendored renderer match Preview. Stable Gradle
identity/signing/model configuration, blue launcher, 79M pointer/verification,
F-Droid review copy and Zapstore publication procedure match Stable main.
The native-reference entry point is deliberately adapted to accept only Stable
packaging while retaining full 79M numerical checks.

The inherited generated Freezed files retain three whitespace-only lines exactly
as shipped in Preview. All other changed-file whitespace checks pass; these
generator-output lines are not a new runtime/source modification.

Tracked source line counts, including comments/blanks and all test/helper costs:

| Category | Stable base | Promotion | Delta |
| --- | ---: | ---: | ---: |
| Application Dart | 24,482 | 32,913 | +8,431 |
| Copied/adapted Lichess Dart, including generated | 0 | 1,540 | +1,540 |
| Generated localization Dart | 19,920 | 22,957 | +3,037 |
| Vendored renderer Dart | 7,134 | 7,367 | +233 |
| Dart tests and fixtures | 35,636 | 52,801 | +17,165 |
| Native source and tests | 2,615 | 3,696 | +1,081 |
| Tooling source | 7,288 | 9,146 | +1,858 |

This is a feature promotion, **not a net source-reduction or APK-size claim**.
Models/assets/docs/locks are excluded from these source-line categories.
The maintained-Markdown review inventory covers 151 paths, preserving original
dated records and public anchors. New current guidance is linked from the index.

The source-bound chess review at preparation commit
`27a3d467a921fb5aabebf380b1970d2a62c6cc9a` is **REVIEWED**: Chessground 11.1.0
and dartchess 0.15.0 are current. The final metadata follow-up changes none of
its four hashed source inputs; the final frozen source still requires its automatic build review and complete Stable dependency/security review. No extra Stable-only 24-hour chess-receipt qualification gate is introduced. See [dependency review](dependency-review-2.7.0.md).

- Stable preparation [initial CI](https://github.com/Dash1971/maia-chess-android/actions/runs/47485885991)
  checks the initial PR source. Final head checks and their exact source belong
  in [PR #122](https://github.com/Dash1971/maia-chess-android/pull/122); an earlier
  run is never reassigned to a later commit.
- Preview companion [CI](https://github.com/Dash1971/maia-chess-android-preview/actions/runs/47486053481)
  independently checks its own head. Neither PR is merged. These ordinary PR
  jobs do not perform signed upgrade or release APK qualification.

## Tooling PRs in simple language

| PR | What it does | Proposed timing, after review and approval |
| --- | --- | --- |
| #103 (closed) | Its old empty code inventory is replaced by the complete inventory in #122. | No separate merge. |
| #106 (closed) | Preview's existing automatic version check comes with #122; the additional Stable gate is deferred. | No separate merge for 2.7. |
| #108 (closed) | Adds expected en passant test data used by the new 2.7 rules test. Stable 2.6 does not use it. | Already included with its consumer in #122; no separate merge. |
| #110 (closed) | The existing Preview helper comes with #122. More translation-refresh work can wait. | No separate merge; revisit later when needed. |
| #120 (closed) | Avoids false upgrade failures when PGN formatting changes but the game and clocks stay the same. | Complete fix and regressions already included in #122; no separate merge. |

No PR was merged. All five former tooling PRs are closed; the applicable changes are already in #122.

## Current CI limitation

The initial Stable dependency job exhausted its three bounded attempts on Maven HTTP 429 while resolving Kotlin build dependencies. OSV did not run in that attempt, so there is no clean advisory result from it. The original failure/artifact is retained. A later run resolved dependencies but exposed the Pub-version checker bug described below. After the fix, [run 47487686860](https://github.com/Dash1971/maia-chess-android/actions/runs/47487686860) passes the dependency audit on `3282023807a3fa5243601d495cd4a74772d47019`; its separate host tests and any later source head must pass independently. Persistent rate limiting would remain a release-readiness blocker. Do not change repositories, package pins or retry guards merely to obtain a green result.

## Preparation cleanup

Task-owned host-test and PDF intermediates are removed with the checked cleanup command before handoff. The final cleanup receipt and final-head CI status are linked from PR #122. The review PDF is a requested deliverable retained separately from disposable output; it is not added to app source or a release package.

PR #108 classification was corrected after inspecting its consumer: the test data is shared, but the additional legal-EP expectation is used only by the promoted rules test. The check runs in the existing automated chess suite, not during play.

## Claude review - December 5

The first comments were on #103, #106, #110 and #120. The later [promotion review](https://github.com/Dash1971/maia-chess-android/pull/122#issuecomment-7433165058) independently confirms the beta.9 app comparison and identifies the same Pub-version audit bug fixed here. #103's empty inventory is superseded by the promoted inventory. #110 needs no separate merge because its already published Preview helper is carried with the app; further maintenance work waits. #120 is a justified current verifier fix, including the observed redundant clock-fraction zeros. #106 requires a distinction: D49 explicitly requires automatic chess-version review, already shipped in Preview, so that behavior remains. Its extra Stable-only 24-hour chess-receipt qualification gate is not adopted for 2.7. The existing Stable operator attestation/security/reproduction gates remain unchanged. #103/#106/#110 are closed with those reasons. The later review also confirms #120 is already fully carried; it is now closed. Earlier Preview data-transplant checks (31 games) and in-place Preview upgrade checks (33 games) are relevant supporting evidence, as recorded in that review, but do not replace the final signed Stable-to-Stable upgrade check.

## Branch cleanup and audit correction

At the owner's request, 21 old remote Stable branches were retired after each original head was verified at a non-release `archive/stable-...-20261205` tag. Stable now has two remote branches: `main` and the promotion branch. No local branch/worktree, existing tag, source history, key or release was deleted; no release was published.

The later CI run reached the audit and found a checker bug: fixed Pub version `visibility_detector 0.4.0+2` was incorrectly treated as a Maven-style dynamic version. The fix accepts Pub semantic-version build metadata unchanged while retaining rejection of dynamic Maven selectors, ranges and malformed Pub versions. Existing audit tests now cover both boundaries. A local audit using the actual CI Maven graph and complete promoted lockfile passes all **198 packages**, with no returned advisory findings. The old failed run remains failed; the new full-SHA CI run must pass independently. Preview has no corresponding full Maven/OSV audit tool, so no port of this Stable-only checker applies.
