# Stable 2.7 promotion dependency review

> **Release outcome, December 5, 2026:** the fresh exact-source reviews and Maven/OSV audit passed for the published release. [Qualification](release-notes/v2.7.0-verification.md) records the final source and receipts; the preparation scope below remains dated.

Reviewed **December 5, 2026**. This preparation retains the dependency lock shipped
in Preview beta.9; no additional package, model, engine or toolchain upgrade is
mixed into promotion. Repeat the source-bound review and full Maven/OSV audit on
the eventual frozen Stable commit. Preparation receipts are not release acceptance.

Fresh `flutter pub outdated --json` reports the same 20 available updates listed
in the [same-day beta.9 review](https://github.com/Dash1971/maia-chess-android-preview/blob/c601bafb8cb0b53ab2dab6057b94a92744d41b0b/docs/releases/preview-2.7.0-beta.9-upstream.md).
That review inspected their official archive changelogs. Retain those deferrals:
storage/JNI, platform/plugin, UI and SDK transitions need separate compatibility,
performance and reproduction evidence. A newer package alone is not a blocker.

## Primary sources and decisions

| Area | Promotion pin and decision | Fresh primary check |
| --- | --- | --- |
| Flutter / Dart | Retain Flutter 3.47.8, `737ba8f885dc774b53b442759999a312c9461e4e`, and Dart 3.13.7. The compromised-CA fix is included; a renderer/SDK migration is separate scope. | [Flutter stable changelog](https://github.com/flutter/flutter/blob/stable/CHANGELOG.md), [Dart stable changelog](https://github.com/dart-lang/sdk/blob/stable/CHANGELOG.md), [CA advisory](https://github.com/dart-lang/sdk/security/advisories/GHSA-frr6-h895-5pxp). Dart stable lists 3.14.3; Flutter lists the 3.50 line. |
| Gradle / AGP / Kotlin | Retain 9.9.2 / 9.1.0 / 2.4.20. The exact wrapper distribution/checksum guard passes. Current published Gradle catalog, TestKit, daemon, verification and SFTP advisories have patches no later than 9.9.2 in this line; do not infer safety merely from OSV. | [Gradle advisories](https://github.com/gradle/gradle/security/advisories), [AGP metadata](https://dl.google.com/dl/android/maven2/com/android/tools/build/gradle/maven-metadata.xml), [Kotlin releases](https://github.com/JetBrains/kotlin/releases). Newest AGP metadata is an alpha, not a reason to change the pin. Kotlin 2.5.0 is available; defer the toolchain migration. |
| ONNX Runtime Android | Retain 1.24.3 with the reviewed model/native boundary. Newer runtime servicing requires native parity, memory/performance and reproduction checks. | [Official Maven metadata](https://repo.maven.apache.org/maven2/com/microsoft/onnxruntime/onnxruntime-android/maven-metadata.xml) lists 1.32.0; [servicing guidance](https://onnxruntime.ai/docs/reference/releases-servicing.html). The beta.9 GitHub release/advisory endpoint 404 is unavailable coverage, not a clean audit. |
| Maia model / inference | Retain the exact existing 79M export, checkpoint references, hashes and full numerical test requirement. | [Maia source](https://github.com/CSSLab/maia3) current main remains `1e13597c42d4858b7cfd7cfdae01e297263364b2`. Stable's complete export provenance remains local in MODEL_PROVENANCE.md. |
| Stockfish | Adopt beta.9's multistockfish 0.7.1 family and NNUE download guard, including the reviewed output-race correction. Keep Stockfish 19 Light and its pinned NNUE. | [Official Stockfish releases](https://github.com/official-stockfish/Stockfish/releases) still identify sf_19. Stable draft #97 is overlap, not an extra patch to replay. |
| Chessground / dartchess | Carry reviewed 11.1.0 / 0.15.0 and filtered artwork/notices. Update Stable's exact dependency-audit renderer pin to `6acd24eeec642c146a26b414ecb9211008ddf6a2`; retain fail-closed source/asset/license corruption checks. | Canonical source-bound review tool is adopted unchanged from Preview; its final-commit receipt is separate from the SDK/advisory review. |

## Imported Lichess inventory

A fresh full comparison covers all **15** inventoried/support/reference paths
against current Mobile main `9fb391283c8ecea3588d1c9d83efebef20a84d5e`. Copied/adapted
source, associated tests, focus/clock references and license are unchanged from
the recorded baseline. Only online websocket constants and upstream app/dependency
pubspec changes differ outside the imported slices. Do not import online code,
the upstream app's SDK constraint, notification stack or Riverpod as part of this
promotion. Maia already uses multistockfish 0.7.1. No inventory pin/source update
applies; local adaptations remain documented in [UPSTREAM.md](../lib/src/lichess/UPSTREAM.md).
This is imported-source review, not whole-app parity or source-security proof.

Compact primary-response hashes, complete inventory diffs and the Pub report
are retained with preparation evidence. The ordinary PR dependency job must
resolve Stable's actual release Maven graph and query exact locked dependencies.
The 98-query Preview OSV receipt is not a substitute for that Stable audit.
