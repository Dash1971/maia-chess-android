part of '../main.dart';

final _screenOnHolders = <Object>{};

/// Keeps the screen on while any holder asks for it. Focus reports on push and
/// pop can arrive with the old screen's "off" last, so one shared set decides
/// instead of the last caller (D73).
void _keepScreenOn(Object holder, bool on) {
  final wasOn = _screenOnHolders.isNotEmpty;
  on ? _screenOnHolders.add(holder) : _screenOnHolders.remove(holder);
  if (_screenOnHolders.isNotEmpty == wasOn) return;
  unawaited(
    WakelockPlus.toggle(enable: !wasOn).catchError(
      (Object error, StackTrace stackTrace) =>
          AppDiagnostics.record('screen-wake-lock', error, stackTrace),
    ),
  );
}

/// Keeps the screen on while [child] is in focus, like Lichess's
/// WakelockWidget:
/// https://github.com/lichess-org/mobile/blob/9fb3912/lib/src/utils/immersive_mode.dart#L37-L59
class _WakelockWidget extends StatefulWidget {
  const _WakelockWidget({required this.child});

  final Widget child;

  @override
  State<_WakelockWidget> createState() => _WakelockWidgetState();
}

class _WakelockWidgetState extends State<_WakelockWidget> {
  @override
  void dispose() {
    _keepScreenOn(this, false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FocusDetector(
    onFocusGained: () => _keepScreenOn(this, true),
    onFocusLost: () => _keepScreenOn(this, false),
    child: widget.child,
  );
}
