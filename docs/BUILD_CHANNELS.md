# Build channels and promotion status

Stable **2.8.0 / code 87** is published on GitHub and Zapstore. F-Droid catalog
publication follows its separate upstream process. Channels retain separate
packages and publication records.

| Channel | Published release | Package / model | Source policy |
| --- | --- | --- | --- |
| Stable | [Published Stable releases](https://github.com/Dash1971/maia-chess-android/releases/latest) | `com.dash1971.maia_chess`, blue icon, 79M | 2.8.0 / code 87; full Stable release procedure. |
| Preview | [2.9.0-beta.1 / code 2901](https://github.com/Dash1971/maia-chess-android-preview/releases/tag/v2.9.0-beta.1) | Gold icon; 79M | Canonical `preview` source; this release feed retains Preview versions and release history. |
| Dev | [Dev releases](https://github.com/Dash1971/maia-chess-android-preview-dev/releases) | `com.dash1971.maia_chess.preview.dev`, red icon, 5M | Canonical repository's `preview` source, separate Dev procedure; automatic detailed diagnostics remain Dev-only. |

## Repository and branch ownership

[The canonical repository](https://github.com/Dash1971/maia-chess-android) owns
source, current documentation, issues and PRs for every channel. Development
targets its `preview` branch; Stable `main` receives tested Preview changes after
promotion approval. The separate Preview repository retains Preview build
releases and historical source/discussions, rather than a second development
stream. Existing app identities, signing, data separation, release gates and
Obtainium/download URLs stay in place. Branch/build/publication consolidation
and its validation are tracked in [#139](https://github.com/Dash1971/maia-chess-android/issues/139).
The branch name does not select Android packaging: the unflavored build is
Stable. Use [explicit channel inputs](CHANNEL_BUILDS.md) and the
[canonical Preview/Dev release flow](PREVIEW_RELEASING.md). The 2.9 development
cycle begins with Preview; Stable promotion/publication is a later owner-approved
milestone. ARM-only Stable builds are outside this migration.

## Preview 2.9.0-beta.1 — December 13, 2026

[Preview 2.9.0-beta.1 / code 2901](https://github.com/Dash1971/maia-chess-android-preview/releases/tag/v2.9.0-beta.1)
is published from canonical source `9c609b9049142afca71f1b53f7118b5db9afe9ca`.
The actual public APK, original signer/model and matching independent Linux
payloads are verified. Signed upgrade preserved 34 records, nondefault settings
and the unfinished archive. Real gameplay/restart/analysis, single-game and
35-game Save/Share, and all three scanner images passed on ARM64.

The required native Flutter suite passed 19 checks, including four 79M
references; scanner JVM checks passed 30. The two extra Java instrumentation
tests did not execute because of the runner conflict in
[#162](https://github.com/Dash1971/maia-chess-android/issues/162).
Affected physical ARM32 hardware remains unverified in #138. Temporary build,
APK/model and emulator output is retired on every task host; compact evidence
is retained. See the release's BUILD_VERIFICATION.json and UPSTREAM_REVIEW.md.
Stable remains 2.8.0; #139 stays open through the later approved 2.9 promotion.

## Stable 2.8.0 distribution — December 12, 2026

- [GitHub 2.8.0](https://github.com/Dash1971/maia-chess-android/releases/tag/v2.8.0): public; exact tag, original-signed upgrade, public APK/signature and independent F-Droid binary comparison verified.
- [Zapstore](https://zapstore.dev/apps/com.dash1971.maia_chess): 2.8.0 / code 87 publicly served. Signed app/release/asset events, approved Markdown, all seven screenshots and rendered website verified; the advertised APK matches GitHub.
- [F-Droid](https://f-droid.org/packages/com.dash1971.maia_chess/): official local detection finds 2.8.0 / code 87 / source `696ade1f` with unchanged inherited instructions. At 07:12 UTC its catalog served 2.7.1 / code 86; no relevant open update request was observed. Upstream request/build/catalog publication remains pending. The release operator owns the next status check; no scheduled background monitor is configured.

[Qualification, distribution and cleanup](release-notes/v2.8.0-verification.md). The seven approved Fastlane screenshots are committed in the immutable release source for F-Droid's normal update process.

## Stable 2.7.1 distribution — December 7, 2026

- [GitHub 2.7.1](https://github.com/Dash1971/maia-chess-android/releases/tag/v2.7.1): published; public download, signer/model checks and independent official F-Droid binary comparison passed.
- [Zapstore](https://zapstore.dev/apps/com.dash1971.maia_chess): 2.7.1 / code 86 publicly served; signed events, advertised download, original description and all six screenshots verified.
- [F-Droid](https://f-droid.org/packages/com.dash1971.maia_chess/): official local detection finds 2.7.1 / code 86 / source `18f8ca83` with unchanged inherited instructions. At 03:10 UTC its catalog served 2.6.0 / code 84; no relevant open update request was observed. Request/build/catalog publication remains pending upstream. The release operator owns follow-up; no background monitor is configured.

[Qualification, distribution and cleanup](release-notes/v2.7.1-verification.md). The six selected Fastlane screenshots are included in the immutable 2.7.1 source for F-Droid's normal update process.

## Stable 2.7.0 distribution — December 5, 2026

- [GitHub 2.7.0](https://github.com/Dash1971/maia-chess-android/releases/tag/v2.7.0): published; actual public APK and independent official F-Droid binary comparison verified.
- [Zapstore](https://zapstore.dev/apps/com.dash1971.maia_chess): 2.7.0 published; signed events, actual advertised APK, approved text, six product screenshots and rendered website verified.
- [F-Droid](https://f-droid.org/packages/com.dash1971.maia_chess/): official local update detection finds 2.7.0 / code 85 / source c9888f94 with inherited instructions. At 10:40 UTC its catalog served 2.6.0 / code 84 and no update request was observed. Build/catalog publication remains pending upstream.

[Qualification, delivery limits and cleanup](release-notes/v2.7.0-verification.md). The revised Fastlane gallery is committed after publication; F-Droid’s normal automatic update still selects the original 2.7.0 release snapshot, which contains the initial gallery. The owner chose to leave the F-Droid submission unchanged; no manual correction was submitted. No published APK/tag is replaced.

## Stable 2.6.0 distribution — November 26, 2026

- [GitHub 2.6.0](https://github.com/Dash1971/maia-chess-android/releases/tag/v2.6.0): published; the public APK was downloaded and verified on two hosts.
- [Zapstore](https://zapstore.dev/apps/com.dash1971.maia_chess): 2.6.0 published; signed events, website, screenshots and advertised APK verified.
- [F-Droid](https://f-droid.org/packages/com.dash1971.maia_chess/): local official update detection finds code 84 and the published APK passes official binary comparison. The public catalog still lists 2.5.1 / code 83 at 07:20 UTC; upstream build/catalog publication is pending.

See the [qualification and distribution record](release-notes/v2.6.0-verification.md).

## Stable 2.7 promotion

Stable 2.7 promotes published [Preview beta.9](https://github.com/Dash1971/maia-chess-android-preview/releases/tag/v2.7.0-beta.9), app source `c601bafb8cb0b53ab2dab6057b94a92744d41b0b`, through [#122](https://github.com/Dash1971/maia-chess-android/pull/122) and final verification-driver corrections. Published Stable’s exact source is `c9888f94378178f9b03c4708252b6065c010cbb8`. [Preparation history](stable-2.7-preparation.md) preserves the original source selection, closed overlaps, review outcomes and deferred enhancements.

## Current source policy

Chessnut and Grand Kingdom are the only supported board families. Pegasus is
removed from every channel because initialization permission and downstream
redistribution remain unresolved. The [decision](decisions/2026-11-22-electronic-board-support.md)
distinguishes that concern from the GPL-licensed protocol reference. See the
[README table](../README.md#electronic-board-support) for hardware testing status.
Old Dev saves recover on the phone without reconnecting to the retired board.

Grand Kingdom is supported across Stable 2.6, Preview and Dev and has passed
user acceptance testing; see the
[acceptance record](ELECTRONIC_BOARD_GRAND_KINGDOM_26.md). Both source repositories use the same Dart and native policy for these channels, including
unflavored Stable. Unknown packaging channels remain closed. Shared Chessnut behavior, motor session guards and
channel restriction tests remain in place. Only Dev records automatic local
traces; Stable/Preview routine diagnostics remain bounded summaries.

The packages install side by side with separate app data. PGN collection
transfer now uses matching 5 MiB import/export limits and imports every game
into Recent games. It transfers games/annotations, not app settings or live
clock/motor session checkpoints. Recent games import saves every game, including single-game files; Analysis
Board offers a multi-game chooser. Stable 2.7 removes Android Open with/shared attachment intake; use the in-app PGN pickers.

## Release instructions

- [Stable release procedure](https://github.com/Dash1971/maia-chess-android/blob/main/docs/RELEASING.md): exact-source qualification, canonical F-Droid reproduction, signed upgrade checks and separate GitHub/F-Droid/Zapstore delivery status.
- [Preview/Dev release procedure](https://github.com/Dash1971/maia-chess-android-preview/blob/main/docs/RELEASING.md): preserve each channel's model, identity, native/upgrade checks and release gates.

Source promotion does not publish an APK. Stable publication requires its own
exact-source CI, independent Linux/F-Droid reproduction, signed-upgrade and
store checks. Earlier published APKs and tags are immutable.

## Saved analysis in Mobile Maia 2.6

Mobile Maia 2.6 includes PGN evaluations/markings, graph restoration,
initial-score-only recovery for compatible imports, and Include analysis in
existing export menus. It uses existing game records and preserves Stable's
identity, universal ABIs and 79M model. See [feature behavior](PGN_ANALYSIS.md)
and the dated [preparation record](stable-2.6-preparation.md).

## Historical channel records

[Dated channel and publication records](history/channel-publication-records.md)
retain the earlier sources, results and limits. Current Preview records belong in
[Preview's release directory](https://github.com/Dash1971/maia-chess-android-preview/tree/main/docs/releases).
Historical statements about retired board gates do not override current support.

<details>
<summary>Links to archived sections</summary>

<a id="opening-variety-promoted-in-stable-24"></a><a href="history/channel-publication-records.md#opening-variety-promoted-in-stable-24">Opening variety promoted in Stable 2.4</a><br>

<a id="beta14-baseline-for-stable-24"></a><a href="history/channel-publication-records.md#beta14-baseline-for-stable-24">Beta.14 baseline for Stable 2.4</a><br>

<a id="stable-24-promotion-boundary"></a><a href="history/channel-publication-records.md#stable-24-promotion-boundary">Stable 2.4 promotion boundary</a><br>

<a id="dev-limitations"></a><a href="history/channel-publication-records.md#dev-limitations">Dev limitations</a><br>

<a id="preview-240-beta1-publication-record"></a><a href="history/channel-publication-records.md#preview-240-beta1-publication-record">Preview 2.4.0-beta.1 publication record</a><br>

<a id="preview-240-beta2-publication-record"></a><a href="history/channel-publication-records.md#preview-240-beta2-publication-record">Preview 2.4.0-beta.2 publication record</a><br>

<a id="preview-240-beta3-publication-record"></a><a href="history/channel-publication-records.md#preview-240-beta3-publication-record">Preview 2.4.0-beta.3 publication record</a><br>

<a id="preview-240-beta4-publication-record"></a><a href="history/channel-publication-records.md#preview-240-beta4-publication-record">Preview 2.4.0-beta.4 publication record</a><br>

<a id="preview-240-beta5-publication-record"></a><a href="history/channel-publication-records.md#preview-240-beta5-publication-record">Preview 2.4.0-beta.5 publication record</a><br>

<a id="preview-240-beta6-publication-record"></a><a href="history/channel-publication-records.md#preview-240-beta6-publication-record">Preview 2.4.0-beta.6 publication record</a><br>

<a id="preview-240-beta7-publication-record"></a><a href="history/channel-publication-records.md#preview-240-beta7-publication-record">Preview 2.4.0-beta.7 publication record</a><br>

<a id="preview-240-beta8-publication-record"></a><a href="history/channel-publication-records.md#preview-240-beta8-publication-record">Preview 2.4.0-beta.8 publication record</a><br>

<a id="preview-240-beta9-publication-record"></a><a href="history/channel-publication-records.md#preview-240-beta9-publication-record">Preview 2.4.0-beta.9 publication record</a><br>

<a id="preview-240-beta10-publication-record"></a><a href="history/channel-publication-records.md#preview-240-beta10-publication-record">Preview 2.4.0-beta.10 publication record</a><br>

<a id="preview-240-beta11-publication-record"></a><a href="history/channel-publication-records.md#preview-240-beta11-publication-record">Preview 2.4.0-beta.11 publication record</a><br>

<a id="preview-240-beta12-publication-record"></a><a href="history/channel-publication-records.md#preview-240-beta12-publication-record">Preview 2.4.0-beta.12 publication record</a><br>

<a id="preview-240-beta13-publication-record"></a><a href="history/channel-publication-records.md#preview-240-beta13-publication-record">Preview 2.4.0-beta.13 publication record</a><br>

<a id="preview-240-beta14-publication-record"></a><a href="history/channel-publication-records.md#preview-240-beta14-publication-record">Preview 2.4.0-beta.14 publication record</a><br>

<a id="preview-240-beta15-publication-record"></a><a href="history/channel-publication-records.md#preview-240-beta15-publication-record">Preview 2.4.0-beta.15 publication record</a><br>

</details>
