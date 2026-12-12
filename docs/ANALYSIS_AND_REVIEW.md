# Analysis and Review

Use **Analysis Board** on Home to explore a position, or open a game from
[Recent games](PGN_AND_RECENT_GAMES.md) to review it. The editor and PGN actions
can also open an Analysis screen above the current one; Back returns to its
source position or chooser.

## Navigate and explore

Select a move in the move list, tap the arrows to step, or hold them to reach
mainline endpoints or return from a variation. The board, engine output and move
list have separate regions so scrolling the moves keeps the controls available.
Opening names come from the bundled offline opening table.

Playing a legal board move in Analysis creates or follows a variation. Long-
press a move for the available variation actions. Game Review protects the
actual played line while allowing analysis variations to be edited. The editor
can load FEN or change pieces/metadata. Analysis Board’s **Load a position from
FEN** accepts the same input as the editor, including a four-field EPD or piece
placement alone. Placement alone keeps the shown side to move, applicable
castling rights and move counters. **Continue from here** starts a new game
from the selected position after confirmation, keeping the source game separate.

## Engines and computer analysis

Stockfish shows evaluated lines; tapping a line plays its first legal move in
the analysis tree. Maia shows human move-choice probabilities. An optional
second Maia compares another rating, and **Other** opens the full distribution.
The master assistance switch hides both engines' help. Ratings and the optional
Maia expected-score display are explained in [Maia settings](MAIA_SETTINGS.md).

The **Computer analysis** tab runs through the game, showing evaluations,
accuracy, a graph and move-quality counts. Choose Fast, Balanced or Thorough in
Settings. Long-press Run computer analysis (including rerun) to choose a quality for that run only; the menu marks the Settings quality. Graph points and classification counts select the corresponding move.
Stop cancels unfinished work; completed evaluations can appear before the
classification stage finishes. See [How moves are marked](MOVE_MARKS.md) for the rules, thresholds and board examples.

Book marks known opening theory through the last named opening position, including
intermediate moves. Its row has separate White/Black counts that jump to the next
matching move; Book moves are excluded from the other displayed grades.

Once a graph exists, **Expand analysis** opens a sheet using about 95% of the
available height, with a taller graph and the complete summary including Book.
Close it with X, Back, a downward drag or the visible outside area. Selecting a
graph point or count closes it and selects that move on the board. Expansion is
not saved; large text and landscape can scroll.

## What is retained

Saved-game Review retains changed variations, annotations and completed computer
analysis when leaving/backgrounding that screen. Merely navigating or flipping
never changes the saved game. Reopening restores the saved graph and markings
without starting a full rerun. Explicit reanalysis replaces evaluations and,
once classification completes, quality grades; comments, clock tags and other
annotations are preserved.

Standalone and child Analysis live only in memory. Closing them or losing the
Android process loses those edits. Use **Save PGN file**, **Share PGN** or
**Copy PGN** to keep a portable copy; see [PGN and Recent games](PGN_AND_RECENT_GAMES.md#export-and-analysis).

Maia-specific choices: [navigation](LICHESS_DIFFERENCES.md#d01),
[layout](LICHESS_DIFFERENCES.md#d02), [two Maia analyses](LICHESS_DIFFERENCES.md#d03),
[recorded analysis](LICHESS_DIFFERENCES.md#d15), [played-line protection](LICHESS_DIFFERENCES.md#d64)
and [in-memory Analysis](LICHESS_DIFFERENCES.md#d67).
Implementation: [Architecture](ARCHITECTURE.md#native-tree-and-analysis-handoffs).
