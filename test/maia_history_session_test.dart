import 'fixtures/saved_game.dart';

import 'package:dartchess/dartchess.dart' as dc;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:maia_chess/src/lichess/widgets/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/immediate_maia_preferences.dart';
import 'fixtures/widget_actions.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final start = dc.kInitialFEN;
  final game = playSan(dc.Chess.initial, 'e4');
  final afterE4 = game.fen;
  final captures = <List<double>>[];
  setUp(() async {
    setImmediateMaiaPreferences({});
    await ActiveSessionStore.clear();
    captures.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, (call) async {
          if (call.method == 'predict') {
            expect(call.arguments['tokens'], isA<Float32List>());
            captures.add(
              (call.arguments['tokens'] as List)
                  .cast<num>()
                  .map((v) => v.toDouble())
                  .toList(),
            );
            return Float32List(4352);
          }
          return null;
        });
  });
  tearDown(() async {
    await ActiveSessionStore.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, null);
  });
  test(
    'restored prefix requires a legal chain and at most seven positions',
    () {
      expect(restoreMaiaHistoryPrefix([start], afterE4), [start]);
      for (final invalid in [
        null,
        'invalid',
        [1],
        ['not a fen'],
        [afterE4],
        List.filled(8, start),
      ]) {
        expect(restoreMaiaHistoryPrefix(invalid, afterE4), isEmpty);
      }
    },
  );
  testWidgets(
    'continuation encodes frozen on/off history and restores snapshots',
    (tester) async {
      for (final enabled in [false, true]) {
        captures.clear();
        await ActiveSessionStore.clear();
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('maiaUseMoveHistoryV1', !enabled);
        await tester.pumpWidgetAndSettle(
          MaterialApp(
            home: GamePage(
              startingFen: afterE4,
              startingSide: PlayerSide.white,
              startingUseMoveHistory: enabled,
              startingPositionHistory: [start, afterE4],
            ),
          ),
        );
        for (var i = 0; i < 50 && captures.isEmpty; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump();
        }
        expect(captures, hasLength(1));
        expect(
          captures.single,
          MaiaEncoding.historicalTokens([
            start,
            afterE4,
          ], useMoveHistory: enabled),
        );
        final saved = await loadActiveSession();
        expect(saved!['maiaUseMoveHistory'], enabled);
        expect(saved['historyPrefix'], [start]);
        await prefs.setBool('maiaUseMoveHistoryV1', !enabled);
        await tester.pumpWidgetAndSettle(const SizedBox.shrink());
        await tester.pumpWidgetAndSettle(const MaterialApp(home: GamePage()));
        await tester.openRecentGame();
        expect((await loadActiveSession())!['maiaUseMoveHistory'], enabled);
        expect((await loadActiveSession())!['historyPrefix'], [start]);
        await tester.pumpWidgetAndSettle(const SizedBox.shrink());
      }
      captures.clear();
      await ActiveSessionStore.clear();
      await tester.pumpWidgetAndSettle(
        MaterialApp(
          home: GamePage(
            startingFen: afterE4,
            startingSide: PlayerSide.white,
            startingUseMoveHistory: true,
            startingPositionHistory: ['invalid', afterE4],
          ),
        ),
      );
      for (var i = 0; i < 50 && captures.isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      expect(
        captures.single,
        MaiaEncoding.historicalTokens([afterE4], useMoveHistory: true),
      );
      expect((await loadActiveSession())!['historyPrefix'], isEmpty);
      final legacy = Map<String, Object?>.from((await loadActiveSession())!);
      legacy.remove('maiaUseMoveHistory');
      // Actual legacy records predate the authoritative native tree.
      legacy.remove('tree');
      legacy['pgn'] = AnalysisSession.fromFen(afterE4).pgn;
      legacy['positions'] = [afterE4];
      legacy['uciMoves'] = <String>[];
      legacy['clockPaused'] = false;
      legacy['historyPrefix'] = [start];
      await tester.pumpWidgetAndSettle(const SizedBox.shrink());
      await ActiveSessionStore.save(legacy);
      await (await SharedPreferences.getInstance()).setBool(
        'maiaUseMoveHistoryV1',
        true,
      );
      captures.clear();
      await tester.pumpWidgetAndSettle(const MaterialApp(home: GamePage()));
      await tester.openRecentGame();
      for (var i = 0; i < 50 && captures.isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(
        captures.single,
        MaiaEncoding.historicalTokens([start, afterE4], useMoveHistory: false),
      );
      expect((await loadActiveSession())!['maiaUseMoveHistory'], false);
      await tester.pumpWidgetAndSettle(const SizedBox.shrink());
      await ActiveSessionStore.clear();
      captures.clear();
      await tester.pumpWidgetAndSettle(
        MaterialApp(
          home: GamePage(
            startingFen: afterE4,
            startingSide: PlayerSide.white,
            startingPositionHistory: [start, afterE4],
          ),
        ),
      );
      for (var i = 0; i < 50 && captures.isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(
        captures.single,
        MaiaEncoding.historicalTokens([start, afterE4], useMoveHistory: true),
      );
      expect((await loadActiveSession())!['maiaUseMoveHistory'], true);
    },
  );

  testWidgets('in-memory analysis keeps history until FEN replacement', (
    tester,
  ) async {
    final histories = <List<String>>[];
    await tester.pumpWidgetAndSettle(
      MaterialApp(
        home: AnalysisBoardPage(
          initialSession: AnalysisSession.fromFen(afterE4),
          maiaElo: 1600,
          useMoveHistory: true,
          historyPrefix: [start],
          evaluator: (_) async => const StockfishReview(0, ''),
          maiaEvaluator: (positions, _) async {
            histories.add(List.of(positions));
            return null;
          },
        ),
      ),
    );
    var review = tester.widget<ReviewPage>(find.byType(ReviewPage));
    expect(review.useMoveHistory, true);
    expect(review.historyPrefix, [start]);
    expect(histories.last, [start, afterE4]);
    await tester.tapAndSettle(
      find.byKey(const ValueKey('analysis-flip-button')),
    );
    expect(await loadActiveSession(), isNull);
    await tester.tapAndSettle(
      find.byKey(const ValueKey('analysis-actions-menu')),
    );
    await tester.tapAndSettle(find.text('Load a position from FEN'));
    await tester.enterText(find.byType(TextField), start);
    await tester.tapAndSettle(find.text('Load').last);
    review = tester.widget<ReviewPage>(find.byType(ReviewPage));
    expect(review.historyPrefix, isEmpty);
    expect(histories.last, [start]);
    expect(review.useMoveHistory, true);
    expect(await loadActiveSession(), isNull);
  });

  testWidgets('reset engine defaults disables persisted history', (
    tester,
  ) async {
    setImmediateMaiaPreferences({'maiaUseMoveHistoryV1': true});
    await tester.pumpWidgetAndSettle(const MaterialApp(home: GamePage()));
    await tester.tapAndSettle(
      find.byKey(const ValueKey('home-settings-button')),
    );
    expect(
      tester
          .widget<SwitchSettingTile>(
            find.byKey(const ValueKey('maia-history-setting')),
          )
          .value,
      true,
    );
    await tester.ensureVisible(find.text('Reset settings to default'));
    await tester.tapAndSettle(find.text('Reset settings to default'));
    await tester.tapAndSettle(
      find.byKey(const ValueKey('confirm-reset-settings')),
    );
    expect(
      tester
          .widget<SwitchSettingTile>(
            find.byKey(const ValueKey('maia-history-setting')),
          )
          .value,
      false,
    );
    expect(
      (await SharedPreferences.getInstance()).getBool('maiaUseMoveHistoryV1'),
      false,
    );
  });
  for (final malformed in [null, 'true', 1]) {
    testWidgets('history preference defaults safely for $malformed', (
      tester,
    ) async {
      setImmediateMaiaPreferences({'maiaUseMoveHistoryV1': ?malformed});
      await tester.pumpWidgetAndSettle(const MaterialApp(home: GamePage()));
      await tester.tapAndSettle(
        find.byKey(const ValueKey('home-settings-button')),
      );
      expect(
        tester
            .widget<SwitchSettingTile>(
              find.byKey(const ValueKey('maia-history-setting')),
            )
            .value,
        false,
      );
      expect(
        (await SharedPreferences.getInstance()).get('maiaUseMoveHistoryV1'),
        isNull,
      );
    });
  }
}
