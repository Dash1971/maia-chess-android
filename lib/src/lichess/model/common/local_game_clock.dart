// Ported from Lichess Mobile d675ab834b246d1fffdb8b4e7ee770738929533d.
// GPL-3.0; source and adaptation inventory: ../../UPSTREAM.md.

import 'dart:async';
import 'dart:math';

import 'package:dartchess/dartchess.dart';
import 'package:flutter/foundation.dart';

/// A paired reading. [activeClock] is presentation state, never saved history.
class ClockSnapshot {
  const ClockSnapshot(this.whiteMillis, this.blackMillis, {this.activeClock});

  final int whiteMillis;
  final int blackMillis;
  final Side? activeClock;
}

/// Lichess's local elapsed-flush clock with a concrete Flutter listener bridge.
/// Maia adds paired historical readings, drill inspection, and the
/// optional fixed premove charge. Clock ticks never notify the game/board.
class LocalGameClock extends ValueNotifier<ClockSnapshot> {
  LocalGameClock({Stopwatch Function()? clockFactory, required this.onFlag})
    : _stopwatch = (clockFactory ?? Stopwatch.new)(),
      super(const ClockSnapshot(0, 0));

  final Stopwatch _stopwatch;
  final void Function(Side) onFlag;
  Timer? _updateTimer;
  Duration _whiteTimeLeft = Duration.zero, _blackTimeLeft = Duration.zero;
  Duration _increment = Duration.zero, _chargedThisTurn = Duration.zero;
  Side _turn = Side.white;
  Side? _flagSide;
  bool _enabled = false, _activated = false, _paused = true;

  bool get enabled => _enabled;
  bool get activated => _activated;
  bool get paused => _paused;
  int get incrementMillis => _increment.inMilliseconds;
  Side? get flagSide => _flagSide;
  Side? get activeClock => _enabled && _activated && !_paused && _flagSide == null ? _turn : null;
  Duration _timeLeft(Side side) => side == Side.white ? _whiteTimeLeft : _blackTimeLeft;
  void _setTimeLeft(Side side, Duration time) {
    if (side == Side.white) {
      _whiteTimeLeft = time;
    } else {
      _blackTimeLeft = time;
    }
  }

  ClockSnapshot get committedSnapshot =>
      ClockSnapshot(max(0, _whiteTimeLeft.inMilliseconds), max(0, _blackTimeLeft.inMilliseconds));

  void setupClock({
    required int whiteMillis,
    required int blackMillis,
    required int incrementMillis,
    required bool enabled,
    required Side turn,
    bool paused = true,
    bool activated = false,
  }) {
    _stopwatch.stop();
    _stopwatch.reset();
    _whiteTimeLeft = Duration(milliseconds: max(0, whiteMillis));
    _blackTimeLeft = Duration(milliseconds: max(0, blackMillis));
    _increment = Duration(milliseconds: incrementMillis);
    _enabled = enabled;
    _turn = turn;
    _paused = paused;
    _activated = activated;
    _flagSide = null;
    _chargedThisTurn = Duration.zero;
    if (activeClock != null) _stopwatch.start();
    _updateTimer ??= Timer.periodic(const Duration(milliseconds: 100), (_) => _flushElapsed());
    _publish();
  }

  int liveMillis(Side side) => max(
    0,
    (_timeLeft(side) -
            (activeClock == side && _stopwatch.isRunning ? _stopwatch.elapsed : Duration.zero))
        .inMilliseconds,
  );

  /// Charge/reset the same watch on each tick and before stopping or switching.
  /// Duration arithmetic preserves submillisecond remainders between flushes.
  void _flushElapsed() {
    final activeClock = this.activeClock;
    if (!_stopwatch.isRunning || activeClock == null) return;

    final elapsed = _stopwatch.elapsed;
    final newTime = _timeLeft(activeClock) - elapsed;
    _chargedThisTurn += elapsed;
    _stopwatch.reset();
    _setTimeLeft(activeClock, newTime);
    if (newTime <= Duration.zero) {
      _flagSide = activeClock;
      stop();
      onFlag(activeClock);
    } else {
      _publish();
    }
  }

  /// The first move starts the clock without adding increment.
  bool switchSide({required Side newSideToMove, bool? addIncrement, int? premoveChargeMillis}) {
    if (_flagSide != null) return false;
    final increment = (addIncrement ?? _activated) ? _increment : Duration.zero;
    if (premoveChargeMillis != null && activeClock != null) {
      // Replace this turn's charged elapsed time with the approved fixed cost.
      _setTimeLeft(
        _turn,
        _timeLeft(_turn) + _chargedThisTurn - Duration(milliseconds: premoveChargeMillis),
      );
      _stopwatch.reset();
    }
    _flushElapsed();
    if (_flagSide != null) return false;
    if (_enabled) _setTimeLeft(_turn, _timeLeft(_turn) + increment);
    _turn = newSideToMove;
    _paused = false;
    _activated = true;
    _chargedThisTurn = Duration.zero;
    _stopwatch.reset();
    if (_enabled) _stopwatch.start();
    _publish();
    return true;
  }

  void pause() {
    if (_stopwatch.isRunning) {
      _flushElapsed();
      _stopwatch.stop();
    }
    _paused = true;
    _publish();
  }

  void resume(Side turn, {bool? activated}) {
    if (_flagSide != null) return;
    _turn = turn;
    _activated = activated ?? _activated;
    _paused = false;
    _chargedThisTurn = Duration.zero;
    _stopwatch.reset();
    if (activeClock != null) _stopwatch.start();
    _publish();
  }

  /// Natural endings freeze the post-move pair without charging the opponent.
  void stop({bool captureElapsed = false}) {
    if (captureElapsed) _flushElapsed();
    _stopwatch.stop();
    _stopwatch.reset();
    _paused = true;
    _publish();
  }

  /// Ending commands must observe a deadline between presentation ticks.
  void checkFlag() => _flushElapsed();

  void _publish() {
    final white = liveMillis(Side.white), black = liveMillis(Side.black);
    final active = activeClock;
    if (value.whiteMillis != white || value.blackMillis != black || value.activeClock != active) {
      value = ClockSnapshot(white, black, activeClock: active);
    }
  }

  @override
  void dispose() {
    _updateTimer?.cancel();
    _stopwatch.stop();
    super.dispose();
  }
}
