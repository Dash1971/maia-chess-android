# Drill menu refinements — reviewed specification

Status: published in [Preview 2.7.0-beta.3](https://github.com/Dash1971/maia-chess-android-preview/releases/tag/v2.7.0-beta.3).
See [qualification and cleanup](https://github.com/Dash1971/maia-chess-android-preview/blob/c601bafb8cb0b53ab2dab6057b94a92744d41b0b/docs/releases/preview-2.7.0-beta.3.md). Related: [#285](https://github.com/Dash1971/maia-chess-android-preview/issues/285).

The [result/reset refinement](DRILL_RESET_RESULTS_27.md) is published in beta.4
and supersedes the setup/result details below. This page retains the beta.3 specification.

## Screen flow

**Home → bottom-right ⋮ → Endgame drills → setup → Start drill → existing game screen.**

- Home tools popup: 256–320 dp wide, 64 dp minimum rows, slightly more padding.
- Drill dropdown: at least 64 dp tall, with padded menu rows. Long names and
  large text wrap instead of being clipped. No White/Black selector in setup.
- Setup: drill, Maia strength, optional pawn checkbox, time and optional custom
  increment, clock help, Resume when applicable, Start, then **Goal & technique**.
- The info button opens **Practice tips** with the approved copy below.
- After finishing: full-width **New position**, then **Return to menu**;
  Retry, Analysis and Save game remain available.
- Return to menu opens setup without a new attempt or automatic archive save.
  Finished history is no longer accessible there; save it before leaving if
  wanted. No confirmation or history-loss warning is added.
- Back from play also returns to setup. Back from setup returns Home, retaining
  the existing protection after an actual checkpoint failure.
- Every new entry from Home opens setup, including after completing a drill or
  restarting the app. Only an unfinished attempt offers **Resume drill**.
- Resume keeps the exact attempt, assigned color, position and clock state.
  Storage retry stays in setup rather than reopening a completed board.

## Actual widget renders

Host-rendered Flutter widgets, not Android device captures. Left: larger setup
selector and technique. Middle: practice tips. Right: result after resigning,
with New position and Return to menu.

<table><tr>
<td><img src="images/drill-menu-refinements/phone-setup.png" width="240" alt="Drill setup with larger selector, own pawns and ten seconds"></td>
<td><img src="images/drill-menu-refinements/phone-tips.png" width="240" alt="Approved practice tips without a course reference"></td>
<td><img src="images/drill-menu-refinements/phone-completed.png" width="240" alt="Drill result with New position and Return to menu"></td>
</tr></table>

## Collection and defaults

See the [ordered table](ENDGAME_DRILLS_27.md#use). The two general pawn
collections stay first. Then: queen; queen with pieces; two queens; two queens
with pieces; two pawns; queen and rook; two rooks; rook; rook and pawn; rook and
three pawns; two bishops; bishop and knight. Lucena and Philidor remain last
with their existing fixed structures.

- Queen through rook mating drills, including both with-pieces drills: **10 s**.
- Pawn collections, two pawns, rook and pawn, rook and three pawns: **30 s**.
- Two bishops, bishop and knight, Lucena and Philidor: **1 min**.
- First-use defaults do not overwrite a previously saved time or increment.
- Presets include 5 s and 10 s; custom seconds, increments and Unlimited remain.
- Maia retains the existing +30 s in timed drills. Clocks activate on the first
  legal player move; pacing follows Maia's initial clock and increment.

## New position families

**Queen + king with pieces** and **Two queens with pieces** use the existing
mating-position generator. Each always includes one own bishop, one own knight
and two own pawns. Maia has a lone king. These two drills have no pawn option;
the older No pawns preference does not affect them.

Starts are generated at random, not drawn from a 512-layout bank. The existing
last-16 exclusion, automatic color assignment and chess-preserving transforms
apply. The spare minor pieces begin protected by the player's king, and the
opponent cannot immediately capture a queen. Both kings are safe, the start
is nonterminal and there is no mate in one. Bounded failure retains the current
attempt and offers the existing error/retry path. Existing certified banks and
the original generator's deterministic sequences remain unchanged.

The player clears their own pieces and pawns from the mating area using
premoves, then executes the normal mating technique. The drills have no scripted
solution or requirement to sacrifice the spare material. They run entirely in
GamePage, including stacked premoves, assets, clocks, feedback, lifecycle,
analysis, retry and explicit saving. No second play implementation is added.

## Practice tips

**Become a time-scramble endgame master!**

Practice until you can do the patterns blindfolded, in your sleep.

We recommend enabling **Multiple premoves** in Settings, premoving as much as
possible in the drills, and gradually reducing your time to a few seconds.

No paid-course reference appears in the UI. The standard-technique summaries
and position families are authored for this app; no course content is included.

## Validation and channel scope

Regression coverage includes completed and unfinished reentry, explicit Return
to menu, Resume, storage retry, exact new-mode recovery, saved time preservation,
original generation certificates, both colors and required own pawns, material
safety, last-16 exclusion, shared board/premoves, enlarged Home menu, and all ten
locales at 200% text on compact layouts.

This is a Preview feature follow-up. Stable has no drill implementation to patch;
Stable receives it through the separately authorized 2.7 promotion. No shared
build, CI or verification tooling changes require a companion PR.
