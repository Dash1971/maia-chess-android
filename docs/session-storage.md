> **Stable 2.7.0 released, December 5, 2026:** [download and release notes](https://github.com/Dash1971/maia-chess-android/releases/tag/v2.7.0) · [qualification and distribution](release-notes/v2.7.0-verification.md). The current feature behavior below ships in Stable 2.7. Dated Preview development and verification records retain their original sources, outcomes and limits.

# Saved-game history and compatibility contract

Recent Games shows when a game **started**, not when the app last saved or
analyzed it. Opening, resuming, completing, annotating, or analyzing a game keeps
its identity, played date, and chronological position. This contract addresses
[issue #81](https://github.com/Dash1971/maia-chess-android-preview/issues/81).
Track compatibility maintenance in
[issue #77](https://github.com/Dash1971/maia-chess-android-preview/issues/77).

## Separate history from recovery

Android uses app-private session files. The existing version-1 envelope retains
`id`, `updatedAt`, and `data`; it adds an optional `gameHistory` object:

```json
{
  "version": 1,
  "playedOn": "2026-10-05",
  "startedAt": "2026-10-04T15:15:00.000Z"
}
```

- `playedOn` is the calendar date at game creation, stored as `YYYY-MM-DD`.
  Render its components with the selected locale. Never convert it to the
  current timezone. Traveling or changing language must not change the day.
- `startedAt` is the exact UTC start instant for explicitly created games.
  Legacy games usually lack this information; leave it null.
- `updatedAt` is still the envelope's latest-save timestamp. It is neither the
  display date nor the Recent Games sort key.
- In the controller-migration source, `savedAt` is truthful UTC snapshot metadata.
  Restore the recorded remaining pair without charging process-dead wall time;
  it is independent of the original played date. Preserve old completed results.
- `clockHistory` is the boundary serialization of exact/unknown paired native
  node readings for historical Review and PGN metadata. Live undo retains current
  remaining time and adds no increment; it does not refund a historical pair.
  See [clock accounting](ARCHITECTURE.md#clock-accounting-and-display) for the
  source behavior and concrete old-save effects.
- The envelope ID identifies the game across its game/review representations.
  PGN content, date, engine rating, and filename modification time are not IDs.

Newest played dates sort first. Within a day, games with an exact start instant
sort first and use that instant newest-first; remaining ties use descending ID.
An ID tie-breaker is deterministic, not a claim about the historical order of
legacy games. Unknown dates sort last, deterministically by ID. Saving or
reviewing never affects any of these keys.

## Game boundaries

An explicit new game, including Continue from here, gets a new ID and a single
captured creation time shared by history and its PGN Date header. The source
game remains separate. Resuming keeps the old identity and date, even when play
spans midnight. Reset/discard retains the existing erase semantics: do not
autosave the discarded game again while creating its replacement.

Imported standalone analysis is not automatically a played game in Recent
Games. A new game started from an imported position uses its own creation date,
not the imported PGN's historical date.

## Upgrade and backup restore

`GameHistory` in `lib/src/session_history.dart` owns history decoding and legacy
inference. Screens consume the normalized result; do not add screen-specific
date migrations.

1. Metadata already present is authoritative, including an explicit unknown
   date. Later PGN edits cannot replace it.
2. For legacy game files without metadata, infer the day only from one valid
   original PGN `Date` header. For review checkpoints use `activeGame`, not the
   analysis session's PGN.
3. Freeze this inference before exposing the old payload or replacing it with
   an edited snapshot. Persist it on the next ordinary write/archive/open.
   Listing games is read-only; there is no bulk rewrite at launch.
4. Missing, partial, duplicate, malformed, or impossible dates become unknown.
   Show localized **Date unknown**. Do not substitute today's date, `updatedAt`,
   a filesystem timestamp, or an invented midnight start instant.
5. The old `activeSessionV1` preference migration remains supported. A durable
   checkpoint, including a tombstone, takes precedence over the old preference.
   Remove the preference only after the authoritative checkpoint is established.

There is no evidence-based retirement date for these adapters. Users can skip
releases or restore an old offline backup. Keeping a small tested reader can be
cheaper and safer than attempting to prove that all old data has disappeared.
Already overwritten PGN dates cannot be reconstructed reliably; do not promise
historical recovery where the original evidence no longer exists.

## Durability and future formats

Retain the existing serialized operations, detached save snapshots, flushed
pending writes, previous-generation recovery, and authoritative tombstones.
Returned game maps must not alias the cached checkpoint. New history metadata
must not weaken delete/reset or interrupted-write recovery. A failed Recent-game
switch retains the cached active identity until its replacement checkpoint is
written, including when the checkpoint path is temporarily unreadable.

The December 4 owner policy in [#369](https://github.com/Dash1971/maia-chess-android-preview/issues/369)
supersedes the earlier global future-format rejection. Reads skip an unsupported
envelope, session, tree or history generation without changing its path or bytes.
An unsupported primary is skipped as a whole item; a known malformed primary can
still use its readable previous generation. Other Recent games remain available.
Show one dismissible notice per newly encountered item in the process, including
when Recent runs in a worker. Unknown legacy preference data stays unchanged in
its original preference while new file checkpoints work normally.

Only an actual active-slot write moves unsupported active generations to
`.unreadable-<unique>` siblings, after the replacement has passed validation and
JSON encoding. Unknown archive generations cannot be overwritten or deleted;
archive mutation preflights reject before changing any selected game. Future
readers adding support for those retained active formats must also inspect the
`active.json*.unreadable-*` siblings; a preserved in-progress checkpoint is not
automatically an ordinary Recent game. If preservation fails, report the error
rather than overwrite the data. No manifest, ZIP export, second parser or saved
data decoding service is added. This policy is published in Preview beta.8.
Corrupt JSON can still recover from a valid previous generation. A directory
obstructing the pending path must fail writes without hiding the readable last
checkpoint; other unreadable-file errors must not be treated as missing saves.

These protections apply to this reader and later versions that retain them.
They cannot make already released older apps safe downgrade targets. Support
upgrades and restoration of supported old formats; do not promise arbitrary
downgrades or preservation of metadata by old app versions.

<a id="saved-analysis-in-the-stable-26-candidate"></a>

## Saved analysis

Under [#394 Change E](https://github.com/Dash1971/maia-chess-android-preview/issues/394),
Preview source keeps every Analysis Board only in memory. Navigation and flips
neither serialize PGN nor write checkpoints. Old beta.8 standalone Analysis
checkpoints are dropped without conversion; ordinary legacy game readers stay.
Only confirmed Continue from here transfers the active save to a real game.
This source policy is not yet published.

For saved games in Recent, changed variations, annotations and completed computer
analysis are written to that game's record. Cursor movement and board flips do
not change the record. Completed full-game evaluations and quality NAGs are stored
in the same PGN and game identity. Root comments and main-line move annotations survive the
Review content callback and existing save/export paths; no analysis database or sidecar
is introduced. Reopening reconstructs the graph from annotations. An import
missing only the initial score can obtain that score without rewriting its
existing annotations or running full analysis. Partial analysis work is not a
persistent per-position cache.

Analysis-free Save/Share/Copy changes only the outgoing copy, not the record.
Evaluation and move-symbol changes remain part of PGN duplicate identity. See
[PGN analysis behavior](PGN_ANALYSIS.md). Regressions cover existing-record
persistence/restoration, classification cancellation, storage failure and
unchanged source during large background-copy exports.

<a id="preview-26-recovery-and-interrupted-analysis"></a>

## Game recovery and interrupted analysis

In Stable 2.6.0 and Preview 2.6 (since beta.10), an unclean exit opens Home
rather than silently restoring the active checkpoint. The interrupted game remains available through its manually
selected **Incomplete** entry in Recent games. A damaged temporary save must not
hide or overwrite the last committed game. Opening another game preserves the
interrupted record; repeated Home/background saves retain the same identity.
These changes do not automatically remove duplicates created by older releases.

An unfinished computer-analysis run pauses while the app is backgrounded or its
Review is covered, and resumes unfinished work when that same Review returns.
Stop, engine-off and settings/line changes discard the pending run. This is
separate from saving completed evaluation/quality annotations in PGN, delivered
in beta.13; see [PGN analysis](PGN_ANALYSIS.md). PGN import transfers games and
supported annotations, not live clocks, motor sessions or all app preferences.

## Native schema and conversion

Preview 2.7 uses session schema 2 and a native tree record with version 2, complete
editable PGN and sibling-index playedPath. Beta.8 Analysis/Review checkpoints
also stored an ordinal currentPath; Preview source no longer writes them.
Game Review protects played moves from deletion
(D64), so it no longer writes or needs the draft sourcePath replay anchor. Envelope/history versions remain 1; drill
checkpoints use version 3. Released schema 1/old drill
versions 1/2 use their supported readers. Earlier unreleased native version 1 is
rejected, not supported by a second ID decoder. Old apps reject schema 2; portable
PGN is the interchange route and arbitrary downgrades are not promised.

Ordinary game snapshots store the editable tree once and derive played positions
and moves from it rather than writing redundant arrays. Drill records retain
the arrays their existing progress logic consumes. Supported old session/PGN and
array inputs remain readable; this does not add a downgrade guarantee. The played
PGN and full editable tree remain distinct where their endpoints differ.

D50's one-time reader restores JSON-only takeback branches directly into native
nodes, validating SAN, parent context, FEN, depth and move budget. Existing PGN
engine evaluations/quality/clocks stay authoritative; JSON-only human prose,
diagrams/unknown commands/general NAGs survive. Remove only exact recovered
legacy generated descriptions, never authored prefix-like prose or prose parsed
as a hidden tree. Preserve identity/history (including unknown dates), played
endpoint/result/clocks and source ownership. Convert nested payloads before any
atomic write, and only on actual load/selected open/save. Listing, fingerprints
and preflight remain read-only. Retirement needs its own #77 decision and fixtures.

## Selected Recent-only failure recovery

The owner chose D57 after rejecting the full opaque-generation/manifest/ZIP/
Settings-export proposal. Adopted [source `8673e33`](https://github.com/Dash1971/maia-chess-android-preview/commit/8673e33ca89549471b48ef7e0ab62203cf9f4f5d)
passed [CI 46987617333](https://github.com/Dash1971/maia-chess-android-preview/actions/runs/46987617333)
(Android skipped); [public cost/qualification evidence](https://github.com/Dash1971/maia-chess-android-preview/issues/77#issuecomment-7361784211)
records 69 maintained + 46 generated incremental lines beyond the retained
173-line reader + 8-line original exception. At that source the exclusive family is 250 maintained
(173 reader + 11 current exception + 66 other) + 46 generated, versus the rejected
historical 396 + 82: 146 maintained and 36 generated lines removed.

Beta.7 qualification additionally retained a 71-line iterative helper for duplicate complete PGN subtrees in legacy saves, alongside unique-context JSON continuation reuse. New imports and native contexts bypass normalization. The counts above describe their dated snapshots; retirement remains tracked in [#77](https://github.com/Dash1971/maia-chess-android-preview/issues/77).

The Preview follow-up for [#368](https://github.com/Dash1971/maia-chess-android-preview/issues/368)
also recognizes a released takeback descriptor matching both the recorded or
parent line and one unclocked side-line copy. It reuses that copy without changing the
recorded path, clocks or branch layout. Whole-line root copies, clocked copies,
more than two matches, or two matches both outside the recorded/parent line
remain ambiguous and reject. Empty or discarded quality-only JSON annotations
do not introduce empty glyph lists or change portable PGN formatting. This is a
bounded reader correction; the saved schema and D57/D58 recovery policy remain.

That source CI does not qualify later coherent source or publication. D58's
active-checkpoint follow-up is merged through #359; the completed beta.7 qualification is recorded with the release, separately from historical source CI for
[#334](https://github.com/Dash1971/maia-chess-android-preview/pull/334) and
[#337](https://github.com/Dash1971/maia-chess-android-preview/pull/337).
No new decoder/support-export service is selected. A single honest warning must
allow startup/queued PGN delivery to complete without claiming unavailable recovery.

The following table records the beta.8 checkpoint policy. Under #394, known
Analysis checkpoints are dropped without conversion and no new Analysis/Review
checkpoints are written. Ordinary game and selected Recent readers remain.

| Known legacy conversion failure (D57) or unsupported active checkpoint (D58) | Selected retained data and accepted loss |
| --- | --- |
| Ordinary game | For D58, reuse existing `_archive(checkSetup: false)` at the failed active-source boundary. Preserve moves/setup/annotations, PGN/raw descriptors, precise clocks/clockHistory, ID/date and recorded history in Recent before freeing the active slot. Normalize active archive status to incomplete/clockPaused so Recent displays it; missing history metadata may be initialized. This is logical game preservation, not a verbatim envelope or all-generation guarantee. |
| Review | Retain only its nested activeGame as above; outer Review edits, annotations, selection/orientation and checkpoint progress can be lost. |
| Standalone Analysis | Clear only its known-unusable checkpoint; current selection/edits can be lost. |
| Drill | Clear only its known-unusable active attempt/nested game/current clocks/progress; unrelated setup/preferences and the separate normal slot remain. |

Failed Recent opens preserve that archive. D57's read-only PGN fallback applies
only when its original recorded PGN validates; failed JSON-only tails are never
exported. D58's unsupported setup still rejects selected reopening **and export**,
using existing Invalid position feedback rather than promising a readable recovery
PGN. No rights are sanitized and no Chess960 reader is added. All checkpoint operations use the same session repository; the old preference
remains a supported migration input rather than an alternate storage backend.

Future-format preflight still checks every generation before writes, preserving
and skipping only unreadable generations under D65. Malformed source PGN remains
outside D57/D58's narrow recovery paths. An archive failure must not free the
ordinary active slot or falsely report preservation.

Automatic recovery requires a recognized root checkpoint kind; unknown/missing
root kinds retain blocking/no-write behavior. Present nested ordinary-game
sources must use existing recognized shapes, without new missing-kind
normalization. A Review's ordinary source must be extractable through existing
`GameHistory.gameData`/`_recentGameData` before it can be released. Opaque
repository payloads without a recovery error remain valid; default destructive
writes/archives still validate the actual selected setup.

## Required regression coverage

| Contract | Checked-in tests |
| --- | --- |
| Stable ID/date/order across open, review, changed PGN, resume, completion, archive and restart | `test/recent_game_history_test.dart` |
| Local calendar date, UTC instant, same-day ties and unknowns; legacy missing/invalid/duplicate dates | `test/recent_game_history_test.dart` |
| Direct preference migration, repeated migration, backups/tombstones and unsupported future generations | `test/recent_game_history_test.dart`, `test/session_repository_test.dart` |
| Detached payloads, failed writes/opens, recovery and a 1,000-game archive | `test/recent_game_history_test.dart`, `test/storage_failure_test.dart` |
| New game, resume and Continue from here; storage transition/error handling | `test/game_start_history_test.dart` |
| Date rendering and unknown dates in all supported languages | `test/recent_game_history_ui_test.dart`, `test/storage_localization_test.dart` |
| Existing reset, takeback, game/clock and navigation behavior | Full `flutter test` suite |

All tests above run in normal PR CI. When changing this contract, update its
fixtures and documentation together. Verify device lifecycle behavior separately
before release; host storage tests do not simulate Android process termination
or physical flash failures.


<a id="draft-standard-only-castling-rejection"></a>

## Preview beta.7 standard-only castling rejection

The Preview beta.7 [rules migration](DARTCHESS_MIGRATION.md#standard-only-castling-boundary)
rejects selected records with retained nonstandard king/rook castling homes,
including Recent reopening/export. D58 separately permits the active-checkpoint
handling above so normal use continues; it does not treat the setup as valid,
clear effective rights or add Chess960. Future-format preservation still runs first.

## Save failures and Android process exits — draft fixes

Routine live-game autosaves report the first failed write in an episode without
freezing play or erasing the last good save. A successful save resets that notice,
so a later failure warns again. Explicit user actions, such as opening Analysis
or drills, always report a failed save even during an already-warned episode.
Destructive New game/reset transitions still
require their checkpoint write to succeed; motor commands are not sent after a
failed prerequisite save. A failed Game → Analysis save unwinds its temporary
Review pause and preserves the prior clock pause state. D61 remains the exit rule.

Under [#394](https://github.com/Dash1971/maia-chess-android-preview/issues/394),
launch always opens Home. An ordinary game left in the active slot, including a
Review's source game, is archived through the existing Leave game transition as
Incomplete before its active slot is cleared, including an unplayed standard game.
Startup does not parse PGN to suppress empty entries; explicit Leave game retains
its existing empty-game discard behavior.
Saved clock readings, game identity,
date, moves and notes are retained. The user resumes from Recent games; the app
does not classify an Android exit as a crash or maintain automatic-restore markers.
Old Analysis checkpoints are discarded without reopening or converting their trees;
Analysis is memory-only and starts fresh.
Drill checkpoints remain in their separate existing resume flow. Legacy conversion
runs when selected; the unreadable-item policy in D65 remains unchanged.


<a id="child-analysis-checkpoints-d67-deferred"></a>

## Analysis navigation (D63/D67)

[#394 Change E](https://github.com/Dash1971/maia-chess-android-preview/issues/394)
replaces the deferred checkpoint proposal. Root, child and mid-game Analysis,
editor drafts and chooser navigation stay in memory. Live Back retains the
same source screen; Android process death loses that Analysis. No source
Analysis checkpoint is saved or copied for a view-only route. Before covering a
live game with Analysis, its current clock readings are saved in the ordinary
game record. Changed saved-game Review content is committed on leaving or
backgrounding the screen.

Only confirmed Continue from here starts a saved game and transfers the active
slot. Back restores its source game; Home archives the appropriate played games.
After restart, played games are available in Recent under the Home-first policy.
See [D63 and D67](LICHESS_DIFFERENCES.md#saved-analysis-child-stacks).
