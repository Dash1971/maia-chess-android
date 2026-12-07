import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'stockfish_session_test.dart' show SessionEngine;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('transpositions have different immutable UCI context', () async {
    final first = NativeTree.fromPgn('1. Nf3 Nf6 2. Nc3 Nc6 *');
    final second = NativeTree.fromPgn('1. Nc3 Nc6 2. Nf3 Nf6 *');
    final a = StockfishHistory(first, first.playedPath);
    final b = StockfishHistory(second, second.playedPath);
    expect(a.fen, b.fen);
    expect(a.positionCommand, isNot(b.positionCommand));
    expect(a.positionCommand, endsWith('moves g1f3 g8f6 b1c3 b8c6'));
    expect(b.positionCommand, endsWith('moves b1c3 b8c6 g1f3 g8f6'));
    final prefixes = StockfishHistory.line(first);
    first.playedPath = first.playedPath.truncate(0);
    expect(a.uciMoves.length, 4);
    expect(prefixes.map((h) => h.uciMoves.length), [0, 1, 2, 3, 4]);
    expect(prefixes.last.uciMoves, a.uciMoves);
    final engine = SessionEngine();
    final analyzer = StockfishAnalyzer.withFactory(engine.create);
    try {
      await analyzer.evaluate(a.fen, history: a);
      await analyzer.evaluate(b.fen, history: b, background: true);
      expect(engine.commands.where((c) => c.startsWith('position ')), [
        a.positionCommand,
        b.positionCommand,
      ]);
    } finally {
      await analyzer.close();
      await engine.output.close();
    }
  });

  test('custom roots and castling use the real root and standard UCI', () {
    final tree = NativeTree.fromPgn(
      '[SetUp "1"]\n[FEN "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1"]\n\n1. O-O O-O-O *',
    );
    final root = StockfishHistory(tree, tree.playedPath.truncate(0));
    final end = StockfishHistory(tree, tree.playedPath);
    expect(root.positionCommand, 'position fen ${root.fen}');
    expect(end.positionCommand, '${root.positionCommand} moves e1g1 e8c8');
  });

  test('history supplies the target as well as its moves', () async {
    final tree = NativeTree.fromPgn('1. e4 *');
    final history = StockfishHistory(tree, tree.playedPath);
    final engine = SessionEngine()
      ..searchOutput = ['info depth 12 score cp 42 pv e7e5', 'bestmove e7e5'];
    final analyzer = StockfishAnalyzer.withFactory(engine.create);
    try {
      await analyzer.evaluate(tree.root.position.fen, history: history);
      expect(engine.commands.where((c) => c.startsWith('position ')), [
        history.positionCommand,
      ]);
      // The history ends with Black to move; a root-FEN target would be +42.
      expect(
        (await analyzer.evaluate('unused', history: history)).evaluation,
        -42,
      );
    } finally {
      await analyzer.close();
      await engine.output.close();
    }
  });
}
