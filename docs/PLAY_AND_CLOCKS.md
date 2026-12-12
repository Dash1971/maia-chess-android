# Play and clocks

On Home, choose White, Black or Random, Maia's target-player rating, and a time
control, then tap **Play**. Maia models a person's move choices at that rating;
it is not a calibrated competitive Elo or a guarantee of mistake-free play.
For physical-board setup, use [Electronic boards](ELECTRONIC_BOARD_CONTINUATION.md).

## Moves and game controls

Tap or drag pieces and choose a piece when promoting. While Maia is thinking,
you can queue a premove; it executes only if legal when your turn arrives.
Settings offers multiple premoves and an optional execution charge. Use the
cancel-premoves control to clear the queue.

The game menu provides takeback, draw and resignation actions. Review opens the
current game's moves without playing them again. Back/Home from an unfinished
game uses the leave confirmation. Leaving saves best effort; a save warning
means the last committed checkpoint may be older than the board you just saw.

The move strip above the board lets you inspect played positions: tap a move
or use the arrows to step, and hold an arrow to reach Start or the latest move.
Tap the latest move to return to the live board. Rotating the phone keeps the
selected move in view.

## Time controls

In a control such as **5+3**, each player starts with five minutes and receives
three seconds after a move. Custom minutes/increment and Unlimited are available.
Human move timing can add pauses to Maia's replies while the real clock continues;
see [Maia settings](MAIA_SETTINGS.md).

Menus and promotion choices keep time running. Backgrounding the app or opening
Analysis pauses play; returning to play resumes an already running clock.
Takeback does not refund live elapsed time or increment. Clocks shown in history
and exported PGN remain the recorded readings rather than a new live-clock value.

Launch opens Home. Interrupted ordinary games appear as Unfinished in
[Recent games](PGN_AND_RECENT_GAMES.md). Open one to resume its saved position and
clock readings; time spent with the app closed is not deducted, and the clock
waits for the next move before starting again.

## Draws

The game can offer a draw claim when a reached position qualifies for threefold
repetition or the fifty-move rule. While the claim dialog is open, the clock
and Maia wait for your answer. Yes claims the draw; No resumes play. Settings
offers **Claim draw on threefold repetition automatically**, off by default.
When enabled, a third repetition ends the game without asking; a fifty-move
claim still asks.
Fivefold repetition and the seventy-five-move rule end the game automatically,
with checkmate taking precedence. Draw offers to Maia use its endgame assessment.
Electronic-board repetition handling is described in the board guide.

Maia-specific choices: [premoves](LICHESS_DIFFERENCES.md#d04),
[draw offers](LICHESS_DIFFERENCES.md#d21), [draw claims](LICHESS_DIFFERENCES.md#d47), [claim choices](LICHESS_DIFFERENCES.md#d86),
[saved clocks](LICHESS_DIFFERENCES.md#d60), [leaving a game](LICHESS_DIFFERENCES.md#d61)
and [focus/clock handling](LICHESS_DIFFERENCES.md#d62).
Implementation ownership: [Architecture](ARCHITECTURE.md#game-ownership-and-lifecycle).
