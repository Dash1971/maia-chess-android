# Stable 2.7.1 preparation record

Published December 7, 2026 through [#129](https://github.com/Dash1971/maia-chess-android/pull/129). [Qualification and distribution](release-notes/v2.7.1-verification.md) records the completed Stable checks and cleanup.

Promotion from merged Preview #416–#419, carried in Preview beta.10.
Stable version 2.7.1 / code 86 retains its blue icon, package, 79M model and
established signer. Stable 2.7.0 was the upgrade baseline. Issue #420 is deferred.

## Scope

- Scanner acquisition uses official image_picker with bounded images and
  one-shot Android lost-photo recovery. An active game or Settings wins the
  startup race; existing editor handoffs and model pins remain.
- Newly imported movetext-only results display correctly. Stored original PGNs,
  duplicate identity and ordinary game results retain their behavior.
- Stockfish receives the selected line's root FEN and moves, retaining repetition
  history and separate cache identity for transposed positions.
- About credits and bundled license entries are updated in all ten languages.

The six selected [store screenshots](screenshots/20261205_stable_2_7_store_gallery.md)
are already on Stable main, including the real Brilliant, premoves, drill and
scanner captures. They were added after the 2.7.0 tag. Keeping them in the 2.7.1
release source lets F-Droid import this gallery through its normal release
process. All six PNGs were decoded, visually inspected and hashed again during
preparation. No feature redesign requires replacing these captures.

## Acceptance and qualification

The combined private Preview artifact passed emulator changed-feature acceptance;
the final German wording fix passed host tests. [Public Preview beta.10](https://github.com/Dash1971/maia-chess-android-preview/releases/tag/v2.7.0-beta.10)
is published after exact-source CI, matching Linux builds, signature reconstruction,
16 real-79M ARM64 native tests, actual signed upgrade and changed-feature checks.
Public download and all-host cleanup are verified. Pixel 6a phone testing with
the real camera is complete, and release approval is granted. Preview
qualification does not replace Stable qualification.

Stable exact-source CI/security, canonical F-Droid source/APK scans, matching
Linux reproduction, signing/reconstruction, ARM64/native and actual signed
2.7.0 upgrade checks subsequently passed. GitHub and Zapstore public downloads
are verified; F-Droid local detection passed and catalog publication remains
pending upstream. Task-owned bulk output was cleaned on all three hosts before
this documentation update. See the release record above for evidence.

No shared build, CI or cleanup mechanics change. The scanner JVM fixture runner
and asset regression updates are carried with their app feature; channel gates
and Stable-only release tools remain intact.
