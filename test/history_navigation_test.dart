import 'fixtures/view.dart';

import 'dart:ui' show SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';

import 'fixtures/widget_actions.dart';

import 'package:dartchess/dartchess.dart' as dc;

import 'fixtures/saved_game.dart';
import 'fixtures/launch_game.dart';
import 'fixtures/electronic_board.dart';
import 'fixtures/immediate_maia_preferences.dart';

void main() {
  group('Core behavior', () {
    testWidgets('navigator exposes two large controls with long-press jumps', (
      tester,
    ) async {
      final feedback = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate' ||
              call.method == 'SystemSound.play') {
            feedback.add(call);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      var selected = '';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MoveHistoryNavigator(
              previousKey: const ValueKey('previous'),
              nextKey: const ValueKey('next'),
              canGoBack: true,
              canGoForward: true,
              onFirst: () => selected = 'first',
              onPrevious: () => selected = 'previous',
              onNext: () => selected = 'next',
              onLast: () => selected = 'last',
            ),
          ),
        ),
      );

      for (final key in const ['previous', 'next']) {
        final size = tester.getSize(find.byKey(ValueKey(key)));
        expect(size.height, 56);
        expect(size.width, greaterThanOrEqualTo(72));
      }
      expect(find.bySemanticsLabel('Previous move'), findsOneWidget);
      expect(find.bySemanticsLabel('Next move'), findsOneWidget);
      expect(find.byIcon(Icons.first_page), findsNothing);
      expect(find.byIcon(Icons.last_page), findsNothing);

      await tester.tap(find.byKey(const ValueKey('previous')));
      expect(selected, 'previous');
      await tester.tap(find.byKey(const ValueKey('next')));
      expect(selected, 'next');
      await tester.longPress(find.byKey(const ValueKey('previous')));
      expect(selected, 'first');
      await tester.longPress(find.byKey(const ValueKey('next')));
      expect(selected, 'last');
      expect(feedback, isEmpty, reason: 'Browsing history is silent');
    });
    testWidgets(
      'navigator keeps large arrows below actions on narrow layouts',
      (tester) async {
        setTestView(tester, const Size(280, 400));
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
              child: Scaffold(
                body: MoveHistoryNavigator(
                  previousKey: const ValueKey('previous'),
                  nextKey: const ValueKey('next'),
                  canGoBack: true,
                  canGoForward: true,
                  onFirst: () {},
                  onPrevious: () {},
                  onNext: () {},
                  onLast: () {},
                  headerActionWidth: 56,
                  headerActions: const [
                    Icon(Icons.menu, key: ValueKey('action-1')),
                    Icon(Icons.flip, key: ValueKey('action-2')),
                    Icon(Icons.power, key: ValueKey('action-3')),
                  ],
                ),
              ),
            ),
          ),
        );

        expect(
          tester.getCenter(find.byKey(const ValueKey('action-1'))).dy,
          lessThan(tester.getCenter(find.byKey(const ValueKey('previous'))).dy),
        );
        for (final key in const ['previous', 'next']) {
          final size = tester.getSize(find.byKey(ValueKey(key)));
          expect(size.height, 56);
          expect(size.width, greaterThanOrEqualTo(72));
        }
        expect(tester.takeException(), isNull);
      },
    );
    testWidgets(
      'a boundary can disable tapping while retaining accessible long press',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          var taps = 0;
          var holds = 0;
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: MoveHistoryNavigator(
                  previousKey: const ValueKey('previous'),
                  nextKey: const ValueKey('next'),
                  canGoBack: true,
                  canGoForward: false,
                  canHoldNext: true,
                  onFirst: () {},
                  onPrevious: () {},
                  onNext: () => taps++,
                  onLast: () => holds++,
                  endTooltip: 'main line',
                ),
              ),
            ),
          );
          final next = find.byKey(const ValueKey('next'));
          expect(tester.widget<InkWell>(next).onTap, isNull);
          expect(tester.widget<InkWell>(next).onLongPress, isNotNull);
          final node = tester.getSemantics(find.bySemanticsLabel('Next move'));
          expect(node.getSemanticsData().hint, 'Hold for main line');
          expect(
            node.getSemanticsData().hasAction(SemanticsAction.tap),
            isFalse,
          );
          expect(
            node.getSemanticsData().hasAction(SemanticsAction.longPress),
            isTrue,
          );
          await tester.tap(next);
          await tester.pumpAndSettle();
          expect(taps, 0);
          await tester.longPress(next);
          await tester.pumpAndSettle();
          expect(holds, 1);
          expect(taps, 0);
        } finally {
          semantics.dispose();
        }
      },
    );
  });
  group('Game interaction', () {
    setUp(() {
      setImmediateMaiaPreferences({});

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {}
            return null;
          });
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, (_) async => null);
    });
    tearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, null),
    );
    for (final completed in [false, true]) {
      testWidgets('tap and hold history controls, completed=$completed', (
        tester,
      ) async {
        final maia = ControlledMaia();
        final history = [
          [60000, 60000],
          [61900, 60000],
          [61900, 61700],
          [62800, 61700],
          [62800, 63000],
        ];
        final record = gameRecord(
          pgn: '1. e4 e5 2. Nf3 Nc6 ${completed ? '1-0' : '*'}',
          history: history,
          white: 61000,
          black: completed ? 0 : 63000,
          result: completed ? '1-0' : null,
        );
        await ActiveSessionStore.save(record);
        await tester.pumpWidget(
          MaterialApp(
            home: GamePage(
              maiaEvaluator: maia.call,
              clockFactory: () => TestClock(0),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.openRecentGame();
        if (completed) {
          Navigator.of(tester.element(find.byType(AlertDialog))).pop();
          await tester.pumpAndSettle();
        }
        final savedBefore = await loadActiveSession();
        final previous = find.byKey(
          const ValueKey('game-previous-move-button'),
        );
        final next = find.byKey(const ValueKey('game-next-move-button'));
        String clock(String side) {
          final text = tester.widget<Text>(
            find.descendant(
              of: find.byKey(ValueKey('$side-clock')),
              matching: find.byType(Text),
            ),
          );
          return text.data ?? text.textSpan!.toPlainText();
        }

        if (completed) expect(clock('black'), '0:00.00');
        await tester.tap(previous);
        await tester.pumpAndSettle();
        expect(
          boardOf(tester).controller.fen,
          AnalysisSession.fromPgn('1. e4 e5 2. Nf3 *').positions.last,
        );
        if (completed) {
          expect(clock('white'), '1:02');
          expect(clock('black'), '1:01');
        }
        await tester.longPress(previous);
        await tester.pumpAndSettle();
        expect(boardOf(tester).controller.fen, dc.kInitialFEN);
        expect(tester.widget<InkResponse>(previous).onTap, isNull);
        expect(tester.widget<InkResponse>(previous).onLongPress, isNull);
        if (completed) {
          expect(clock('white'), '1:00');
          expect(clock('black'), '1:00');
        }
        await tester.tap(next);
        await tester.pumpAndSettle();
        if (completed) {
          expect(clock('white'), '1:01');
          expect(clock('black'), '1:00');
        }
        await tester.longPress(next);
        await tester.pumpAndSettle();
        expect(
          boardOf(tester).controller.fen,
          AnalysisSession.fromPgn(record['pgn']! as String).positions.last,
        );
        expect(tester.widget<InkResponse>(next).onLongPress, isNull);
        if (completed) {
          expect(clock('white'), '1:01');
          expect(clock('black'), '0:00.00');
        }
        expect(await loadActiveSession(), savedBefore);
        expect(maia.requests, isEmpty);
        await disposeGame(tester);
      });
    }
    testWidgets(
      'completed history never starts the clock and Chessnut never queues premoves',
      (tester) async {
        final clocks = <TestClock>[];
        await ActiveSessionStore.save(
          gameRecord(pgn: '1. e4 e5 1-0', result: '1-0'),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: GamePage(
              clockFactory: () {
                final clock = TestClock(0);
                clocks.add(clock);
                return clock;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.openRecentGame();
        Navigator.of(tester.element(find.byType(AlertDialog))).pop();
        await tester.pumpAndSettle();
        await tester.longPress(
          find.byKey(const ValueKey('game-previous-move-button')),
        );
        await tester.pumpAndSettle();
        await tester.longPress(
          find.byKey(const ValueKey('game-next-move-button')),
        );
        await tester.pumpAndSettle();
        expect(clocks, hasLength(1));
        expect(clocks.single.isRunning, isFalse);
        await disposeGame(tester);
        setImmediateMaiaPreferences({
          'multiplePremoves': true,
          'premovePenalty': true,
        });
        final transport = SimulatedElectronicBoard();
        await ActiveSessionStore.save({
          ...gameRecord(pgn: '1. e4 *', preset: 'unlimited'),
          'electronicBoard': 'chessnut-go',
        });
        await tester.pumpWidget(
          MaterialApp(home: GamePage(electronicBoardTransport: transport)),
        );
        await tester.pumpAndSettle();
        await tester.openRecentGame();
        expect(boardOf(tester).controller.interactive, false);
        boardOf(tester).controller.premove = dc.NormalMove.fromUci('g1f3');
        await flush(tester);
        expect(find.byKey(const ValueKey('premove-queue')), findsNothing);
        expect(boardOf(tester).controller.premove, isNull);
        await disposeGame(tester);
        await transport.close();
      },
    );
  });
}
