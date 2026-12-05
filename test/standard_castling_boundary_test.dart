import 'fixtures/saved_game.dart';

import 'dart:convert';
import 'dart:typed_data';
import 'dart:io';

import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'stockfish_failure_test.dart' show FakeStockfish;

const unsupported = [
  '4k3/8/8/8/8/8/8/1K5R w K - 0 1',
  '4k3/8/8/8/8/8/8/4K1R1 w K - 0 1',
  '4k3/8/8/8/8/8/8/R2K4 w Q - 0 1',
  '4k3/8/8/8/8/8/8/1R2K3 w Q - 0 1',
  '1k5r/8/8/8/8/8/8/4K3 b k - 0 1',
  '4k1r1/8/8/8/8/8/8/4K3 b k - 0 1',
  'r2k4/8/8/8/8/8/8/4K3 b q - 0 1',
  '1r2k3/8/8/8/8/8/8/4K3 b q - 0 1',
];
String pgn(String fen) => '[SetUp "1"]\n[FEN "$fen"]\n[Result "*"]\n\n*';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  for (final fen in unsupported) {
    test('retained nonstandard castling is rejected: $fen', () {
      expect(() => AnalysisSession.validateFen(fen), throwsFormatException);
      expect(() => AnalysisSession.fromPgn(pgn(fen)), throwsFormatException);
      expect(() => BoardEditorDraft(fen), throwsFormatException);
      expect(() => MaiaEncoding.tokenizeFen(fen), throwsFormatException);
      final native = dc.Chess.fromSetup(dc.Setup.parseFen(fen));
      expect(() => standardLegalMoves(native), throwsFormatException);
      expect(
        () => ChessnutProtocol.inferLegalMove(
          native,
          ChessnutProtocol.pieceMapFromFen(fen),
        ),
        throwsFormatException,
      );
    });
  }
  test('standard rights, no-rights custom positions and stale-right cleanup remain valid', () {
    final standard = AnalysisSession.validateFen(
      'r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1',
    );
    expect(
      standardLegalMoves(standard).map((m) => standardUci(standard, m)),
      containsAll(['e1g1', 'e1c1']),
    );
    for (final fen in unsupported) {
      final fields = fen.split(' ')..[2] = '-';
      expect(
        AnalysisSession.validateFen(fields.join(' ')).fen.split(' ')[2],
        '-',
      );
    }
    final stale = AnalysisSession.validateFen(
      '4k3/8/8/8/8/8/8/R3K3 w KQkq - 0 1',
    );
    expect(stale.fen.split(' ')[2], 'Q');
  });
  test('brace-comment header-looking text is not a setup or rejection', () async {
    final directory = await Directory.systemTemp.createTemp(
      'castling-comment-',
    );
    final store = SessionRepository(directory);
    ActiveSessionStore.setTestRepository(store);
    addTearDown(() async {
      ActiveSessionStore.setTestRepository(null);
      await directory.delete(recursive: true);
    });
    final source =
        '[Result "*"]\n\n1. e4 {Human note\n\n [FEN "${unsupported.first}"]\nStill just text} *';
    final prefs = await SharedPreferences.getInstance();
    final original = jsonEncode({'schema': 1, 'type': 'game', 'pgn': source});
    await prefs.setString('activeSessionV1', original);
    await ActiveSessionStore.prepareHome();
    expect(prefs.getString('activeSessionV1'), isNull);
    expect(await loadActiveSession(), isNull);
    final archived = (await ActiveSessionStore.recent()).single;
    expect(archived.data['pgn'], source);
    expect((await ActiveSessionStore.open(archived.id))!['pgn'], source);
    expect((await loadActiveSession())!['pgn'], source);
    await store.save({'schema': 1, 'type': 'game', 'pgn': source});
    expect((await store.load())!['pgn'], source);
  });
  test('failed full-FEN editor load leaves the original draft intact', () {
    final draft = BoardEditorDraft(dc.kInitialFEN);
    for (final fen in unsupported) {
      expect(() => draft.load(fen), throwsFormatException);
      expect(draft.fen, dc.kInitialFEN);
    }
  });
  test(
    'PGN import and Stockfish reject before native engine startup',
    () async {
      final engine = FakeStockfish();
      final analyzer = StockfishAnalyzer.withFactory(engine.create);
      try {
        for (final fen in unsupported) {
          await expectLater(
            PgnCollection.parse(pgn(fen)),
            throwsFormatException,
          );
          await expectLater(analyzer.evaluate(fen), throwsFormatException);
        }
        expect(engine.starts, 0);
      } finally {
        await analyzer.close();
        await engine.output.close();
      }
    },
  );
  test('legacy mutation paths preserve unsupported original and skip future preferences', () async {
    final directory = await Directory.systemTemp.createTemp('castling-legacy-');
    final store = SessionRepository(directory);
    ActiveSessionStore.setTestRepository(store);
    addTearDown(() async {
      ActiveSessionStore.setTestRepository(null);
      await directory.delete(recursive: true);
    });
    final prefs = await SharedPreferences.getInstance();
    final original = jsonEncode({
      'schema': 1,
      'type': 'game',
      'pgn': pgn(unsupported.last),
    });
    await prefs.setString('activeSessionV1', original);
    await ActiveSessionStore.prepareHome();
    expect(prefs.getString('activeSessionV1'), isNull);
    expect(await loadActiveSession(), isNull);
    final archived = (await ActiveSessionStore.recent()).single;
    expect(archived.data, jsonDecode(original));
    final archive = File('${directory.path}/games/${archived.id}.json');
    final originalBytes = await archive.readAsBytes();
    await expectLater(
      ActiveSessionStore.open(archived.id),
      throwsFormatException,
    );
    expect(await archive.readAsBytes(), originalBytes);
    expect(await loadActiveSession(), isNull);
    for (final operation in <Future<dynamic> Function()>[
      ActiveSessionStore.startNew,
      ActiveSessionStore.discardActive,
      ActiveSessionStore.clear,
      () => ActiveSessionStore.save({'type': 'game', 'pgn': '1. e4 *'}),
    ]) {
      await prefs.setString('activeSessionV1', original);
      await expectLater(operation(), throwsFormatException);
      expect(prefs.getString('activeSessionV1'), original);
    }
    final future = jsonEncode({
      'schema': 99,
      'type': 'game',
      'pgn': pgn(unsupported.last),
    });
    await prefs.setString('activeSessionV1', future);
    await ActiveSessionStore.prepareHome();
    expect(await loadActiveSession(), isNull);
    expect(prefs.getString('activeSessionV1'), future);
    await ActiveSessionStore.save({'type': 'game', 'pgn': '1. e4 *'});
    expect((await loadActiveSession())!['pgn'], '1. e4 *');
    expect(prefs.getString('activeSessionV1'), future);
    expect(await archive.readAsBytes(), originalBytes);
  });
  for (final history in [false, true]) {
    testWidgets(
      'direct invalid Play ${history ? 'history' : 'setup'} never calls Maia or overwrites a source save',
      (tester) async {
        final original = {'schema': 1, 'type': 'game', 'pgn': '1. d4 *'};
        await ActiveSessionStore.save(original);
        var calls = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: GamePage(
              startingFen: history ? dc.kInitialFEN : unsupported.first,
              startingPositionHistory: history
                  ? [unsupported.first, dc.kInitialFEN]
                  : null,
              startingSide: PlayerSide.black,
              maiaEvaluator: (_, _) async {
                calls++;
                return Float32List(1858);
              },
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(calls, 0);
        expect((await loadActiveSession())!['pgn'], original['pgn']);
        expect(
          find.text('Invalid position. Check the board and FEN.'),
          findsOneWidget,
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );
  }
}
