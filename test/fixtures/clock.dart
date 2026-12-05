import 'package:maia_chess/src/lichess/model/common/local_game_clock.dart';

class TestClock extends Stopwatch {
  TestClock(this.initialMilliseconds) : milliseconds = initialMilliseconds;
  final int initialMilliseconds;
  int milliseconds;
  @override
  int get elapsedMilliseconds => milliseconds;
  @override
  Duration get elapsed => Duration(milliseconds: milliseconds);
  @override
  void reset() {
    milliseconds = 0;
  }

  @override
  void start() {
    super.start();
    milliseconds = initialMilliseconds;
  }
}

List<int>? pair(ClockSnapshot? value) =>
    value == null ? null : [value.whiteMillis, value.blackMillis];
