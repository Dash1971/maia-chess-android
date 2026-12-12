# Drills

Open **Endgame drills** on Home. Choose a goal/technique, Maia rating and time,
then **Play**. The app assigns your color and puts your pieces at the
bottom; Home's White/Black/Random choice does not select the drill side.

The sixteen collections cover pawn wins/draws, mating material, rook endings,
Lucena and Philidor. The picker shows the selected goal and technique. Optional
**Include pawns** choices apply where offered; the with-pieces collections have
their required additional material.

## Practice

Drills use the ordinary game board, promotion, premoves, history and menus.
Maia plays the other side. Use [Maia settings](MAIA_SETTINGS.md) for the shared
human timing and input preferences.

Timed practice begins with your first legal move. Menus and promotion choices
keep the clock running; backgrounding/Analysis pauses it and returning resumes
play. Takeback does not refund time or restore the initial inspection period.
The drill clock allowances and start policy are linked below.

## Resume, retry and save

Returning to the drill entry shows setup. **Resume drill** is available for an
unfinished attempt; it does not replace your ordinary game's separate recovery.
Resetting drill defaults does not delete saved games, captures or the resumable
attempt.

At completion, the outcome appears before the actions become active, preventing
accidental taps. The actions are one stack of full-width buttons, as in
Lichess's game result dialog, with **New position** first. **Retry** repeats the position/color and chosen setup;
**New position** chooses another start. **Analysis** lets you inspect the result,
and **Drill menu** returns to setup. You can dismiss the result to inspect the
final board.

**Save** appears once a drill is finished, in the result and in the drill
menu. It keeps the drill in [Recent games](PGN_AND_RECENT_GAMES.md), where it
keeps its drill label when reopened. Finished drill history is not saved
merely because you visited Analysis or left the screen.

Maia-specific choices: [shared drill play and clocks](LICHESS_DIFFERENCES.md#d10)
and [setup/results/saving](LICHESS_DIFFERENCES.md#d39).
Implementation: [Architecture](ARCHITECTURE.md#game-ownership-and-lifecycle).
