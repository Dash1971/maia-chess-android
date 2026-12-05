# Translation scrub — 2 December 2026

All 556 messages in each of the ten catalogs were reviewed against their
channel's English meaning, Lichess app and website translations, and affected
runtime contexts. Three language reviewers covered all nine translations;
independent cross-reviews checked their changes, and a separate second pass
checked English and the newer scanner, drill, reset and credit call sites.
Shared values were read together; channel-specific values were checked separately.
This is an editorial source review, not native-speaking chess-player approval.

| Catalog | Messages reviewed | Messages corrected |
| --- | ---: | ---: |
| English | 556 | 1 |
| Japanese | 556 | 18 |
| Simplified Chinese | 556 | 16 |
| Korean | 556 | 25 |
| Spanish | 556 | 13 |
| German | 556 | 9 |
| French | 556 | 13 |
| Russian | 556 | 10 |
| Hindi | 556 | 28 |
| Brazilian Portuguese | 556 | 19 |

There are **152 corrected messages** in this channel. English now explicitly
announces a material difference rather than suggesting the displayed extra pieces
are the side's entire army. No algorithms, features, supported locales, saved data,
channel identities or release versions change. Source changes await publication.

## Source precedence and pinned evidence

1. Favor Lichess's app and website wording where it is natural and describes the
   same chess concept or UI action. Inspect context and downstream meaning.
2. For Japanese chess wording that is absent or awkward in Lichess, consult the
   [Japan Shogi Association's chess introduction](https://www.shogi.or.jp/history/world/chess.php).
   It is Japanese evidence, not a translation authority for other languages.
3. Keep documented native-language/context adaptations where copying upstream
   would obscure an action or change Maia-specific meaning. Platform/AI concepts
   retain the official localized sources and research described in
   [the earlier review](TRANSLATION_QUALITY_REVIEW.md).

The primary app reference is [Lichess Mobile
f480b38928103f3ba6d5679e34cf544093e42963](https://github.com/lichess-org/mobile/tree/f480b38928103f3ba6d5679e34cf544093e42963/lib/l10n).
The website reference is [lila
bd2c85b1aafb785761f76639f9e97b5b50c1ec26](https://github.com/lichess-org/lila/tree/bd2c85b1aafb785761f76639f9e97b5b50c1ec26/translation).
Our `pt` uses app `pt_BR` / website `pt-BR`; `zh` uses Simplified Chinese.

The offline [terminology reference](../lichess-terminology.json)
records 122 concepts, refreshed upstream values and explicit adaptations.
Entries with `source: website` name a module and key under the separately pinned
`website_reference`; other entries use the primary mobile catalog. The added
website evidence covers colored-piece accessibility names and date/result labels.
The renamed upstream `mistake` / `blunder` keys replace obsolete study keys.
No upstream catalogs are fetched at build time or on a user's device.

## Findings and retained context decisions

- Newer reset/help prose now uses the existing sampling-data feature name.
  Recent-games destination messages use the screen's actual translated title.
  Explicit premove instructions, pawn promotion and increment wording remain
  consistent with their controls. Missing behind-the-queen guidance, grammar,
  Lucena path wording and Maia agreement were corrected where applicable.
- Portuguese and Hindi use explicit zero plural branches for an all-duplicate
  import, zero skipped duplicates and a fresh zero-move drill where supplied.
  Regression tests cover zero, one and two; this changes displayed grammar only.
- Korean and Portuguese drag-target Square controls select a geometric outline.
  Their labels are **사각형** / **Quadrado**; upstream **칸** / **Casa** names a
  board cell. Hindi magnification uses the established chess-piece noun **मोहरा**.
- German **Fertig** remains the natural editor completion action. Portuguese
  **Configurações do motor** remains natural chess terminology and **Erro grave**
  remains a clear neutral grade instead of upstream colloquial **Capivarada**.
  These decisions are explicit reference adaptations, not unexamined differences.
- Shared feature fixes apply to existing Stable messages. Preview-only scanner,
  drills and Open Brilly Finder text do not enter Stable. Stable credits continue
  to describe its En Croissant heuristics; each channel keeps its own reset scope.

## Japanese piece counters

Lichess's [app queen-mate description](https://github.com/lichess-org/mobile/blob/f480b38928103f3ba6d5679e34cf544093e42963/lib/l10n/app_ja.arb)
(`puzzleThemeDovetailMateDescription`) and its [website counterpart](https://github.com/lichess-org/lila/blob/bd2c85b1aafb785761f76639f9e97b5b50c1ec26/translation/dest/puzzleTheme/ja-JP.xml)
use **クイーン1個**. The Japan Shogi Association also counts chess pieces with
**個**. Thus drill labels use **クイーン2個**, with **個** consistently for fixed
piece counts and the existing arbitrary material counts. This replaces the newer
**枚** wording where drills exist; Stable already used **個** in material counts.

Lichess's learning example **2つのルーク** shows that **つ** also occurs, but the
queen-specific **個** evidence is more direct. There is no exact upstream label
for Maia's two-queen drill; its full title and technique prose are context-specific
translations. Piece counting does not change chess rules or imply shogi mechanics.

## Follow-up on Claude's review

Checked every finding in [the review](https://github.com/Dash1971/maia-chess-android-preview/pull/309#issuecomment-7344775863)
against the pinned sources and the complete message context, with independent
language assessments. Corrected the remaining move-grade credit names where
that detector exists, extra-piece labels where drills exist, Russian import
navigation, Korean player perspective and report nouns, and Chinese 你 register.
Shared fixes are mirrored only for messages present in each channel.

Hindi now uses concise, familiar UI actions for Settings, Reset, Copy/Share PGN,
Draw and Analysis board. PGN remains the recognizable file-format acronym.
Starting position is an action, so it has no field-heading colon. Each departure
from Lichess has an explicit adaptation while its exact upstream value is retained.
The import operation consistently uses खेल with correct zero/one agreement;
other natural बाज़ी chess prose remains intact. Portuguese do Maia and Spanish
sentence casing are explicit house-style alignments, not gender or meaning errors.

Retained natural pinned Lichess wording for French timeout color capitalization
and Japanese 持時間. Lowercase French colors and the compact Japanese spelling
are valid in these complete messages; the differing forms elsewhere do not make
them mistranslations. These retention decisions follow the requested natural
Lichess-first precedence.

## Validation and limits

Run generation, both offline catalog/terminology checks, static analysis, the
Flutter suite including all-language compact/large-text widgets, and Python tools
in both repositories. The linked companion PRs record actual results and merge
states separately. Host widget fonts do not establish Android CJK glyph quality,
TalkBack behavior or native-speaker acceptance. No APK is built or published by
this translation scrub.
