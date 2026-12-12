import 'dart:async';
import 'dart:convert';

import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:maia_chess/src/lichess/model/common/node.dart' as nt;
import 'package:maia_chess/src/lichess/model/common/uci.dart';

import 'fixtures/widget_actions.dart';
import 'support/legacy_tree_fixture.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'fixtures/saved_game.dart';
import 'fixtures/launch_game.dart';
import 'fixtures/immediate_maia_preferences.dart';

nt.LocalClockCheckpoint paired(int white, int black) =>
    (reading: (whiteMillis: white, blackMillis: black));

const nt.LocalClockCheckpoint unknown = (reading: null);

GameController _loadClockGame(NativeTree tree, Object? history) {
  final controller = GameController();
  controller.loadGame(
    tree: tree,
    clockHistory: history,
    playerSide: dc.Side.black,
    whiteMillis: 7000,
    blackMillis: 9000,
    incrementMillis: 0,
    timed: true,
    paused: true,
    activated: true,
    savedStatus: 'gameInProgress',
  );
  return controller;
}

GameController gameWithClocks(
  String pgn, {
  Object? history,
  int? baseSeconds,
  int incrementSeconds = 0,
  NativeTree? tree,
}) {
  final controller = GameController();
  controller.timePreset = baseSeconds == null
      ? TimePreset.unlimited
      : TimePreset.custom;
  controller.customMinutes = (baseSeconds ?? 0) ~/ 60;
  controller.customIncrement = incrementSeconds;
  controller.loadGame(
    tree: tree ?? NativeTree.fromPgn(pgn),
    clockHistory: history,
    playerSide: dc.Side.white,
    whiteMillis: (baseSeconds ?? 0) * 1000,
    blackMillis: (baseSeconds ?? 0) * 1000,
    incrementMillis: incrementSeconds * 1000,
    timed: baseSeconds != null,
    paused: true,
    activated: true,
    savedStatus: 'gameInProgress',
  );
  addTearDown(controller.dispose);
  return controller;
}

void main() {
  group('Core behavior', () {
    test(
      'promoted Review context preserves the recorded path and paired readings',
      () {
        final source = NativeTree.fromPgn(
          '{Root} 1. e4 {Source [%clk 0:00:09]} '
          '(1. e4 \$14 {Other [%clk 0:00:07] [%csl Ge4] [%anno Author]} e5) e5 {Source reply} *',
        );
        source.root.localClockCheckpoint = paired(60000, 60001);
        final original = source.playedMoves.toList();
        original[0].localClockCheckpoint = unknown;
        original[1].localClockCheckpoint = paired(61001, 61002);
        final other = source.root.children[1];
        other.localClockCheckpoint = paired(45001, 38002);
        other.children.single.localClockCheckpoint = paired(45001, 37003);
        other.isCollapsed = true;
        final edited = source.copy();
        final copiedOther = edited.root.children[1];
        expect(copiedOther.isCollapsed, true);
        copiedOther.comments!.single.shapes.clear();
        copiedOther.comments!.single.commands.clear();
        copiedOther.nags!.clear();
        edited.comments.clear();
        edited.headers['Event'] = 'Edited';
        expect(other.comments!.single.shapes, hasLength(1));
        expect(other.comments!.single.commands, ['[%anno Author]']);
        expect(other.nags, [14]);
        expect(source.comments.single.text, 'Root');
        expect(source.headers['Event'], isNull);
        final selected = UciPath.fromId(other.id) + other.children.single.id;
        edited.promote(selected, toMainline: true, editable: false);
        expect(edited.playedPath, source.playedPath);
        final controller = _loadClockGame(source, [
          [60000, 60001],
          null,
          [61001, 61002],
        ]);
        controller.acceptAnnotations(edited);
        final returned = controller.tree;
        final actual = returned.playedMoves.toList();
        expect(actual.first, isNot(same(original.first)));
        expect(actual.first.comments!.single.text, 'Source');
        expect(actual.first.clock, const Duration(seconds: 9));
        expect(actual.first.localClockCheckpoint, unknown);
        expect(actual.last.comments!.single.text, 'Source reply');
        expect(actual.last.localClockCheckpoint, paired(61001, 61002));
        expect(returned.root.localClockCheckpoint, paired(60000, 60001));
        final retainedOther = returned.root.children.singleWhere(
          (node) => node.comments!.single.text == 'Other',
        );
        expect(retainedOther.localClockCheckpoint, paired(45001, 38002));
        expect(
          retainedOther.children.single.localClockCheckpoint,
          paired(45001, 37003),
        );
        controller.dispose();
      },
    );
    testWidgets(
      'wire history follows only the played path and never infers local readings from PGN clocks',
      (tester) async {
        final tree = NativeTree.fromPgn(
          '1. e4 {[%clk 0:00:09]} e5 {Unplayed [%clk 0:00:08]} *',
        );
        tree.playedPath = tree.playedPath.truncate(1);
        tree.root.localClockCheckpoint = paired(60001, 60002);
        tree.root.mainline.first.localClockCheckpoint = unknown;
        tree.root.mainline.last.localClockCheckpoint = paired(1234, 5678);
        final controller = _loadClockGame(tree.copy(), [
          [60001, 60002],
          null,
        ]);
        final encoded = jsonDecode(
          jsonEncode({
            'tree': controller.tree.toJson(),
            'clockHistory': controller.savedClockHistory,
          }),
        ) as Map;
        expect(encoded['clockHistory'], [
          [60001, 60002],
          null,
        ]);
        expect(
          (encoded['tree'] as Map).keys,
          unorderedEquals(['version', 'pgn', 'playedPath']),
        );
        final reopened = NativeTree.fromJson(encoded['tree'] as Map);
        reopened.root.updateAll(
          (node) => expect(node.localClockCheckpoint, isNull),
        );
        expect(reopened.root.mainline.first.clock, const Duration(seconds: 9));
        expect(reopened.root.mainline.last.clock, const Duration(seconds: 8));
        final restored = _loadClockGame(reopened, encoded['clockHistory']);
        expect(restored.savedClockHistory, [
          [60001, 60002],
          null,
        ]);
        expect(restored.clockAt(1), isNull);
        expect(restored.tree.root.localClockCheckpoint, paired(60001, 60002));
        expect(restored.tree.root.mainline.first.localClockCheckpoint, unknown);
        expect(restored.tree.root.mainline.last.localClockCheckpoint, isNull);
        expect(restored.tree.export(), contains('Unplayed'));
        restored.dispose();
        controller.dispose();
      },
    );
  });
  group('Game interaction', () {
    String? copiedPgn;
    setUp(() {
      setImmediateMaiaPreferences({});
      copiedPgn = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              copiedPgn = (call.arguments as Map)['text'] as String;
            }
            return null;
          });
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, (_) async => null);
    });
    tearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(maiaEngineChannel, null),
    );
    testWidgets(
      'legacy history displays unknown, and annotation metadata survives game restore',
      (tester) async {
        const pgn =
            '[TimeControl "600+7"]\n[Event "Keep"]\n[Result "1-0"]\n\n'
            '{Intro} 1. e4 \$1 {Original [%clk 0:09:59.123]} (1. d4 {Variation}) e5 1-0';
        await ActiveSessionStore.save(
          gameRecord(
            pgn: pgn,
            result: '1-0',
            history: [
              null,
              [599123, 600000],
            ],
          ),
        );
        await tester.pumpWidget(const MaterialApp(home: GamePage()));
        await tester.pumpAndSettle();
        await tester.openRecentGame();
        Navigator.of(tester.element(find.byType(AlertDialog))).pop();
        await tester.pumpAndSettle();
        await tester.longPress(
          find.byKey(const ValueKey('game-previous-move-button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('—'), findsNWidgets(2));
        await tester.tap(find.byKey(const ValueKey('game-share-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Copy PGN'));
        await tester.pumpAndSettle();
        expect(copiedPgn, isNotNull);
        final parsed = dc.PgnGame.parsePgn(copiedPgn!);
        expect(parsed.headers['TimeControl'], '600+7');
        expect(parsed.comments, ['Intro']);
        expect(parsed.moves.children.first.data.nags, [1]);
        expect(copiedPgn, contains('Original [%clk 0:09:59.123]'));
        expect(copiedPgn, contains('Variation'));
        expect(RegExp(r'\[%clk ').allMatches(copiedPgn!).length, 1);
        await disposeGame(tester);
      },
    );
    for (final draw in [false, true]) {
      testWidgets(
        'final clocks freeze at ${draw ? 'draw agreement' : 'resignation'}',
        (tester) async {
          final clock = TestClock(0);
          final maia = ControlledMaia();
          const fen = '4k3/pp6/8/8/8/8/PP6/4K3 w - - 0 1';
          await ActiveSessionStore.save(
            gameRecord(
              pgn: '[SetUp "1"]\n[FEN "$fen"]\n\n1. a3 a6 *',
              history: [
                [5000, 5000],
                [5000, 5000],
                [5000, 5000],
              ],
            ),
          );
          await tester.pumpWidget(
            MaterialApp(
              home: GamePage(
                clockFactory: () => clock,
                maiaEvaluator: maia.call,
                drawEvaluator: (_) async => const StockfishReview(0, 'a2a3'),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.openRecentGame();
          await queueMove(tester, 'a3a4');
          await tester.pumpAndSettle();
          maia.reply('a6a5');
          await tester.pumpAndSettle();
          clock.milliseconds = 1234;
          if (draw) {
            await tester.tap(find.byKey(const ValueKey('game-actions-menu')));
            await tester.pumpAndSettle();
            await tester.tap(find.text('Offer draw'));
            await tester.pumpAndSettle();
            await tester.tap(find.widgetWithText(TextButton, 'Yes'));
          } else {
            await tester.tap(find.byKey(const ValueKey('quick-resign-button')));
            await tester.pumpAndSettle();
            await tester.tap(find.widgetWithText(TextButton, 'Yes'));
          }
          await tester.pumpAndSettle();
          final saved = (await loadActiveSession())!;
          expect(saved['whiteMillis'], 3766);
          expect(saved['blackMillis'], 7000);
          expect(saved['clockHistory'], [
            [5000, 5000],
            [5000, 5000],
            [5000, 5000],
            [5000, 5000],
            [5000, 7000],
          ]);
          clock.milliseconds = 4999;
          await tester.pump(const Duration(seconds: 1));
          expect(
            tester
                .widget<Text>(
                  find.descendant(
                    of: find.byKey(const ValueKey('white-clock')),
                    matching: find.byType(Text),
                  ),
                )
                .textSpan!
                .toPlainText(),
            '0:03.7',
          );
          await disposeGame(tester);
        },
      );
    }
    testWidgets(
      'a draw accepted as the clock runs out ends on time and clears the offer, so the menu works',
      (tester) async {
        final clock = TestClock(0);
        final review = Completer<StockfishReview>();
        final maia = ControlledMaia();
        const fen = '4k3/pp6/8/8/8/8/PP6/4K3 w - - 0 1';
        final controller = GameController(
          maiaEvaluator: maia.call,
          clockFactory: () => clock,
          drawEvaluator: (_) => review.future,
        );
        await controller.restoreGameRecord(
          Map<String, dynamic>.from(
            gameRecord(
              pgn: '[SetUp "1"]\n[FEN "$fen"]\n\n1. a3 a6 *',
              history: [
                [5000, 5000],
                [5000, 5000],
                [5000, 5000],
              ],
            ),
          ),
        );
        controller.resume();
        final move = controller.commitHumanMove('a3a4');
        for (var i = 0; i < 500 && maia.requests.isEmpty; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
        }
        maia.reply('a6a5');
        await move;
        // Maia's reply needs both real async work and fake timer time.
        for (
          var i = 0;
          i < 500 && controller.clock.activeClock != dc.Side.white;
          i++
        ) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump(const Duration(milliseconds: 10));
        }
        expect(controller.clock.activeClock, dc.Side.white);
        expect(controller.canOfferDraw, isTrue);
        final offer = controller.offerDraw();
        expect(controller.drawOfferEvaluating, isTrue);
        // White's time runs out between clock ticks, as Maia accepts.
        clock.milliseconds = 6000;
        review.complete(const StockfishReview(0, 'a2a3'));
        await offer;
        expect(controller.finished, isTrue);
        expect(controller.drawOfferEvaluating, isFalse);
        await controller.saveGame();
        final saved = (await loadActiveSession())!;
        expect(saved['forcedResult'], '0-1');
        expect(saved['statusCode'], 'whiteOutOfTime');
        controller.dispose();
      },
    );
    testWidgets(
      'timed takeback replaces mainline clocks and retains existing branch notes',
      (_) async {
        final maia = ControlledMaia();
        const pgn = '1. e4 e5 2. Nf3 {Keep knight note} Nc6 *';
        final controller = GameController(
          maiaEvaluator: maia.call,
          clockFactory: () => TestClock(17),
        );
        await controller.restoreGameRecord(
          Map<String, dynamic>.from(
            gameRecord(
              pgn: pgn,
              history: [
                [60000, 60000],
                [61001, 60000],
                [61001, 61002],
                [62003, 61002],
                [62003, 62004],
              ],
            ),
          ),
        );
        await controller.takeBack();
        await controller.commitHumanMove('f1c4');
        await controller.saveGame();
        final saved = (await loadActiveSession())!;
        final parsed = dc.PgnGame.parsePgn(savedGamePgn(saved));
        final moves = parsed.moves.mainline().toList();
        expect(moves.map((move) => move.san), ['e4', 'e5', 'Bc4']);
        expect(moves.last.comments, ['[%clk 0:00:05]']);
        expect(savedGamePgn(saved), contains('Keep knight note'));
        final branches = TreeFixture.parseTree(savedGamePgn(saved))
            .single
            .children;
        expect(branches.single.sanMoves, ['Nf3', 'Nc6']);
        expect(
          branches.single.annotations.any(
            (note) => note.toString().contains('[%clk'),
          ),
          false,
        );
        expect((saved['clockHistory'] as List).length, 4);
        controller.dispose();
      },
    );
    testWidgets(
      'restored timed takeback removes clock tags from the abandoned branch',
      (tester) async {
        const pgn =
            '[TimeControl "60+2"]\n\n'
            '1. e4 {[%clk 0:01:01.001]} e5 {[%clk 0:01:01.002]} '
            '2. Nf3 \$1 {Keep knight note [%clk 0:01:02.003]} '
            'Nc6 {[%clk 0:01:02.004]} *';
        await ActiveSessionStore.save(
          gameRecord(
            pgn: pgn,
            history: [
              [60000, 60000],
              [61001, 60000],
              [61001, 61002],
              [62003, 61002],
              [62003, 62004],
            ],
          ),
        );
        await tester.pumpWidget(const MaterialApp(home: GamePage()));
        await tester.pumpAndSettle();
        await tester.openRecentGame();
        await tester.tap(find.byKey(const ValueKey('game-actions-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Takeback'));
        await tester.pumpAndSettle();

        final saved = (await loadActiveSession())!;
        final exported = savedGamePgn(saved);
        expect(RegExp(r'\[%clk ').allMatches(exported).length, 2);
        expect(AnalysisSession.fromPgn(exported).uciMoves, ['e2e4', 'e7e5']);
        final native = NativeTree.fromJson(saved['tree'] as Map);
        expect(
          native.root.nodeAt(native.playedPath).children.single.sanMove.san,
          'Nf3',
        );
        expect(exported, contains('Keep knight note'));
        expect(exported, contains(r'$1'));
        final branch = fixtureJson(saved)
            .map(
              (item) => LegacyVariation.fromJson(
                Map<String, dynamic>.from(item as Map),
              ),
            )
            .singleWhere((line) => line.basePly == 2);
        expect(branch.sanMoves, ['Nf3', 'Nc6']);
        expect(branch.annotations.first['nags'], [1]);
        expect(branch.annotations.first['comments'], ['Keep knight note']);
        expect(branch.annotations.toString(), isNot(contains('[%clk')));
        await disposeGame(tester);
        await tester.pumpWidget(const MaterialApp(home: GamePage()));
        await tester.pumpAndSettle();
        await tester.openRecentGame();
        expect(
          boardOf(tester).controller.fen,
          AnalysisSession.fromPgn('1. e4 e5 *').positions.last,
        );
        final maia = ControlledMaia();
        await disposeGame(tester);
        await tester.pumpWidget(
          MaterialApp(home: GamePage(maiaEvaluator: maia.call)),
        );
        await tester.pumpAndSettle();
        await tester.openRecentGame();
        boardOf(tester).onMove!(dc.NormalMove.fromUci('f1c4'));
        await tester.pumpAndSettle();
        final continued = savedGamePgn((await loadActiveSession())!);
        // The native root owns author prose. Played-PGN summaries are generated
        // export descriptions and must not be imported back as author comments.
        expect(
          continued,
          isNot(contains('Unplayed takeback line after ply 2')),
        );
        expect(continued, isNot(contains('Analysis after ply 2')));
        expect(RegExp('Keep knight note').allMatches(continued), hasLength(1));
        expect(
          TreeFixture.parseTree(continued).single.children.single.sanMoves,
          ['Nf3', 'Nc6'],
        );
        await disposeGame(tester);
      },
    );
    testWidgets(
      'legacy takeback without snapshots preserves both current clocks',
      (_) async {
        final maia = ControlledMaia();
        final controller = GameController(
          maiaEvaluator: maia.call,
          clockFactory: () => TestClock(17),
        );
        await controller.restoreGameRecord(
          Map<String, dynamic>.from(
            gameRecord(pgn: '1. e4 *', white: 7000, black: 9000),
          ),
        );
        await controller.takeBack();
        await controller.saveGame();
        final saved = (await loadActiveSession())!;
        // Undo preserves the saved readings without activating either clock.
        expect(saved['whiteMillis'], 7000);
        expect(saved['blackMillis'], 9000);
        expect(saved['clockHistory'], [null]);
        expect(savedGamePgn(saved), isNot(contains('[%clk')));
        controller.dispose();
      },
    );
  });
  group('Clock metadata and projection', () {
    test(
      'incomplete and malformed histories retain their original ply indices',
      () {
        final controller = gameWithClocks(
          '1. e4 e5 2. Nf3 Nc6 3. Bb5 a6 *',
          history: [
            [60000, 60000],
            null,
            [50000],
            [-1, 30000],
            ['bad', 2],
            [42001, 31009],
          ],
        );
        expect(controller.savedClockHistory.length, 7);
        expect(controller.clockAt(0)!.whiteMillis, 60000);
        for (final index in [1, 2, 3, 4, 6]) {
          expect(controller.clockAt(index), isNull);
        }
        expect(controller.clockAt(5)!.blackMillis, 31009);
        expect(gameWithClocks('1. e4 e5 *').savedClockHistory, [
          null,
          null,
          null,
        ]);
      },
    );
    for (final control in [(300, 5), (600, 0), (420, 13)]) {
      test(
        'PGN clocks: exact ${control.$1}+${control.$2}, no export-time deduction',
        () {
          final result = gameWithClocks(
            '1. e4 e5 2. Nf3 *',
            baseSeconds: control.$1,
            incrementSeconds: control.$2,
            history: const [
              [300000, 300000],
              [299800, 300000],
              [299800, 298650],
              [301001, 298650],
            ],
          ).exportPgn();
          final pgn = dc.PgnGame.parsePgn(result);
          expect(pgn.headers['TimeControl'], '${control.$1}+${control.$2}');
          expect(
            pgn.moves.mainline().map(
              (move) => dc.PgnComment.fromPgn(move.comments!.single).clock,
            ),
            [
              const Duration(milliseconds: 299800),
              const Duration(milliseconds: 298650),
              const Duration(milliseconds: 301001),
            ],
          );
          expect(
            gameWithClocks(
              result,
              baseSeconds: 300,
              history: const [
                null,
                [99, 99],
              ],
            ).exportPgn(),
            result,
          );
        },
      );
    }
    test('clock export retains imported annotations and never annotates variations', () {
      const source =
          '[TimeControl "600+7"]\n[Event "Example"]\n[Result "*"]\n\n'
          '{Intro} 1. e4 \$1 {Good [%clk 0:09:59.123]} (1. d4 \$5 {Try this} d5) '
          'e5 {Reply} (1... c5 {[%clk 0:09:57.432]}) 2. Nf3 *';
      final output = gameWithClocks(
        source,
        baseSeconds: 999,
        history: const [
          null,
          [5, 5],
          [8, 598001],
        ],
      ).exportPgn();
      final parsed = dc.PgnGame.parsePgn(output);
      expect(parsed.headers['TimeControl'], '600+7');
      expect(parsed.headers['Event'], 'Example');
      expect(parsed.comments, ['Intro']);
      expect(parsed.moves.children.first.data.nags, [1]);
      expect(parsed.moves.children.last.data.nags, [5]);
      expect(parsed.moves.children.last.data.comments, ['Try this']);
      expect(output, contains('Good [%clk 0:09:59.123]'));
      expect(output, contains('Reply'));
      expect(output, contains('[%clk 0:09:58.001]'));
      expect(output, contains('[%clk 0:09:57.432]'));
      expect(RegExp(r'\[%clk ').allMatches(output).length, 3);
    });
    test('native save retains precise played clocks without annotating an unplayed tail', () {
      final tree = NativeTree.fromPgn('1. e4 c5 *');
      tree.playedPath = tree.playedPath.truncate(1);
      gameWithClocks(
        '',
        tree: tree,
        baseSeconds: 60,
        history: const [
          [60000, 60000],
          [59123, 60000],
          [59123, 57987],
        ],
      ).annotatedTree();
      final saved = NativeTree.fromJson(tree.toJson());
      expect(saved.playedPath.size, 1);
      expect(
        saved.root.mainline.first.clock,
        const Duration(milliseconds: 59123),
      );
      expect(saved.root.mainline.last.clock, isNull);
      expect(saved.headers['TimeControl'], '60+0');
      final exported = dc.PgnGame.parsePgn(saved.exportPlayed());
      expect(exported.moves.mainline().length, 1);
      expect(
        exported.moves.mainline().single.comments!.single,
        '[%clk 0:00:59.123]',
      );
    });
    test('Black-to-move custom FEN clocks use the mover, not odd/even ply', () {
      dc.Position game = dc.Chess.initial;
      game = game.play(game.parseSan('e4')!);
      final output = gameWithClocks(
        '[FEN "${game.fen}"]\n[SetUp "1"]\n\n1... e5 2. Nf3 *',
        baseSeconds: 60,
        history: const [
          [60000, 60000],
          [60000, 59999],
          [59901, 59999],
        ],
      ).exportPgn();
      expect(
        dc.PgnGame.parsePgn(output).moves
            .mainline()
            .map((node) => node.comments!.single),
        ['[%clk 0:00:59.999]', '[%clk 0:00:59.901]'],
      );
    });
    test('unlimited and unknown histories never invent move clocks', () {
      const source = '1. e4 *';
      final unlimited = gameWithClocks(
        source,
        history: const [
          [0, 0],
          [0, 0],
        ],
      );
      expect(unlimited.exportPgn(), unlimited.tree.exportPlayed());
      expect(unlimited.exportPgn(), isNot(contains('[%clk')));
      final output = gameWithClocks(
        source,
        baseSeconds: 60,
        history: [null, null],
      ).exportPgn();
      expect(output, isNot(contains('[%clk')));
      expect(output, contains('[TimeControl "60+0"]'));
      for (final millis in [0, 1, 3599999, 3600000]) {
        final precise = gameWithClocks(
          '1. e4 *',
          baseSeconds: 60,
          history: [
            null,
            [millis, 0],
          ],
        ).exportPgn();
        final comment = dc.PgnGame.parsePgn(precise).moves
            .mainline()
            .single
            .comments!
            .single;
        expect(
          dc.PgnComment.fromPgn(comment).clock,
          Duration(milliseconds: millis),
        );
      }
    });
  });
}
