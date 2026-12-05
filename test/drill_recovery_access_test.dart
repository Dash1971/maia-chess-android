import 'dart:io';

import 'fixtures/recovery_scenarios.dart' as recovery;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/l10n/app_localizations.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ReasonStore extends EndgameDrillStore {
  Object? error;
  Map<String, dynamic>? data;
  @override
  Future<Map<String, dynamic>?> load() async {
    if (error != null) throw error!;
    return data;
  }

  @override
  Future<void> save(Map<String, Object?> value) async {
    data = Map<String, dynamic>.from(value);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final setup in [false, true]) {
    testWidgets(
      '${setup ? 'unsupported setup' : 'known-tail'} drill recovery shows truthful feedback and keeps Retry/Start',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final store = _ReasonStore()
          ..error = setup
              ? const UnsupportedCastlingSetupException(recovered: true)
              : const SavedTreeConversionException(
                  FormatException('Known fixture'),
                  recovered: true,
                );
        final drill = EndgameDrillController(store: store);
        addTearDown(drill.dispose);
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: EndgameDrillsPage(controller: drill),
          ),
        );
        await tester.pumpAndSettle();
        final strings = AppLocalizations.of(
          tester.element(find.byType(EndgameDrillsPage)),
        )!;
        expect(find.text(strings.savedPositionRecoveryLimited), findsOneWidget);
        expect(find.text(strings.invalidPosition), findsNothing);
        final retry = find.byKey(const ValueKey('drill-storage-retry'));
        await tester.ensureVisible(retry);
        expect(tester.widget<TextButton>(retry).onPressed, isNotNull);
        store.error = null;
        await tester.tap(retry);
        await tester.pumpAndSettle();
        expect(drill.problem, isNull);
        final start = find.byKey(const ValueKey('start-drill'));
        await tester.ensureVisible(start);
        expect(tester.widget<FilledButton>(start).onPressed, isNotNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );
  }
  for (final next in [
    'null',
    'success',
    'unrelated failure',
    'future format',
  ]) {
    test('known-recovered drill reason clears after $next', () async {
      final store = _ReasonStore()
        ..error = const SavedTreeConversionException(
          FormatException('Known fixture'),
          recovered: true,
        );
      final drill = EndgameDrillController(store: store);
      addTearDown(drill.dispose);
      await drill.restore();
      expect(drill.recoveredCheckpoint, true);
      expect(drill.unsupportedCheckpoint, false);
      store.error = next == 'unrelated failure'
          ? const FileSystemException('Unrelated fixture')
          : next == 'future format'
          ? const UnsupportedSessionFormatException('drill', 99)
          : null;
      if (next == 'success') {
        store.data = recovery.drillV1('7k/8/8/8/8/3Q4/8/4K3 w - - 0 1');
      }
      await drill.restore();
      expect(drill.recoveredCheckpoint, false);
      expect(drill.unsupportedCheckpoint, next == 'future format');
      expect(
        drill.problem,
        ['null', 'success'].contains(next) ? null : DrillProblem.storage,
      );
      if (next == 'success') expect(drill.hasAttempt, true);
    });
  }
}
