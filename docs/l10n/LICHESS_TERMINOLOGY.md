# Lichess terminology baseline — 2026-10-06

## Semantic coverage follow-up — December 3, 2026

The coverage CSV is a one-time audit snapshot dated December 3, 2026 and
requires no release-by-release upkeep. The ongoing sources remain the ARBs,
`docs/lichess-terminology.json` and the existing translator
`docs/l10n_review.csv`. Findings are limited to the inspected source scope
and establish no permanent coverage ceiling.

The [complete original inventory](../lichess-translation-coverage.csv) accounts for
all 434 previously unmapped messages at Preview `6a79ec7`, using production
callers and 3,885 messages in the pinned Mobile English catalog and eleven Lila
English modules. This supersedes the older inventory counts below. It is an
editorial source comparison, not native-speaker acceptance.

| Original unmapped messages | Count |
| --- | ---: |
| Unused; retired after resolved production-caller audit | 17 |
| Consolidated into a mapped shared getter | 18 |
| Newly mapped without a getter consolidation | 12 |
| Context, partial-alias or pin-limit candidate not adopted | 58 |
| Consolidated into an unmapped local getter | 1 |
| No complete equivalent found in the inspected source scope | 328 |
| Total | 434 |

The catalog shrinks from 564 to 530 messages; mapped messages change from 130 to
144. Nineteen unused getters are retired in total, including two already mapped
piece labels. The remaining 386 messages are the 58 held candidates plus 328
scoped findings. A held candidate is an unverified suggestion, not an approved
alias; absence from the inspected catalogs is not permanent permission to diverge.

Menus, copy confirmation, terminal game status and PGN import share canonical
getters. Reset, New game, Accuracy, Cancel, Delete, Offer draw and Resign reuse
existing mapped getters. Import destinations, confirmation dialogs, asynchronous
success feedback and serialized game/status identifiers retain their behavior.
Plain drill Save stays separate from the sampling Save… format chooser.

New mappings follow Mobile `f480b38928103f3ba6d5679e34cf544093e42963` in all ten
catalogs. The reference records missing native-language fallbacks and actual
context exceptions: Japanese piece color, Korean/French empty squares, German FEN loading,
Chinese next-item navigation, the scanner's pinned Choose a photo action and
US English View licenses. Descriptive castling accessibility labels remain held;
short O-O labels would lose their spoken wing description.

The archive/result fallback `recentCompleted` retains its prior local wording.
It can cover an unknown or inconsistent result, so upstream Finished is not a
complete equivalent. This rejects the mapping without changing outcome logic,
saved data or endorsing the existing fallback as an ideal final label.

The context follow-up also shares Play between the configured start actions and
reuses New game/Reset for confirmation titles while retaining their separate
warnings and hardware guards. Run analysis again reuses the local Run analysis
getter; this is local deduplication, not upstream coverage. The notation tooltip
uses nvui Move list. The generic upstream FEN hint correctly covers the editor's
placement-only input as well as Analysis's six-field validation. HISTORY/START
remain replay-position indicators; Recent games/Play would mislabel them.

Current source precedence, pinned app/website revisions and the all-language
[2 December 2026 scrub](TRANSLATION_SCRUB_2026_12_02.md) supersede the older
baseline below. The earlier review is retained as dated history.

The draft PGN analysis chooser uses the pinned baseline's `nbGames` plural
message in all ten catalogs (`pgnGameCount`). Its search field and Back control
use Flutter's localized platform labels. The chooser changes selection only;
it does not change PGN import terminology or import collections automatically.

Mobile Maia follows Lichess as its baseline for clear, uncluttered chess UI/UX
and free/open-source design philosophy. Consistent terminology is part of that
approach. Lichess is authoritative for direct equivalents in **all ten supported languages**.
This applies to chess terms and matching UI actions, not to Mobile Maia's engine
behavior or analysis algorithms. Maia-specific text still needs its own translation.

## Source and scope

The Home menu's `scanBoard` label is app-specific: the pinned baseline has no
board-scanning action. It is translated in all ten catalogs. The menu button
uses Flutter's localized Material menu tooltip rather than introducing another
English-only navigation label.

The reviewed source is [Lichess Mobile commit
99dd3e0e4859afc7de37290b3f1905045af92004](https://github.com/lichess-org/mobile/tree/99dd3e0e4859afc7de37290b3f1905045af92004/lib/l10n).
Use its `app_en`, `app_ja`, `app_zh`, `app_ko`, `app_es`, `app_de`, `app_fr`,
`app_ru`, `app_hi`, and `app_pt_BR` ARB catalogs. Our single `pt` catalog is
Brazilian Portuguese; `zh` is Simplified Chinese. Spanish uses Lichess's single
Spanish catalog, without inventing a separate Latin American translation.

All 302 message IDs in each catalog were considered for direct equivalents.
The checked-in [reference](../lichess-terminology.json) records shared concepts,
including unchanged terms, their exact upstream strings, and reasoned adaptations.
The rest are app-specific messages or context-dependent descriptions, not copied
wholesale from superficially similar Lichess text. This is an editorial terminology
review, **not native-speaker certification** or a promise that all prose is perfect.

## High-level changes

- Aligned settings, navigation, analysis, time-control and board-editor wording.
- Aligned results, draw offers, takebacks, and familiar game actions.
- Adopted Lichess's study annotation terms for the six existing move classifications.
  The En Croissant-based classifier and its thresholds are unchanged.
- Aligned premove terminology, including related help and accessibility text.
- Kept references to renamed screens consistent in saved-game messages.
- Reviewed English and piece names; their existing concise wording was retained.

All nine non-English catalogs changed. No locales were added, no settings or saved
formats changed, and no engine behavior changed.

## Context adaptations

The reference records every adaptation rather than silently overriding upstream:

- About means this app, not Lichess or a website (Japanese, Korean, Russian).
- Japanese promote-variation must describe promotion by one level; Mobile Maia
  exposes make-main-line as a separate action.
- Hindi collapse-variations must not say erase: folding a line does not delete it.
- Castling **rights** stays explicit in the board editor. Piece-picker names omit
  lesson-title articles. Premove headings omit the upstream parenthetical because
  their explanatory text is already separate.
- English keeps concise category headings and existing capitalization/context.
- Missing upstream translations keep the existing native-language wording.
- Hindi annotation labels omit stray punctuation/zero-width formatting, and the
  clear-board label corrects an upstream spelling error.
- Hindi variation actions describe alternative chess lines, rather than the
  upstream literal wording about diversity; continue-from-here corrects a spelling
  error. Game-phase labels use upstream `opening` / `middlegame` / `endgame`, rather
  than the puzzle-theme keys (which include a Hindi adjective for opening).

Do not copy Lichess wording when it would make a different action sound equivalent.
Conversely, stylistic preference alone is not a reason to depart from its vocabulary.
Match the action and grammar, not just the English text: our initial-position
`START` label is not the study-start command, and our Moves tab is not a Puzzle
Storm move count. Similarly, completed-game labels need the gender/number of a
single game, not a list of completed tournaments.

## Follow-up review after Preview beta.8

Reviewed all 302 messages in each of the ten catalogs again, including app-specific
sampling help, Chessnut recovery, saved-game messages and accessibility text. This
is an editorial review, not native-speaker approval. The follow-up makes 51 small
message corrections across the ten catalogs, including six English labels/statuses.

- Added missing direct equivalents for White/Black running out of time and the
  PGN-copied confirmation to the pinned reference (now 70 concepts). Missing
  upstream translations retain documented fallbacks.
- Matched Portuguese draw/resignation confirmations and Russian increment
  accessibility text to the terminology already used by their controls.
- Clarified Spanish board-sound help: the illegal-move beep follows a completed
  move, not a piece still being moved. Improved Japanese instructions for finishing
  a physical-board move and Korean analysis progress wording for completed positions.
- Corrected the Hindi grammar and chess-variation meanings described above; the
  game-phase labels now use the more directly applicable upstream keys.

The final pre-publication pass also aligned English Touch feedback and Takeback,
and English/French turn announcements. Existing punctuation, screen titles,
piece-picker articles and compact category headings have explicit context reasons
in the reference. Chinese turn messages retain the app’s consistent 你 form, and
Korean status messages addressed the player rather than copying a first-person
label in that review. **Superseded by the 2 December scrub follow-up:** current
Korean turn statuses use Lichess 내 차례 in sentence form, 내 차례입니다.; win
announcements omit the unnecessary 당신 pronoun. The current reference records
this correction instead of retaining the earlier second-person adaptation.

The Temperature/Top-P explanations were reviewed and retained. No gameplay,
engine behavior, saved-data formats, language selection or analysis logic changed.

## Maintenance and verification

`lib/l10n/app_*.arb` remains the translation source. The reference is a small offline
regression baseline, not a second localization system. Updating Lichess terminology
is a deliberate source change: pin a new commit, review matching keys and meanings,
update the reference and ARBs together, and explain any adaptation. Add newly
introduced direct equivalents to the reference; its checker cannot discover them.
Do not fetch upstream translations at build time or on a user's device.

### Review an offline mapped refresh

Use already acquired local Git objects at explicit full commit pins. The helper
never fetches, uses replacement refs, or changes catalogs/reference files:

```sh
python3 tool/check_lichess_terminology.py --propose-refresh \
  --mobile-repo /path/to/mobile.git --website-repo /path/to/lila.git \
  > proposed.patch 2> report.json
```

The current reference supplies the default pins, locale aliases, selected keys
and adaptations. An explicit `--revision <full-SHA>` proposes a new app pin.
References with website entries also require `--website-repo /path/to/lila.git`;
`--website-revision <full-SHA>` proposes its separate pin. Website XML module and
English-source paths remain explicit. No complete upstream catalog is imported.

Inspect both outputs before applying any patch. Errors leave standard output
empty. Missing catalogs/new missing keys, incompatible placeholder contracts and
changed formatted messages are rejected; ICU changes need manual review rather
than another parser. Existing documented missing translations retain their
reviewed fallbacks. Every adaptation object, including US-English/context
wording, stays intact and still needs review when upstream wording changes.
The report is a proposal, not linguistic approval or an updated review date.
After review, apply the selected diff and run the checks below, including Flutter
localization generation for any catalog change. Stable and Preview retain their
own mappings/pins and feature inventories; this command does not promote text.

Run:

```sh
flutter gen-l10n
python3 tool/check_localization.py --write-review
python3 tool/check_lichess_terminology.py
flutter analyze
flutter test
python3 -m unittest discover -s tool -p '*_test.py'
```

CI checks both the terminology baseline and the existing catalog/placeholder/CSV/
generated-code contracts. Localization widget tests cover all languages, compact
layouts and 200% text, including the longer classification labels. Real-device
fonts and native-language acceptance still require human review.

Lichess translation attribution is included in `THIRD_PARTY_NOTICES.md`, which is
bundled in the app's license information.

## Experimental electronic-board Dev messages

Added 28 electronic-board messages in all ten catalogs for device selection,
connection recovery, physical setup, ambiguous moves and hardware-button
confirmation. These are app-specific device operations; the pinned Lichess
reference has no direct equivalent for the complete messages. They reuse the
existing chess vocabulary for moves, positions, pieces and unlimited time where
the meaning applies. The standard physical starting arrangement is described
explicitly rather than copying a board-editor action label. Japanese uses the
established physical-setup term 初期配置; Hindi uses a natural sentence form
for the starting arrangement, rather than the upstream standalone label with
a trailing colon. Unlimited-time prose describes the absence of a clock; it
does not mechanically insert a standalone adjective into an instruction.

`NEW GAME` remains unchanged in every language because it names the physical
button printed on supported hardware. The surrounding instructions are translated,
including the two-press confirmation window. Bluetooth likewise retains its
protocol name. No new placeholders or English prose fallbacks were introduced.
The translations and review CSV remain provisional pending native-speaker review.

## Plain-language sampling guidance (Dev review)

Temperature, Top-P and Maia's human-move predictions are app-specific concepts.
The revised help uses examples rather than new preset controls, and distinguishes
likely human moves from objectively best moves. All ten catalogs retain the same
meaning. Decimal commas are used in the European-language examples where customary.
The Spanish temperature paragraph follows the native-speaker suggestion in
Stable #23; timed-premove help restores the missing clock condition while retaining
Lichess's existing “movimiento anticipado” terminology.

The source of truth for the evidence remains the sampling study (1600 setting),
not a claim of guaranteed strength at every rating. No sampling defaults, saved
settings or algorithms change with this copy update.

The experimental move-history setting adds six messages in every language.
“History” here means previous board positions supplied to Maia, not the move-list
navigation action; languages may explicitly say previous positions to avoid that
ambiguity. The help limits its research claim to the 79M tests, keeps the option
experimental and off by default, and explains saved-session behavior. This is
app-specific prose, not an upstream Lichess translation. Both Maia probability
sheets and accessible engine-label tooltips identify the effective input mode.

## Named electronic-board connection status

Connection/disconnection confirmations name the recognized product (for example,
Chessnut Go or DGT Pegasus), falling back to the brand or a localized chessboard
label when identification is unavailable. These hardware connection messages have
no direct equivalent in the pinned Lichess terminology baseline. Product names
remain unchanged; all ten languages translate the surrounding status. Languages
where product-name gender is ambiguous use a compact device-status label. Setup
and recovery instructions still take priority over a connection confirmation.

## Sampling data export (#122)

The opt-in sampling capture label, help, counts and export/clear actions are
Maia-specific features with no direct equivalent in the pinned Lichess catalog.
They have dedicated wording in all ten languages. The dialog retains the
existing Lichess-aligned Close action. No shared chess terminology is redefined.
As with other app-specific prose, these are editorial translations, not a claim
of native-speaker certification.

## Readable sampling reports (#128)

Report explanations, partial-capture notices, effective selection probabilities and research
format descriptions are Maia-specific and translated in all ten catalogs.
Save follows the pinned Lichess `save` label, adding an ellipsis because another
choice follows. Share follows the meaning of `mobileShareGamePGN`, omitting PGN
because these exports are HTML/JSONL; both adaptations are recorded in the
terminology reference. White/Black, Temperature, Top-P, history input status,
Cancel and chess notation reuse existing app concepts. Report SAN remains
standard international algebraic notation, as in the existing move list.
These translations require the normal native-speaker review; automated checks
verify consistency, placeholders and layout, not linguistic certification.

The report uses probabilities after the recorded Temperature/Top-P settings.
The localized reciprocal (“about a 1 in X chance”), certainty wording and
most-probable labels are Maia-specific explanatory prose. “View summary” and
its screen were removed; Save/Share remain the only export actions.

## Sampling report game metadata

The report keeps the latest ten captured games and lists them newest first;
its retention notice explains that storage limits can remove older games sooner.
The setting help gives the same policy in every language. Existing White, Black
and You labels are reused. Game results use the pinned Lichess `victory`, `defeat`
and `draw` translations, recorded as three additional reference entries. Missing
results, openings and timestamps, incomplete captures, and report navigation are
app-specific contextual descriptions translated in every catalog. They do not
claim that incomplete captures are complete game records.

## Sampling deletion confirmation

The confirmation reuses the pinned Cancel translations. “Delete data” adapts
Lichess’s Delete verb with an explicit object in each language; the reference
records this context adaptation. The concise warning is app-specific prose
explaining that deleting sampling data cannot be undone. Separately saved/shared
files remain unaffected. All ten translations receive layout and terminology checks; this is not native-speaker
certification.

<a id="settings-organisation-137"></a>

## Settings organization (#137)

Analysis settings uses pinned Lichess `preferencesAnalysisSettings` in nine
languages; Hindi has no upstream value and uses a documented native fallback.
Sampling data and the reset-scope explanation are Maia-specific prose translated
in all ten languages. The move-history setting and on-status drop only their
experimental suffix; the substantive help, off recommendation and saved-session
behavior remain unchanged. Experimental electronic-board wording is untouched.
The now-unused inline history subtitle and export-row title were removed.

## Research-link language and settings help

Research report links have a dedicated label separate from the JSONL export
format. Both report links identify English as the document language in all
non-English catalogs (Japanese: 英文). These are Maia-specific research labels,
not direct Lichess equivalents. Sampling help omits the automatic-upload sentence
in every language; file-content and retention explanations remain unchanged.
Reset settings to default sits above Diagnostics and restores every preference
shown on Settings, including language (system default), sounds/haptics, board
sounds and sampling recording (off). Its scope note and failure message are
app-specific, translated in all ten languages. Stored games, sampling captures
and home game-setup selections are preserved. Sampling retention wording now
explicitly says the last ten recorded games are saved and shown newest first.

The settings reset requires explicit confirmation. The dialog keeps the pinned
Lichess Cancel label and uses app-specific reset/preserved-data wording in all
ten languages. Cancel, Back and outside dismissal do not change preferences.

## Expanded sampling explanation — Preview beta.13

The Temperature/Top-P dialog follows the maintainer-approved seven-paragraph
English copy, translated into all nine other languages. These explanations are
Maia-specific, with no direct Lichess equivalent; shared chess terms retain the
existing Lichess baseline. The new paragraph IDs replace the former example-list
messages rather than keeping unused translations. Research links still identify
English in non-English locales.

Translations preserve the distinction between low probability and poor move
quality, the roughly 300 Elo equivalent result in direct matches at the 1600
setting, and a Top-P cutoff covering at least 95% of probability after Temperature.
Decimal commas follow the established European-language conventions. These are
editorially reviewed translations, not native-speaker certification. Existing
all-language tests check the expanded dialog at 320px and 200% text, its paragraph
order, accessible research link and dismissal, with unchanged engine settings.

## Move-history and capture help refresh

The two information dialogs follow the maintainer's shorter move-history copy
and research-oriented capture explanation in all ten languages. These are
Maia-specific explanations; existing Lichess terminology, setting titles and
research-link labels are retained.

The [move-history study](https://github.com/Dash1971/mobile-maia-research/blob/main/studies/move-history-2026-10-09/REPORT.md)
measured top-move prediction accuracy of 57.00% without history and 59.36% with
history. The help rounds this to about two **percentage points**, not a relative
two percent. It says a strength increase was not established, rather than
implying that a complete-game strength trial found no improvement.

Capture help distinguishes the readable HTML subset from all **recorded** data
in JSONL; neither promises an uninterrupted recording of every move. It retains
the ten-game/storage-limit explanation and separation from Recent Games, and
recommends keeping capture off unless researching Maia. Only help text changes;
capture, retention, saved-session choices and engine defaults are unchanged.

## Maximum opening variety

The maximum-opening-variety setting and its help are Maia-specific sampling
controls with no direct equivalent in the pinned Lichess catalog. All ten
languages explain that each side's first five moves use Temperature/Top-P
1.0 / 1.0, with the configured values restored from move 6. The help identifies
the default values as making this option unnecessary and describes potentially
stronger later play without promising a strength increase. It preserves the
distinction between low move probability and poor move quality. Existing chess
vocabulary and localized Temperature labels are retained; European-language
translations follow the established decimal-comma convention. These are
editorial translations, subject to the usual native-speaker review.


## 2.5 sampling defaults and two explanation levels (draft)

Both explanation levels, the contextual notices, opening-variety help and the
Temperature-zero Top-P explanation are Maia-specific concepts without direct
Lichess equivalents. All ten catalogs retain existing chess vocabulary and
translate the new prose; no new English-only fallback is introduced. Research
links are marked English in non-English catalogs. Simple prose keeps the
creative-player/angel analogy but does not equate probability with move quality.
Technical prose defines the crossing-move nucleus and distinguishes probability
mass from a per-move cutoff. Research results name the tested 1600 input, not
the new 1500 default. Editorial review is not native-speaker certification.

### Approved simple sampling explanation follow-up

The Simple explanation now uses the maintainer-approved English copy verbatim
and faithful translations in all nine other languages, preserving the
conservative OTB / creative blitz and angel / devil analogies. This remains
Maia-specific prose with no complete Lichess equivalent; the existing localized
Temperature and chess vocabulary is retained. Technical guidance is unchanged.
The restricted-opening notice now applies below Temperature 1 or Top-P 1 when
opening variety is off, including the recommended Top-P 0.95.

Lower nonzero sampling settings with opening variety on now also have a
Maia-specific strength notice from move 6, translated into all ten languages.
Only the zero-setting notices retain “Good luck!”. The approved help copy is
unchanged.

With opening variety off, lower nonzero settings show the same translated
strength advice without the move-six qualifier or “Good luck!”, alongside the
existing limited-opening notice. Both notices are checked at 320px/200% text in
all ten languages.

Strength notices use a separate threshold from the repertoire notice: below the
recommended defaults (Temperature < 1.0 or Top-P < 0.95), with or without opening
variety. The repertoire threshold remains below 1.0 with variety off. Translated
wording and the approved explanations are unchanged.

## Appearance settings (#124)

Theme, Light and Dark follow the pinned Lichess mobile catalogs in all ten
languages. The system-colors label adapts the pinned `mobileSystemColors` to an
explicit independent switch; Chinese explicitly says colors so it cannot be
confused with following system brightness. These references are recorded in the
terminology baseline. Appearance, OLED explanation, platform availability and
storage-error prose are contextual app settings, translated in all ten catalogs.
The initial implementation reused the language-selector System default message;
the October quality review below replaces that context-unsafe reuse. As elsewhere, automated
layout/consistency checks are not native-speaker certification.


## Platform and AI terminology quality review — 2026-10-20

The [all-catalog quality review](TRANSLATION_QUALITY_REVIEW.md) supplements the
chess baseline with official Google platform and AI references. Keep Lichess as
the first source for equivalent chess/UI concepts. Compare context rather than
assuming any upstream translation is automatically appropriate.

Appearance now uses a dedicated `appearanceSystemDefault`, pinned to Lichess
`deviceTheme` in nine languages, with a documented Google Hindi fallback and an
English context adaptation. The language selector keeps `systemDefault`; its
French/Hindi translations explicitly mean system language and cannot label a
light/dark theme choice. Documented Google theme-selector adaptations retain the
upstream snapshot but use Japanese ライト / ダーク, French Clair, and Hindi
हल्के रंग वाली थीम / गहरे रंग वाली थीम. Pure black remains a separate preference.

Official localized AI references corroborate Temperature vocabulary and the
conventional Top-P identifier. Their terminology does not replace Maia's own
sampling algorithm, edge cases, opening override, defaults or research results.
The quality review records source-language fallbacks and editorial corrections,
including reports, reset warnings, prose numbers and grammatical consistency.

## Engine help translation review (2026-10-25)

The English Temperature/Top-P dialog now uses the approved single explanation,
including opening probabilities, the Temperature 0.5 example, cumulative Top-P
filtering, and the first-five-moves override. Its technical/simple selector and
six obsolete localization messages were removed in all catalogs. The English
move-history help is shorter and retains the research link and off recommendation.

The approved English is unchanged by the translation pass. All nine other
languages now translate its six sampling sections and shortened history help
(63 updated messages). The examples, probabilities, cumulative Top-P thresholds,
research comparison and five-moves-per-side override retain the English meaning.
Localized decimal separators and existing chess/sampling terminology are used.
The six existing samplingHelp IDs remain in reading order; translator descriptions
reflect their revised sections. No direct Lichess equivalents were introduced.
The review CSV and generated localization code are updated. The existing widget
test exercises both dialogs and research links in all ten languages at 200% text
size. Automated checks verify structure and layout, not native-speaker approval;
the review CSV retains its native-review status.

This Preview change describes Preview's 1.0 / 0.95 defaults with opening variety
on. Stable retains its own 1.0 / 1.0 defaults; the full text must not be copied
there until those defaults are promoted. No build, CI or cleanup tooling changes
require a companion PR.

## Configurable board aids (#178)

The Board section uses the pinned board, coordinates, animation, drag magnification,
shape and target terms in all ten languages. Compact headings omit coordinate
ranges. Last-move highlighting is narrower than Lichess's combined last-move/check
setting, so its translations explicitly name only the last move. Legal destinations
name the destination marks; committed premove overlays remain independent.
Japanese animation wording omits the upstream speed qualifier because this is a
boolean switch. Each adaptation is recorded in the terminology reference. The
persistence error is app-specific prose. These translations remain subject to
native-speaker review.

## Board and piece design selectors (#177)

Board design and Piece set use pinned Lichess `board` and `pieceSet` terms,
including native Hindi fallbacks where the upstream catalog has no value.
Design names remain Lichess's artwork proper names, including Cburnett and
Kiwen-suwi, in every language. Selected state is exposed through native semantics
in addition to its visible checkmark. Persistence errors reuse the board-aid text.

## Optional Maia expected score (#186)

The eight new score/settings/help/error messages describe Maia-specific model
outcomes and have no direct Lichess equivalent. Existing White/Black, analysis,
draw and victory labels retain the pinned translations. All ten catalogs follow the requester’s approved English: the 60 points in
100 games example explains half-point draws; each engine uses its own rating
for both players; Stockfish advantage can be difficult for a human to convert. These
translations remain subject to native-speaker review.
## Lichess-style board editor (#189)

The Move/Delete actions name pieces explicitly in tooltips and screen-reader
labels, and Share game becomes Share FEN for the editor's exported position.
These adaptations are recorded against the pinned upstream catalogs. Position
settings, unavailable image import, empty squares and FEN counter descriptions
are editor-specific labels in all ten languages. No Variant/Challenge labels or
camera-working-state claims are introduced. Source interaction reference and
layout adaptations are pinned in `docs/BOARD_EDITOR.md`.
The Hindi dragged-piece target label corrects upstream grammatical agreement
and uses मोहरा for a chess piece. The original reference is retained with a
documented adaptation; the terminology regression rejects restoring the typo.

Editor piece names use complete singular phrases for each color and role, rather
than concatenating the White/Black player labels. The pinned Lichess catalog has
no complete colored-piece labels; existing Lichess role names are retained with
native word order and grammatical agreement (for example Rey blanco / Dama blanca,
Roi blanc / Dame blanche). Dedicated messages cover all twelve kinds in all
ten languages, including palette tooltips and board-square accessibility labels.

Spanish Maia-score help explicitly names Elo as the rating input for both players,
keeping it distinct from the predicted game score. The English meaning is unchanged.

## Adaptive layout headings (2.6 draft)

The pinned mobile English catalog at `99dd3e0e4859afc7de37290b3f1905045af92004`
has no direct Date/Game/Result table headings or application Diagnostics category.
The four new keys (`recentDateColumn`, `recentGameColumn`, `recentResultColumn`,
`settingsDiagnostics`) therefore use context-specific native fallbacks in all ten
catalogs, rather than unrelated study, tournament, or search-result labels. Date
is the original played day, Game is the stored player/opponent pairing, Result
is the game's saved result, and Diagnostics groups the existing reset/export
actions. French uses “Date de jeu” to make the played-date meaning explicit and
“Diagnostic” for the category. Existing player names, colors, result descriptions,
settings actions, and chess terms continue to use their reviewed translations.
New rows in the translation review sheet require native review; this source
update does not certify linguistic acceptance.

## Board-neutral recovery and individual PGN export limits — 22 November 2026

The existing Bluetooth-permission, Bluetooth-disabled, Android-only and status
messages now refer to the board rather than a specific brand in every catalog.
Their legacy message identifiers and persisted status codes are retained. The
individual 5 MiB PGN export error is separate from the combined 5 MiB limit.
These device/error messages are app-specific, with no direct pinned Lichess
equivalent; they reuse the existing board, Bluetooth, PGN and size terminology.
Generated catalogs, the review CSV and compact/large-text regression tests cover
all ten languages. Translations remain provisional pending native-speaker review.

## Android board-permission recovery (#372, Preview draft)

`boardPermissionSettings`, `openSettings` and `openSettingsFailed` describe
Android app-permission recovery, with no direct Lichess chess equivalent.
The permission/settings terminology follows Google's official
[Android permission guidance](https://support.google.com/android/answer/9431959),
inspected on December 4 in [Japanese](https://support.google.com/android/answer/9431959?hl=ja),
[Simplified Chinese](https://support.google.com/android/answer/9431959?hl=zh-Hans),
[Korean](https://support.google.com/android/answer/9431959?hl=ko),
[Spanish](https://support.google.com/android/answer/9431959?hl=es),
[German](https://support.google.com/android/answer/9431959?hl=de),
[French](https://support.google.com/android/answer/9431959?hl=fr),
[Russian](https://support.google.com/android/answer/9431959?hl=ru),
[Hindi](https://support.google.com/android/answer/9431959?hl=hi) and
[Brazilian Portuguese](https://support.google.com/android/answer/9431959?hl=pt-BR).
Each page loaded its requested language. These sentences are contextual
translations for a board reconnect, not claims of verbatim Android labels or
completed native-speaker review. The instruction names both Nearby devices and Location, using each page's
localized permission-group labels, because BLE uses Nearby devices on Android
12 and later and Location on older supported versions. The action opens this app's settings, not the
Bluetooth device picker. Existing Bluetooth-off and no-board guidance is reused.

## Pegasus withdrawal — 22 November 2026

The dedicated Pegasus lock message was removed from every catalog with the
adapter. Generic board recovery wording remains available for Chessnut and
Grand Kingdom. No new chess terminology or upstream translation is introduced.

## PGN import progress and duplicate counts — 22 November 2026

The two messages `pgnImportProgress` and `pgnCollectionImportSummary` describe Mobile Maia’s collection transaction and exact-content duplicate policy. The pinned Lichess baseline has no direct equivalent for this combined workflow. All ten catalogs use context-specific native wording, existing PGN/game terminology and explicit counts. The progress label is also its accessibility label. These provisional translations require native review; no shared chess term is changed.

## Supported electronic boards — 22 November 2026

The supported-device decision applies equally to Stable, Preview and Dev. The Home/panel labels now use `electronicBoard` and `chessnutBoard`, without experimental qualifiers, in all ten catalogs. The obsolete experimental-support notice is removed. Motor recovery still explains the actual limitation and phone continuation without describing a supported adapter as experimental. Product names and existing board/motor vocabulary are retained; these app-specific hardware messages have no direct pinned Lichess equivalent. Hardware test coverage remains separate in the README table.

The catalog checker’s former experimental-label exception is replaced with a product-name exception for `chessnutBoard`; the canonical brand token is enforced. A shared checker regression verifies both the allowed unchanged name and rejection of a renamed product. The same checker/test changes are ported to both repositories; mandatory workspace helpers are unchanged.

## Explicit PGN import and first-game analysis — 23 November 2026

Recent games uses the pinned Lichess `importPgn` action in all ten catalogs.
Analysis Board's collection notice is app-specific prose: only the first game
opens for analysis; the whole file can be imported through Recent games → Import
PGN. Each translation uses the actual localized screen and action labels.
The translations remain provisional pending native review.

## PGN analysis export — 23 November 2026

`includeAnalysisAnnotations` (Include analysis) and `analysisSaveFailed` describe
Mobile Maia's PGN evaluation/NAG export choice and existing-record persistence.
The pinned Lichess reference has no direct equivalent for this combined checkbox
or this failure message. All ten catalogs therefore use contextual translations
rather than borrowing an unrelated study or engine action. Existing Save PGN,
Share PGN, Copy PGN and move-classification labels retain the reviewed baseline.
Compact/large-text widget coverage includes the new checkbox in every locale.

<a id="board-editor-camera--27-draft"></a>

## Board Editor camera — Preview 2.7

The new camera follows Lichess Mobile’s outlined Board Editor action and exact English “Take a photo” / “Choose a photo” labels. Lichess’s current scanner source hardcodes these labels; the pinned translated catalogs have no equivalent camera/recognition messages. All ten catalogs therefore use contextual native translations for the eight new keys, recorded in the review sheet. They do not add a separate review/confirmation concept. Translations remain provisional pending native-speaker review.

The editor’s Rotate position 180° action changes the actual placement; it is not
the existing Lichess Flip board view action. The pinned catalogs have no matching
action. All ten languages use dedicated contextual wording, including the menu’s
accessible label. Existing chess terms are retained; native review remains pending.

<a id="open-brilly-finder-credits--27-draft"></a>

## Open Brilly Finder credits — Preview 2.7

The existing About review credit now distinguishes En Croissant's move grades
from Open Brilly Finder's Brilliant classification. This is app-specific project
attribution, with no equivalent Lichess string. All ten catalogs retain the
project names and translate the explanation; move-grade names are unchanged.
These translations remain provisional pending native-speaker review.

<a id="endgame-drills-27-draft"></a>

## Endgame drills (Preview 2.7)

The drill result headings use the pinned `checkmate` and `draw` strings in all
ten locales. Drill names combine the existing chess-piece terminology; Lucena
and Philidor use localized position names. Setup actions, first-move clock
help and explicit saving are app-specific. New position means another start
for the same drill, rather than another drill category. No color selector is
added to drill setup.

The first-move hint uses Lichess's pinned `stormMoveToStart` in all ten languages.
The two pawn collection names adapt `puzzleThemePawnEndgame` to include a win or
defend goal. The pinned reference records those contextual adaptations.

The drill setup hint `drillMaiaTimeBonus` describes Mobile Maia’s automatic
30-second Maia clock bonus. It is app-specific, has no equivalent in the pinned
Lichess catalog, and is translated in all ten languages.


The drill-only `drillLeaveUnsaved` confirmation appears after an actual checkpoint
write failure when leaving through Home or leaving drill setup. The pinned
Lichess catalog has no direct equivalent for this recovery case. All ten catalogs
have contextual translations;
the existing Cancel, Continue and leave-game labels are reused. Back from play
retains the attempt in setup without this confirmation. Native-language review remains pending.


## Drill menu refinements — Preview 2.7 follow-up

The two with-pieces names, Return to menu, Goal & technique,
practice tips and standard-technique summaries are contextual drill messages in
all ten catalogs. The pinned Lichess baseline has no direct equivalent for these
combined flows. Existing piece, premove, settings and result terminology is
retained. These translations remain provisional pending native-speaker review.

The unused Your pawns message was removed in all ten catalogs: both with-pieces
drills always include two own pawns and have no pawn checkbox.


## Drill reset and result controls — December 1, 2026

Settings reset now includes drill setup preferences while preserving resumable
attempts. The scope and preservation text is updated in all ten catalogs.
The existing return-to-menu action has the shorter label **Drill menu**. Its
action is unchanged. The new move-count summary describes player moves made
from the drill root, not the PGN's absolute move number, with native plural
forms. These are app-specific messages with no direct pinned Lichess equivalent;
existing result, piece and analysis terminology is retained. Translations remain
provisional pending native-speaker review.

### Drill setup regrouping — December 1, 2026

Include pawns replaces the negative No pawns label in the seven optional mating
drills. Switch-on includes pawns; the stored negative preference is unchanged.
Both with-pieces drills retain mandatory own pawns and have no switch. The
combined first-move/30-second clock caption and Maia rating line are app-specific
messages with no direct pinned Lichess equivalent. All ten catalogs use the
existing pawn, rating, move and clock terminology; translations remain
provisional pending native review. Resume drill keeps its existing label.

## Scanner progress — December 2, 2026

The five scanner stage labels, stage count, elapsed-time label and local-processing
reassurance describe Mobile Maia's offline native pipeline. The pinned Lichess
catalogs have no equivalent stage/timing messages. All ten ARBs use contextual
native wording and existing board/piece terminology; the same labels describe
the progress bar to accessibility services. They count processing stages, not
estimated remaining time. Translations remain provisional pending native review.


The scanner's `scanFinishingPrevious` message explains native single-job ownership
when the user returns through Home before the previous read has released its
image. The pinned Lichess catalogs have no equivalent. All ten catalogs use
context-specific wording and no estimated finish time. Translations remain
provisional pending native review.

## About credits — Stable 2.7.1 preparation

The two new project attribution paragraphs have no pinned Lichess equivalent.
All ten catalogs retain project names and SPDX identifiers, with contextual
translations. View licenses is Flutter's existing localized action; scanner model
and training disclosures are registered in that same offline license list.
