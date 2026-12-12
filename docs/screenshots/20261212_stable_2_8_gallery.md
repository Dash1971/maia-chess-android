# Stable 2.8 screenshot drafts

These seven images are prepared for owner review for Zapstore and F-Droid.
They are not published store media or signed-APK qualification. The same ordered
Fastlane files are proposed for both stores. Each PNG is below 500,000 bytes.

Six captures render the promoted production Flutter widgets at 412×892 logical
pixels, exported at 2×. Brown/Cburnett and the dark theme match the existing gallery.
The review harness loads the real fonts and waits for piece assets. Two Canvas
text painters use an explicit Roboto fallback in the disposable capture copy to
match Android instead of flutter_test's Ahem fallback. That font substitution is
not a product patch and no screenshot pixels are retouched.

The analysis PGN is the recorded real Stockfish/Open Brilly Finder analysis of
Byrne–Fischer 1956 from the verified Stable 2.7 capture archive (archive SHA256
69701b66e056ed697398ee214b479b09c32e428ef2f046eedcc8ba2b77c6802c).
Its recorded evaluations/NAGs are reused; awards were not added for these drafts.
The current renderer computes Book markers from the bundled opening table.
The live engine suggestions and Maia probabilities are frozen illustrative layout
inputs, not new inference measurements. Recent uses a synthetic mixed library.
Settings demonstrates enabled multiple premoves; it does not claim fresh defaults.
The ladder-mate position is set up in the normal GamePage: Ra5 is played, then
Rb6, Ra7 and Rb8 are queued while a test evaluator holds the reply for the frame.
Drills shows the production setup screen.

The scanner image is intentionally the existing native Stable 2.7 capture requested
by the owner: source c9888f94378178f9b03c4708252b6065c010cbb8, version 2.7.0/code85,
APK SHA256 11acebba73ce905acb5c7fcdfff6737edf3757aedcfb1b7b3169efe3a145.
It uses the generated public book-photo fixture, not a personal photo. Its original
pixels, status bar and processing display are retained. See the [prior provenance](20261205_stable_2_7_store_gallery.md).

The app-layout source checkpoint is 5efbe763 (the promotion branch retains the full
commit). Subsequent source-preparation changes are documentation/tooling only.
Before publication, compare the approved drafts with the qualified Stable APK
and complete the separate media delivery/readback checks.

| Slot | Draft | Dimensions | Bytes | SHA256 |
| --- | --- | --- | --- | --- |
| 1 | [Analysis: colored arrows and Brilliant moves](../../fastlane/metadata/android/en-US/images/phoneScreenshots/1.png) | 824×1784 | 180196 | `e2919d368f82dd3f2e098dd4c373a7161ed6083ff845510e7c22ddbd8fa109a8` |
| 2 | [Computer analysis: Book and Brilliant counts](../../fastlane/metadata/android/en-US/images/phoneScreenshots/2.png) | 824×1784 | 104012 | `a43d4f871629d16f00fa76981d811dee0efa773e79ae92f6383ebcd641cd4d90` |
| 3 | [Offline board scanner](../../fastlane/metadata/android/en-US/images/phoneScreenshots/3.png) | 412×892 | 77651 | `df80df9abd76dabf269ee47771ca63bbd650636d30f7b60fe45061bd63601499` |
| 4 | [Recent games: speed, drill and import icons](../../fastlane/metadata/android/en-US/images/phoneScreenshots/4.png) | 824×1784 | 111834 | `c2dcdd89f6348ad248c2f914eebd584c28716c36e5558677758b48a1f4f4d852` |
| 5 | [Settings: premoves, clocks and draw claims](../../fastlane/metadata/android/en-US/images/phoneScreenshots/5.png) | 824×1784 | 177200 | `8dbec3c72dc1f4f73d3e5f13e7afde94e0cdb52ffb4a298431976f9ef9f23ca0` |
| 6 | [A queued ladder mate](../../fastlane/metadata/android/en-US/images/phoneScreenshots/6.png) | 824×1784 | 64354 | `bce3fb97bfe30c45da5ea6caf6961f510ff7441e97820b05d563d748de4bc972` |
| 7 | [Endgame drills](../../fastlane/metadata/android/en-US/images/phoneScreenshots/7.png) | 824×1784 | 79521 | `6abed270ab8a44ac8e81e70dca43832e9f5c6c5401746a2e6574a1386dbf5f7d` |

## Gallery

### 1. Analysis: colored arrows and Brilliant moves

![Analysis: colored arrows and Brilliant moves](../../fastlane/metadata/android/en-US/images/phoneScreenshots/1.png)

### 2. Computer analysis: Book and Brilliant counts

![Computer analysis: Book and Brilliant counts](../../fastlane/metadata/android/en-US/images/phoneScreenshots/2.png)

### 3. Offline board scanner

![Offline board scanner](../../fastlane/metadata/android/en-US/images/phoneScreenshots/3.png)

### 4. Recent games: speed, drill and import icons

![Recent games: speed, drill and import icons](../../fastlane/metadata/android/en-US/images/phoneScreenshots/4.png)

### 5. Settings: premoves, clocks and draw claims

![Settings: premoves, clocks and draw claims](../../fastlane/metadata/android/en-US/images/phoneScreenshots/5.png)

### 6. A queued ladder mate

![A queued ladder mate](../../fastlane/metadata/android/en-US/images/phoneScreenshots/6.png)

### 7. Endgame drills

![Endgame drills](../../fastlane/metadata/android/en-US/images/phoneScreenshots/7.png)

