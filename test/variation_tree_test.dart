import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:maia_chess/src/lichess/model/common/uci.dart';

import 'support/legacy_tree_fixture.dart';

import 'package:chessground/chessground.dart' as cg;
import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/widget_actions.dart';
import 'fixtures/review_contract.dart';
import 'fixtures/review_contract.dart' show flushReviewContent;

const _pgn = '''
[Result "*"]

1. e4 {Root note} e5 {Played reply}
(1... c5 {Sicilian} 2. Nf3 {Parent move}
  (2. Nc3 \$1 {Nested move} Nc6 {Nested reply}
    (2... a6 \$6 {Separate alternative}) 3. f4 {Leaf note})
  d6 {Parent tail}) 2. Nf3 Nc6 *
''';

Map<String, Object> _nodes(String pgn) {
  final result = <String, Object>{};
  void walk(dc.PgnNode<dc.PgnNodeData> node, List<String> prefix) {
    for (final child in node.children) {
      final path = [...prefix, child.data.san];
      final key = path.join(' ');
      expect(result.containsKey(key), isFalse, reason: 'Duplicate path: $key');
      result[key] = {
        'comments': child.data.comments ?? const [],
        'startingComments': child.data.startingComments ?? const [],
        'nags': child.data.nags ?? const [],
      };
      walk(child, path);
    }
  }

  walk(dc.PgnGame.parsePgn(pgn).moves, []);
  return result;
}

void main() {
  group('Core behavior', () {
    final session = AnalysisSession.fromPgn(
      '1. e4 c5 2. Nf3 d6 3. d4 cxd4 4. Nxd4 *',
    );
    LegacyVariation segment(
      int start,
      int end, {
      List<LegacyVariation> children = const [],
      String? comment,
    }) => LegacyVariation(
      basePly: start,
      baseFen: session.positions[start],
      sanMoves: session.sanMoves.sublist(start, end),
      children: children,
      annotations: comment == null
          ? const []
          : [
              {
                'comments': [comment],
                'nags': [1],
              },
            ],
    );
    test(
      'all 32 legacy segmentations become one native continuation with notes',
      () {
        final descriptors = <LegacyVariation>[];
        for (var mask = 0; mask < 32; mask++) {
          final cuts = [
            1,
            for (var i = 2; i < session.sanMoves.length; i++)
              if ((mask & (1 << (i - 2))) != 0) i,
            session.sanMoves.length,
          ];
          LegacyVariation? tail;
          for (var i = cuts.length - 2; i >= 0; i--) {
            tail = segment(
              cuts[i],
              cuts[i + 1],
              children: tail == null ? [] : [tail],
              comment: 'Note at ${cuts[i]}',
            );
          }
          descriptors.add(tail!);
        }
        final tree = readSessionTree({
          'variations': descriptors.map((v) => v.toJson()).toList(),
        }, '1. e4 *');
        expect(tree.playedPath.size, 1);
        expect(tree.root.mainline.map((n) => n.sanMove.san), session.sanMoves);
        final nodes = tree.root.mainline.toList();
        for (var i = 1; i < nodes.length; i++) {
          expect(nodes[i].comments!.map((c) => c.text), ['Note at $i']);
          expect(nodes[i].nags, [1]);
        }
        final canonical = jsonEncode(tree.toJson());
        expect(
          jsonEncode(NativeTree.fromJson(tree.toJson()).toJson()),
          canonical,
        );
      },
    );
    for (final length in [0, 1, 3]) {
      test(
        'played boundary $length retains a native editable tail without extending actual PGN',
        () {
          final sans = session.sanMoves.take(length).toList();
          final main = NativeTree.fromPgn('*')..recordLine(sans, []);
          final tree = readSessionTree({
            'variations': [
              segment(
                length,
                session.sanMoves.length,
                comment: 'Keep tail',
              ).toJson(),
            ],
          }, main.export());
          expect(tree.playedPath.size, length);
          expect(tree.root.mainline.length, session.sanMoves.length);
          final reopened = NativeTree.fromJson(tree.toJson());
          expect(reopened.playedPath, tree.playedPath);
          expect(
            AnalysisSession.fromPgn(reopened.exportPlayed()).sanMoves,
            sans,
          );
          final tail = reopened.root
              .branchesOn(reopened.root.mainlinePath)
              .elementAt(length);
          expect(tail.comments!.single.text, 'Keep tail');
          expect(tail.nags, [1]);
        },
      );
    }
    test(
      'PGN computed metadata supersedes JSON while human prose survives',
      () {
        final tree = readSessionTree({
          'variations': [
            segment(0, 1, comment: 'Additional human note').toJson(),
            segment(
              0,
              1,
              comment: 'Recorded note [%eval 9.99] [%clk 0:00:01]',
            ).toJson(),
          ],
        }, '1. e4 \$2 {Recorded note [%eval 0.31] [%clk 0:00:59.123]} *');
        expect(tree.export(), contains('Recorded note'));
        expect(tree.export(), contains('Additional human note'));
        expect(RegExp('Recorded note').allMatches(tree.export()), hasLength(1));
        expect(tree.export(), contains('[%eval 0.31]'));
        expect(tree.export(), isNot(contains('[%eval 9.99]')));
        expect(tree.root.children.single.nags, [2]);
        expect(
          tree.root.children.single.clock,
          const Duration(milliseconds: 59123),
        );
      },
    );
    for (final operation in ['promote', 'delete sibling', 'leave side line']) {
      test(
        'played context survives duplicate $operation and serialization',
        () {
          final tree = NativeTree.fromPgn(
            '1. e4 {first} (1. e4 {second} e5 {second continuation [%clk 0:00:59.123]}) '
            '(1. e4 {third}) e5 *',
          );
          final first = tree.root.children.first;
          final second = tree.root.children[1];
          tree.playedPath =
              UciPath.fromId(second.id) + second.children.single.id;
          if (operation == 'promote') {
            tree.root.promoteAt(tree.playedPath, toMainline: true);
          } else if (operation == 'delete sibling') {
            tree.root.deleteAt(UciPath.fromId(first.id));
          }
          final expected = tree.root.nodeAt(tree.playedPath).position.fen;
          for (final clone in [
            tree.copy(),
            NativeTree.fromJson(tree.toJson()),
          ]) {
            final selected = clone.root.branchAt(clone.playedPath)!;
            expect(selected.comments!.single.text, 'second continuation');
            expect(selected.clock, const Duration(milliseconds: 59123));
            expect(selected.position.fen, expected);
            expect(
              clone.root.children.first.comments!.single.text,
              operation == 'leave side line' ? 'first' : 'second',
            );
            expect(clone.export(), contains('third'));
            final before = jsonEncode(clone.toJson());
            final firstChild = clone.root.children.first;
            final played = NativeTree.fromPgn(clone.exportPlayed());
            expect(jsonEncode(clone.toJson()), before);
            expect(clone.root.children.first, same(firstChild));
            expect(
              played.root.mainline.last.comments!.single.text,
              'second continuation',
            );
            expect(
              played.root.mainline.last.clock,
              const Duration(milliseconds: 59123),
            );
          }
        },
      );
    }
    test('native insertion merges shared prefixes and preserves different descendants', () {
      final tree = readSessionTree({
        'variations': [
          segment(
            1,
            3,
            comment: 'First note',
            children: [segment(3, 7)],
          ).toJson(),
          segment(
            1,
            7,
            comment: 'Second note',
            children: [
              LegacyVariation(
                basePly: 3,
                baseFen: session.positions[3],
                sanMoves: ['Nc6'],
              ).toJson(),
            ].map((v) => LegacyVariation.fromJson(v)).toList(),
          ).toJson(),
        ],
      }, '1. e4 e5 *');
      final c5 = tree.root.children.single.children[1];
      expect(c5.comments!.map((c) => c.text), ['First note', 'Second note']);
      expect(c5.children.single.children.map((n) => n.sanMove.san), [
        'd6',
        'Nc6',
      ]);
    });
    test(
      'ambiguous parent, illegal saved SAN, and unsupported native format fail',
      () {
        final descriptor = segment(1, 3).toJson();
        expect(
          () => readSessionTree({
            'variations': [
              {...descriptor, 'baseFen': session.positions[0]},
            ],
          }, '1. e4 *'),
          throwsFormatException,
        );
        expect(
          () => readSessionTree({
            'variations': [
              {
                ...descriptor,
                'sanMoves': ['Qh8'],
              },
            ],
          }, '1. e4 *'),
          throwsFormatException,
        );
        expect(
          () => NativeTree.fromJson({'version': 3}),
          throwsA(isA<UnsupportedSessionFormatException>()),
        );
        final tree = NativeTree.fromPgn('1. e4 *');
        expect(
          () => NativeTree.fromJson({...tree.toJson(), 'playedPath': 'x'}),
          throwsFormatException,
        );
        expect(tree.root.nodeAtOrNull(UciPath.empty), same(tree.root));
      },
    );
    test('unplayed top-level parents resolve uniquely and reject transposed ambiguity', () {
      final first = LegacyVariation(
        basePly: 0,
        baseFen: session.positions.first,
        sanMoves: const ['Nf3', 'Nf6', 'Nc3', 'Nc6'],
      );
      final other = LegacyVariation(
        basePly: 0,
        baseFen: session.positions.first,
        sanMoves: const ['Nc3', 'Nc6', 'Nf3', 'Nf6'],
      );
      final fen = AnalysisSession.fromPgn('1. Nf3 Nf6 2. Nc3 Nc6 *')
          .positions
          .last;
      final orphan = LegacyVariation(
        basePly: 4,
        baseFen: fen,
        sanMoves: const ['e4'],
      );
      final recovered = readSessionTree({
        'variations': [first.toJson(), orphan.toJson()],
      }, '*');
      expect(recovered.root.mainline.last.sanMove.san, 'e4');
      expect(recovered.playedPath.size, 0);
      expect(
        () => readSessionTree({
          'variations': [first.toJson(), other.toJson(), orphan.toJson()],
        }, '*'),
        throwsFormatException,
      );
    });
    test('application import does not enable another chess rules variant', () {
      expect(
        () => AnalysisSession.fromPgn('[Variant "Crazyhouse"]\n\n1. e4 *'),
        throwsFormatException,
      );
    });
    test('human root prose sharing a generated-note prefix survives export copy and reopen', () {
      const prose = 'Unplayed takeback lines explain the alternative';
      const oldNote = 'Unplayed takeback line after ply 1: 1... c5 *';
      final tree = NativeTree.fromPgn('{ $prose } {$oldNote} 1. e4 *');
      final copied = tree.copy();
      final exported = copied.exportPlayed();
      expect(exported, contains(prose));
      expect(NativeTree.fromPgn(exported).comments.map((c) => c.text), [
        prose,
        oldNote,
      ]);
      tree.root.addMoveAt(
        tree.playedPath,
        tree.root.nodeAt(tree.playedPath).position.parseSan('c5')!,
      );
      final withTail = tree.exportPlayed();
      expect(withTail, contains(prose));
      expect(
        RegExp('Analysis after ply 1:').allMatches(withTail),
        hasLength(1),
      );
      expect(RegExp(RegExp.escape(oldNote)).allMatches(withTail), hasLength(1));
      expect(NativeTree.fromJson(tree.toJson()).exportPlayed(), withTail);
      expect(NativeTree.fromPgn(withTail).exportPlayed(), withTail);
    });
    test('terminal portable description retains header-looking prose and blank lines', () {
      const note = 'Intro\n[White "inside comment"]\n\nLast paragraph';
      for (final (ply, moves) in [
        (0, <String>[]),
        (1, ['e4']),
      ]) {
        final tree = NativeTree.fromPgn('1. e4 e5 {$note} *');
        tree.playedPath = tree.playedPath.truncate(ply);
        final full = tree.export();
        final portable = tree.exportPlayed();
        expect(full, contains(note));
        expect(portable, contains(note));
        expect(portable, contains('Analysis after ply $ply:'));
        expect(AnalysisSession.fromPgn(portable).sanMoves, moves);
        expect(NativeTree.fromJson(tree.toJson()).export(), full);
      }
    });
    test('conversion removes the exact historical header-stripped description only', () {
      const note = 'Intro\n[White "inside comment"]\n\nLast paragraph';
      const historical =
          'Unplayed takeback line after ply 1: 1... e5 ( Intro\nLast paragraph ) *';
      const prose = 'Unplayed takeback lines explain the alternative';
      final tree = readSessionTree({
        'variations': [
          {
            'basePly': 1,
            'baseFen': AnalysisSession.fromPgn('1. e4 *').positions.last,
            'sanMoves': ['e5'],
            'annotations': [
              {
                'comments': [note],
              },
            ],
          },
        ],
      }, '{$prose} {$historical} 1. e4 *');
      expect(tree.comments.map((comment) => comment.text), [prose]);
      expect(tree.root.mainline.last.comments!.single.text, note);
      final exported = tree.exportPlayed();
      expect(exported, contains(note));
      expect(
        RegExp('Analysis after ply 1:').allMatches(exported),
        hasLength(1),
      );
      expect(exported, isNot(contains(historical)));
      expect(NativeTree.fromJson(tree.toJson()).exportPlayed(), exported);
    });
    for (final (label, pgn, endpoint, selected, full, expected) in [
      (
        'longer mainline',
        '1. e4 e5 (1... c5 2. Nf3 d6 3. d4) 2. Nf3 *',
        null,
        [0, 1, 0],
        true,
        ['e4', 'c5', 'Nf3', 'd6', 'd4'],
      ),
      (
        'later move rank',
        '1. e4 e5 (1... c5 2. Nf3 d6 3. d4) 2. Nf3 *',
        null,
        [0, 1, 0],
        false,
        ['e4', 'c5', 'Nf3', 'd6', 'd4'],
      ),
      (
        'already first unplayed tail',
        '1. e4 e5 2. Nf3 *',
        [0],
        [0, 0, 0],
        true,
        ['e4', 'e5', 'Nf3'],
      ),
      (
        'nested rank keeps endpoint',
        '1. e4 e5 (1... c5 2. Nf3 (2. Nc3 Nc6)) 2. Nf3 *',
        [0],
        [0, 1, 1],
        false,
        ['e4'],
      ),
      (
        'rank from actual nonfirst source',
        '1. e4 e5 (1... c5 2. Nf3) 2. Nf3 Nc6 *',
        [0, 1, 0],
        [0, 0],
        false,
        ['e4', 'e5', 'Nf3', 'Nc6'],
      ),
    ]) {
      test('editable promotion: $label', () {
        final tree = NativeTree.fromPgn(pgn);
        if (endpoint != null) tree.playedPath = tree.readPath(endpoint)!;
        final path = tree.readPath(selected)!;
        tree.promote(path, toMainline: full, editable: true);
        expect(tree.mainline.sanMoves, expected);
        expect(AnalysisSession.fromPgn(tree.exportPlayed()).sanMoves, expected);
        final reopened = NativeTree.fromJson(tree.toJson());
        expect(reopened.mainline.sanMoves, expected);
        expect(reopened.exportPlayed(), tree.exportPlayed());
      });
    }
  });
  test(
    'saved-game Review offers only promotions that keep the played line',
    () {
      final tree = NativeTree.fromPgn(
        '1. e4 e5 (1... c5 2. Nf3 (2. Nc3 Nc6) d6) 2. Nf3 *',
      );
      final sideLine = tree.readPath([0, 1])!;
      final nested = tree.readPath([0, 1, 1])!;
      expect(tree.promoteKeepsPlayedLine(nested, toMainline: false), isTrue);
      expect(tree.promoteKeepsPlayedLine(nested, toMainline: true), isFalse);
      expect(tree.promoteKeepsPlayedLine(sideLine, toMainline: false), isFalse);
      expect(tree.promoteKeepsPlayedLine(sideLine, toMainline: true), isFalse);
      final before = tree.exportPlayed();
      tree.promote(nested, toMainline: false, editable: false);
      expect(tree.root.mainlinePath, tree.playedPath);
      expect(tree.readPath([0, 1, 0]), nested);
      expect(tree.promoteKeepsPlayedLine(nested, toMainline: false), isFalse);
      expect(tree.exportPlayed(), isNot(before));
    },
  );
  test('saved-game Review offers promotions after the game ends', () {
    final tree = NativeTree.fromPgn('1. e4 e5 2. Nf3 (2. Nc3 Nc6) *');
    tree.playedPath = tree.playedPath.truncate(2);
    final continuation = tree.readPath([0, 0, 1])!;
    expect(
      tree.promoteKeepsPlayedLine(continuation, toMainline: false),
      isTrue,
    );
    expect(tree.promoteKeepsPlayedLine(continuation, toMainline: true), isTrue);
  });
  group('Editable variations', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));
    testWidgets(
      'deleting an editable main-line move promotes the surviving sibling',
      (tester) async {
        var tree = NativeTree.fromPgn(
          '1. e4 e5 2. Nf3 (2. Bc4 {Keep bishop}) *',
        );
        await tester.pumpWidgetAndSettle(
          MaterialApp(
            home: ReviewPage(
              source: tree,
              playerIsWhite: true,
              onHome: () => true,
              evaluator: (_) async => const StockfishReview(0, ''),
              maiaEvaluator: (_, _) async => null,
              onContentSaved: (updated) async => tree = updated.copy(),
            ),
          ),
        );
        await tester.longPress(find.text('Nf3'));
        await tester.pumpAndSettle();
        await tester.tapAndSettle(find.text('Delete from here'));
        await flushReviewContent(tester);
        expect(tree.mainline.sanMoves, ['e4', 'e5', 'Bc4']);
        expect(AnalysisSession.fromPgn(tree.exportPlayed()).sanMoves, [
          'e4',
          'e5',
          'Bc4',
        ]);
        expect(NativeTree.fromJson(tree.toJson()).mainline.sanMoves, [
          'e4',
          'e5',
          'Bc4',
        ]);
        await tester.tapAndSettle(
          find.byKey(const ValueKey('next-move-button')),
        );
        expect(
          tester
              .widget<cg.Chessboard>(find.byType(cg.Chessboard))
              .controller
              .fen,
          tree.root.nodeAt(tree.playedPath).position.fen,
        );
        expect(tree.exportPlayed(), contains('Keep bishop'));
      },
    );
    for (final action in ['Make main line', 'Promote variation']) {
      testWidgets(
        '$action on nested line preserves notes through editing and reopen',
        (tester) async {
          final original = AnalysisSession.fromPgn(_pgn);
          var tree = NativeTree.fromPgn(_pgn);
          var currentFen = dc.kInitialFEN;
          var revision = 0;

          Future<void> open() async {
            await tester.pumpWidgetAndSettle(
              MaterialApp(
                home: ReviewPage(
                  key: ValueKey(revision++),
                  source: tree,
                  playerIsWhite: true,

                  initialCurrentFen: currentFen,
                  onHome: () => true,
                  evaluator: (_) async => const StockfishReview(0, ''),
                  maiaEvaluator: (_, _) async => null,
                  onContentSaved: (variations) async {
                    tree = variations.copy();
                  },
                ),
              ),
            );
          }

          Finder move(String san) => find.descendant(
            of: find.byKey(const ValueKey('analysis-move-list')),
            matching: find.text(san),
          );

          Future<void> edit(String san, String choice) async {
            await tester.ensureVisible(move(san));
            await tester.longPress(move(san));
            await tester.pumpAndSettle();
            await tester.tapAndSettle(find.text(choice));
            await flushReviewContent(tester);
            expect(tester.takeException(), isNull);
          }

          String export() => tree.export();

          await open();
          await edit('Nc3!', action);
          expect(_nodes(export()), _nodes(_pgn));
          final expectedMainline = action == 'Make main line'
              ? ['e4', 'c5', 'Nc3', 'Nc6', 'f4']
              : original.sanMoves;
          expect(AnalysisSession.fromPgn(export()).sanMoves, expectedMainline);
          expect(tree.mainline.sanMoves, expectedMainline);
          if (action == 'Promote variation') {
            await edit('Nc3!', action);
            expect(AnalysisSession.fromPgn(export()).sanMoves, [
              'e4',
              'c5',
              'Nc3',
              'Nc6',
              'f4',
            ]);
            expect(
              tree.mainline.sanMoves,
              AnalysisSession.fromPgn(export()).sanMoves,
            );
            expect(_nodes(export()), _nodes(_pgn));
          }

          await edit('a6?!', 'Delete from here');
          final expected = _nodes(_pgn)..remove('e4 c5 Nc3 a6');
          expect(_nodes(export()), expected);
          final selected = tester
              .widget<cg.Chessboard>(find.byType(cg.Chessboard))
              .controller
              .fen;
          currentFen = selected;
          expect(
            tester
                .widget<cg.Chessboard>(find.byType(cg.Chessboard))
                .controller
                .fen,
            selected,
          );
          final finalPgn = export();
          for (var reopen = 0; reopen < 4; reopen++) {
            tree = NativeTree.fromJson(
              Map<String, dynamic>.from(
                jsonDecode(jsonEncode(tree.toJson())) as Map,
              ),
            );
            await open();
            expect(export(), finalPgn);
            expect(
              tree.mainline.sanMoves,
              AnalysisSession.fromPgn(finalPgn).sanMoves,
            );
            expect(_nodes(export()), expected);
            expect(
              tester
                  .widget<cg.Chessboard>(find.byType(cg.Chessboard))
                  .controller
                  .fen,
              selected,
            );
            expect(tester.takeException(), isNull);
          }
        },
      );
    }
  });
  group('Played-line ownership', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));
    for (final editable in [false, true]) {
      for (final action in ['Promote variation', 'Make main line']) {
        testWidgets(
          '$action follows editable line or is not offered, editable=$editable',
          (tester) async {
            final tree = NativeTree.fromPgn('1. e4 (1. d4 d5) e5 2. Nf3 *');
            tree.playedPath = tree.playedPath.truncate(1);
            NativeTree? saved;
            await tester.pumpWidgetAndSettle(
              MaterialApp(
                home: ReviewPage(
                  source: tree,
                  playerIsWhite: true,
                  editableMainline: editable,
                  onHome: () => true,
                  evaluator: (_) async => const StockfishReview(0, 'a2a3'),
                  onContentSaved: (value) async {
                    saved = value.copy();
                  },
                ),
              ),
            );
            await tester.ensureVisible(find.text('d4'));
            await tester.longPress(find.text('d4').hitTestable());
            await tester.pumpAndSettle();
            if (!editable) {
              // Saved-game Review never offers to put d4 ahead of played e4.
              expect(find.text(action), findsNothing);
              await tester.pumpWidgetAndSettle(const SizedBox.shrink());
              return;
            }
            await tester.tapAndSettle(find.text(action));
            await flushReviewContent(tester);
            expect(saved, isNotNull);
            expect(saved!.playedPath.size, 2);
            expect(saved!.mainline.sanMoves, ['d4', 'd5']);
            final reopened = NativeTree.fromJson(saved!.toJson());
            expect(reopened.mainline.sanMoves, saved!.mainline.sanMoves);
            expect(reopened.export(), contains('Nf3'));
            await tester.longPress(
              find.byKey(const ValueKey('next-move-button')),
            );
            await tester.pumpAndSettle();
            expect(saved!.playedPath.size, 2);
            expect(
              tester
                  .widget<cg.Chessboard>(find.byType(cg.Chessboard))
                  .controller
                  .fen,
              saved!.root.nodeAt(saved!.playedPath).position.fen,
            );
            await tester.pumpWidgetAndSettle(const SizedBox.shrink());
          },
        );
      }
    }
  });
}
