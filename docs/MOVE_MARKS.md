<a id="brilliant-moves-mute-exchange"></a>
# How moves are marked

Both apps use **En Croissant v0.15.0** for `??`, `?`, `?!`, `!` and `!?`, and **Open Brilly Finder (Mute Exchange)** for `!!`. Book labels take priority in the review display. There is no additional double check or rule that a mistake cannot be Brilliant.

## Inputs and order

Stockfish supplies the two best lines (MultiPV 2) for each position, including the root. Each line has an evaluation and a best move. At a position with only one legal move, only one line can exist.

| Quality | Target depth | Maximum search time per position |
| --- | ---: | ---: |
| Fast | 12 | 0.5 seconds |
| Balanced | 14 | 1 second |
| Thorough | 16 | 1.5 seconds |

A search ends when its depth or time limit is reached. The retained search setup uses complete, same-depth MultiPV iterations and fresh full-review sessions, so browsing a warm engine cannot supply the review’s scores. Classification adds no confirmation searches.

For the En Croissant rules, flip scores to the mover’s side and clamp them to **−1000…+1000 cp**. A mate is represented by **+1000 or −1000**, according to its sign; it is not converted to a literal 100% or 0%. The shared formula is:

```text
winChance(cp) = 50 + 50 × (2 / (1 + exp(−0.00368208 × cp)) − 1)
loss = winChance(before) − winChance(after)
```

This is a grading scale, not a calibrated prediction of the game’s result. Its capped extremes are about 2.46% and 97.54%. Loss is measured in **percentage points**, not centipawns, and can be negative when the move improves the evaluation.

Open Brilly Finder gets the actual board, played move, preceding board when available, the two root lines, and the opponent’s best reply. It can award `!!` on **any** move, including one En Croissant would mark `?!`, `?` or `??`. Otherwise the En Croissant result is kept, except that its provisional `!!` becomes `!?` when the mover’s score after the move is strictly above **−200 cp**; otherwise it becomes unmarked.

The error thresholds below are tested in order. A loss of exactly 20 is not `??`; exactly 10 is not `?`; exactly 5 is not `?!`.

## ?? — Blunder

**A move loses more than 20 percentage points of win chance.**

![Byrne–Fischer, before White’s 11.Bg5](move-marks/bg5.svg)

**Byrne–Fischer, 1956: 11.Bg5, Thorough recording.**
Mover’s scores: **+39 → -200 cp**; win chance **53.58% → 32.38%**; loss **21.21 percentage points**.

## ? — Mistake

**A move loses more than 10, but no more than 20, percentage points.**

![Byrne–Fischer, before White’s 11.Bg5](move-marks/bg5.svg)

**The same 11.Bg5, Fast recording.**
Mover’s scores: **+23 → -118 cp**; win chance **52.12% → 39.31%**; loss **12.81 percentage points**.

This deliberate reuse of the same board shows why different search budgets can produce different marks.

## ?! — Dubious

**A move loses more than 5, but no more than 10, percentage points.**

![Byrne–Fischer, before Black’s 8...Nbd7](move-marks/nbd7.svg)

**Byrne–Fischer: 8...Nbd7, Fast recording.**
Mover’s scores: **-9 → -80 cp**; win chance **49.17% → 42.69%**; loss **6.48 percentage points**.

## ! — Good

**The played move is the clear best move and improves the mover’s position, without meeting En Croissant’s sacrifice test.**

The loss must first be at most **5**. The played move must be the first engine line, that line must beat the second by **more than 10** percentage points, and it must improve win chance by **more than 5** points over the position before the opponent’s preceding move. At the root, use **0 cp** for that preceding score.

![Byrne–Fischer, before Black’s 18...Bxc4+](move-marks/bxc4.svg)

**Byrne–Fischer: 18...Bxc4+, Fast recording.** The best move’s score is **+348 cp** from Black’s side; the alternative `...Bxd4` is **−331 cp**. Their win-chance gap is **55.45 points**. The preceding comparison score is **+200 cp**, so the improvement is **10.65 points**. The capture-only test does not call this a sacrifice.
Mover’s scores: **+348 → +428 cp**; win chance **78.27% → 82.86%**; loss **-4.59 percentage points**.

## !! — Brilliant

**Open Brilly Finder recognizes a concrete piece offer and its trained model scores it at or above the published cutoff.**

The candidate test requires a legal capture sequence on one square that gains the opponent **at least 2 pawn units** against an offered knight, bishop, rook or queen. The unchanged model then uses **91 features** and **222 exported trees**. Its exact cutoff is **0.8193002847777424**, inclusive. The score is not a probability that a move is objectively brilliant. There is no extra loss threshold, “not a mistake” filter, or second search.

![Recorded online game, before White’s 12.Bxg6](move-marks/bxg6.svg)

**Recorded online game 147572300744: 12.Bxg6.** Engine lines before the move are **0 cp** for `Bxg6` and **−209 cp** for `Qf3`; the reply `...hxg6` is **0 cp**. This is a real piece-offer candidate with model score **0.9690135429557073**, above the cutoff, so it receives `!!`.

See the [Open Brilly Finder report](https://github.com/Dash1971/open-brilly-finder/blob/59cab58a8b63387d9775252f03a6875fe451f697/studies/brilliant-exchange-2026-11-22/REPORT.md) and [methods, training data and limits](https://github.com/Dash1971/open-brilly-finder/blob/59cab58a8b63387d9775252f03a6875fe451f697/studies/brilliant-exchange-2026-11-22/METHODS.md).

## !? — Interesting: two routes

### 1. En Croissant’s sacrifice branch

**A sacrifice outside the clear-best-move branch holds above −200 cp without losing more than 5 percentage points.**

There must be two engine lines. The move either is not the first line or does not have a best-versus-second gap above **10 points**. The mover’s after-score must be **strictly greater than −200 cp**.

![Byrne–Fischer, before White’s 12.Qa3](move-marks/qa3.svg)

**Byrne–Fischer: 12.Qa3, Fast recording.** The engine prefers `Qe5` (**−174 cp**); the played `Qa3` is its second line (**−186 cp**), and the position after the move is **−197 cp**. The capture-only material values are **+210 → 0**, a drop greater than 100 units, so this is an En Croissant sacrifice. Open Brilly Finder does not recognize a concrete offer here.
Mover’s scores: **-174 → -197 cp**; win chance **34.51% → 32.62%**; loss **1.89 percentage points**.

### 2. En Croissant’s !! falls back to !?

**A move En Croissant would mark `!!` becomes `!?` when Open Brilly Finder does not award Brilliant and the after-score is above −200 cp.**

At −200 cp or below it gets no mark. This is the same condition as En Croissant's own `!?` rule ([score.ts L114](https://github.com/franciscoBSalgueiro/en-croissant/blob/v0.15.0/src/utils/score.ts#L114)). A move En Croissant marks `!!` already lost 5 points or less, so it can never be `?!`, `?` or `??`.

![Byrne–Fischer, before Black’s 19...Ne2+](move-marks/ne2.svg)

**Byrne–Fischer: 19...Ne2+, Fast recording.** It is the first line at **+429 cp** from Black’s side, versus **+57 cp** for `...Nxd1`: a **27.69-point** gap. The after-score is **+435 cp**. Capture-only material falls from **−200 to −310** units, so En Croissant would give `!!`. Open Brilly Finder finds no qualifying concrete offer; the shared fallback therefore gives `!?`.
Mover’s scores: **+429 → +435 cp**; win chance **82.91% → 83.23%**; loss **-0.31 percentage points**.

### The capture-only sacrifice test

En Croissant tries every legal first move, then searches captures only. It uses pawn **90**, knight/bishop **300**, rook **500**, queen **1000**. A nonterminal played move is a sacrifice when:

```text
materialBefore > materialAfterFromMoverSide + 100
```

This test is unchanged. It is different from Open Brilly Finder’s concrete exchange test. Neither an extra piece-offer filter on `!?` nor a new hand-written sacrifice rule is applied.

<a id="book-moves"></a>
## Book — opening theory

**Every mainline move through the last position recognized by the shared Lichess opening table is displayed as Book.** Intermediate positions need not have their own entries. Book moves are excluded from quality-mark counts and receive no newly computed quality NAG. Book itself is never written to PGN.

![Initial position, before 1.Nf3](move-marks/nf3.svg)

**Byrne–Fischer: 1.Nf3.** The resulting position is **A04 · Zukertort Opening**. The recorded Fast scores are **+43 → +26 cp**; those numbers do not determine Book. The opening-table match does.

## Limits and saved annotations

Mute’s browser and Mobile Maia’s Android app run different Stockfish builds. Search budgets, platform speed and engine versions can change the live scores and therefore a mark, even when the classification rules match exactly. The examples above use recorded Stockfish 18 snapshots, not a promise that a fresh analysis reproduces their numbers or a judgment that the human move deserves that mark at every depth.

Opening or exporting imported PGN keeps its annotations as written; reopening an old analysis does not rewrite the original grades. Mute retains genuine imported marks when recomputing its separate computer badges. In Mobile Maia, explicitly rerunning computer analysis replaces mainline evaluations and, once classification finishes, quality NAGs; comments, clock tags, variations and positional annotations remain. Until that explicit rerun, Mobile Maia exports the original marks. A Book display label can cover an imported quality mark without deleting it from the original export.

## Sources and diagrams

The game examples and engine numbers come from the unchanged [En Croissant reference corpora](https://github.com/Dash1971/maia-chess-android-preview/tree/f8a292bc2ef409525444b63c0f390b2a258fb4cc/test/fixtures/classification) and the [Open Brilly Finder parity fixture](https://github.com/Dash1971/maia-chess-android-preview/blob/f8a292bc2ef409525444b63c0f390b2a258fb4cc/test/fixtures/brilly-exchange-parity.json). The reference rules are [En Croissant v0.15.0 score.ts](https://github.com/franciscoBSalgueiro/en-croissant/blob/v0.15.0/src/utils/score.ts) and its [capture search](https://github.com/franciscoBSalgueiro/en-croissant/blob/v0.15.0/src-tauri/src/chess.rs).

Each static SVG is drawn from the recorded position before the move, with White at the bottom and a green move arrow. The identical `Bg5` diagram is reused for the Fast and Thorough examples. Pieces are **Cburnett by Colin M. L. Burnett and contributors**, [GPL-2.0-or-later](https://www.gnu.org/licenses/old-licenses/gpl-2.0.html), from the [pinned SVG sources](https://github.com/Dash1971/lila/tree/236891dc6785f8e0eb268f3cba254fb4596910a9/public/piece/cburnett). There are no screenshots, external image requests or model downloads in this guide.

<a id="what-the-tests-show"></a><a id="what-the-tests-show-1"></a><a id="what-has-and-has-not-been-validated"></a><a id="exact-classifier"></a><a id="previous-classifier-mute-selective-v5"></a><a id="historical-64-tree-model-and-en-croissant-comparison"></a><a id="further-improvement"></a><a id="exact-frozen-classifier"></a><a id="confirmation-fallback-and-native-behavior"></a><a id="historical-implementation-parity-and-current-limits"></a>
Earlier Mute classifiers and their historical measurements remain in Git history and the linked research reports; they are not additional rules in this classifier.
