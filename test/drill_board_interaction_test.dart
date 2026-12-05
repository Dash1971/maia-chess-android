import 'fixtures/view.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:chessground/chessground.dart' as cg;
import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:maia_chess/l10n/app_localizations.dart';
import 'package:maia_chess/main.dart';

import 'endgame_drill_controller_test.dart'
    show MemoryDrillStore, ManualWatch, policy;
import 'fixtures/immediate_maia_preferences.dart';
import 'fixtures/launch_game.dart' show ControlledMaia;

class DrillBoardPositions extends EndgamePositions {
  DrillBoardPositions(this.root, this.white);
  final String root;
  final bool white;
  @override
  EndgameStart choose(EndgameKind kind, {required bool noPawns}) =>
      EndgameStart(root, 'board-interaction-fixture', white);
}

const root = '8/p7/7k/8/8/3Q4/8/4K3 w - - 0 1';

String rotated(String uci, bool white) {
  if (white) return uci;
  String square(String name) {
    final s = dc.Square.fromName(name);
    return dc.Square.fromCoords(dc.File(7 - s.file), dc.Rank(7 - s.rank)).name;
  }

  return '${square(uci.substring(0, 2))}${square(uci.substring(2, 4))}'
      '${uci.length > 4 ? uci.substring(4) : ''}';
}

class DelayedDrillStore extends MemoryDrillStore {
  Completer<void>? gate;
  @override
  Future<void> save(Map<String, Object?> value) async {
    if (gate != null) await gate!.future;
    await super.save(value);
  }
}

class DrillBoardFixture {
  DrillBoardFixture({
    required this.white,
    this.rootFen = root,
    MemoryDrillStore? storage,
    this.seconds = 30,
    this.increment = 0,
    this.timingRandom,
    this.delay,
  }) : store = storage ?? MemoryDrillStore();
  final bool white;
  final int seconds, increment;
  final Random? timingRandom;
  final Future<void> Function(Duration)? delay;
  final String rootFen;
  final MemoryDrillStore store;
  final maia = ControlledMaia();
  late EndgameDrillController controller;
  final watches = <ManualWatch>[];
  cg.Chessboard board(WidgetTester tester) =>
      tester.widget<cg.Chessboard>(find.byKey(const ValueKey('game-board')));

  Future<void> mount(
    WidgetTester tester,
    Size size, {
    Locale locale = const Locale('en'),
    bool asRoute = false,
  }) async {
    setTestView(tester, size);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'endgameDrillSettingsV1',
      jsonEncode({
        'kind': 'queen',
        'noPawns': true,
        'elo': 1600,
        'times': {
          'queen': {
            'preset': seconds == 0 ? '0' : 'custom',
            'seconds': seconds,
            'increment': increment,
          },
        },
      }),
    );
    final fen = white ? rootFen : transformEndgameFen(rootFen, swap: true);
    var warmed = false;
    controller = EndgameDrillController(
      store: store,
      positions: DrillBoardPositions(fen, white),
      timingRandom: timingRandom,
      responseDelay: delay,
      clockFactory: () {
        final watch = ManualWatch();
        watches.add(watch);
        return watch;
      },
      evaluator: (history, elo) {
        if (!warmed) {
          warmed = true;
          return Future<Float32List>.value(policy());
        }
        return maia.call(history, elo);
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        navigatorObservers: [maiaRouteObserver],
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: asRoute
            ? Builder(
                builder: (context) => Scaffold(
                  body: TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            EndgameDrillsPage(controller: controller),
                      ),
                    ),
                    child: const Text('Open drills'),
                  ),
                ),
              )
            : EndgameDrillsPage(controller: controller),
      ),
    );
    await tester.pumpAndSettle();
    if (asRoute) {
      await tester.tap(find.text('Open drills'));
      await tester.pumpAndSettle();
    }
    tester
        .widget<DropdownButtonFormField<EndgameKind>>(
          find.byType(DropdownButtonFormField<EndgameKind>),
        )
        .onChanged!(EndgameKind.queen);
    await tester.pump();
    final start = find.byKey(const ValueKey('start-drill'));
    await tester.ensureVisible(start);
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(controller.config!.seconds, seconds);
    expect(controller.config!.increment, increment);
  }

  Offset center(WidgetTester tester, String name) {
    final b = board(tester);
    final r = tester.getRect(find.byKey(const ValueKey('game-board')));
    final s = dc.Square.fromName(name);
    final w = b.orientation == dc.Side.white;
    return r.topLeft +
        Offset(
          ((w ? s.file : 7 - s.file) + .5) * b.size / 8,
          ((w ? 7 - s.rank : s.rank) + .5) * b.size / 8,
        );
  }

  Future<void> move(
    WidgetTester tester,
    String uci, {
    bool drag = false,
  }) async {
    final transformed = rotated(uci, white);
    final from = center(tester, transformed.substring(0, 2));
    final to = center(tester, transformed.substring(2, 4));
    if (drag) {
      await tester.dragFrom(from, to - from);
    } else {
      await tester.tapAt(from);
      await tester.pump();
      await tester.tapAt(to);
    }
    await tester.pumpAndSettle();
  }

  Future<void> reply(WidgetTester tester, String move) async {
    maia.reply(rotated(move, white));
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
    await tester.pump();
  }
}

Iterable<PremoveHighlights> highlights(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((w) => w.painter)
    .whereType<PremoveHighlights>();

void main() {
  for (final size in [
    const Size(390, 844),
    const Size(844, 390),
    const Size(1024, 768),
  ]) {
    for (final white in [true, false]) {
      for (final multiple in [false, true]) {
        for (final drag in [false, true]) {
          testWidgets(
            'drill premoves $size white=$white stacked=$multiple drag=$drag',
            (tester) async {
              setImmediateMaiaPreferences({'multiplePremoves': multiple});
              final f = DrillBoardFixture(white: white);
              await f.mount(tester, size);
              expect(
                f.board(tester).orientation,
                white ? dc.Side.white : dc.Side.black,
              );
              await f.move(tester, 'd3d4', drag: drag);
              expect(f.controller.moves, [rotated('d3d4', white)]);
              expect(f.maia.requests.length, 1);
              await f.move(tester, 'd4d5', drag: drag);
              if (multiple) {
                await f.move(tester, 'd5d6', drag: drag);
                expect(
                  highlights(tester).single.squares,
                  containsPair(
                    dc.Square.fromName(rotated('d5d6', white).substring(2)),
                    true,
                  ),
                );
              } else {
                expect(
                  f.board(tester).controller.premove?.uci,
                  rotated('d4d5', white),
                );
                expect(highlights(tester), isEmpty);
              }
              final updates = <String>[];
              void record() => updates.add(f.board(tester).controller.fen);
              f.board(tester).controller.addListener(record);
              await f.reply(tester, 'a7a6');
              expect(f.controller.moves, [
                rotated('d3d4', white),
                rotated('a7a6', white),
                rotated('d4d5', white),
              ]);
              expect(f.maia.requests.length, 2);
              expect(f.board(tester).controller.premove, isNull);
              if (multiple) {
                // Check every published frame, not just the settled position.
                final destination = dc.Square.fromName(
                  rotated('d5d6', white).substring(2),
                );
                expect(updates, isNotEmpty);
                for (final fen in updates) {
                  expect(
                    dc.Setup.parseFen(fen).board.pieceAt(destination)?.role,
                    dc.Role.queen,
                    reason: 'Queued queen snapped back: $fen',
                  );
                }
                expect(highlights(tester), isNotEmpty);
                await f.reply(tester, 'a6a5');
                expect(f.controller.moves.last, rotated('d5d6', white));
                expect(highlights(tester), isEmpty);
                expect(
                  find.byKey(const ValueKey('premove-queue')),
                  findsNothing,
                );
              }
              f.board(tester).controller.removeListener(record);
              expect(tester.takeException(), isNull);
              await f.close(tester);
            },
          );
        }
      }
    }
  }

  for (final multiple in [false, true]) {
    testWidgets('disabled drill premoves reject gestures, stacked=$multiple', (
      tester,
    ) async {
      setImmediateMaiaPreferences({
        'premovesEnabled': false,
        'multiplePremoves': multiple,
      });
      final f = DrillBoardFixture(white: true);
      await f.mount(tester, const Size(390, 844));
      await f.move(tester, 'd3d4');
      await f.move(tester, 'd4d5');
      await f.reply(tester, 'a7a6');
      expect(f.controller.moves, ['d3d4', 'a7a6']);
      expect(f.board(tester).controller.premove, isNull);
      await f.close(tester);
    });
  }

  testWidgets(
    'cancel drill queue reveals real position and prevents execution',
    (tester) async {
      setImmediateMaiaPreferences({'multiplePremoves': true});
      final f = DrillBoardFixture(white: true);
      await f.mount(tester, const Size(390, 844));
      await f.move(tester, 'd3d4');
      await f.move(tester, 'd4d5');
      final cancel = find.byKey(const ValueKey('cancel-premoves'));
      await tester.ensureVisible(cancel);
      await tester.tap(cancel);
      await tester.pumpAndSettle();
      expect(highlights(tester), isEmpty);
      expect(f.board(tester).controller.fen, f.controller.fen);
      await f.reply(tester, 'a7a6');
      expect(f.controller.moves, ['d3d4', 'a7a6']);
      await f.close(tester);
    },
  );
  for (final white in [true, false]) {
    for (final multiple in [false, true]) {
      testWidgets('drill premove promotion white=$white stacked=$multiple', (
        tester,
      ) async {
        setImmediateMaiaPreferences({'multiplePremoves': multiple});
        final f = DrillBoardFixture(
          white: white,
          rootFen: '7k/2P5/8/8/8/8/8/4K3 w - - 0 1',
        );
        await f.mount(tester, const Size(390, 844));
        await f.move(tester, 'e1e2');
        await f.move(tester, 'c7c8');
        await f.reply(tester, 'h8h7');
        expect(f.controller.moves, [
          rotated('e1e2', white),
          rotated('h8h7', white),
          rotated('c7c8q', white),
        ]);
        expect(highlights(tester), isEmpty);
        expect(f.board(tester).controller.premove, isNull);
        await f.close(tester);
      });

      testWidgets(
        'illegal drill premove clears the remaining plan white=$white stacked=$multiple',
        (tester) async {
          setImmediateMaiaPreferences({'multiplePremoves': multiple});
          final f = DrillBoardFixture(
            white: white,
            rootFen: '8/r7/7k/8/8/3Q4/8/4K3 w - - 0 1',
          );
          await f.mount(tester, const Size(390, 844));
          await f.move(tester, 'd3d4');
          await f.move(tester, 'd4d5');
          if (multiple) await f.move(tester, 'd5d6');
          await f.reply(
            tester,
            'a7e7',
          ); // Check makes the queen premove illegal.
          expect(f.controller.moves, [
            rotated('d3d4', white),
            rotated('a7e7', white),
          ]);
          expect(f.maia.requests.length, 1);
          expect(f.board(tester).controller.fen, f.controller.fen);
          expect(f.board(tester).controller.premove, isNull);
          expect(highlights(tester), isEmpty);
          expect(find.byKey(const ValueKey('premove-queue')), findsNothing);
          await f.close(tester);
        },
      );

      testWidgets(
        'background retains drill premove until resumed Maia reply white=$white stacked=$multiple',
        (tester) async {
          setImmediateMaiaPreferences({'multiplePremoves': multiple});
          final f = DrillBoardFixture(white: white);
          await f.mount(tester, const Size(390, 844));
          await f.move(tester, 'd3d4');
          await f.move(tester, 'd4d5');
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.paused,
          );
          await tester.pump();
          // Complete the stale request while backgrounded, then render the
          // paused state on foreground return; paused bindings skip frames.
          await f.reply(tester, 'a7a6');
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          );
          await tester.pumpAndSettle();
          expect(f.controller.clockActivated, true);
          expect(f.watches.first.isRunning, true);
          expect(f.maia.requests, hasLength(2));
          expect(f.controller.moves, [rotated('d3d4', white)]);
          await f.reply(tester, 'a7a6');
          expect(f.controller.moves, [
            rotated('d3d4', white),
            rotated('a7a6', white),
            rotated('d4d5', white),
          ]);
          expect(f.maia.requests, hasLength(3));
          expect(highlights(tester), isEmpty);
          expect(f.board(tester).controller.premove, isNull);
          expect(f.board(tester).controller.fen, f.controller.fen);
          await f.close(tester);
        },
      );
    }
  }
  for (final penalty in [false, true]) {
    testWidgets('drill board honors premove penalty preference=$penalty', (
      tester,
    ) async {
      setImmediateMaiaPreferences({'premovePenalty': penalty});
      final f = DrillBoardFixture(white: true);
      await f.mount(tester, const Size(390, 844));
      await f.move(tester, 'd3d4');
      await f.move(tester, 'd4d5');
      await f.reply(tester, 'a7a6');
      expect(f.controller.moves.last, 'd4d5');
      expect(f.controller.remainingMillis, penalty ? 29900 : 30000);
      await f.close(tester);
    });
  }
  testWidgets(
    'slow reply checkpoint never reveals the unprojected drill board',
    (tester) async {
      setImmediateMaiaPreferences({'multiplePremoves': true});
      final storage = DelayedDrillStore();
      final f = DrillBoardFixture(white: true, storage: storage);
      await f.mount(tester, const Size(390, 844));
      await f.move(tester, 'd3d4');
      await f.move(tester, 'd4d5');
      await f.move(tester, 'd5d6');
      final board = f.board(tester).controller;
      final frames = <String>[];
      void record() => frames.add(board.fen);
      board.addListener(record);
      storage.gate = Completer<void>();
      f.maia.reply('a7a6');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(f.controller.gameRecord['clockPaused'], isNotNull);
      expect(f.controller.moves, ['d3d4', 'a7a6', 'd4d5']);
      expect(
        dc.Setup.parseFen(board.fen).board.pieceAt(dc.Square.d6)?.role,
        dc.Role.queen,
      );
      storage.gate!.complete();
      await tester.pumpAndSettle();
      expect(f.controller.moves, ['d3d4', 'a7a6', 'd4d5']);
      expect(frames, isNotEmpty);
      for (final fen in frames) {
        expect(
          dc.Setup.parseFen(fen).board.pieceAt(dc.Square.d6)?.role,
          dc.Role.queen,
          reason: 'Checkpoint exposed an intermediate board: $fen',
        );
      }
      board.removeListener(record);
      await f.close(tester);
    },
  );
  for (final cancel in [false, true]) {
    testWidgets('native single drill premove replace/cancel=$cancel', (
      tester,
    ) async {
      setImmediateMaiaPreferences({});
      final f = DrillBoardFixture(white: true);
      await f.mount(tester, const Size(390, 844));
      await f.move(tester, 'd3d4');
      await f.move(tester, 'd4d5');
      if (cancel) {
        await tester.tapAt(f.center(tester, 'a1'));
        await tester.pumpAndSettle();
        expect(f.board(tester).controller.premove, isNull);
      } else {
        await f.move(tester, 'd4c4');
        expect(f.board(tester).controller.premove?.uci, 'd4c4');
      }
      await f.reply(tester, 'a7a6');
      expect(
        f.controller.moves,
        cancel ? ['d3d4', 'a7a6'] : ['d3d4', 'a7a6', 'd4c4'],
      );
      await f.close(tester);
    });
  }
}
