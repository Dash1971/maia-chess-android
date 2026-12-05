// Adapted from Lichess Mobile v0.31.10 (GPL-3.0).
// Source: d675ab834b246d1fffdb8b4e7ee770738929533d,
// lib/src/widgets/clock.dart (Clock/ClockStyle only).
// See UPSTREAM.md for the exact source hashes and scoped adaptations.
import 'package:flutter/material.dart';

// Values from the pinned Lichess constants and account preference enum.
const kMaxClockTextScaleFactor = 1.94;

enum ClockTenths { never, lessThan10s, always }

// Same screen-space calculation as upstream utils/screen.dart. This reads the
// top-level view, so nested player rows do not change the estimate.
bool isShortVerticalScreen(BuildContext context) {
  final query = MediaQueryData.fromView(View.of(context));
  return query.size.height - query.viewPadding.vertical - query.size.width - kToolbarHeight - 56.0 <
      200.0;
}

// Offline computer-game rule, using each side's initial time in Maia drills.
Duration clockEmergencyThreshold(int initialSeconds) =>
    Duration(seconds: (initialSeconds * 0.125).clamp(10, 60).toInt());

const _kClockFontSize = 26.0;
const _kClockTenthFontSize = 20.0;
const _kClockHundredsFontSize = 18.0;

/// A stateless widget that displays the time left on the clock.
class const Clock({
  /// The time left to be displayed on the clock.
  required final Duration timeLeft,

  /// If `true`, the active colors are used unless the clock is in emergency.
  final bool active = false,

  /// Clock style to use.
  final ClockStyle? clockStyle,

  /// If [timeLeft] is at or below [emergencyThreshold], the emergency background is used, dimmed
  /// when the clock is inactive and still has time remaining.
  final Duration? emergencyThreshold,
  final ClockTenths? clockTenths,

  /// Maia preserves the metrics of its existing player rows.
  final double fontSize = _kClockFontSize,
  final FontWeight? fontWeight,

  /// Whether to pad with a leading zero (default is `false`).
  final bool padLeft = false,

  /// Padding around the clock.
  final EdgeInsets padding = const EdgeInsets.symmetric(vertical: 3.0, horizontal: 5.0),
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final hours = timeLeft.inHours;
    final mins = timeLeft.inMinutes.remainder(60);
    final secs = timeLeft.inSeconds.remainder(60).toString().padLeft(2, '0');
    final isEmergency = emergencyThreshold != null && timeLeft <= emergencyThreshold!;

    final showTenths = switch (clockTenths) {
      ClockTenths.never => false,
      ClockTenths.lessThan10s || null => timeLeft < const Duration(seconds: 10),
      ClockTenths.always => timeLeft < const Duration(hours: 1),
    };

    final hoursDisplay = padLeft ? hours.toString().padLeft(2, '0') : hours.toString();
    final minsDisplay = padLeft ? mins.toString().padLeft(2, '0') : mins.toString();

    final brightness = Theme.of(context).brightness;
    final colorScheme = ColorScheme.of(context);
    final effectiveClockStyle = clockStyle ?? ClockStyle.defaultStyle(brightness, colorScheme);
    final emergencyBackgroundColor = effectiveClockStyle.emergencyBackgroundColor.withValues(
      alpha: effectiveClockStyle.emergencyBackgroundColor.a * (active ? 1.0 : 0.5),
    );

    return Container(
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.all(Radius.circular(5.0)),
        color: timeLeft > Duration.zero
            ? active || isEmergency
                  ? isEmergency
                        ? emergencyBackgroundColor
                        : effectiveClockStyle.activeBackgroundColor
                  : effectiveClockStyle.backgroundColor
            : effectiveClockStyle.emergencyBackgroundColor,
      ),
      child: Padding(
        padding: padding,
        // The clock must stay on one line: wrapping (e.g. when tenths show up below 10 seconds
        // with a large text size) makes it taller and pushes away the widgets below it, such as
        // the crazyhouse pockets. Shrink it to fit the available width instead.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: kMaxClockTextScaleFactor,
            child: Text.rich(
              TextSpan(
                text: hours > 0
                    ? '$hoursDisplay:${mins.toString().padLeft(2, '0')}:$secs'
                    : '$minsDisplay:$secs',
                style: TextStyle(
                  color: timeLeft > Duration.zero
                      ? active
                            ? isEmergency
                                  ? effectiveClockStyle.emergencyTextColor
                                  : effectiveClockStyle.activeTextColor
                            : effectiveClockStyle.textColor
                      : effectiveClockStyle.emergencyTextColor,
                  fontSize: fontSize,
                  fontWeight: fontWeight,
                  height: isShortVerticalScreen(context) ? 1.0 : null,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                children: [
                  if (showTenths)
                    TextSpan(
                      text: '.${timeLeft.inMilliseconds.remainder(1000) ~/ 100}',
                      style: const TextStyle(fontSize: _kClockTenthFontSize),
                    ),
                  if (showTenths && !active && timeLeft < const Duration(seconds: 1))
                    TextSpan(
                      text: '${timeLeft.inMilliseconds.remainder(1000) ~/ 10 % 10}',
                      style: const TextStyle(fontSize: _kClockHundredsFontSize),
                    ),
                ],
              ),
              maxLines: 1,
              softWrap: false,
            ),
          ),
        ),
      ),
    );
  }
}

@immutable
class const ClockStyle({
  required final Color textColor,
  required final Color activeTextColor,
  required final Color emergencyTextColor,
  required final Color backgroundColor,
  required final Color activeBackgroundColor,
  required final Color emergencyBackgroundColor,
}) {
  factory defaultStyle(Brightness brightness, ColorScheme colorScheme) => ClockStyle(
    backgroundColor: colorScheme.surface,
    textColor: colorScheme.outline,
    activeBackgroundColor: brightness == Brightness.dark
        ? colorScheme.inverseSurface
        : colorScheme.secondary.withValues(alpha: 0.85),
    activeTextColor: brightness == Brightness.dark
        ? colorScheme.onInverseSurface
        : colorScheme.onSecondary,
    emergencyBackgroundColor: colorScheme.error.withValues(
      alpha: brightness == Brightness.dark ? 0.6 : 0.4,
    ),
    emergencyTextColor: brightness == Brightness.dark ? Colors.white60 : Colors.black87,
  );
}
