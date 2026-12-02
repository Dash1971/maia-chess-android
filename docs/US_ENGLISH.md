# US English in Mobile Maia

The owner selected US English on December 2, 2026; see D51 in the
[decision register](LICHESS_DIFFERENCES.md). App-owned English labels, help,
accessibility text, documentation and GitHub prose use American spelling.
Other languages retain their own translations. Lichess remains the behavior
and terminology reference: record a US spelling adaptation in the existing
terminology reference when an equivalent upstream English label requires one.
Do not rewrite the pinned source quotation to make it match the adaptation.

The paired audit read tracked UTF-8 text, including all ten catalogs, first-party
Dart/Kotlin/Python text, maintained Markdown, store metadata and workflow labels.
The English catalog now uses **License**, including its about text; the app-owned
board selector displays **Gray**. Native connection messages and maintained prose
use US spelling. The affected catalog messages are app-specific and have no
pinned equivalent entry to override. Gray is an app-owned display label; the
upstream enum remains unchanged. These edits do not change algorithms,
persistence or channels.

Retained exceptions are intentional source or compatibility records:

- Unmodified vendor/source copies, legal text and legal quotations, including
  the scanner's copied model-license disclosure, retain their original bytes.
  First-party notice headings and explanatory prose use US spelling.
- Pinned translation/reference snapshots and non-English messages remain intact;
  French `Licence` and German/French forms of analysis are not English errors.
- Message IDs such as `licence` / `aboutLicence`, framework/enum names such as
  `Colors.grey` / `BoardDesign.grey`, asset paths, URLs, public anchors and API
  error codes remain stable. These identifiers do not dictate displayed spelling.
- Saved sampling values such as `cancelled-or-stale`, opaque fixture values and GitHub's
  `cancelled` status retain their established data contracts.
- Exact source quotations, captured logs, hash records and data identifiers
  retain their original bytes. Authored English prose uses US spelling even in
  dated release notes and historical verification reports. Spelling edits preserve
  recorded checks, outcomes, dates, numbers, metadata and links.

The audit and automated localization/layout checks are editorial and technical
verification, not a new claim of native-speaker review or physical-device testing.
