> **Stable 2.7.0 released, December 5, 2026:** [download and release notes](https://github.com/Dash1971/maia-chess-android/releases/tag/v2.7.0) · [qualification and distribution](release-notes/v2.7.0-verification.md). The current feature behavior below ships in Stable 2.7. Dated Preview development and verification records retain their original sources, outcomes and limits.

<a id="endgame-drills--preview-27-candidate"></a>

# Endgame drills — Preview 2.7

Published in [Preview 2.7.0-beta.5](https://github.com/Dash1971/maia-chess-android-preview/releases/tag/v2.7.0-beta.5); first introduced in beta.1. Stable promotion is separate. See
[issue #285 and the reviewed specification](https://github.com/Dash1971/maia-chess-android-preview/issues/285#issuecomment-7250859581).
Beta.5 uses the direct Home shortcut described in [Home layout](HOME_LAYOUT_27.md). Beta.4 uses the Home tools menu introduced by [scanner PR #283](https://github.com/Dash1971/maia-chess-android-preview/pull/283).

The shared GamePage behavior below is published in beta.2 from [PR #290](https://github.com/Dash1971/maia-chess-android-preview/pull/290). Beta.1 retains the earlier drill screen; [Build channels](BUILD_CHANNELS.md) maintains current status.

**Controller migration published in Preview beta.7:** clock/undo/menu/background
corrections are marked below. The release links describe published builds;
[source ownership and decision evidence](ARCHITECTURE.md#clock-accounting-and-display) are separate.

## Setup, reset and result controls published in beta.4

The separate [Home layout follow-up](HOME_LAYOUT_27.md) adds a direct
**Endgame drills** button alongside Scan board. Beta.4 still uses the tools menu.

**Settings → Reset settings to default** also resets drill setup choices,
including each drill's remembered time, increment, strength and pawn preference.
Saved games, sampling data and the resumable drill checkpoint are preserved.
Resume retains that attempt's position and original clocks; a fresh Start uses
the reset defaults.

The setup places goal and technique below the picker, uses one rating line and
one timed-clock caption, and keeps Start drill below the scrollable controls.
Resume drill retains its label and appears as an outlined action above Start.
The seven optional pawn choices use an **Include pawns** switch (on by default),
preserving saved choices. Both with-pieces drills still require own pawns and
have no pawn option. Short screens can scroll the complete form.

The revised result dialog shows the outcome immediately, then reveals its actions
**1.5 seconds later** to avoid accidental time-scramble taps. Retry and New position
are the main pair; Analysis, Save game and Drill menu form a quieter row. There
is still no confirmation for leaving finished history. These follow-up changes are published in beta.4; beta.3 retains its earlier setup and results. See [the specification and host renders](DRILL_RESET_RESULTS_27.md).

## Earlier menu refinements — beta.3 history

Beta.3 adds two with-pieces drills, larger setup/menu tap
areas, technique descriptions and practice tips. It fixes entry so **Home → ⋮ →
Endgame drills** always opens setup; only an unfinished attempt offers **Resume
drill**. A finished attempt has **New position**, **Drill menu** (called Return to menu in beta.3), Retry,
Analysis and Save game. Returning to setup leaves finished history behind
without a confirmation; Save game remains available before leaving.

The table below describes the published beta.3 defaults.
The [reviewed follow-up specification](DRILL_MENU_REFINEMENTS_27.md) records the
screen flow and test scope. The shared playing mechanics remain those in beta.2.

## Use

Open **Home → Endgame drills** in beta.5 (beta.4: **Home → ⋮ → Endgame drills**). Choose a drill, Maia strength and time.
Your color is assigned automatically, with your pieces at the bottom.
The ordinary Home screen’s White/Black/Random controls do not apply to drills.

| Drill | Goal | Initial player time |
| --- | --- | --- |
| Pawn endgames: Win | Convert the win | 30 seconds |
| Pawn endgames: Hold a draw | Draw or win | 30 seconds |
| Queen vs. king | Checkmate | 10 seconds |
| Queen + king with pieces | Clear own material, then checkmate | 10 seconds |
| Two queens vs. king | Checkmate | 10 seconds |
| Two queens with pieces | Clear own material, then checkmate | 10 seconds |
| Two connected pawns vs. king | Convert the win | 30 seconds |
| Queen and rook vs. king | Checkmate | 10 seconds |
| Two rooks vs. king | Checkmate | 10 seconds |
| Rook vs. king | Checkmate | 10 seconds |
| Rook and pawn vs. king | Convert the win | 30 seconds |
| Rook and three connected pawns vs. rook | Convert the win | 30 seconds |
| Two bishops vs. king | Checkmate | 1 minute |
| Bishop and knight vs. king | Checkmate | 1 minute |
| Lucena | Convert the win | 1 minute |
| Philidor | Draw or win | 1 minute |

Defaults apply only when a drill has no saved time. Each drill remembers its
last chosen time; saved presets, custom controls and increments are retained.
Maia strength initially uses Home's play rating; drills then remember their own
shared rating without changing Home.

The first two collections mix single-pawn endings, pawn races, and creating or
defending against passed pawns. Each has 86 single-pawn bases, 85 race bases,
and 85 passed-pawn or blocked-pawn-defense bases, plus their file reflections.
They contain only kings and pawns, with at most seven pieces. Starting outcomes
are certified; a draw or win succeeds in the defensive collection. A loss on time is not a held draw.

Both kings are included. **Include pawns** defaults on for the seven original mating drills;
turning it off removes the optional pawns. The seven pawn/technique drills always keep their
required pawn structures. The two **with pieces** drills add the player's own
bishop, knight and two pawns alongside the mating material. They have no pawn
option and always include those own pawns; the older **No pawns** preference does
not affect them. Park the spare material clear of the mating
area with premoves; it does not need to be captured. Lucena practices converting
the win; Philidor practices holding the draw. A win also succeeds in Philidor. Promotion alone does not end
an exercise: play continues until the game ends.

**New position** starts another position of the same drill, strength, time and
pawn setting, with a newly assigned color. **Retry** repeats the exact starting
position and color with fresh clocks. Neither action prompts you to save.

**Move to start** appears with both clocks stopped. Your first legal move
activates its clock without increment. Later moves receive the selected increment. Each side spends its own remaining time. Retry and New position reset both clocks; pause, Resume and recovery
retain their activation state and remaining times. Restoring an existing attempt
never adds another bonus; older equal-time checkpoints keep their saved clocks.
Retry and New position start fresh with the new allowance. Published shared-
GamePage betas restored recorded clock snapshots on takeback, with the regular
fallback for beta.1 checkpoints lacking per-move history. This is implementation
history; the original reviewed scope prohibits live refunds.

The **controller migration source** keeps current remaining time on takeback,
refunds neither elapsed time nor increments, and grants no new inspection or
bonus. Exact/unknown historical pairs remain available for Review/PGN; they do
not determine live undo time. Missing older pairs remain honestly unknown.

Drills honor **Human move timing** in Settings and use the regular game's timing
function with **Maia's initial allowance and the selected increment**. Both
regular games and drills select pacing using [Lichess's speed categories](https://lichess.org/faq#time-controls):
initial seconds + 40 × increment. Below 180 estimated seconds uses bullet pacing
(including shorter controls); 180–479 uses blitz pacing. Rapid, classical and
Unlimited retain the default distribution. A two-minute drill gives Maia 2:30:
2+0 therefore uses bullet pacing, while 2+1 gives Maia 2:30+1 and uses blitz.
The remaining clock does not select the timing profile. With timing off, Maia
moves when inference finishes. Maia pays for inference and any response delay, and can flag. Opening variety does
not override drill sampling, including restored attempts; the chosen Temperature
and Top-P still apply.

Drills run in the existing `GamePage`. Board interaction, single and stacked
premoves, history navigation (including long-press jumps), flip, menus, feedback,
clock display, wake lock and responsive layouts use the ordinary playing path.
The same premove settings apply, including the optional 0.1-second charge.
Use the bottom **Game menu** for Retry, New position and explicit Save game.

Choose a preset, Unlimited, or a custom 1–3600 seconds with a 0–30 second
increment. In timed drills, Maia starts with **30 extra seconds**: 30 seconds
for the player gives Maia 60; two minutes gives Maia 2:30. Both sides receive
the same increment. Unlimited leaves both clocks untimed. No extra setting is
added. Flags use the app's normal results: the opponent wins unless it lacks possible mating material, in which
case the result is a draw. Winning on time succeeds in every drill; a draw
succeeds in the two defensive drills. The PGN retains that actual result and
per-side PGN time-control tags. `TimeControl` is `?` for unequal timed
controls, with `WhiteTimeControl` and `BlackTimeControl` recording each side.
Unlimited remains `-`; legacy equal-time attempts retain their old control.
`XMobileMaiaDrillMaiaTimeSeconds` records Maia’s initial allowance. These are
PGN header extensions, following the [per-side convention used by DroidFish](https://github.com/peterosterlund2/droidfish/blob/master/DroidFishApp/src/main/java/org/petero/droidfish/gamelogic/GameTree.java);
the games still reopen in the normal reader.

Back pauses and returns to drill setup, retaining the latest attempt in memory
even if a checkpoint write fails. Retry saves those retained moves. Home asks
before leaving only when the latest checkpoint actually could not be saved.
Leaving setup performs the same check: Cancel retains the attempt, and Continue
allows leaving with unsaved moves. If writing now succeeds, no warning appears.
Home from Analysis also respects Cancel. A successful later write clears a
checkpoint failure; an outstanding Save game error remains until that archive
write also succeeds. Resume restores the same attempt.
Current 2.7 source follows D62/#394: menus, sheets, claim dialogs and promotion do not pause clocks. Actual loss of visible foreground focus pauses work; returning resumes automatically. There is no manual Resume requirement after backgrounding. The first legal move starts a fresh/resumed clock without increment; live takebacks never grant untimed inspection or refunds. Existing queued premoves remain queued across focus changes and are checked normally on execution.

Analysis uses the configured Analysis rating, optional second Maia and analysis quality. It stays only in memory; returning to the playing screen resumes through the same focus handling. Repeated Home drill-entry taps open one setup route.

During New position or Retry preparation, the game menu is disabled;
Back cancels preparation, and setup also provides Cancel. A storage error offers **Retry**:
it rereads a saved attempt after a restore failure, or retries saving the current
paused attempt. Failed restores return to setup without rewriting the checkpoint
or showing the normal Home screen. All checkpoint metadata is parsed before
publishing a recovered attempt. Reset actions are guarded before their first
write; Back can cancel during that write without restarting the old clock.
Failed directory initialization is retried rather than cached permanently.
With no loaded attempt, Back can leave setup without changing its
checkpoint. Start can retry a failed first save or explicitly replace a corrupt
drill after a successful save. Unknown-format checkpoints are skipped and preserved under D65; an actual active-slot replacement must first preserve unsupported generations. Preservation failure still blocks that write.

## Saving

Drills **never save automatically to Recent games**. To keep an attempt, choose
**Game menu → Save game**. A brief “Saved to Recent games” message confirms it. Saving
again updates that entry. If saving fails, Retry completes the requested save
to Recent games, including after returning to setup. A checkpoint write alone
is not reported as a successful archive save. If you later continue the saved
copy as a normal game, its later moves are preserved when saving the practice copy again.

Sampling capture retains fractional-minute controls (for example, `0.5+0` for
30 seconds) and records Maia's initial seconds separately.

The separate drill checkpoint is only for recovery and Resume; it is not a
Recent games entry. Save PGN file, Share PGN and Copy PGN use the existing
Include analysis option. Saved evaluations and move annotations are retained.
Opening or importing a drill PGN elsewhere does not automatically start a timed drill.

## Variety and offline use

Bare mating drills generate fresh legal positions within a restricted winning
family, using bounded retries and certified fallbacks. The two with-pieces drills
extend that generator with protected own minor pieces and required own pawns.
They generate random starts rather than using a 512-position bank. Generation
is bounded; failure leaves the previous attempt available. Neither king starts
in check, there is no mate in one, and Maia cannot immediately capture a queen.
Each pawn/technique variant has **256 base positions plus their file reflections: 512 distinct layouts**.
Either color can be assigned; color swaps are not counted toward the 512.
The last 16 starts are excluded from New position; Retry deliberately repeats one.

All existing constrained banks have development-time tablebase certificates for the
intended win/draw result. Philidor contains equal coverage of its third-rank
barrier and rear-check transition. These are practical games against Maia,
whose moves may differ from textbook defense. There is no forced solution line.

The app uses its existing Maia model. It downloads no tablebases or new model,
and makes no tablebase requests. Position strings total about 120 KiB before
compilation/compression. Tests, certificates and documentation are not bundled
as app assets; per-release APK sizes are recorded in the release evidence.

These are standard checkmate patterns and endgame techniques. Positions and
technique summaries are authored for this app; no course PGNs, annotations or
lesson lines are distributed.

## Shared game screen

These host renders show the shared game screen introduced after beta.1.
This is the existing game screen in drill mode, including its move-history
navigation and menu. The drill name, goal and result actions remain specific to
practice.

<img src="images/drill-shared-board/phone-playing.png" width="300" alt="Drill on phone with the regular player rows, clock tiles and move strip">

![Landscape phone with shared game panel](images/drill-shared-board/landscape-playing.png)
![Tablet with shared game panel](images/drill-shared-board/tablet-playing.png)

<a id="host-renders"></a>

## Beta.1 host renders

These show the actual Flutter widgets rendered by host tests, not an Android
build or a claim of physical-tablet testing.

<table><tr><th>Pawn win setup</th><th>Before the first move</th><th>After moving</th></tr>
<tr><td><img src="images/endgame-drills/phone-setup.png" width="230" alt="Pawn wins first in the drill list"></td>
<td><img src="images/endgame-drills/phone-ready.png" width="230" alt="Ready position with Move to start and frozen clocks: player 2:00, Maia 2:30"></td>
<td><img src="images/endgame-drills/phone-playing.png" width="230" alt="After the first move and Maia reply, the player's clock runs"></td></tr></table>

<table><tr><th>Pawn draw setup</th><th>Ready to defend</th><th>Explicit saving</th></tr>
<tr><td><img src="images/endgame-drills/phone-draw-setup.png" width="230" alt="Pawn draw collection setup"></td>
<td><img src="images/endgame-drills/phone-draw-ready.png" width="230" alt="Hold the draw with Move to start"></td>
<td><img src="images/endgame-drills/phone-menu.png" width="230" alt="Save game in the three-dot menu"></td></tr></table>

![Tablet: fixed board and Move to start](images/endgame-drills/tablet-ready.png)

## Authoring and checks

Beta.4 passed exact-source CI, independent Linux reproduction, established signing/reconstruction, all 18 ARM64/79M native tests, actual signed beta.3 upgrade, installed reset/recovery/result/layout checks and all 3 archive/restart fixtures. [Evidence and cleanup](https://github.com/Dash1971/maia-chess-android-preview/blob/c601bafb8cb0b53ab2dab6057b94a92744d41b0b/docs/releases/preview-2.7.0-beta.4.md) record scope and limits.

Beta.3 passed fresh exact-source CI, independent Linux reproduction, production signing/reconstruction, all 18 ARM64/79M native tests, actual signed beta.2 upgrade and installed new-collection/navigation/layout checks. [Release evidence](https://github.com/Dash1971/maia-chess-android-preview/blob/c601bafb8cb0b53ab2dab6057b94a92744d41b0b/docs/releases/preview-2.7.0-beta.3.md) records the PGN fixture repair, limits and completed cleanup.

Beta.2 passed exact-source Linux reproduction, signing, full ARM64/79M native checks and installed production-APK drill qualification. A played beta.1 drill migrated to version 2 with the same moves and initial allowance. Fresh clocks stayed frozen until moving; actual Maia reply, restart/Resume, explicit saving, PGN clock tags, Retry and shared-screen layouts passed. [Release evidence](https://github.com/Dash1971/maia-chess-android-preview/blob/c601bafb8cb0b53ab2dab6057b94a92744d41b0b/docs/releases/preview-2.7.0-beta.2.md) records the exact checks and limits.

`endgame_positions.dart` provides position generation. `EndgameDrillsPage` contains
setup; `EndgameDrillController` prepares positions and stores a separate normal-game
record. It has no live move loop, running clocks or inference loop. `GamePage`
owns live play, menus, lifecycle, review and feedback. Only drill preparation,
goals/results, first-move activation, asymmetric initial time and separate
persistence are mode-specific. The temporary shared-board/widget wrappers from
the first #290 revision have been removed.

Recovery reads beta.1's version-1 checkpoints and writes version 2 containing the
normal game record and clock history. It retains the original initial allowance;
restoring never adds 30 seconds. Unsupported newer formats remain untouched.
Electronic-board support and release tooling are unchanged. Stable promotion is
separate.

PR #290 author host validation: **2,342 Preview tests pass**, with the existing
Dev-only diagnostics test skipped; 210 focused checks pass. Static analysis and
localization contracts pass. Regressions cover opening-variety exclusion,
checkpoint and archive retry, unsaved exits from setup and Analysis, reset
reentrancy/cancellation, corrupt restoration, sampling time values and shared
timing boundaries in normal/restored/drill play. No Android builds, Actions or
LFS downloads were run; these checks do not claim device qualification.

The following qualification/evidence is historical beta.1 evidence, not validation
of the beta.2 GamePage revision.

Installed production-signed ARM64 qualification passed: visible 30/60-second clocks remained frozen before the first move; a legal Black move received an actual Maia reply; both clocks charged correctly. Pause/process restart retained the attempt without adding another bonus. Explicit saving added exactly one archive without changing existing games; independent PGN parsing confirmed both moves and asymmetric clock headers. A subsequent scanner flow preserved the drill checkpoint. [Release evidence](https://github.com/Dash1971/maia-chess-android-preview/blob/c601bafb8cb0b53ab2dab6057b94a92744d41b0b/docs/releases/preview-2.7.0-beta.1.md) records scope and cleanup.

The dated authoring checks below retain their original host-only scope.

November 29 review fixes: 126 focused host checks pass across the controller,
widget, real-file storage and position suites. Coverage includes app/system Back
after a bad restore or first-save failure, storage initialization/read/write
retry, restoring unfinished and completed attempts, preserving newer formats
and ordinary games, menu taps during New position/Retry warm-up, and deliberate
Back cancellation. Static analysis and the 520-message, ten-language contracts
are clean. Existing Retry/update-required translations are reused; no catalog
changes are needed. No Android builds, Actions or LFS downloads; #286 remains
draft. These checks do not replace installed Android qualification.

November 29 clock-bonus follow-up: **140 focused host checks pass**, including
new controls from one second to one hour, both player colors, equal increments,
Unlimited, pause/recovery without bonus stacking, legacy checkpoints, Retry/New
position and per-side PGN metadata. Phone/tablet host renders are refreshed;
static analysis and all 521 messages in ten catalogs pass. No Android builds,
Actions or LFS downloads.

Certificates are in `test/fixtures/endgames.json`. The 21 banks contain 3,668 certified bases. A tablebase legal-move response
certifies the resulting position from its new side to move. Our worker replays
that move, rejects captures/material changes, check, terminal positions and mate
in one, and validates the named technique. Each record retains its source FEN,
move and date. File reflection and half-turn/color swap preserve WDL; tests
validate every shipped transform. Fresh starts reset the halfmove clock to zero.

The generated-family corpus is independently checked against tablebases and
pinned in `test/fixtures/endgame_generated_wdl.json`. The 70,000 deterministic
generation tests check structural legality and repeat handling; they are not
70,000 live tablebase queries. Normal host tests run offline from pinned data.

For an explicit authoring refresh, use task-owned temporary outputs:

```sh
dart run tool/author_endgame_candidates.dart > /tmp/endgame-candidates.json
dart run tool/author_endgame_candidates.dart --pawn-collections > /tmp/pawn-candidates.json
dart run tool/sample_generated_endgames.dart > /tmp/endgame-generated.json
python3 tool/certify_endgame_banks.py /tmp/endgame-candidates.json \
  --cache /tmp/endgame-wdl-cache.json --dart /path/to/dart \
  --generated-corpus /tmp/endgame-generated.json
flutter test test/endgame_positions_test.dart test/endgame_drill_controller_test.dart \
  test/endgame_drill_storage_test.dart test/endgame_drill_widget_test.dart
```

To refresh the two pawn banks, pass `/tmp/pawn-candidates.json` to the same
certification command; existing banks are preserved.

The authoring command explicitly uses the public
[Lichess tablebase API](https://github.com/lichess-org/lila-tablebase#http-api),
with bounded requests and rate-limit backoff. It downloads no tablebase files.
Production APK/ARM64 integration is recorded above. Physical-phone/tablet usability feedback remains welcome.
