import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart' show ReviewPage;

import 'pump_io.dart';

/// Exact default WidgetTester operations, followed by the default settle.
extension WidgetActions on WidgetTester {
  /// Open a saved game through the same explicit Home/Recent flow as users.
  Future<void> openRecentGame({String? id}) async {
    final recent = find.byKey(const ValueKey('home-recent-games'));
    await pumpUntil(
      this,
      () =>
          recent.evaluate().isNotEmpty &&
          widget<ButtonStyleButton>(recent).onPressed != null,
      reason: 'Home did not finish loading',
    );
    await ensureVisible(recent);
    await tap(recent);
    await pump();
    final rows = id == null
        ? find.byWidgetPredicate((widget) {
            final key = widget.key;
            return key is ValueKey<String> &&
                key.value.startsWith('recent-game-');
          })
        : find.byKey(ValueKey('recent-game-$id'));
    await pumpUntil(
      this,
      () => rows.evaluate().isNotEmpty,
      reason: 'Recent games did not finish loading',
    );
    final row = rows.first;
    await ensureVisible(row);
    // Tap near the top: at 200% text in a short landscape a row can be
    // taller than the visible list, so its center may sit off screen.
    await tapAt(getRect(row).topLeft + const Offset(24, 12));
    await pumpUntil(this, () {
      if (rows.hitTestable().evaluate().isNotEmpty) return false;
      final page =
          find
              .byKey(const ValueKey('game-home-button'))
              .evaluate()
              .firstOrNull ??
          find.byType(ReviewPage).evaluate().firstOrNull;
      if (page == null) return false;
      final route = ModalRoute.of(page);
      return route?.animation?.status == AnimationStatus.completed &&
          route?.secondaryAnimation?.status == AnimationStatus.dismissed;
    }, reason: 'Selected game did not finish opening');
    await pump();
  }

  Future<void> tapAndSettle(FinderBase<Element> target) async {
    await tap(target);
    await pumpAndSettle();
  }

  Future<void> pumpWidgetAndSettle(Widget widget) async {
    await pumpWidget(widget);
    await pumpAndSettle();
  }
}
