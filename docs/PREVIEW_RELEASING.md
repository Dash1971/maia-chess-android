# Preview and Dev publication from canonical source

Source, issues, app PRs and current operator documentation live in this
repository. Develop on `preview`; distribute Preview and Dev through their
existing release repositories. Stable `main` remains a separately approved
promotion and follows [RELEASING.md](RELEASING.md), including F-Droid and store
gates. Migration [#139](https://github.com/Dash1971/maia-chess-android/issues/139)
stays open through successful **2.9 Stable** promotion, build and publication.
No ARM-only Stable work is part of that migration; it is tracked separately.

## Freeze and qualify Preview

1. Review/merge the selected app and tooling PRs into canonical `preview`.
   Resolve overlap before merging. Do not merge the old Preview app tree wholesale.
   Complete affected feature/operator documentation and release notes before
   freezing the full source SHA; a changed commit requires fresh exact-source
   qualification because its timestamp is a build input.
2. Recheck current security advisories and dependency updates, including
   sound_effect, file_picker, share_plus, url_launcher and wakelock_plus against
   Lichess's current pubspec/lockfile. Inspect upstream changes and record any
   reviewed upgrade/deferral. Run the existing dependency/advisory audit and
   source-bound chess review. A lockfile check does not perform this review.
3. Run the existing applicable app CI and manual **Checks** Android build on
   that exact canonical source. Select `preview` explicitly, set an unused
   prerelease name/code above the actual published baseline, and supply
   `expected_source_sha`. The wrapper's no-argument default remains Stable.
   Do not change committed Stable pubspec/Fastlane versions for Preview.

   ```sh
   gh workflow run checks.yml --repo Dash1971/maia-chess-android --ref preview \
     -f build_android=true -f channel=preview \
     -f channel_build_name=2.9.0-beta.2 -f channel_build_number=2902 \
     -f expected_source_sha=FULL_FROZEN_SHA
   ```

   Preview 2.9.0-beta.1 / 2901 is published from `9c609b90`. These inputs
   illustrate a possible next Preview, not a release assignment; always check
   whether they have already been published before reusing the example.
   Reproduce older artifacts from their immutable qualified source and inputs.
   Download the `unsigned-android-release-preview-<sha>` and
   `release-verification-preview-<sha>` artifacts and retain compact provenance.
   Record the CI run/artifact IDs and verify downloaded archives against their
   GitHub artifact digests. Check the actual APK report and Linux environment
   against the candidate source, channel, version and unsigned APK hash.
4. Independently build the same clean source on a separate Linux host using
   the pinned shared SDK/JDK/Flutter/Gradle environment and identical explicit
   channel/version inputs. Require matching unsigned APK SHA-256 values.
   Preserve source-date/native-build-ID and dependency/model/artwork guards.
5. Sign that verified Linux APK on the existing signing host without rebuilding
   or moving the key. Use the established Preview key/password/alias; verify
   with `tool/verify_release_apk.py --channel preview --require-signature`,
   explicit version/code and all three supported ABIs. Reconstruct the signed
   APK from the independent unsigned APK and require an exact signed hash match.
6. Check the exact signed APK on a task-owned ARM64 emulator/phone with the real
   79M model: gameplay, Maia/Stockfish analysis, saved-game/restart recovery,
   changed features and PGN Save/Share. Perform a signed in-place upgrade from
   the preceding published Preview, retaining seeded games/settings. Check
   actual filename/received bytes and round trips rather than a stale saved
   file. Native/scanner changes need their applicable real-model/native checks.
   Physical Bluetooth/LED/button/motor acceptance remains separate; unchanged
   approved board support is not relabeled experimental. If affected ARM32
   hardware is unavailable, record that specific coverage as pending rather
   than claiming an ARM64 emulator reproduced the ARM32 defect.

Use [CHANNEL_BUILDS.md](CHANNEL_BUILDS.md), [operator setup](RELEASE_TEST_SETUP.md)
and [disk/cleanup](BUILD_WORKSPACE.md) throughout. Preserve every required
channel gate from the historical procedure for its older tagged artifacts.

## Lighter Dev qualification

Dev is `com.dash1971.maia_chess.preview.dev`, red icon, ARM64 and the pinned 5M
model. Build once from canonical source with explicit `--channel dev`, a new
prerelease name ending `-dev`, new version code and `--arm64-only`. Sign on the
original Dev signing host/key documented in [CHANNEL_BUILDS.md](CHANNEL_BUILDS.md).
Do not substitute the local Mac's debug key or the production key.

Run relevant automated checks and changed-feature smoke on a suitable device,
including data-upgrade checks where affected. Dev does not acquire Preview's
second Linux build, real-79M/full suite, production signer, F-Droid/Zapstore or
post-publication re-download gates. Requesting a Preview release does not itself
publish a Dev snapshot; record which channel was requested.

## Stage and publish through the existing feed

Use the established release operator and existing authenticated GitHub client.
The proposed automatic publisher and its local sealed-report system are
**deferred** by the owner's December 13 decision. No new publisher workflow,
Actions write permission, workflow secret or signing-key migration is needed.
The canonical build workflow remains read-only.

1. Before assigning the candidate version, inspect the destination feed's
   published APK releases, selecting the newest by publication time rather than
   list position or tag spelling. Read its actual package/version code from its
   verification metadata or verified APK. Require the candidate code to be
   greater and the baseline in `tool/build_channels.json` to agree with the live
   release. Recheck immediately before publication; stale pins, unavailable
   metadata or a changed baseline block publication until resolved. A passing
   build's pinned minimum alone is insufficient.
2. Retain compact evidence outside source: full canonical source SHA; CI run and
   artifact IDs/digests; both actual unsigned APK hashes; signed APK, signer and
   model hashes; signature reconstruction; actual security, device, upgrade and
   PGN results. Tie results to the exact source and APK. Pending/failed checks
   remain pending/failed. Publish concise verification information without
   private host paths, raw logs or credentials; a declaration does not replace
   the underlying checks.
3. Use an explicit destination URL to push **only a new release tag** pointing
   to the frozen, qualified canonical commit into the appropriate release feed.
   Ensure the source objects and pinned LFS models are retrievable, and verify
   the remote tag resolves to that exact SHA. Never move an existing tag or
   rewrite the feed's historical `main`.

   Preview publishes only in `Dash1971/maia-chess-android-preview`; Dev only in
   `Dash1971/maia-chess-android-preview-dev`. Never push Preview/Dev/test tags
   into the canonical Stable repository. Preserve its active
   [no-prerelease-tag rule](https://github.com/Dash1971/maia-chess-android/rules/29406298)
   blocking `v*-*`, its
   [release-tag prefix rule](https://github.com/Dash1971/maia-chess-android/rules/29406297)
   blocking tags outside `v*`, and its frozen Preview-history archive branch.
   Do not bypass or test those rules by creating tags. They do not authorize a
   Stable release.
4. Create an unpublished **draft prerelease** through the existing operator
   client. Verify its existing tag, then upload the qualified signed APK,
   release notes, `SHA256SUMS.txt`, compact build verification and upstream
   review. Never replace a published release or its assets. Check every uploaded
   asset against the retained local bytes/hashes; check the tag, source SHA,
   package, version, model and established signer. For Preview, retain the full
   Linux/reproduction, signature and signed-device qualification from above.
5. Run one publication at a time per feed. Immediately before publishing,
   recheck the draft's notes, tag/source, asset inventory/hashes and live version
   baseline against the verified candidate. If anything changed, stop and
   repeat the affected verification. There is no new automatic finalizer or
   atomic lock against another operator's manual changes.
6. Publish that same verified draft as a **prerelease**, without marking it as
   the Stable/latest release. Use the explicit feed repository in every client
   command. Confirm the publication result. A failed staging step leaves a draft
   for inspection; do not silently move tags, overwrite artifacts or blindly
   retry an uncertain publication result.

This retains the established operator-led publication process and all channel
checks. Feed companions update routing documentation only. No workflow pin or
new report schema is required. Any future publisher is separate reviewed work
tracked in [#139](https://github.com/Dash1971/maia-chess-android/issues/139).

## Verify delivery and retire output

For Preview, download the public APK and compare its SHA-256, existing signer,
payloads and model with the qualified artifact. Verify the release links, source
tag and existing update-feed URLs. The owner checks the published Preview on
their phone; owner or Claude sign-off is not an added prepublication gate.
For Dev, successful publication/upload confirmation is sufficient; no public
APK re-download is required.

Immediately stop task-owned processes and use checked cleanup on every host,
including download/APK/model/intermediate/emulator copies. Retain
compact source/model/APK hashes, actual checks and cleanup receipts outside
source. Cleanup precedes any follow-up documentation PR. Update current channel
status and last-published version baselines afterwards; do not change the
published source tag or rebuild its APK. Stable 2.9 promotion/publication remains
a future separately approved milestone in #139.
