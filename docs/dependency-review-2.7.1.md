# Stable 2.7.1 dependency and upstream review

Reviewed December 7, 2026 (JST), before source freeze. Retain the qualified
Flutter 3.47.8 / Dart 3.13.7, Gradle 9.9.2, AGP 9.1.0, Kotlin 2.4.20,
Android API/build-tools 36 and ONNX Runtime Android 1.24.3 pins.

- [Dart advisories](https://github.com/dart-lang/sdk/security/advisories): the
  compromised-CA issue is fixed by these SDK versions; earlier extraction/URL
  advisories affect older versions. [Flutter stable](https://github.com/flutter/flutter/blob/stable/CHANGELOG.md)
  3.50.2 / [Dart stable](https://github.com/dart-lang/sdk/blob/stable/CHANGELOG.md)
  3.14.3 are available. Defer renderer, compiler and platform migrations to
  separate qualification; the credential-logging fix concerns credential-bearing
  SDK origins, while this build uses the public Flutter origin.
- [Gradle advisories](https://github.com/gradle/gradle/security/advisories) are
  patched by 9.9.2. Gradle 9.9.3 and Kotlin 2.5.0 are available; retain reviewed
  toolchain pins for this bounded patch release. Current AGP metadata and Android
  platform-tools notes were checked without replacing shared installations.
- [ONNX servicing](https://onnxruntime.ai/docs/reference/releases-servicing.html)
  and [official Maven metadata](https://repo.maven.apache.org/maven2/com/microsoft/onnxruntime/onnxruntime-android/maven-metadata.xml)
  were checked. GitHub ONNX release/advisory endpoints remain unavailable (404),
  an explicit coverage limit. Retain 1.24.3; runtime changes need native/parity
  qualification. [Stockfish](https://github.com/official-stockfish/Stockfish/releases)
  and [Maia](https://github.com/CSSLab/maia3) were reviewed; this patch changes
  Stockfish position history, not engine/model weights or search budgets.
- Fresh [OSV](https://google.github.io/osv.dev/api/) batch queries for 112 exact
  hosted Pub/direct Maven pins returned no findings. This is not a complete
  Stable Maven audit. Raw responses, versions and dated hashes are retained in
  compact evidence.
- The new scanner acquisition dependency is official image_picker 1.2.4 /
  image_picker_android 0.8.13+25, already device-tested in the combined candidate.
  Keep that reviewed API; cross_file 0.4.0 introduces a breaking file/storage API.

## Available Pub updates

Official release metadata and SHA-verified archive changelogs were inspected.
Defer these updates: storage JNI/Pigeon/FFI migrations, platform/plugin APIs,
framework UI changes and unrelated utility/test fixes require separate review.
No advisory match requires mixing them into this patch. Chessground 11.1.0,
dartchess 0.15.0 and the Stockfish packages remain current stable Pub pins.

| Package | Locked | Available |
| --- | --- | --- |
| [clock](https://pub.dev/packages/clock/changelog) | 1.1.2 | 1.1.3 |
| [cross_file](https://pub.dev/packages/cross_file/changelog) | 0.3.5+5 | 0.4.0 |
| [crypto](https://pub.dev/packages/crypto/changelog) | 3.0.7 | 3.0.8 |
| [cupertino_icons](https://pub.dev/packages/cupertino_icons/changelog) | 1.0.9 | 2.0.0 |
| [dynamic_color](https://pub.dev/packages/dynamic_color/changelog) | 1.9.0 | 2.1.0 |
| [fast_immutable_collections](https://pub.dev/packages/fast_immutable_collections/changelog) | 12.0.1 | 12.0.2 |
| [material_color_utilities](https://pub.dev/packages/material_color_utilities/changelog) | 0.13.0 | 0.13.1 |
| [meta](https://pub.dev/packages/meta/changelog) | 1.18.3 | 1.19.0 |
| [package_info_plus](https://pub.dev/packages/package_info_plus/changelog) | 10.2.1 | 10.2.2 |
| [platform](https://pub.dev/packages/platform/changelog) | 3.1.6 | 3.2.0 |
| [process](https://pub.dev/packages/process/changelog) | 5.0.5 | 5.0.6 |
| [shared_preferences](https://pub.dev/packages/shared_preferences/changelog) | 2.5.5 | 2.5.6 |
| [shared_preferences_android](https://pub.dev/packages/shared_preferences_android/changelog) | 2.4.27 | 2.5.5 |
| [shared_preferences_foundation](https://pub.dev/packages/shared_preferences_foundation/changelog) | 2.5.6 | 2.6.2 |
| [stack_trace](https://pub.dev/packages/stack_trace/changelog) | 1.12.1 | 1.12.2 |
| [sync_http](https://pub.dev/packages/sync_http/changelog) | 0.3.1 | 0.3.2 |
| [test_api](https://pub.dev/packages/test_api/changelog) | 0.7.12 | 0.7.15 |
| [vector_math](https://pub.dev/packages/vector_math/changelog) | 2.4.0 | 2.4.4 |
| [vm_service](https://pub.dev/packages/vm_service/changelog) | 15.3.0 | 15.4.0 |
| [web](https://pub.dev/packages/web/changelog) | 1.1.1 | 1.1.2 |
| [webdriver](https://pub.dev/packages/webdriver/changelog) | 3.1.0 | 3.2.0 |

## Lichess inventory sync

Current Mobile main is `47fb7fcf8f8b2c40243d6a60097f402a9db413d3`.
Fresh comparison of all 15 inventory/support/test/reference files found no
imported-code, test, focus/clock or license delta. Only online websocket constants
and upstream app/dependency pubspec changes remain outside the imported slices;
Maia already uses multistockfish 0.7.1. No pin/code update applies. Preserve local
adaptations. This is inventory sync, not whole-app parity or release acceptance.

Carried from the Preview beta.10 review and refreshed before source freeze.
The exact-source Stable advisory and resolved Maven audit passed in release CI.
[Qualification and distribution](release-notes/v2.7.1-verification.md) retains
the completed source, build and device checks.
