# Lichess clock display in Preview 2.7

See [clock accounting and display](ARCHITECTURE.md#clock-accounting-and-display) and the [owner decisions](LICHESS_DIFFERENCES.md).

[Historical source comparison and measurements](https://github.com/Dash1971/maia-chess-android-preview/blob/28570826265c88a400cf5299e85a71a67a27e2e6/docs/CLOCKS_LICHESS_PARITY.md)
remain evidence for that snapshot, not current release qualification.

## Ordinary timed-game restoration

[D60](LICHESS_DIFFERENCES.md#ordinary-timed-game-restoration) records the owner's
December 3 choice: resume ordinary timed games with the saved remaining readings
after process death. Do not deduct time spent with the process stopped, even if
the last checkpoint was marked running. Preview beta.7 does
this; no runtime change is needed for the decision.

The complete pinned Lichess offline-computer flow saves the paired durations
after suspending the clock, then loads those durations without a saved timestamp
or closed-time deduction. See its [storage record][saved-clock],
[screen save/focus flow][clock-screen] and [controller load][clock-load]. This is
an accounting comparison, not a claim of background/focus or initial-activation
parity. Review/drill pause and activation rules, free-first behavior, finished
results and historical readings remain separate. Preserve the existing `savedAt`
and `clockPaused` wire fields. This documentation does not promote the choice to
Stable or qualify a release.

[saved-clock]: https://github.com/lichess-org/mobile/blob/d675ab834b246d1fffdb8b4e7ee770738929533d/lib/src/model/offline_computer/offline_computer_game_storage.dart#L19
[clock-screen]: https://github.com/lichess-org/mobile/blob/d675ab834b246d1fffdb8b4e7ee770738929533d/lib/src/view/offline_computer/offline_computer_game_screen.dart#L153
[clock-load]: https://github.com/lichess-org/mobile/blob/d675ab834b246d1fffdb8b4e7ee770738929533d/lib/src/model/offline_computer/offline_computer_game_controller.dart#L280
