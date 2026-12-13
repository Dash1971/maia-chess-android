# Channel builds from canonical source

Develop in `Dash1971/maia-chess-android`, with feature PRs targeting `preview`.
After owner acceptance of a tested Preview build, promote reviewed changes to
Stable `main` through a separate PR. [Migration #139](https://github.com/Dash1971/maia-chess-android/issues/139)
tracks this routing through the eventual 2.9 Stable release. Preview/Dev operators
use [the canonical publication procedure](PREVIEW_RELEASING.md).

## Identities and explicit selection

| Channel | Package | Launcher | Maia model |
| --- | --- | --- | --- |
| Stable | `com.dash1971.maia_chess` | Mobile Maia, blue | 79M |
| Preview | `com.dash1971.maia_chess.preview` | Mobile Maia Preview, gold | 79M |
| Dev | `com.dash1971.maia_chess.preview.dev` | Mobile Maia Preview Dev, red | 5M |

The package IDs preserve each app's separate saved games and settings. Artwork
and model references come from the existing channel source; no new model export
or signing key is introduced. `tool/build_channels.json` records the expected
identities/model hashes. Android checks that its explicit channel matches
Flutter's `MOBILE_MAIA_CHANNEL` define; a mismatch fails before compilation.
Git branch names are not Android build inputs.

The default remains exactly the unflavored Stable command sequence:

```sh
tool/build_android_release.sh
```

No Android product flavors or Flutter `default-flavor` are added. The committed
pubspec still selects 79M and the Stable version. The existing F-Droid recipe,
Stable unsigned APK path, universal ABI set and CI artifact names remain in use.

Preview and Dev require an explicit prerelease name and version code. Examples
below are illustrative future versions, not a release/version assignment:

```sh
tool/build_android_release.sh --channel preview --build-name 2.9.0-beta.1 --build-number 2901
tool/build_android_release.sh --channel dev --build-name 2.9.0-beta.1-dev --build-number 2901 --arm64-only
```

Preview/Dev codes must exceed their pinned last-published code in
`tool/build_channels.json`: Preview's `2.8.0-beta.7 / 2807` requires **2808 or
higher**, and Dev's `2.6.0-alpha.2-dev / 2602` requires **2603 or higher**. These
baselines are verified from each public release's compact verification asset.
Update the baseline, release URL and minimum after every publication; before
publishing, compare against the actual latest release as well. The older 2075
ABI-offset floor alone is insufficient. Dev names end in `-dev`; Preview names
do not. Only Dev accepts ARM64-only packaging. Stable takes its version from
committed `pubspec.yaml`, with no override through this interface.

Use one clean task-owned checkout per active build, shared SDK/JDK/pub/Gradle
caches and the existing [disk/cleanup rules](BUILD_WORKSPACE.md). Materialize
the selected pinned Git LFS model first. A model pointer or wrong bytes/hash
fails before Flutter compilation. Both build paths retain source/Gradle/model
guards, chess-dependency review, package-URI preparation, source timestamps and
native build-ID checks. The no-argument Stable wrapper additionally refuses a
pubspec that differs from HEAD before SDK, dependency or model work, including
a leftover Dev asset declaration after a forced kill.

## Dev asset selection and recovery

Keeping the Stable pubspec unchanged preserves unflavored F-Droid builds. The
explicit Dev helper temporarily replaces its single model asset declaration
with the pinned 5M path, under a checkout lock. It restores the original bytes
after success, compilation failure, interruption or normal termination. Preview
does not alter the declaration. Each completed channel build records the source
commit, original/derived pubspec hashes, model hash, version and Flutter arguments
in `release-checks/channel-build-inputs.json`.

A forced OS kill cannot run cleanup. The next channel build refuses a pubspec
that differs from HEAD. In that task-owned checkout, inspect the diff and restore
only the helper-generated model declaration before retrying; never discard
unrelated user edits. Do not run two builds concurrently in one checkout.

## CI and artifact verification

Pull requests and pushes to `main` and `preview` run the existing applicable
checks. Dependency CI also configures all three real Gradle channels and compares
the resulting package, launcher resources and native model hash with the channel
manifest, without downloading models or building APKs for that audit.

The existing **Checks** manual workflow retains the exact-source SHA input and
unsigned Android build. Choose a channel explicitly, or use `auto`: `main`
selects Stable, `preview` selects Preview. Other qualification branches/tags
require explicit selection. Preview/Dev also require their version inputs;
omitting them never falls back to Stable packaging. Manual Dev builds use ARM64;
Stable/Preview keep the universal ABI set.

Artifacts are channel-qualified except for Stable, whose existing
`unsigned-android-release-<sha>` and `release-verification-<sha>` names are retained
for the Stable qualification gate. The workflow has read-only repository access,
contains no signing credentials and does not create releases or tags.

`tool/verify_release_apk.py --channel preview` (or `dev`) checks the selected
package, expected version, launcher label and actual icon resource references,
the exact model set/hash, offline permissions, ABI/alignment, native libraries,
build IDs and absence of private source paths. Preview/Dev verification requires
the expected version name/code. Existing Stable verification defaults remain.

## Signing, qualification and publication

Existing Stable/Preview production signing environment variables and alias are
retained. Their established certificate SHA-256 is
`cd6c07c4efacf52bcccb83009b522c1dcad4a171197505a486f0a58edb6f172e`.
The verifier checks that certificate when `--require-signature` is requested.
No key is copied, generated, rotated or stored in source/scratch by these tools.

Dev builds from this helper are unsigned. The **existing Dev signing key** is
on the established signing host (`openclaw-mac`) at
`/Users/openclaw/.android/debug.keystore`, alias **`androiddebugkey`**. A read-only
certificate inspection on December 13, 2026 matched the certificate in the
[published Dev alpha.2 verification](https://github.com/Dash1971/maia-chess-android-preview-dev/releases/download/v2.6.0-alpha.2-dev/verification.json):
`907a6e676235c52ade43c253e27b37aa4544ee8fb23e395715986cec62959d92`.
This is the same key that the old signing host's Gradle debug configuration
used; a different build machine's default `~/.android/debug.keystore` is **not**
interchangeable. The current local Mac's default certificate does not match.

Sign only on that existing host/key, without copying or regenerating it, then
verify with `--channel dev --require-signature` and the expected version/code.
The Dev certificate is now pinned in the channel manifest, just like production;
`--expected-signer-sha256` may confirm that value but cannot override it. A new
local debug key, arbitrary supplied fingerprint or production key is rejected.
Actual signed in-place upgrade testing remains part of Dev release acceptance.

Stable retains its complete [release procedure](RELEASING.md), independent Linux
F-Droid reproduction, original-signed upgrade and GitHub/store checks. Preview
retains full exact-source qualification, independent Linux reproduction, real-79M
ARM64 smoke/upgrade checks and public-download verification under
[PREVIEW_RELEASING.md](PREVIEW_RELEASING.md). Older Preview tags retain their
historical release procedure. Calling the canonical wrapper without arguments
selects Stable; the branch never substitutes for explicit channel inputs.

Dev retains the lighter ARM64/5M development-signed build and changed-feature
smoke procedure. Build support does not itself qualify or publish a release.

Publish Preview APKs only through the existing Preview repository/update feed
and Dev through its separate feed. Never create Preview/Dev/test tags in the
canonical Stable repository: F-Droid follows its tags. The shared publication
workflow is called from the destination feed using its own short-lived token;
the canonical builder remains read-only. No signing key or cross-repository PAT
is added to Actions. Source-history consolidation is not a build command.

## Counterpart assessment

The separate Preview repository now retains release distribution and historical
source, while new channel source/build tooling lives here. Its existing tagged
builders, signers and reproduction instructions remain available unchanged.
Duplicating this canonical channel builder into that historical app tree would
recreate the development split removed by the owner decision, so no app/tooling
companion port applies. The release-feed README companion is
[Preview #532](https://github.com/Dash1971/maia-chess-android-preview/pull/532).
Existing shared cleanup, SDK/reproducibility and bounded verification helpers are
reused; their implementations are unchanged.
