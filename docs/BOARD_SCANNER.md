# Board scanner

Open **Scan board** from Home or the camera action in Board Editor. Choose an
image or use an installed camera app. The scanner runs locally with the bundled
Open Board Scanner models; it does not download a model or upload the photo.

## Scan and check

Use a clear screenshot or photograph of a printed two-dimensional diagram.
The scanner is not a reader for physical 3D chessboards. If a page contains
several diagrams, choose a tighter image. Recognition can be wrong: always
check the pieces, orientation and position metadata before continuing.

The progress dialog shows actual preparation/finding/reading stages and elapsed
time. Cancel/Back closes it; late results cannot replace a dismissed editor.
A failed scan leaves the previous draft available for correction or another try.

The result supplies piece placement to the shared editor. Set side to move,
castling rights, en-passant square and counters yourself where needed (the
editor's position sheet uses Lichess's chips and lists only possible en-passant
squares); a photo
cannot establish whether a king or rook moved earlier. Placement-only scans
preserve these editable selections. **Rotate position 180°** corrects an upside-
down placement; recheck metadata afterward. **Flip board** changes the view.

Use the normal Analysis or Continue action after checking the position. Invalid
or incomplete readings stay editable and are validated before analysis/play.
See [Analysis and Review](ANALYSIS_AND_REVIEW.md).

## Privacy and model information

The app uses private temporary image copies and scoped Android grants, then
removes its copies. Camera/gallery selection uses Android's installed apps;
Mobile Maia adds no camera or broad media permission. Compact scanner diagnostics
contain total duration and outcome, not images, paths, EXIF or positions.
They leave the device only through an explicit diagnostic export.

[Privacy](../PRIVACY.md), [model pins](../MODEL_PROVENANCE.md#open-board-scanner)
and [third-party notices](../THIRD_PARTY_NOTICES.md#open-board-scanner-preview-27)
retain the licensing and training-source disclosures. Training images and
intermediate checkpoints are excluded from the app and repository.

Maia-specific choices: [scanner model/scope](LICHESS_DIFFERENCES.md#d37),
[editor handoff](LICHESS_DIFFERENCES.md#d38) and [recovered photos](LICHESS_DIFFERENCES.md#d69).
Implementation overview: [Architecture](ARCHITECTURE.md).
