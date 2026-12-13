# Contributing to Mobile Maia

Bug reports, documentation, translations and code contributions are welcome.
Use [this repository's issues](https://github.com/Dash1971/maia-chess-android/issues)
for every channel. Search existing issues and link shared hardware discussions
rather than creating a second history. Use [private reporting](SECURITY.md) for
security vulnerabilities.

Feature work and ordinary fixes target this repository's `preview` branch.
Stable `main` receives tested Preview changes only through an explicitly approved
promotion. A separate Stable hotfix still needs an approved reason. The separate
Preview repository hosts Preview build releases and historical source/discussions;
new app development and issue tracking no longer happen there. See the
[migration tracker](https://github.com/Dash1971/maia-chess-android/issues/139) for
branch/build/publication setup and validation; preserve all channel release gates.

## Set up and run

To build an installable Stable APK for your own phone, follow
[Build your own Stable APK](docs/BUILD_YOUR_OWN_APK.md). The instructions below
are for development and debug runs.

Use the Flutter version/revision in the checked-out `.fvmrc` and CI, JDK 17,
Android SDK 36, Python 3 and Git LFS. Reuse existing SDKs/caches. Before model
downloads or Android builds, follow [workspace and disk preflight](docs/BUILD_WORKSPACE.md).

```sh
GIT_LFS_SKIP_SMUDGE=1 git clone https://github.com/Dash1971/maia-chess-android.git
cd maia-chess-android
git lfs install
git lfs pull
flutter pub get --enforce-lockfile
```

A source ZIP contains LFS pointers, not usable model weights. Model checks and
provenance are documented in [MODEL_PROVENANCE.md](MODEL_PROVENANCE.md).

**Do not use plain `flutter run` on a phone with Stable installed.** The default
debug build uses Stable's package ID with a different signer. Flutter may offer
to uninstall the installed app to resolve the mismatch, which erases its saved
games and settings. Do not accept that uninstall; use a task-owned emulator for
the default debug build. A channel-safe Dev launcher is tracked in
[migration #139](https://github.com/Dash1971/maia-chess-android/issues/139).

Use the explicit
[channel builder](docs/CHANNEL_BUILDS.md) for Preview/Dev packaging and
[Preview/Dev publication](docs/PREVIEW_RELEASING.md) for qualified releases.
The branch name does not select Preview packaging. Preserve the intended
package and its existing signer; export important games before development work.

## Checks

README and guide-only Markdown changes use [documentation-only CI](docs/SHARED_BUILD_PROCESS.md#documentation-only-ci).
You can check their local links without installing Flutter:

```sh
python3 -m unittest discover -s tool -p documentation_links_test.py
```

Code, tooling, app inputs and manual release runs retain the full checks below.

```sh
flutter gen-l10n
python3 tool/check_localization.py
python3 tool/check_lichess_terminology.py
flutter analyze
flutter test --reporter expanded
```

CI additionally checks generated localization drift, native policies and release
verification tools. Use [the testing guide](tool/hardening/README.md) and the
[shared operator setup](docs/RELEASE_TEST_SETUP.md) for those Python/native tests.
A debug run is not a release. APK publication follows this channel's
[release procedure](docs/RELEASING.md), including all reproduction and signing gates.

## Translations and pull requests

Edit language ARBs, not generated Dart. Follow [localization review](docs/l10n/L10N_REVIEW.md),
[native chess-player review](docs/l10n/NATIVE_REVIEW.md) and the pinned Lichess terminology.
Keep placeholders and ICU syntax; test changed layouts and request native review.

Before opening a PR:

- Explain the problem and resulting behavior; link the issue and changed docs.
- Run relevant checks and state their results and remaining hardware limits.
- Preserve offline behavior, games/preferences and channel identities.
- Assess a companion in the other repository for shared build/test/cleanup work.
- Keep keys, private photos, local paths, models and bulk output out of the PR.

Contributions use the [project license](LICENSE). See [the docs index](docs/README.md)
for feature, architecture, release and historical references.
