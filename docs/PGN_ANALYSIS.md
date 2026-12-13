> **Stable 2.7.0 released, December 5, 2026:** [download and release notes](https://github.com/Dash1971/maia-chess-android/releases/tag/v2.7.0) · [qualification and distribution](release-notes/v2.7.0-verification.md). The current feature behavior below ships in Stable 2.7. Dated Preview development and verification records retain their original sources, outcomes and limits.

# Saved analysis in PGN

Released in Stable 2.6.0 and Preview beta.13. Mobile Maia saves evaluations and
move-quality annotations in PGN. This behavior was introduced in [Preview beta.13](https://github.com/Dash1971/maia-chess-android-preview/releases/tag/v2.6.0-beta.13).
Scope and implementation originated in [Preview #61](https://github.com/Dash1971/maia-chess-android-preview/issues/61)
and [#267](https://github.com/Dash1971/maia-chess-android-preview/pull/267).

Under [#394 Change E](https://github.com/Dash1971/maia-chess-android-preview/issues/394),
Stable 2.7 and current Preview save changed content only from saved-game Review, once when
leaving or backgrounding that screen. Standalone,
child and mid-game Analysis stay in memory; explicit PGN export remains available.

Run Computer analysis as usual. Once every position has been evaluated, Mobile
Maia adds those evaluations to the in-memory PGN. When move classification
finishes, it adds the move-quality symbols too. Saved-game Review commits changed
content when leaving or backgrounding the screen. Reopening the saved game restores
the graph and markings without another full-game run. The ordinary live engine
lines still analyze the selected position.

Running analysis again replaces the previous evaluations and quality symbols on
the analyzed line, including imported ones. Existing prose comments, clock tags,
variations and other positional annotations are preserved. Saved scores are
opinions from the analysis that produced them; changing engines or settings does
not automatically discard them. Stop before evaluation finishes retains the
previous saved analysis. Stop during classification retains the newly completed
evaluations without publishing a late classification result.

<a id="brilliant-classification-in-the-27-draft"></a>

<a id="brilliant-classification-in-preview-27"></a>

## Brilliant classification in 2.7

Published in Preview 2.7.0-beta.1, [Open Brilly Finder](OPEN_BRILLY_FINDER_27.md) changes how new Brilliant awards
are selected. PGN still uses `$3` for `!!`; no new tags or model scores are saved.
Existing saved awards remain until reanalysis, which replaces quality symbols on
that line using the new classifier. Include analysis keeps its existing behavior.

## Save, share or copy

Published in [Preview 2.9.0-beta.1](https://github.com/Dash1971/maia-chess-android-preview/releases/tag/v2.9.0-beta.1), one saved/shared game is named
`mobile-maia_pgn_<game date>_<White>_vs_<Black>.pgn`, using its PGN date and
player names. Missing dates use today's date and missing players use
`Anonymous`. Unsafe characters become underscores, and long Unicode names
are shortened to fit the filename limit. A Recent export uses the export date,
with part numbers when split. Save and Share use the same filenames.

The existing export menu has an **Include analysis** checkbox, checked by default.
It applies to **Save PGN file**, **Share PGN** and **Copy PGN**, with no additional
dialog. Recent games offers the same checkbox above Save/Share for selected-game
collections. The choice lasts while that screen is open; it is not an app setting.
Analysis stripping for Save, Share and Copy PGN runs in a background worker.

Uncheck it to remove evaluation tags and the six move-quality symbols from the
exported copy. Prose comments, clocks, variations and other positional annotations
remain. This does not erase analysis from the saved game. Collection export strips
each selected game's analysis before checking the combined 5 MiB limit.

<a id="graph-phase-labels--preview-source"></a>

## Graph phase labels

Opening, Middlegame and Endgame labels use whole words rotated 90° clockwise,
matching Lichess's [pinned AcplChart](https://github.com/lichess-org/mobile/blob/d675ab834b246d1fffdb8b4e7ee770738929533d/lib/src/widgets/acpl_chart.dart#L121).
The renderer is unchanged at the [upstream commit reviewed on December 4](https://github.com/lichess-org/mobile/blob/4249baa8954f0c75cbcbc7909f6e9d8b647d3c0f/lib/src/widgets/acpl_chart.dart#L121).
Its [fl_chart renderer](https://github.com/imaNNeo/fl_chart/blob/636904db0b00b7e8479e45e09121085352bd5cb6/lib/src/utils/canvas_wrapper.dart#L112)
lays out one line before rotating; it does not wrap or hide late phase labels.

Lichess lets labels paint into padding outside its plot. Maia retains its
existing rounded, clipped graph and moves a right-edge label just far enough
inward to remain visible. This placement adjustment preserves the graph's curve,
phase detector, markers and tap-to-select mapping. Maia includes the initial
position in its score array, so its phase indexes are not shifted by Lichess's
move-only indexing. No new chart dependency or graph redesign is introduced.
This corrects letter-stacking in short games and is published in Preview beta.8.

## Portable representation

Scores use the common PGN comment extension `[%eval 0.35]`, from White's point of
view, with `[%eval #3]` for mate and `[%eval #0]` at actual checkmate. The initial
position's score is a comment before the first move; later scores follow their
moves. A complete graph uses a score for the initial position and every move on
the analyzed line. Some imports, including Lichess game exports, omit only the
initial evaluation. When every move has a readable score and the initial tag is
absent, Mobile Maia reuses its initial-position evaluation or evaluates just that
position in the background, then restores the graph. Imported move scores and
markings stay unchanged; this does not rerun the game or classification, or
rewrite the imported annotations. Lifecycle/engine changes can retry this work;
line edits, disposal and explicit reanalysis prevent stale results from appearing.
Missing scores elsewhere, or explicitly malformed evaluations, are not filled.
They do not prevent the underlying game or readable move symbols from opening.

Move-quality symbols use standard numeric annotation glyphs:

| PGN | Symbol | Mobile Maia classification |
| --- | --- | --- |
| `$1` | ! | Good move |
| `$2` | ? | Mistake |
| `$3` | !! | Brilliant move |
| `$4` | ?? | Blunder |
| `$5` | !? | Interesting move |
| `$6` | ?! | Dubious move |

These remain PGN games usable by other readers. Readers may display or ignore the
evaluation extension and may interpret the standard symbols differently. Mobile
Maia does not export the full engine report, candidate lines, model probabilities,
engine internals, provenance records or a resumable partial-analysis cache.
Annotations add a small amount of text; the existing 5 MiB limits still apply.

Storage uses the existing game/session record and identity. There is no new
analysis database, file attachment, dependency, permission or network service.
If an annotated PGN exceeds the limit or saving fails, a localized error is shown.
The existing stored game is retained. After a storage failure, visible analysis can
be retried through the existing export actions, subject to the same size limit.
For an oversized export, uncheck Include analysis or select fewer games.

## Verification

`test/pgn_saved_analysis_test.dart` covers evaluation/NAG round trips, replacement
on reanalysis, mates and custom starting positions, incomplete/malformed tags,
played prefixes, size limits, reopen without a full rerun, cancellation,
existing-record persistence, Save/Share and collection export with and without
analysis, storage failure and all ten locales at 320 pixels with 200% text.
`test/pgn_analysis_review_regressions_test.dart` covers imports missing only the
initial score, custom Black-to-move positions, incomplete/malformed tags,
selected-position cancellation, background/resume, engine toggling, late results
after reanalysis/disposal and responsive Copy PGN on both screens with a PGN over
2 MiB. The Copy tests detect the original synchronous stripping behavior.

Host checks do not replace installed Android save/share and upgrade testing before
publication. Installed checks and exact-source qualification are recorded with each release.

See [Stable 2.6.0 qualification](https://github.com/Dash1971/maia-chess-android/blob/main/docs/release-notes/v2.6.0-verification.md) and
[Preview beta.13 qualification](https://github.com/Dash1971/maia-chess-android-preview/blob/main/docs/releases/preview-2.6.0-beta.13.md)
for installed save/share/copy, restoration, near-limit export and signed-upgrade results.

<a id="stockfish-line-taps--preview-draft"></a>
<a id="stockfish-line-taps--merged-for-preview-beta7"></a>

## Stockfish line taps — published in Preview beta.7

In the merged 2.7 source, tapping either existing Stockfish row plays only
the first move of that principal variation through the normal board/variation
handler. An existing continuation is reused; the whole displayed line is not
inserted. Imported comments and the original parent analysis remain intact.

The action requires current, legal output with engine assistance enabled. Empty,
invalid or stale rows cannot play a move; navigation or a source change invalidates
an old action. The existing two rows, search limits, Maia interactions, layouts
and hold-arrow navigation remain unchanged. This is the owner's
[tap-only scope](https://github.com/Dash1971/maia-chess-android-preview/issues/319),
not new engine settings or a deeper-search feature. It is published in Preview beta.7;
the same behavior is included in Stable 2.7.

<a id="evaluation-graph-phase-labels--draft-update"></a>

## Evaluation graph phase labels — Preview beta.8

The graph follows [Lichess AcplChart](https://github.com/lichess-org/mobile/blob/4249baa8954f0c75cbcbc7909f6e9d8b647d3c0f/lib/src/widgets/acpl_chart.dart#L121)'s clockwise single-line phase labels, so a
short final phase does not wrap into a vertical column of individual letters.
Near the right edge, place the whole label left of its phase line. A small dark
shadow retains contrast across Maia's existing dark/light score fills; phase
boundaries, graph selection and classification behavior remain unchanged.
Preview #365 is published in beta.8.
