# Stable 2.8 store screenshots

These seven images are approved for Stable 2.8 on Zapstore and F-Droid.
They illustrate the current UI; signed-APK qualification is recorded separately. The same ordered
Fastlane files ship in the immutable 2.8 source for F-Droid and are served on the
public Zapstore listing. F-Droid catalog publication remains separate. Each PNG is below 500,000 bytes.

All seven captures render the promoted production Flutter widgets at 412×892 logical
pixels, exported at 2×. Brown/Cburnett and the dark theme match the existing gallery.
The review harness loads the real fonts and waits for piece assets. Two Canvas
text painters use an explicit Roboto fallback in the disposable capture copy to
match Android instead of flutter_test's Ahem fallback. That font substitution is
not a product patch and no screenshot pixels are retouched.

The analysis PGN is the recorded real Stockfish/Open Brilly Finder analysis of
Byrne–Fischer 1956 from the verified Stable 2.7 capture archive (archive SHA256
69701b66e056ed697398ee214b479b09c32e428ef2f046eedcc8ba2b77c6802c).
Its recorded evaluations/NAGs are reused; awards were not added for these captures.
The current renderer computes Book markers from the bundled opening table.
The live engine suggestions and Maia probabilities are frozen illustrative layout
inputs, not new inference measurements. Recent uses a synthetic mixed library.
Settings demonstrates enabled multiple premoves; it does not claim fresh defaults.
The ladder-mate position is set up in the normal GamePage: Ra5 is played, then
Rb6, Ra7 and Rb8 are queued while a test evaluator holds the reply for the frame.
Drills shows the production setup screen.

The Recent image was refreshed from app-layout checkpoint `bae13b7a`; the
recognized-board scanner image was rendered from `2c03cf9b`, both on December 12.
They use the same 412×892 logical viewport and
2× export as the other five, without Android system bars. Scanner uses the
production Board Editor route and photo/progress dialog with the pinned public
[book-photo fixture](https://github.com/Dash1971/open-board-scanner/blob/5c2b9bea9788ba8b8daeb48d22b98c665c34f4ef/docs/integration/book-photo.png)
(SHA256 `d2266562db16af63f9e09d86372eaed8b9eb5ee3bc89c4e2b37ac2a1e06d2664`).
The scanner image shows the recognized placement in the current Board Editor,
not the loading dialog. Placement `8/1k6/4n2p/4P2P/N2P4/3R3P/3N4/2KR4`
was reconstructed from all 64 square labels in the verified Stable 2.7 native
scanner handoff (`scanner-no-animation-capture.json` in the same archive cited
above). The test bridge returns that recorded placement, then the real editor
renders it with White at the bottom. This is a current-layout capture of an
actual recorded recognition result, not a new native inference measurement.
The original 2.7 native capture remains in its
[historical provenance](20261205_stable_2_7_store_gallery.md).
Recent includes canonical start timestamps across several days, opening names,
and a legacy imported game with only its original PGN date. Its sample clock
format is English 12-hour time and its capture timezone is UTC.

The other five app-layout captures use checkpoint `5efbe763`. Later promotion
changes affect documentation, tooling and save-failure recovery; the captured
app widgets are unchanged.
Publication checks verified the qualified Stable APK, the actual signed
Zapstore image references, all seven full-size images and thumbnails, and the
rendered website gallery. The [release verification record](../release-notes/v2.8.0-verification.md)
links the evidence and distinguishes the website check from the Android Zapstore client.

| Slot | Image | Dimensions | Bytes | SHA256 |
| --- | --- | --- | --- | --- |
| 1 | [Analysis: colored arrows and Brilliant moves](../../fastlane/metadata/android/en-US/images/phoneScreenshots/1.png) | 824×1784 | 180196 | `e2919d368f82dd3f2e098dd4c373a7161ed6083ff845510e7c22ddbd8fa109a8` |
| 2 | [Computer analysis: Book and Brilliant counts](../../fastlane/metadata/android/en-US/images/phoneScreenshots/2.png) | 824×1784 | 104012 | `a43d4f871629d16f00fa76981d811dee0efa773e79ae92f6383ebcd641cd4d90` |
| 3 | [Scanner: recognized board](../../fastlane/metadata/android/en-US/images/phoneScreenshots/3.png) | 824×1784 | 123125 | `a5bf4e283d52ea7d01a45aaacca4edf0ead3a09811bb0ce3590bca58b7f2cf02` |
| 4 | [Recent games: speed, drill and import icons](../../fastlane/metadata/android/en-US/images/phoneScreenshots/4.png) | 824×1784 | 144856 | `44b850f5c8ef6c7423ed444c617b2d3e4ffd0bccf4d314b43cb699862a058484` |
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
