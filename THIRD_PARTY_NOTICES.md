# Third-party notices

## Chessnut e-board protocol

- Official API: <https://github.com/chessnutech/Chessnut_eBoards>
- Official EasyLinkSDK: <https://github.com/chessnutech/EasyLinkSDK>
- EasyLinkSDK copyright: Copyright (c) 2022 chessnutech
- EasyLinkSDK license: MIT License
- Reference implementation: <https://github.com/rmarabini/chessnutair>
- Reference implementation copyright: Roberto Marabini and contributors
- Reference implementation license: GNU General Public License v3.0

Mobile Maia's Chessnut Bluetooth protocol constants, board-position decoding,
and LED mapping follow Chessnut's published API and were cross-checked against
the GPL-3.0 chessnutair reference implementation. The buzzer command encoding
follows Chessnut's MIT-licensed EasyLinkSDK. The Android/Kotlin transport and
Dart game integration are new adaptations for Mobile Maia and are
distributed with the combined application under AGPL-3.0-only as permitted by
section 13 of AGPL-3.0.

The EasyLinkSDK license notice follows:

> MIT License
>
> Copyright (c) 2022 chessnutech
>
> Permission is hereby granted, free of charge, to any person obtaining a copy
> of this software and associated documentation files (the "Software"), to deal
> in the Software without restriction, including without limitation the rights
> to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
> copies of the Software, and to permit persons to whom the Software is
> furnished to do so, subject to the following conditions:
>
> The above copyright notice and this permission notice shall be included in all
> copies or substantial portions of the Software.
>
> THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
> IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
> FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
> AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
> LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
> OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
> SOFTWARE.

## Grand Kingdom protocol reference

- Reference: [square-off-remote](https://github.com/greghope667/square-off-remote), by [greghope667](https://github.com/greghope667)
- Pinned source: `c64fc4d99d70071707ebd1acd16442eb3d0a6083`, `communicator.py` and `squareoff.py`
- Upstream license: GPL-3.0-or-later, as stated in its [pinned README](https://github.com/greghope667/square-off-remote/blob/c64fc4d99d70071707ebd1acd16442eb3d0a6083/README.md#license); [license text](https://github.com/greghope667/square-off-remote/blob/c64fc4d99d70071707ebd1acd16442eb3d0a6083/LICENSE)

This implementation is the Grand Kingdom wire-protocol reference for Mobile
Maia's Android/Dart adapter. No Python runtime is bundled. The linked pinned source records the command mapping; supported workflows are
described in the README.

## En Croissant

- Project: <https://github.com/franciscoBSalgueiro/en-croissant>
- Upstream release: [`v0.15.0`](https://github.com/franciscoBSalgueiro/en-croissant/tree/v0.15.0)
- Annotated tag object: `3a3dbc5911dd0cd4997c30ea3e8932045e314830`
- Pinned source commit: `6f2d2628f0fbe11cb62a7dd2f9c102bb52907d53`
- Relevant source: [`src/utils/score.ts`](https://github.com/franciscoBSalgueiro/en-croissant/blob/v0.15.0/src/utils/score.ts) and [`src-tauri/src/chess.rs`](https://github.com/franciscoBSalgueiro/en-croissant/blob/v0.15.0/src-tauri/src/chess.rs)
- Copyright: Francisco Salgueiro and En Croissant contributors
- License: GNU General Public License v3.0

Mobile Maia's Game Review move-classification and sacrifice-detection
heuristics are adapted and translated to Dart from the linked En Croissant
source. Mobile Maia modifies the upstream implementation with
background-isolate execution and
app-specific review integration. The adapted code remains subject to GPL-3.0; Mobile Maia as a combined application
is distributed under AGPL-3.0-only as permitted by section 13 of AGPL-3.0.

## Maia-3

The optional Maia score is P(win) + half P(draw), using side-to-move loss/draw/win
logits and White-perspective conversion for display. Source: [Maia-3 uci.py](https://github.com/CSSLab/maia3/blob/1e13597c42d4858b7cfd7cfdae01e297263364b2/maia3/uci.py),
with the same convention in the [Maia website](https://github.com/CSSLab/maia-platform-frontend/blob/a6e52f5c811ee18863cb2f0e81f2433a5b9905de/src/lib/engine/maia.ts).

- Project: <https://github.com/CSSLab/maia3>
- Model: <https://huggingface.co/UofTCSSLab/Maia3-79M>
- Copyright: University of Toronto CSSLab contributors
- License: GNU Affero General Public License v3.0

`assets/models/maia3-79m.onnx` is a converted form of the released Maia-3 79M
checkpoint. The corresponding architecture, original checkpoint, inference
source, and license are available from the link above. The conversion tool is
included in `tool/export_maia3_onnx.py`. Exact source revisions, checkpoint and
conversion hashes, and reproduction instructions are recorded in
`MODEL_PROVENANCE.md`.

## Stockfish and multistockfish

- Stockfish: <https://github.com/official-stockfish/Stockfish>
- multistockfish: <https://github.com/lichess-org/dart-multistockfish>
- License: GNU General Public License v3.0

The Android application uses Stockfish 19 Light through multistockfish 0.7.1
and its multistockfish_light 0.2.1 native package. Corresponding source and
build instructions are available in the linked repositories.

## Flutter Chessground

- Project: <https://github.com/lichess-org/flutter-chessground>
- Copyright: Lichess contributors (the flutter-chessground authors)
- License: GNU General Public License v3.0 (GPL-3.0-only)

The game board uses the unmodified Chessground 11.1.1 renderer, with a filtered
offline artwork catalog. Brown and Cburnett remain the default designs.

## Lichess icon font

- Project: <https://github.com/lichess-org/mobile>
- Pinned source commit: `a98315df95ca7dade9afe3bc826072ee159a60a0`
- Font source: `assets/fonts/LichessIcons.ttf`
- Copyright: Lichess contributors and the original FlutterIcon/Fontello icon authors
- Licenses: GNU General Public License v3.0 for Lichess Mobile; component icons
  include Font Awesome and Entypo glyphs under the SIL Open Font License

`assets/fonts/LichessIcons.ttf` is the unmodified upstream font. Mobile Maia
uses its Font Awesome chess-piece glyphs for the Lichess-style material
difference display. The upstream generated icon declaration records the
component authors and license links.

## Lichess clock display

- Project: <https://github.com/lichess-org/mobile>
- Pinned source commit: `d675ab834b246d1fffdb8b4e7ee770738929533d`
- Copyright: Lichess Mobile contributors
- License: GNU General Public License v3.0, retained in `lib/src/lichess/LICENSE`

`lib/src/lichess/widgets/clock.dart` adapts the stateless clock display and
themed style, plus small source slices for screen size, tenths and the offline
low-time rule. `lib/src/lichess/model/common/local_game_clock.dart` ports the
single-watch Duration flush/reset clock kernel with documented Maia adaptations.
The exact inputs and changes are recorded in
[`lib/src/lichess/UPSTREAM.md`](lib/src/lichess/UPSTREAM.md).
Mobile Maia remains AGPL-3.0-only as permitted by section 13 of AGPL-3.0.

## Lichess game sounds

- Project: <https://github.com/lichess-org/mobile>
- Pinned source commit: `56eddc238fe485eb49beb6f3c4b483afd3624b93`
- Sound assets: `assets/sounds/standard/{move,capture,error,dong}.mp3`
- Copyright: Lichess Mobile contributors
- License: GNU General Public License v3.0 or later for Lichess Mobile

The four audio clips are unmodified files from the pinned Lichess Mobile
revision. Mobile Maia uses them for accepted moves, captures, rejected input,
and game completion. History/replay, analysis and physical-board phone feedback
are suppressed to avoid repeated or duplicate sound.
Audio playback is implemented in Mobile Maia with Android's platform
`SoundPool` API; no third-party audio plugin is included.
Mobile Maia as a combined application remains distributed under
AGPL-3.0-only as permitted by section 13 of AGPL-3.0.

## Lichess offline chess source

- Project: <https://github.com/lichess-org/mobile>
- Revision: `d675ab834b246d1fffdb8b4e7ee770738929533d`
- Copyright: Lichess Mobile contributors
- License: GNU General Public License v3.0

`lib/src/lichess/model/common/chess.dart` contains the unchanged notation and
promotion helper excerpt from upstream lines 59–81, with an import/notice wrapper.
[Source notes](lib/src/lichess/UPSTREAM.md) describe the local adaptations. Maia's model/SAN boundary in `lib/src/standard_chess.dart` and
its draw policy in `lib/src/offline_rules.dart` are app-owned code, not copied
Lichess source. The ChangeNotifier in `lib/src/game_controller.dart` and its command parts are
local Maia code; the upstream controller is a behavior reference only. No upstream
controller implementation is imported here.
The mutable move tree, compact paths and required move value type are also
adapted upstream copies. The complete [GPL-3.0 license](lib/src/lichess/LICENSE)
is bundled and registered in About.
Mobile Maia as a combined application remains AGPL-3.0-only under section 13.

## dartchess

- Project: [lichess-org/dartchess](https://github.com/lichess-org/dartchess), v0.15.0.
- Pinned commit: `a95e0bc430e81e352bd368eb105838278f313515`.
- Copyright: dartchess contributors.
- Verified license: [GPL-3.0](https://github.com/lichess-org/dartchess/blob/a95e0bc430e81e352bd368eb105838278f313515/LICENSE).

Mobile Maia uses dartchess directly for positions, legal moves and public PGN
models, lazy headers, raw records, parsing and serialization. No private PGN
parser is copied into the application. The app-owned `lib/src/pgn_parser.dart`
temporarily repairs record boundaries and draw-result metadata around those
public APIs; it does not implement move or annotation grammar.
The verified dependency license bytes match
[lib/src/lichess/LICENSE](lib/src/lichess/LICENSE), bundled and registered in
About. [Source notes](lib/src/lichess/UPSTREAM.md) distinguish the public parser
and Maia adapter from copied Lichess code. The combined app
remains AGPL-3.0-only.

## Lichess chess opening names

- Project: <https://github.com/lichess-org/chess-openings>
- Pinned source commit: `4b8622759e7ae6f93f011cc6c83a3823401ab45e`
- License: CC0 1.0 Universal / public domain dedication

`assets/openings/lichess_openings.tsv` is generated from the project's ECO
A–E source files. The bundled CC0 legal text is retained beside the dataset.

## ONNX Runtime

- Project: <https://github.com/microsoft/onnxruntime>
- Android runtime version: `1.25.1`, pinned in `android/app/build.gradle.kts`.
- License: MIT

## Removed dependency: chess.dart

Previous releases used this dependency. The dartchess migration removes it from
the current application; the historical attribution is retained below.

- Project: <https://github.com/davecom/chess.dart>
- Copyright: David Kopec and contributors
- License: MIT; based on chess.js under the BSD license

## Flutter

- Project: <https://github.com/flutter/flutter>
- License: BSD 3-Clause

## Lichess UI translations

- Project: <https://github.com/lichess-org/mobile>
- Pinned source: `99dd3e0e4859afc7de37290b3f1905045af92004`
- Source catalogs: `lib/l10n/app_{en,ja,zh,ko,es,de,fr,ru,hi,pt_BR}.arb`
- Copyright: Lichess contributors and community translators
- License: GNU General Public License v3.0 or later

Shared chess and UI terminology is adapted from these catalogs. Review equivalent labels against the linked source catalogs in context.
The adapted material remains subject to GPL-3.0;
Mobile Maia as a combined application is distributed under AGPL-3.0-only as
permitted by section 13 of AGPL-3.0.

## Dart crypto

- Project: <https://github.com/dart-lang/core/tree/main/pkgs/crypto>
- Copyright: The Dart project authors
- License: BSD 3-Clause (included in Flutter's generated package licenses)
- Used for local sampling-export SHA-256 checksums; no network functionality.

Readable sampling reports embed the existing Cburnett pieces as WebP images.
The original artwork by Colin M. L. Burnett is also offered under CC BY-SA 3.0
(see <https://commons.wikimedia.org/wiki/File:Chess_plt45.svg> and the related
piece set). The report carries artist attribution, the conversion notice, and
links to the artwork and <https://creativecommons.org/licenses/by-sa/3.0/>.
No external image requests are made when opening a report.

## Material dynamic color

- Project: <https://github.com/material-foundation/flutter-packages/tree/main/packages/dynamic_color>
- Package: `dynamic_color` 1.9.0
- Copyright: The Material Flutter authors
- License: Apache License 2.0 (included in Flutter's generated package licenses)
- Reads Android's system palette locally for the optional appearance setting.

## Board and piece artwork (Preview #177)

The offline catalog uses byte-identical assets from flutter-chessground 11.1.0,
commit `6acd24eeec642c146a26b414ecb9211008ddf6a2`. All previously approved
artwork and notices are unchanged from the reviewed 10.1.1 catalog. The renderer is now byte-identical to 11.1.1, commit
`d1289c49ad24dadf88cbd5a8bc8cf838308ab547`, with the same filtered artwork. Its renderer remains GPL-3.0;
only its asset declarations have been filtered. Asset-specific terms follow
[Lila COPYING.md at `995e7ccc4a719bf45923202a1e8d55121df78283`](https://github.com/lichess-org/lila/blob/995e7ccc4a719bf45923202a1e8d55121df78283/COPYING.md).
Packaged board textures come from `public/images/board` and pieces from
`public/piece/<set>` at the linked source revision. The complete included catalog
is attributed below; the app tests exercise the bundled assets directly.

| Artwork | Author | License |
| --- | --- | --- |
| boards | the lila authors and pirouetti | AGPL-3.0-or-later |
| cburnett | Colin M.L. Burnett | GPL-2.0-or-later |
| merida | Armando Hernandez Marroquin | GPL-2.0-or-later |
| pirouetti | pirouetti | AGPL-3.0-or-later |
| chessnut | Alexis Luengas | Apache-2.0 |
| kosal | the lila authors | AGPL-3.0-or-later |
| fantasy | Maurizio Monge | MIT |
| spatial | Maurizio Monge | MIT |
| celtic | Maurizio Monge | MIT |
| pixel | therealqtpi | AGPL-3.0-or-later |
| firi | James Faure | CC-BY-4.0 |
| rhosgfx | RhosGFX | CC0-1.0 |
| governor | the lila authors | AGPL-3.0-or-later |
| mpchess | Maxime Chupin | GPL-3.0-or-later |
| shapes | flugsio | CC-BY-SA-4.0 |
| kiwen-suwi | neverRare | CC-BY-4.0 |
| letter | usolando | AGPL-3.0-or-later |

Piece artwork was rasterized upstream from Lila SVGs into WebP in multiple
resolutions using the preserved `scripts/convert_svgs_to_webp.sh`; Mobile Maia
makes no image conversion or artwork changes. Board textures are unchanged.
The source for piece sets is `public/piece/<set>` and for boards
`public/images/board` in Lila; the renderer source supplies the exact packaged
files. Kosal and Governor use Lila's default AGPLv3+ grant for files without a
separate exception. Horsey **board** artwork is covered by the board grant;
the separately licensed Horsey **pieces** are excluded.

Complete license texts and upstream notices are bundled under
`third_party/chessground/notices/` and available through the app's license
information. Attribution links: [Chessnut](https://github.com/LexLuengas/chessnut-pieces),
[Maurizio Monge's art](https://github.com/maurimo/chess-art),
[Shapes](https://github.com/flugsio/chess_shapes),
[Firi](https://github.com/jfaure/Firi-pieceset),
[Mpchess](https://github.com/chupinmaxime),
[Kiwen-suwi](https://github.com/neverRare),
[RhosGFX](https://rhosgfx.itch.io/).
The CC BY / CC BY-SA / CC0 license names above link to the corresponding
bundled full terms; source and author links are preserved in Lila's bundled
COPYING notice. Restricted, noncommercial and unresolved sets are omitted
from both the selector and the distributed package asset declarations.

## Lichess mobile board editor interaction reference

- Source: https://github.com/lichess-org/mobile
- Revision: v0.30.1, `243b19b532c86101a389072becce60e51c71bbd0`
- Files: `lib/src/view/board_editor/board_editor_screen.dart` and
  `lib/src/model/board_editor/board_editor_controller.dart`
- Authors: Lichess contributors; license: GNU GPL v3.

Mobile Maia's editor layout and placement/drag/castling behavior are adapted from
this reference with its own standard-chess draft state, accessible touch tools,
local analysis/continuation and FEN flows. Variant/challenge/image recognition are
not copied as working features. The adapted component remains subject to GPL v3;
the combined application is distributed under AGPL-3.0-only as permitted by
section 13. The existing bundled GPL license text is available in license information.

## package_info_plus

- Package/version: [package_info_plus 10.2.1](https://pub.dev/packages/package_info_plus/versions/10.2.1)
- License: BSD-3-Clause. The locked source package retains the following notice:

> Copyright 2017 The Chromium Authors. All rights reserved.
>
> Redistribution and use in source and binary forms, with or without
> modification, are permitted provided that the following conditions are
> met:
>
>    * Redistributions of source code must retain the above copyright
> notice, this list of conditions and the following disclaimer.
>    * Redistributions in binary form must reproduce the above
> copyright notice, this list of conditions and the following disclaimer
> in the documentation and/or other materials provided with the
> distribution.
>    * Neither the name of Google Inc. nor the names of its
> contributors may be used to endorse or promote products derived from
> this software without specific prior written permission.
>
> THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS
> "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT
> LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR
> A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT
> OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,
> SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT
> LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE,
> DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY
> THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
> (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
> OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

## shared_preferences

- Package/version: [shared_preferences 2.5.5](https://pub.dev/packages/shared_preferences/versions/2.5.5)
- License: BSD-3-Clause. The locked source package retains the following notice:

> Copyright 2013 The Flutter Authors
>
> Redistribution and use in source and binary forms, with or without modification,
> are permitted provided that the following conditions are met:
>
>     * Redistributions of source code must retain the above copyright
>       notice, this list of conditions and the following disclaimer.
>     * Redistributions in binary form must reproduce the above
>       copyright notice, this list of conditions and the following
>       disclaimer in the documentation and/or other materials provided
>       with the distribution.
>     * Neither the name of Google Inc. nor the names of its
>       contributors may be used to endorse or promote products derived
>       from this software without specific prior written permission.
>
> THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
> ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
> WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
> DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT OWNER OR CONTRIBUTORS BE LIABLE FOR
> ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
> (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
> LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON
> ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
> (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
> SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

## sqflite (Preview 2.8)

- Packages/versions: [sqflite 2.4.6](https://pub.dev/packages/sqflite/versions/2.4.6), with sqflite_android 2.4.6, sqflite_common 2.5.17 and sqflite_platform_interface 2.4.4. Saved games use it, as Lichess does. On Android it uses the system SQLite, so it adds no native library.
- License: BSD-2-Clause. The locked source packages retain the following notice:

> BSD 2-Clause License
>
> Copyright (c) 2019, Alexandre Roux Tekartik
> All rights reserved.
>
> Redistribution and use in source and binary forms, with or without
> modification, are permitted provided that the following conditions are met:
>
> * Redistributions of source code must retain the above copyright notice, this
>   list of conditions and the following disclaimer.
>
> * Redistributions in binary form must reproduce the above copyright notice,
>   this list of conditions and the following disclaimer in the documentation
>   and/or other materials provided with the distribution.
>
> THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
> AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
> IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
> DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE
> FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
> DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR
> SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
> CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY,
> OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
> OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

- Dependency: [synchronized 3.6.1+1](https://pub.dev/packages/synchronized/versions/3.6.1+1). License: MIT. The locked source package retains the following notice:

> MIT License
>
> Copyright (c) 2016, Alexandre Roux Tekartik.
>
> Permission is hereby granted, free of charge, to any person obtaining a copy
> of this software and associated documentation files (the "Software"), to deal
> in the Software without restriction, including without limitation the rights
> to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
> copies of the Software, and to permit persons to whom the Software is
> furnished to do so, subject to the following conditions:
>
> The above copyright notice and this permission notice shall be included in all
> copies or substantial portions of the Software.
>
> THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
> IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
> FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
> AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
> LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
> OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
> SOFTWARE.

## intl

- Package/version: [intl 0.20.3](https://pub.dev/packages/intl/versions/0.20.3)
- License: BSD-3-Clause. The locked source package retains the following notice:

> Copyright 2013, the Dart project authors.
>
> Redistribution and use in source and binary forms, with or without
> modification, are permitted provided that the following conditions are
> met:
>
>     * Redistributions of source code must retain the above copyright
>       notice, this list of conditions and the following disclaimer.
>     * Redistributions in binary form must reproduce the above
>       copyright notice, this list of conditions and the following
>       disclaimer in the documentation and/or other materials provided
>       with the distribution.
>     * Neither the name of Google LLC nor the names of its
>       contributors may be used to endorse or promote products derived
>       from this software without specific prior written permission.
>
> THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS
> "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT
> LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR
> A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT
> OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,
> SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT
> LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE,
> DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY
> THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
> (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
> OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

## cupertino_icons

- Package/version: [cupertino_icons 1.0.9](https://pub.dev/packages/cupertino_icons/versions/1.0.9)
- License: MIT. The locked source package retains the following notice:

> The MIT License (MIT)
>
> Copyright (c) 2016 Vladimir Kharlampidi
>
> Permission is hereby granted, free of charge, to any person obtaining a copy of
> this software and associated documentation files (the "Software"), to deal in
> the Software without restriction, including without limitation the rights to
> use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of
> the Software, and to permit persons to whom the Software is furnished to do so,
> subject to the following conditions:
>
> The above copyright notice and this permission notice shall be included in all
> copies or substantial portions of the Software.
>
> THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
> IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS
> FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
> COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER
> IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN
> CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

<a id="flutter-image_picker-preview-28-draft"></a>

## Flutter image_picker (Preview beta.10)

Photo capture and selection use [image_picker 1.2.4](https://pub.dev/packages/image_picker/versions/1.2.4),
with `image_picker_android 0.8.13+25` locked in pubspec.lock. Source:
[Flutter packages](https://github.com/flutter/packages/tree/72fcf09ad26494caf6c4a94e16898ad6b7b31d23/packages/image_picker).
Both use BSD-3-Clause; their full notices are included by Flutter's generated
package license registry. The plugin owns temporary camera grants and Android
lost-photo recovery. Open Board Scanner model terms and disclosures are unchanged.

<a id="open-board-scanner-preview-27-draft"></a>

## Open Board Scanner (Preview 2.7)

- Source: [Open Board Scanner](https://github.com/Dash1971/open-board-scanner/tree/5c2b9bea9788ba8b8daeb48d22b98c665c34f4ef), revision `5c2b9bea9788ba8b8daeb48d22b98c665c34f4ef`.
- Android `BoardScanCore.kt` adapts `boardscan/pipeline.py` and `boardscan/geometry.py`.
- Code and published `models-v4` weights: AGPL-3.0-only. The complete [license](assets/board_scanner/LICENSE.txt), [weight license/training disclosure](assets/board_scanner/MODEL-LICENSE.md) and [model pins](MODEL_PROVENANCE.md#open-board-scanner) are retained with the app.
- The model notice discloses noncommercial artwork, copyrighted diagram photos/scans, app screenshots, artwork of unstated terms, and publisher/teacher PDFs, including the additional v7 book sources. Training images and intermediate training checkpoints are excluded from Mobile Maia’s repository and APK. This disclosed training basis is accepted for Mobile Maia; it is not a claim of F-Droid adjudication.

## Maia-3 Dev 5M conversion

The Dev flavor uses [Maia3-5M](https://huggingface.co/UofTCSSLab/Maia3-5M); official Preview uses 79M. The 5M ONNX file is 21,346,652 bytes with SHA-256 `ddae2aa893b5ca7ec94d24178871f1c337d09fd72ff38abe8d76b8ecf08cb942`. It retains Maia-3’s AGPL-3.0 terms. Checkpoint and export references are in [model provenance](MODEL_PROVENANCE.md).

<a id="open-brilly-finder--preview-27-draft"></a>

## Open Brilly Finder — Preview 2.7

- Project: <https://github.com/Dash1971/open-brilly-finder>
- Pinned revision: `59cab58a8b63387d9775252f03a6875fe451f697`
- Source: [`noSweatBrilliantExchange.ts`](https://github.com/Dash1971/open-brilly-finder/blob/59cab58a8b63387d9775252f03a6875fe451f697/studies/brilliant-exchange-2026-11-22/model/noSweatBrilliantExchange.ts)
- Source SHA-256: `eaee76561ebbd229887a149285a1c109a8522f7d4931610a1577dfb9fd004fb8`
- Model: `mute-exchange-model.json`; exact bytes/checksum in [model provenance](MODEL_PROVENANCE.md).
- Code/model license: [AGPL-3.0-only](https://github.com/Dash1971/open-brilly-finder/blob/59cab58a8b63387d9775252f03a6875fe451f697/LICENSE), reproduced by this repository's root LICENSE.
- Source lineage: Mute Chess / Mute Chess Research; upstream
  [source boundaries](https://github.com/Dash1971/open-brilly-finder/blob/59cab58a8b63387d9775252f03a6875fe451f697/THIRD_PARTY.md).

`lib/src/brilliant_exchange.dart` ports the static-exchange test, 91-feature
extractor and tree inference to Dart, using existing dartchess legal positions.
The model is bundled byte-for-byte. Existing En Croissant-derived code and GPL
notices above remain for the other grades and the differential test reference.
The app's About screen links both projects.

`test/fixtures/brilly-exchange-parity.json` is the exact 360-case upstream
`parity-fixtures.json`, SHA-256
`4c049a91c96043de607e221149cbf2e4c7a7db293f6a6558e37a1a5719f3cbd6`.
It is a test-only regression fixture, excluded from the application assets.
The upstream source boundaries retain third-party rights in public game records
and observed review labels; this notice grants no new blanket license over them.
`brilly-exchange-edges.json` contains 21 constructed boundary cases, generated
by the pinned reference with synthetic engine scores. Neither fixture is an
independent accuracy benchmark. No upstream imagery or training dataset is bundled.

## Lichess PGN annotation symbols

`lib/src/lichess/widgets/pgn_annotations.dart` adapts the canonical NAG symbol
table and display lookup from Lichess Mobile's `lib/src/widgets/pgn.dart` at
`d675ab834b246d1fffdb8b4e7ee770738929533d`, copyright the Lichess contributors,
under GPL-3.0. The symbol slice removes theme dependencies while retaining the
upstream symbol values and unknown-code behavior. The complete GPL text is
bundled in `lib/src/lichess/LICENSE` and registered in About. Exact hashes and
adaptations are in `lib/src/lichess/UPSTREAM.md`.

## In-app attribution — Preview 2.8

About links Lichess Mobile, Open Board Scanner and Open Brilly Finder directly.
View licenses includes the existing GPL/AGPL texts and the bundled scanner model
and training-source disclosures. These visible credits do not change component
licenses or Mobile Maia’s combined AGPL-3.0-only license.

<a id="book-review--preview-28-draft"></a>

## Book review

Book boundary/display behavior and the book outline are adapted from the
AGPL-3.0 Lila fork in [Dash1971/lila PR #19](https://github.com/Dash1971/lila/pull/19),
merge `236891dc6785f8e0eb268f3cba254fb4596910a9`, including
`ui/analyse/src/noSweatBook.ts`, `noSweatOpening.ts`,
`ui/lib/src/nosweat/book.ts` and the ten `translation/dest/site` Book strings.
The Flutter port uses the existing bundled CC0 opening table. No additional
font, runtime or opening dataset is packaged. The combined app remains AGPL-3.0-only.

## Lichess platform plugins

- [sound_effect 0.2.0](https://pub.dev/packages/sound_effect/versions/0.2.0): GPL-3.0; [Lichess source](https://github.com/lichess-org/flutter-sound-effect).
- [file_picker 13.6.0](https://pub.dev/packages/file_picker/versions/13.6.0): MIT; copyright 2018 Miguel Ruivo.
- [share_plus 13.3.1](https://pub.dev/packages/share_plus/versions/13.3.1): BSD-3-Clause; copyright 2017 Flutter project authors.
- [url_launcher 6.3.3](https://pub.dev/packages/url_launcher/versions/6.3.3): BSD-3-Clause; copyright 2013 Flutter Authors.
- [wakelock_plus 1.8.2](https://pub.dev/packages/wakelock_plus/versions/1.8.2): BSD-3-Clause; copyright 2020–2023 creativecreatorormaybenot.

These plugins replace app-owned Android bridges. Their platform implementations
and dependencies are pinned in pubspec.lock; full license texts are bundled in
Flutter's license registry and available from the app's Licenses screen. The
[reference Lichess dependency set](https://github.com/lichess-org/mobile/blob/88728a4c9807e1a2b35596b144b63e25a3ff82cc/pubspec.lock)
uses these same five versions. Sound assets retain their separate attribution above.
