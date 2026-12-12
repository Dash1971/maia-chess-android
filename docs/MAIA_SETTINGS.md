# Maia settings

Choose the opponent's target-player rating on Home. Analysis has its own primary
rating and an optional second Maia rating, so changing a comparison does not
change your playing opponent. Ratings model human move choices, not calibrated
competitive Elo. Both Maia analyses use the same bundled model.

## Sampling and timing

**Temperature** changes how strongly Maia favors its likely moves.
**Top-P** keeps a cumulative group of likely choices before sampling. A lower
setting changes variety; it is not a guarantee of objectively strongest chess.
Temperature zero selects the most likely legal move and ignores Top-P while
retaining its saved value.

**Max variety in opening** broadens early-game sampling before returning to the
configured sliders. It does not force book replies. **Use move history** changes
the model's position context using the actual game/variation history; it is
optional and retains each game's selected mode.

**Human move timing** adds varied pauses to replies. Calculation time counts
toward the target pause while Maia’s clock continues running. Turning it off removes
the extra wait. See [Play and clocks](PLAY_AND_CLOCKS.md).

## Analysis display

Analysis probabilities describe the model's raw legal-move distribution, without
applying gameplay Temperature/Top-P. **Other** shows moves outside the compact
list. The optional **Show Maia win (score) %** displays expected score, with a
draw counting as half a point; it differs from a move's probability and Stockfish
assessment. Each Maia uses its analysis rating for both players. Flipping the
board changes orientation, not the meaning of the assessment.

Fast/Balanced/Thorough selects full-game computer-analysis quality. It does not
change Maia's playing rating. See [Analysis and Review](ANALYSIS_AND_REVIEW.md).

## Sampling capture and interface preferences

**Save Maia sampling data** is opt-in and local. Capture records actual decisions
without changing inference or random draws. The bounded store retains up to ten
captured games within a 64 MiB cap, deleting the oldest games first, independently
of Recent games. Turning capture off keeps existing data. Clear asks for confirmation;
decisions completed afterward start a new capture file. Save/share its report or JSONL
through the capture controls; clear it explicitly when no longer wanted. Exports
may contain private games and move choices, so review them before sharing.

Language and appearance are independent preferences. Settings provides ten UI
languages, theme/system-color choices, board/piece designs, sound/haptics and
clock/input preferences. As in Lichess, each choice is a row showing its value;
tapping it opens the choices. Resetting Settings restores its defaults without
erasing games or sampling captures; clearing captures is a separate action.

Maia-specific choices: [ratings/defaults](LICHESS_DIFFERENCES.md#d22),
[sampling](LICHESS_DIFFERENCES.md#d24), [opening variety](LICHESS_DIFFERENCES.md#d25),
[history](LICHESS_DIFFERENCES.md#d28), [capture](LICHESS_DIFFERENCES.md#d29),
[human timing](LICHESS_DIFFERENCES.md#d30) and [expected score](LICHESS_DIFFERENCES.md#d13).
Implementation: [Architecture](ARCHITECTURE.md#rules-and-model-boundaries).
