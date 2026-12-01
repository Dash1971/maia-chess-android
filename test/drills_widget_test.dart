import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/l10n/app_localizations.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Widget home) => MaterialApp(
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  home: home,
);

void main() {
  final strings = lookupAppLocalizations(const Locale('en'));

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('setup adds an opening line and stores the selection', (
    tester,
  ) async {
    // Large assets decode on a background isolate; load them outside the
    // fake-async zone so the page receives the cached catalog.
    await tester.runAsync(DrillCatalog.load);
    await tester.pumpWidget(_app(const DrillsPage()));
    await tester.pumpAndSettle();
    expect(find.text(strings.drillQueueEmpty), findsOneWidget);

    final list = find.descendant(
      of: find.byKey(const ValueKey('drill-setup-list')),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('Italian Game'),
      200,
      scrollable: list.first,
    );
    await tester.tap(find.text('Italian Game'));
    await tester.pumpAndSettle();
    final line = find.byKey(const ValueKey('drill-line-italian-game'));
    await tester.ensureVisible(line);
    await tester.tap(line);
    await tester.pumpAndSettle();

    expect(find.text(strings.drillStart('1')), findsOneWidget);
    final stored = await DrillStore.readQueue();
    expect(stored.single.lineId, 'italian-game');
    expect(stored.single.openingName, 'Italian Game');
  });

  testWidgets('Maia opens the drill when the player has Black', (
    tester,
  ) async {
    final start = AnalysisSession.start();
    final instance = DrillInstance(
      selection: DrillSelection(
        kind: DrillKind.custom,
        elo: 1500,
        targetMoves: 3,
        pgn: start.pgn,
      ),
      start: start,
      playerIsWhite: false,
    );
    final requests = <int>[];
    await tester.pumpWidget(
      _app(
        DrillSessionPage(
          instances: [instance],
          catalog: DrillCatalog.parse('[]', '{}'),
          maiaEvaluator: (positions, elo) async {
            requests.add(elo);
            return List<double>.filled(4352, 0);
          },
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(requests, [1500]);
    expect(find.text(strings.drillProgress('1', '1')), findsOneWidget);
    expect(find.text(strings.yourMove), findsOneWidget);
    expect(find.text(strings.drillPlayerMovesValue('0', '3')), findsOneWidget);
  });
}
