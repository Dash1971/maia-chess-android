# Stable 2.8.0 promotion dependency review — December 12, 2026

Preparation review for the promotion from Preview
`d316f97ac3af0f15016b2adc2b40d14991307544`. This is not signed-release
qualification; repeat the source-bound audit on the frozen release commit.

## Required Gradle security update

The December 10 [Kotlin DSL plugin accessor injection advisory](https://github.com/gradle/gradle/security/advisories/GHSA-586q-8676-p43g)
and [repository-filter advisory](https://github.com/gradle/gradle/security/advisories/GHSA-882j-w269-vr32)
affect the inherited Gradle 9.9.2 pin. Upgrade to 9.9.4 and pin its official
`-all` distribution SHA-256
`69da9326e9172e435e986b750a438985ebd0b5ba2b908150f4e04b3be18f15d1`.
The wrapper and offline guard agree; regression tests reject 9.9.2 and 9.9.3.
This supersedes the earlier dated Gradle security assessment; an empty OSV
response does not override upstream advisories.

The identical helper/test and wrapper pin are in [Preview companion #528](https://github.com/Dash1971/maia-chess-android-preview/pull/528).
Both branches remain drafts. Android compilation and independent reproduction
must qualify this toolchain on the final source before publication.

## Other reviewed dependencies

- Flutter 3.47.8 / Dart 3.13.7 already contain the fix for
  [the compromised-CA advisory](https://github.com/dart-lang/sdk/security/advisories/GHSA-frr6-h895-5pxp).
  Fresh Dart advisories contain no later published entry; Flutter, Kotlin,
  ONNX Runtime, Stockfish and Maia repositories list no published advisories.
  This is advisory coverage, not proof of no vulnerabilities. The official
  Flutter Linux release manifest returned HTTP 404; available 3.47.9/3.50.3
  tags and the 3.50.3 changelog were inspected in the carried Preview review.
  Retain this patched compiler/renderer until separate compatibility qualification.
- Retain AGP 9.1.0, Kotlin 2.4.20 and ONNX Android 1.24.3. AGP metadata now
  lists 9.6.0-alpha09, Kotlin publishes 2.5.0 and ONNX publishes 1.32.0.
  These wider Android/native changes need separate compatibility, inference,
  performance and reproduction evidence. Stockfish 19 remains the latest
  official release. Maia main remains `1e13597c42d4858b7cfd7cfdae01e297263364b2`;
  preserve the pinned 79M model and its provenance/checksum.
- Fresh current Lichess pubspec/lockfile blobs are
  `9b570ff440340efead2f42cb75a5dd19bd9f3145` and
  `3c155c658a4f10310a809bbc9db898829910e90d`. Retain its reviewed
  sound_effect 0.2.0, file_picker 13.6.0 with Android 2.4.0 / interface 4.5.0 /
  Darwin 2.7.0, share_plus 13.3.1, url_launcher 6.3.3 and wakelock_plus 1.8.2.
  Available file_picker 13.6.1 only raises the Darwin lower bound already met
  by the lockfile. Defer sound_effect 0.3.0 and chessground 11.1.1 until their
  API/widget changes are reviewed; retain dartchess 0.15.0 and the reviewed
  vendored chessground 11.1.0 adaptation.
- A fresh OSV batch for the matching Preview inventory queried 155 exact
  versions without a match. This preliminary inventory included the old Gradle
  version and missed the two published advisories above. It is not a complete
  current Stable Maven receipt. PR dependency CI resolves Stable's actual graph;
  the exact-source manual release audit remains required.

## Lichess offline-core sync

Inspected current Lichess main
`9ed5ef53903c842e66db63a14e91d551522bfa35` against the actual pins in
[the imported inventory](../lib/src/lichess/UPSTREAM.md). Twelve of thirteen
pinned-source comparisons are byte-identical (settings has two inventory pins).
The sole difference is an optional `choiceEnabled` callback in `widgets/filter.dart`.
Current Recent filter choices are all selectable; retain the reviewed Preview
adaptation and defer the unused API. No upstream bug fix is skipped in these
imported slices. This is inventory sync, not whole-app or device acceptance.

Dated raw API responses, exact hashes, pub-outdated output and source comparisons
are retained in the promotion evidence outside app source. Required remaining
checks follow [the Stable release procedure](RELEASING.md).
