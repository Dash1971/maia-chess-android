# Architecture

Most Flutter UI and session parts share the library in lib/main.dart. Pure-Dart
endgame generation and Brilliant inference remain separate libraries.

| Area | Responsibility |
| --- | --- |
| lib/src/play.dart and game_presentation.dart | Game UI, board gestures, player rows, dialogs and routes. |
| lib/src/game_controller*.dart | One normal/drill game owner: moves, clocks, outcomes, Maia requests, saves, physical delivery and cancellation. |
| lib/src/lichess/model/common/local_game_clock.dart | Lichess-derived clock kernel; clock widgets listen separately from the board. |
| lib/src/endgame_drills.dart and endgame_drill_page.dart | Setup, positions, goals/results and explicit saving; gameplay reuses GameController/GamePage. |
| lib/src/analysis_board.dart and review.dart | In-memory position analysis, variation editing and saved-game Review. |
| lib/src/session_* and repository/store parts | Active slots, recent-game storage and recovery. |
| lib/src/native_tree.dart and lichess/model/common | Native move-tree/path ownership, annotations and played-line boundaries. |
| lib/src/pgn_* | Bounded parsing/import, portable evaluation/clock/NAG annotations and export. |
| lib/src/chessnut.dart and electronic-board parts | Connection/session ownership and board handoffs. |
| android/app/src/main/kotlin | Android engine, scanner and electronic-board bridges; Flutter plugins own documents, sharing, audio, links and wakelock. |

## Game ownership and lifecycle

Normal games and drills share the controller, board interaction and Lichess
FocusDetector. Engine requests are queued and bound to their position/session;
late work cannot update another position or screen. See
[current Maia choices](LICHESS_DIFFERENCES.md) for timing/board adaptations.

## Native tree and analysis handoffs

The played path distinguishes actual moves from editable variations. Review
saves content changes to its source game; cursor movement and flipping do not
write. Standalone/child Analysis lives in memory and never replaces the active
game slot. Continue from here uses an explicit new-game handoff.

## Rules and model boundaries

Standard chess legality and notation use dartchess/Lichess helpers. Maia gets
validated canonical positions and the selected history context. Models and
Stockfish run locally; no account/network stack is required.

## PGN entry and resource boundaries

In-app pickers and pasted PGN share decoding/parsing and validation. Inputs have
a 5 MiB boundary, games a 20,000-node bound and variations depth 64; there is no
separate per-line ply limit. Validate collections before committing imports.

## Local storage and recovery

Launch opens Home and archives interrupted ordinary games into Recent. Resume
uses saved clock readings without charging closed-app time. Saved games are
rows in one SQLite table and the live game is one JSON file, as in Lichess's
[`game_storage.dart`](https://github.com/lichess-org/mobile/blob/main/lib/src/model/game/game_storage.dart)
and [`offline_computer_game_storage.dart`](https://github.com/lichess-org/mobile/blob/main/lib/src/model/offline_computer/offline_computer_game_storage.dart).
The endgame drill checkpoint is one more file, in `endgame-drills/`, with no
database, like Lichess's offline game; a finished drill goes to Recent.
On the first 2.8 launch, games saved as files by older versions move into the
database, 100 at a time; each batch is committed on its own, so a move that is
stopped keeps what it finished. Each game's old files are deleted once its id
is in the table; a write that fails leaves the files for a retry at the next
launch. An old file that can't be read is moved to `set-aside/` (kept, noted
once, not scanned again). A
saved game that can't be read is skipped and left in place, with a notice;
known legacy conversion occurs when the item is selected. Export important
games as PGN.

Collection imports skip individual PGNs over 450,000 UTF-8 bytes, leaving room
for JSON quote escaping and the two PGN copies stored after an annotation save.
The move from old files sets aside any game whose row would pass 900,000 bytes
in `set-aside/`, out of Recent, so no row can exceed Android's read limit.

Source attribution and legal terms are in [third-party notices](../THIRD_PARTY_NOTICES.md).

## Stable release tooling

Stable retains its [release procedure](RELEASING.md), [shared process](SHARED_BUILD_PROCESS.md) and [build workspace safeguards](BUILD_WORKSPACE.md). Canonical Linux/F-Droid reproduction, signatures, upgrade checks and store publication remain separate gates.

<a id="architecture-map"></a>
<a id="rules-and-model-boundaries"></a>
<a id="game-ownership-and-lifecycle"></a>
<a id="native-tree-and-analysis-handoffs"></a>
<a id="imported-annotations-and-engine-actions"></a>
<a id="clock-accounting-and-display"></a>
<a id="pgn-entry-and-resource-boundaries"></a>
<a id="verification-and-source-accounting"></a>
<a id="android-bridges"></a>
