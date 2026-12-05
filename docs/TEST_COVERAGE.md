# Feature coverage and canonical test suites

Status: initial ownership map for the 2.7 consolidation, December 3, 2026.
Current test sources were inspected at `0f5a089`; existing tests are still spread
across files. The suites below define where each behavior belongs as cases are
consolidated. The [owner decision register](LICHESS_DIFFERENCES.md) defines the
approved behavior; an existing test does not establish a design decision.
The release-fixture audit below was updated against published beta.7 source
and subsequent main `7ae5e1e` on December 4, 2026.

## Ownership rules

The #372 board recovery repairs extend `board_connection_wording_test.dart`
with denied/permanent permissions, late status messages, settings actions and
errors in all ten locales, plus a permission prompt left open beyond the command
timeout. The existing native-event diagnostic and lease-handoff suites cover the
error code crossing their boundaries; the existing timeout suite retains its
stalled-write and stale-connection checks. Home mode/Play gating stays in
`home_board_connection_flow_test.dart`. Actual Android permission dialogs and
physical BLE connections remain platform/hardware checks.

The #370 Analysis repairs extend the existing families below: native admission
boundaries in `native_tree_limits_test.dart`; deletion and surviving-mainline
identity in `variation_editing_regressions_test.dart`; destructive replacement
confirmation/orientation in `review_page_test.dart`; memory-only source retention
and root Back/Home in `editor_analysis_navigation_test.dart`;
live PGN child navigation and chooser search/scroll in
`pgn_analysis_chooser_test.dart`; interrupted rerun graph retention in `pgn_saved_analysis_test.dart`; and maximum-depth phone
notation in `analysis_nested_scroll_test.dart`. No parallel Analysis suite is
introduced.

- Give each observable rule one canonical suite. Update that suite when the
  implementation changes. A refactor alone does not need another regression suite.
- A suite may contain focused unit tests and a small integration/UI section.
  Test calculations and data matrices once; retain separate checks for actual
  controls, routes, persistence and transport wiring where they add a contract.
- Reuse the same playing contracts in drills and physical-board modes. Add tests
  for their different behavior rather than repeating the normal-game matrix.
- Before retiring a case, name its surviving behavioral test. Keeping coverage
  does not require preserving every assertion or private implementation check.
- Keep copied upstream tests synced with their code and provenance in
  [UPSTREAM.md](../lib/src/lichess/UPSTREAM.md). Their lines remain maintained code.
- Put future cases in the owning suite rather than adding another general
  regression file. Count helper costs and all maintained tests when reporting
  reductions. The approximate 1.5× test/app-line guideline needs an explicit
  explanation when a change requires a larger integration test.

## Feature ownership

Each numbered row is one canonical test family. The main file is its current
entry point; supporting files below identify distinct boundaries to retain or
fold into that family. A file can currently contain cases from several families;
each case will have one behavioral owner. In particular, distribute the relevant
`review_page_test.dart` cases into their named families during consolidation.
File/case consolidation is still in progress. Shared
constraints such as D48 can apply to several features without requiring another
copy of their tests.

### Play and Maia

| # | Feature and user behavior | Canonical suite: main entry | Distinct supporting checks | Decisions |
| --- | --- | --- | --- | --- |
| 1 | **Legal play and draw rules.** Legal moves, claims, mandatory endings, mate precedence and timeout material. | [offline_rules_test.dart](../test/offline_rules_test.dart) | [draw_claim_test.dart](../test/draw_claim_test.dart)<br>[eboard_threefold_test.dart](../test/eboard_threefold_test.dart) | D47, D59 |
| 2 | **Clock accounting, display, restore and takebacks.** First move, elapsed time, increments, flags, no-refund takebacks, saved readings after process death without closed-time deduction (D60), tenths/display settings and readable clocks. | [maia_clock_contract_test.dart](../test/maia_clock_contract_test.dart) | [offline_game_controller_test.dart](../test/offline_game_controller_test.dart)<br>[native_clock_checkpoint_test.dart](../test/native_clock_checkpoint_test.dart)<br>[clock_preferences_test.dart](../test/clock_preferences_test.dart)<br>[lichess_clock_test.dart](../test/lichess_clock_test.dart) | D04, D10, D42, D60, D62 |
| 3 | **Premoves.** Single/stacked queues, optional 100 ms cost, legality, cancellation and exactly-once execution. | [premove_test.dart](../test/premove_test.dart) | [launch_game_features_test.dart](../test/launch_game_features_test.dart)<br>[premove_lifecycle_test.dart](../test/premove_lifecycle_test.dart) | D04 |
| 4 | **Sound and haptics.** Independent preferences, correct accepted/rejected feedback, silent replay and stale-feedback cancellation. | [game_feedback_test.dart](../test/game_feedback_test.dart) | [game_feedback_lifecycle_test.dart](../test/game_feedback_lifecycle_test.dart) | D05 |
| 5 | **Play settings and Maia draw offers.** Persisted defaults, per-game settings, reset boundaries and agreed-draw acceptance/refusal. | [play_preferences_and_draw_test.dart](../test/play_preferences_and_draw_test.dart) | [settings_organization_test.dart](../test/settings_organization_test.dart)<br>[maia_rating_range_test.dart](../test/maia_rating_range_test.dart) | D21, D22, D23, D26, D32 |
| 6 | **Model inputs and optional move history.** Correct vocabulary/perspective, eight-board history, default-off behavior and exact history identity. | [maia_history_encoding_test.dart](../test/maia_history_encoding_test.dart) | [maia_encoding_test.dart](../test/maia_encoding_test.dart)<br>[maia_history_session_test.dart](../test/maia_history_session_test.dart) | D20, D27, D28 |
| 7 | **Gameplay sampling.** Legal probabilities, Temperature/Top-P ranges, normalization and deterministic boundaries. | [sampling_properties_test.dart](../test/sampling_properties_test.dart) | [sampling_defaults_test.dart](../test/sampling_defaults_test.dart) | D23, D24 |
| 8 | **Opening variety.** Approved early-move sampling override and normal model replies without an opening book. | [opening_variety_test.dart](../test/opening_variety_test.dart) | [opening_variety_settings_test.dart](../test/opening_variety_settings_test.dart) | D23, D25, D27 |
| 9 | **Human pacing.** Timing distributions, inference time counted toward delay, default-on/off choice and drill allowance. | [human_timing_test.dart](../test/human_timing_test.dart) | [human_timing_integration_test.dart](../test/human_timing_integration_test.dart)<br>[drill_gamepage_parity_test.dart](../test/drill_gamepage_parity_test.dart) | D10, D30 |
| 10 | **Engine work and stale results.** Stockfish and Maia queues: serialized work, timeout/cancellation, scope isolation, retry, background suspension and current-context results only. | [engine_queue_test.dart](../test/engine_queue_test.dart) | [stockfish_session_test.dart](../test/stockfish_session_test.dart)<br>[review_page_test.dart](../test/review_page_test.dart)<br>[mobile_reliability_test.dart](../test/mobile_reliability_test.dart) | D03, D06, D16, D17 |
| 11 | **Local sampling capture and reports.** Opt-in local recording, bounded retention, faithful reports, explicit Save/Share and confirmed clearing. | [sampling_capture_test.dart](../test/sampling_capture_test.dart) | [sampling_capture_play_test.dart](../test/sampling_capture_play_test.dart)<br>[sampling_report_widgets_test.dart](../test/sampling_report_widgets_test.dart) | D19, D29 |

### Analysis, Review and editor

| # | Feature and user behavior | Canonical suite: main entry | Distinct supporting checks | Decisions |
| --- | --- | --- | --- | --- |
| 12 | **Move selection and navigation.** Tap/drag/promotion state and D01 holds follow the selected line and reveal the correct endpoints. | [variation_navigation_test.dart](../test/variation_navigation_test.dart) | [review_selection_test.dart](../test/review_selection_test.dart)<br>[analysis_nested_scroll_test.dart](../test/analysis_nested_scroll_test.dart) | D01, D02, D05, D48 |
| 13 | **Variation editing and source identity.** Promote/delete/replay preserve intended lines, exact annotations, contexts and reopening. | [variation_editing_regressions_test.dart](../test/variation_editing_regressions_test.dart) | [native_node_identity_test.dart](../test/native_node_identity_test.dart)<br>[review_position_actions_test.dart](../test/review_position_actions_test.dart) | D01, D15, D42, D48, D50 |
| 14 | **Imported comments and notation.** Readable prose, general NAGs, introductions and unplayed tails, including with assistance off. | [imported_pgn_notation_test.dart](../test/imported_pgn_notation_test.dart) | Within the canonical suite | D01, D02, D06, D15, D48, D54 |
| 15 | **Analysis layout and scrolling.** Fixed board/engine/control regions, independent scrolling, selection reveal and rotation at large text. | [analysis_nested_scroll_test.dart](../test/analysis_nested_scroll_test.dart) | Within the canonical suite | D01, D02, D06, D15, D48, D54 |
| 16 | **Board editor and Analysis handoff.** Piece editing, FEN metadata, orientation, validation and live Back/Home preserve the correct source; view-only routes do not touch saved files, while confirmed continuation preserves the source game. Analysis is lost after process death (D67). | [board_editor_parity_test.dart](../test/board_editor_parity_test.dart) | [editor_analysis_navigation_test.dart](../test/editor_analysis_navigation_test.dart)<br>[review_position_actions_test.dart](../test/review_position_actions_test.dart) | D08, D14, D41, D42, D48, D56, D61, D63 |
| 17 | **Continue from the selected position.** Correct branch/history, Home Play defaults, temporary overrides and separate source/child identities. | [review_position_actions_test.dart](../test/review_position_actions_test.dart) | [maia_history_review_test.dart](../test/maia_history_review_test.dart) | D14, D22, D28, D41, D48 |
| 18 | **Open a PGN in Analysis.** File/paste chooser opens the selected game; cancel, search, live Back and invalid selection remain usable. Analysis/editor/chooser routes remain only in memory under D67/#394; no durable stack is planned. | [pgn_analysis_chooser_test.dart](../test/pgn_analysis_chooser_test.dart) | [pgn_import_destinations_test.dart](../test/pgn_import_destinations_test.dart) | D48, D56, D63 |
| 19 | **Portable saved analysis.** Round-trip evaluations/grades, replace only approved annotations and export without changing stored data. Report content-save errors without trapping Back; Analysis itself writes no checkpoint. | [pgn_saved_analysis_test.dart](../test/pgn_saved_analysis_test.dart) | [pgn_analysis_review_regressions_test.dart](../test/pgn_analysis_review_regressions_test.dart) | D06, D15, D17, D42, D48, D61, D64 |
| 20 | **Full-game analysis and graph lifecycle.** Analyze the actual line at the selected quality; graph/classification, Stop and in-memory resume stay coherent. | [review_native_analysis_test.dart](../test/review_native_analysis_test.dart) | [review_page_test.dart](../test/review_page_test.dart)<br>[review_annotation_pipeline_test.dart](../test/review_annotation_pipeline_test.dart)<br>[mobile_reliability_test.dart](../test/mobile_reliability_test.dart) | D06, D15, D16, D17, D48 |
| 21 | **Move quality and accuracy.** Side/mate-aware reference classification, Maia Brilliant evidence and correctly presented results. | [classification_reference_test.dart](../test/classification_reference_test.dart) | [classification_boundary_reference_test.dart](../test/classification_boundary_reference_test.dart)<br>[review_page_test.dart](../test/review_page_test.dart)<br>[review_annotation_pipeline_test.dart](../test/review_annotation_pipeline_test.dart) | D15, D17, D18 |
| 22 | **Maia probabilities and optional second Maia.** Raw top-three/Other distributions, independent ratings/history and failure/stale-result isolation. | [maia_probability_sheet_test.dart](../test/maia_probability_sheet_test.dart) | [maia_history_review_test.dart](../test/maia_history_review_test.dart)<br>[review_page_test.dart](../test/review_page_test.dart) | D03, D06, D11, D22, D28 |
| 23 | **Expected score and assistance off.** Correct rating/history-conditioned expected scores; stable labels; assistance hides cached and late outputs. | [maia_score_test.dart](../test/maia_score_test.dart) | [review_page_test.dart](../test/review_page_test.dart) | D03, D06, D13, D22, D28, D48 |
| 24 | **Tap existing Stockfish lines.** First legal PV move only, with source/path/disabled/stale guards and normal castling/promotion. | [stockfish_line_tap_test.dart](../test/stockfish_line_tap_test.dart) | Within the canonical suite | D03, D06, D48, D55 |
| 25 | **Engine agreement arrows.** Distinct source colors, split agreement heads and separate promotion kinds; colors identify engines rather than move quality. | [review_arrows_test.dart](../test/review_arrows_test.dart) | Within the canonical suite | D03, D06, D12, D48 |
| 26 | **Opening name and details.** Opening follows the complete selected path; details resize/dismiss without changing selection. | [review_opening_details_test.dart](../test/review_opening_details_test.dart) | [review_native_analysis_test.dart](../test/review_native_analysis_test.dart) | D01, D48 |

### Saved games and PGN

| # | Feature and user behavior | Canonical suite: main entry | Distinct supporting checks | Decisions |
| --- | --- | --- | --- | --- |
| 27 | **Recent games and game history.** Retain game/date/identity/clocks; reopen/delete safely and return to the same Recent list. | [session_repository_test.dart](../test/session_repository_test.dart) | [recent_game_history_ui_test.dart](../test/recent_game_history_ui_test.dart)<br>[recent_games_back_navigation_test.dart](../test/recent_games_back_navigation_test.dart) | D41, D42, D43 |
| 28 | **One-time old-save conversion.** Preserve actual played moves, editable old branches, notes, clocks and independent source identity. | [native_tree_migration_test.dart](../test/native_tree_migration_test.dart) | Within the canonical suite | D15, D42, D50 |
| 29 | **Known unusable active saves.** Retain ordinary source games in Recent; release blocked slots; accept approved Analysis/drill checkpoint loss. | [recent_recovery_policy_test.dart](../test/recent_recovery_policy_test.dart) | [crash_recovery_test.dart](../test/crash_recovery_test.dart)<br>[drill_recovery_access_test.dart](../test/drill_recovery_access_test.dart) | D42, D50, D56, D57, D58 |
| 30 | **Protected saves and failed writes.** Future formats, unknown recovery shapes and malformed source PGN stay protected; destructive actions and failed archive/write operations remain safe to retry. | [unsupported_active_setup_test.dart](../test/unsupported_active_setup_test.dart) | Within the canonical suite | D42, D50, D56, D57, D58 |
| 31 | **Import PGNs into Recent.** Atomic whole-collection import, correct metadata/duplicates and unchanged interrupted games. | [pgn_collection_import_test.dart](../test/pgn_collection_import_test.dart) | [pgn_import_routes_test.dart](../test/pgn_import_routes_test.dart)<br>[pgn_import_destinations_test.dart](../test/pgn_import_destinations_test.dart) | D15, D42, D43, D44 |
| 32 | **Export games and collections.** Read-only selected/all export in displayed order; preserve content and report complete success or failure. | [recent_games_pgn_export_test.dart](../test/recent_games_pgn_export_test.dart) | Within the canonical suite | D15, D42, D44 |

### Electronic boards, scanner and drills

| # | Feature and user behavior | Canonical suite: main entry | Distinct supporting checks | Decisions |
| --- | --- | --- | --- | --- |
| 33 | **Board connection and ownership.** Choose a device explicitly; one current owner; safe reconnect and return of parent ownership. | [board_connection_session_test.dart](../test/board_connection_session_test.dart) | [board_connection_widget_test.dart](../test/board_connection_widget_test.dart)<br>[review_position_actions_test.dart](../test/review_position_actions_test.dart) | D07, D34, D35, D36 |
| 34 | **Physical moves and captures.** Commit complete legal placements only; handle castling/EP/promotion and wait for Maia confirmation. | [chessnut_test.dart](../test/chessnut_test.dart) | Within the canonical suite | D04, D05, D07, D34, D56 |
| 35 | **Grand Kingdom delivery and promotion.** Current-session motor delivery once, physical confirmation, assisted promotion and phone recovery. | [square_off_promotion_test.dart](../test/square_off_promotion_test.dart) | [board_connection_widget_test.dart](../test/board_connection_widget_test.dart) | D07, D34 |
| 36 | **Physical NEW GAME/reset.** Two deliberate presses, safe cancellation/stale events, preserved archives/settings and exact reset placement. | [board_reset_widget_test.dart](../test/board_reset_widget_test.dart) | [board_reset_confirmation_test.dart](../test/board_reset_confirmation_test.dart) | D23, D33, D42, D43 |
| 37 | **Threefold draws on an e-board.** Auto-end only after physical confirmation, including reconnect; preserve phone/all-50-move claims. | [eboard_threefold_test.dart](../test/eboard_threefold_test.dart) | [draw_claim_board_test.dart](../test/draw_claim_board_test.dart)<br>[draw_claim_test.dart](../test/draw_claim_test.dart) | D21, D47, D59 |
| 38 | **Board continuation and phone fallback.** Correct selected position, ownership/placement wait and unchanged game when switching to the phone. | [continuation_board_test.dart](../test/continuation_board_test.dart) | [review_position_actions_test.dart](../test/review_position_actions_test.dart)<br>[chessnut_continuation_test.dart](../test/chessnut_continuation_test.dart) | D07, D14, D34, D41, D42 |
| 39 | **Offline board scanning.** Atomic editor update, preserved metadata/orientation, cancel/late-result safety and complete FEN handoff. | [board_scan_test.dart](../test/board_scan_test.dart) | [home_scan_menu_test.dart](../test/home_scan_menu_test.dart)<br>[board_scan_progress_test.dart](../test/board_scan_progress_test.dart) | D08, D09, D19, D37, D38, D46, D56 |
| 40 | **Drill setup and starts.** Legal practice positions, settings/defaults, Resume/New/Retry/Save and preparation failure handling. | [endgame_drill_widget_test.dart](../test/endgame_drill_widget_test.dart) | [endgame_positions_test.dart](../test/endgame_positions_test.dart)<br>[drill_menu_refinements_test.dart](../test/drill_menu_refinements_test.dart) | D10, D22, D23, D39, D53 |
| 41 | **Drill gameplay and results.** Shared GamePage input; +30s Maia allowance, first-legal-move clock start, manual Resume/no refunds, goals/results and isolated saved progress. | [drill_gamepage_parity_test.dart](../test/drill_gamepage_parity_test.dart) | [maia_clock_contract_test.dart](../test/maia_clock_contract_test.dart)<br>[drill_board_interaction_test.dart](../test/drill_board_interaction_test.dart) | D04, D05, D10, D15, D39, D42, D47, D57, D58 |

### App experience and maintenance

| # | Feature and user behavior | Canonical suite: main entry | Distinct supporting checks | Decisions |
| --- | --- | --- | --- | --- |
| 42 | **Appearance, board preferences and accessibility.** Approved theme/artwork/input settings; readable, reachable controls and preserved navigation/session. | [app_appearance_test.dart](../test/app_appearance_test.dart) | [board_preferences_test.dart](../test/board_preferences_test.dart)<br>[adaptive_layout_test.dart](../test/adaptive_layout_test.dart) | D02, D11, D31, D32, D48 |
| 43 | **Languages and English content.** Language persistence, complete/context-correct catalogs and US English content review. | [app_language_controller_test.dart](../test/app_language_controller_test.dart) | [language_selection_test.dart](../test/language_selection_test.dart)<br>[localization_regression_test.dart](../test/localization_regression_test.dart)<br>[check_localization_test.py](../tool/check_localization_test.py)<br>[check_lichess_terminology_test.py](../tool/check_lichess_terminology_test.py) | D46, D48, D51 |
| 44 | **Offline identity, models and universal APK.** Channel/privacy/model/ABI/artifact contracts, including retained 32-bit ARM support. | [preview_build_contract_test.py](../tool/stable_build_contract_test.py) | [release_checks_test.py](../tool/release_checks_test.py)<br>[verify_model_test.py](../tool/verify_model_test.py) | D19, D20, D45, D52 |
| 45 | **Upstream nodes and local adapters.** Canonical Maia contracts cover annotations, clocks, identity, limits and wire boundaries; the focused upstream subset checks insertion, merge and standard castling. Its source and adaptation scope are recorded in `UPSTREAM.md`. | [lichess_node_maia_contract_test.dart](../test/lichess_node_maia_contract_test.dart) | [lichess_node_upstream_test.dart](../test/lichess_node_upstream_test.dart)<br>[native_node_identity_test.dart](../test/native_node_identity_test.dart)<br>[native_tree_limits_test.dart](../test/native_tree_limits_test.dart) | D01, D15, D42, D45, D50 |
| 46 | **Latest upstream review.** Build-time source-bound comparison with current chessground/dartchess/Lichess and explicit upgrade/deferral. | [review_chess_upstream_test.py](../tool/review_chess_upstream_test.py) | Within the canonical suite | D49 |
| 47 | **Explicit computer board capture.** Selected-device-only bounded recording, relative timestamps, identifier privacy and disconnect cleanup. | [board_capture_test.py](../tool/board_capture_test.py) | Within the canonical suite | D36, D45 |

## Beta.7 small-fix follow-up in source

[#373](https://github.com/Dash1971/maia-chess-android-preview/issues/373) extends
existing ownership rather than introducing another suite: promotion Back in
`launch_game_features_test`; fresh zero-move Home exit and retained continuation/setup/branch context in
`offline_game_controller_test`, alongside natural ending/export/restore. System
and predictive Back skip the leave confirmation for an empty game; reopening an
existing empty Recent entry and leaving preserves its archive. The repository's
existing discard case checks both archive-preserving Home cleanup and the
default explicit erase. Draw-claim and e-board cases check the displayed claim
reason, while the draw-restore case checks mandatory endings. `review_page_test` owns Black-start notation and the single
About license action. Drill start/lifecycle, retained Menu premoves and repeated
Home entry stay in their existing drill/Home suites. Editor/scan suites check
cleared EP and retained remaining metadata. Existing settings, About/localization
and drill-count cases cover distinct help names, failed links (including score
and sampling research), plurals, fractional formatting and units in all ten
locales. Drill preparation checks both transient inactive and actual paused
states in its existing parameterized case.
These are source regressions; no installed-device or release pass is implied.

## Release fixture coverage

Release inputs must exercise their portable behavior in the existing owning
suite before final artifact qualification. Reference the actual fixture instead
of copying it or creating another regression suite. The two boundaries for saved
games are distinct: migration checks tree/data persistence; controller restoration
checks the visible result and remaining clocks. Actual Android upgrades still
verify the installed app and are not replaced by host checks.

Audit of the beta.7 release inputs, December 4, 2026:

| Release input | Canonical coverage |
| --- | --- |
| `tool/hardening/fixtures/duplicate_takebacks.pgn` | `native_tree_migration_test.dart`: merge equivalent complete lines and notes once, preserve headers/played moves/identity, persist and reopen active/archived records. The native save comes from the production controller restore/snapshot. Distinct timing contexts remain covered by existing cases. This PGN-only fixture does not cover JSON-only takeback descriptors; [#368](https://github.com/Dash1971/maia-chess-android-preview/issues/368) and its real-save regressions in [#374](https://github.com/Dash1971/maia-chess-android-preview/pull/374) remain a separate migration boundary, fixed and qualified in published beta.8 using both reported JSON fixtures on the actual production-signed APK. |
| `tool/hardening/fixtures/incomplete_game.pgn` | `offline_game_controller_test.dart`'s saved-clock table restores the exact legacy file with its unfinished state and remaining readings; the existing native migration 0/1/3-ply cases own general save/reload. |
| `tool/hardening/fixtures/checkmate.pgn` | The controller table restores the exact release seed's recorded result, custom timing and clocks. A second row replaces its recorded result with `*` and asserts natural mate and checkmate status despite the redundant forced-result marker; a completed game must not start its clock. |
| Chess and variation oracle corpora | `chess_oracle_test.dart` and `variation_oracle_test.dart` consume the committed 256-position/32-tree data. The release's 3,000-position/512-tree expansion uses those same suites through their corpus environment variables. |
| Recorded Stockfish/classification and Brilliant vectors | The classification reference/boundary and Brilliant parity suites consume the recorded inputs. Android's 83-position Byrne–Fischer fixture follows the same game already represented in those corpora; its distinct purpose is live native search. |
| Sampling Qf5 vector and legacy traces | The existing capture/replay/report and sampling suites cover the recorded vector and old traces. No additional copy is needed. |
| Navigation/takeback games, continuation EP history and unsafe editor FEN | Already consumed by the variation-navigation, takeback, continuation and unsafe-position suites. The reported long-game navigation also has host coverage. |
| 27-case Grand Kingdom promotion qualification | This is the existing `square_off_promotion_test.dart` suite, including physical confirmation, failure/phone continuation, restart and locale cases. |

The archived beta.7 operator drivers were also checked: their preference,
annotated chooser, editor/EP/Back, draw-claim, large-import, interrupted-staging
and sampling cases map to existing suites. Their additional installed-app checks
exercise signed upgrades, process termination, document providers and real models.

The four official Maia logit references stay in the real-model Android suite.
Host encoding, vocabulary, history and sampling already have independent
references; a simulated host inference check would not verify the packaged model.
Live engines, native isolates/FFI, sound, plugin persistence, clipboard and APK
contents likewise retain their platform/artifact checks. Release verification
helpers are covered by the existing Python tool suites. No new suite, fixture
copy, production behavior, release gate or Stable promotion is added here.

Stable's current app has neither the native-tree migration nor this local
GameController. These Preview-specific cases therefore have no direct Stable
port before app promotion; shared build/verification helpers are unchanged.

## Resolved review findings and policy boundaries

The Review follow-up fixes below are merged and published in
[Preview beta.7](https://github.com/Dash1971/maia-chess-android-preview/releases/tag/v2.7.0-beta.7).
The first four were
[Review findings](https://github.com/Dash1971/maia-chess-android-preview/pull/345#issuecomment-7370149468):

1. Displayed/analyzed mainline and saved/exported mainline can disagree after edits.
2. Completed analysis can lose its save notification during a position action.
3. Deleting and replaying a source move can create a duplicate node.
4. A late Review callback can overwrite the game checkpoint after returning.
5. Starting replacement classification clears prior move markings too early; Stop
   during Classifying must preserve them until replacement classification completes
   (D15). This owner-required fix is implemented in the follow-up and also affects published beta.6.

Their fixes and regressions use the existing variation-editing, position-action
and saved-analysis families above. In particular, an existing assertion that
truncated an editable promoted line was corrected; it was not approved policy.

D60 resolves ordinary timed restoration after process death: resume the saved
readings without closed-time deduction. D63 records child Analysis return
behavior; D50/D57/D58 record the accepted legacy conversion/recovery limits.
D15 resolves Stop during Classifying:
retain prior move markings until replacement classification completes.
D61's beta.7 behavior allowed Back after original checkpoint restoration,
accepting loss of unsaved Analysis edits while preserving the saved game. #402
supersedes the ordinary-game Home/Back save gate: enqueue a best-effort save,
leave without waiting, and retain the last successful checkpoint on failure.
Source-identity restoration remains a separate guarded boundary. The existing
storage-failure suite covers last-save recovery and delayed-write ordering.
D58 already requires selected reopening to reject unsupported setups; it is not
an unresolved policy. Compare the complete
upstream flow and the existing owner decisions before adding tests that would
freeze an unintended behavior. Raise concrete saved-data trade-offs with the owner.

## Deferred scope and evidence boundaries

- **D40:** Opening Trainer is planned and unimplemented. Its eventual suite should
  reuse normal GamePage contracts and add only trainer-specific behavior.
- **D53/D54/D55:** Mistake practice, independent visibility switches and additional
  engine-line/search controls are excluded. They need no speculative test framework.
- **D51:** US English is a content-review rule for app text, documentation and
  GitHub prose; catalog tests alone cannot establish correct English or translation.
- Packaging/model/ABI checks and upstream-review tooling have their own canonical
  suites above. Exact-artifact release, reproduction, upgrade and hardware
  evidence remains governed by the existing release procedures. This map adds
  no publication or acceptance gate and does not promote Preview features to Stable.

## Consolidation progress

The first test-only checkpoint removes 940 maintained Dart test lines, including
all helpers, compared with the baseline containing the e-board change. It passes
analysis and 3,145 Mac host tests. Compared with the earlier `fb2e5b3` integration,
including the 182 e-board test lines added afterward, the net reduction is 758 lines.
The next canonical-outcome pass brings the total reduction to 1,970 test lines
versus that D59-containing baseline (1,788 versus `fb2e5b3` including D59).
Analysis and all 3,071 Mac host cases pass on a source-hash-checked freeze.
The requested 5,000-line reduction remains open. Subsequent removals must record
their canonical surviving coverage.

The focused-feature pass brings the current total to **2,042 fewer test lines**
against the D59-containing baseline (**1,860 fewer than `fb2e5b3` including D59**).
Analysis and **3,072 Mac host cases** pass on a source-hash-checked freeze.
The dedicated arrow suite covers its five source combinations and different
promotion kinds. The saved-annotation case checks semantic data and overflow
atomicity instead of internal object identity. The 5,000-line target remains open.
