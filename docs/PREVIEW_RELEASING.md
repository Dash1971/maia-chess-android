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
     -f channel_build_name=2.9.0-beta.1 -f channel_build_number=2901 \
     -f expected_source_sha=FULL_FROZEN_SHA
   ```

   These version inputs describe the first 2.9 Preview preparation; always
   check whether they have already been published before reusing the example.
   Download the `unsigned-android-release-preview-<sha>` and
   `release-verification-preview-<sha>` artifacts and retain compact provenance.
   Also retain the exact raw ZIP of `channel-provenance-preview-<sha>` as
   `CI_PROVENANCE.zip`; verify its bytes against GitHub's artifact digest,
   without extracting/repacking it. It contains only APK verification, Linux
   environment and chess review JSON/text, not the full build log.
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

The release operator retains source/APK/model hashes and actual test outcomes in
compact evidence outside source. Prepare `CHANNEL_QUALIFICATION.json` with:

- `schema: 1`, channel, canonical source repository/full SHA, tag, version name
  and integer version code;
- established package, signer and model hashes; APK filename, SHA-256 and bytes;
- `checks`, each with `status: passed`, the full `source_commit` and exact
  `signed_apk_sha256`. Both channels need `automated_checks` and
  `changed_feature_smoke`. Preview additionally needs `canonical_linux_build`,
  `independent_linux_reproduction`, `signature_reconstruction`,
  `arm64_real_79m_smoke`, `signed_upgrade`, `pgn_save_share` and `security_review`;
- Preview's passing exact-source manual `ci_run_id`, official `ci_artifact_id`
  for the compact provenance ZIP, and matching `canonical_unsigned_sha256` /
  `independent_unsigned_sha256`;
- `additional_assets`, mapping every other public asset filename to its SHA-256,
  including release checksums, compact build verification, upstream review and
  Preview's exact `CI_PROVENANCE.zip`. The validator binds that ZIP to GitHub's
  official artifact ID/digest, run/source, actual unsigned APK hash, channel and
  version; matching operator declarations alone are insufficient.

The record binds operator evidence to the artifact; it does not perform or waive
the listed tests. Do not turn pending/failed checks into a passing record. Keep
private host paths, raw logs and credentials out of public assets.

1. Use the existing authenticated local release operator to push **only the new
   release tag**, pointing to the frozen canonical source, into the appropriate
   release-feed repository. Never force-push or move an existing tag, or change
   its historical `main`. Git must carry the referenced source objects and any
   required pinned LFS objects; verify the remote tag resolves to the exact SHA.
   Never push Preview/Dev/test tags into the canonical Stable repository. Its active
   [no-prerelease-tag rule](https://github.com/Dash1971/maia-chess-android/rules/29406298)
   blocks `v*-*`; the
   [release-tag prefix rule](https://github.com/Dash1971/maia-chess-android/rules/29406297)
   blocks tags outside `v*`, with no bypass actors. Preserve both rules and the
   frozen Preview-history archive branch; do not probe them by creating tags.
   These guards supplement, rather than authorize, a Stable release.
2. Create a **draft prerelease**, verify the tag, and upload the qualified signed
   APK, notes, `SHA256SUMS.txt`, compact verification/upstream review and
   `CHANNEL_QUALIFICATION.json`. Refuse an existing public release or asset
   replacement. Hash the exact local qualification JSON after all other asset
   hashes are filled in. Do not upload signing keys/passwords.
3. Run `tool/validate_channel_draft.py` **locally** in the clean frozen-source
   checkout, using the existing release operator's authenticated client. Supply
   the feed repository, draft ID, full source SHA, qualification JSON hash,
   checked task scratch, SDK and output path `CHANNEL_PUBLICATION.json`.
   Preview also supplies the actual canonical and independent unsigned APK paths:

   ```sh
   "$OPERATOR_PYTHON" tool/validate_channel_draft.py \
     --repository Dash1971/maia-chess-android-preview --release-id DRAFT_ID \
     --source-sha FULL_FROZEN_SHA --qualification-sha256 QUALIFICATION_HASH \
     --scratch "$TASK_BULK" --sdk-root "$ANDROID_HOME" \
     --canonical-unsigned-apk "$TASK_BULK/canonical-unsigned.apk" \
     --independent-unsigned-apk "$TASK_BULK/independent-unsigned.apk" \
     --output "$TASK_BULK/CHANNEL_PUBLICATION.json"
   ```

   This read-only operator command checks source ancestry/tag, actual CI
   provenance, live published version/code against pinned baselines, all required
   evidence and the actual signed APK. Preview's two unsigned files must match
   CI, payload comparison and independent signature reconstruction must pass.
   A stale baseline, lower/reused code or unavailable live metadata fails closed.
   Dev omits the two unsigned arguments and retains its lighter requirements.
4. Upload the resulting sealed `CHANNEL_PUBLICATION.json` as the **only** new
   asset after validation, and hash that exact file. Do not change the draft's
   notes, tag or previous assets afterwards. In the destination repository,
   manually dispatch **Publish qualified channel** with draft ID, source SHA,
   qualification SHA-256 and local validation SHA-256.
5. The destination's fixed, reviewed finalization code downloads the sealed
   record, checks its locally supplied hash, then rechecks draft metadata, every
   previous asset, tag/source and live published baseline. It refuses a public
   release or any mismatch and only publishes that existing draft as a prerelease.
   Per-repository serialization prevents competing dispatches from overtaking
   one another. A concurrent manual publication also invalidates the baseline.

The caller must pin the shared workflow to the **actual merged canonical
commit**, after it reaches `preview`, before the feed caller merges. Do not pin
an unmerged stacked-branch candidate. The workflow executes no code from the
supplied app-source commit and checks out no source in its write-token job.

Only the destination repository's short-lived `GITHUB_TOKEN` is used in Actions,
with `contents: write` for the existing finalization job. GitHub's read-only
workflow token could not read an empty private draft in the December 13 probe;
full validation therefore stays with the existing local operator, rather than
expanding a source-executing validation job's permissions. There is no
cross-repository PAT, inherited signing secret or key rotation. The canonical
builder remains read-only; local operator authentication is not copied into
workflow secrets. GitHub documents
[reusable workflows](https://docs.github.com/en/actions/how-tos/reuse-automations/reuse-workflows)
and [job token permissions](https://docs.github.com/en/actions/tutorials/authenticate-with-github_token).

Preview publishes only in `Dash1971/maia-chess-android-preview`; Dev only in
`Dash1971/maia-chess-android-preview-dev`. A failure after staging leaves a draft
for inspection; do not silently delete/recreate a tag or overwrite artifacts.

## Verify delivery and retire output

For Preview, download the public APK and compare its SHA-256, existing signer,
payloads and model with the qualified artifact. Verify the release links, source
tag and existing update-feed URLs. The owner checks the published Preview on
their phone; owner or Claude sign-off is not an added prepublication gate.
For Dev, successful publication/upload confirmation is sufficient; no public
APK re-download is required.

Immediately stop task-owned processes and use checked cleanup on every host,
including validation/download/APK/model/intermediate/emulator copies. Retain
compact source/model/APK hashes, actual checks and cleanup receipts outside
source. Cleanup precedes any follow-up documentation PR. Update current channel
status and last-published version baselines afterwards; do not change the
published source tag or rebuild its APK. Stable 2.9 promotion/publication remains
a future separately approved milestone in #139.
