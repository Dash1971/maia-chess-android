import 'package:maia_chess/main.dart';

Future<Map<String, dynamic>?> loadActiveSession() async =>
    (await ActiveSessionStore.repository).load();

NativeTree savedGameTree(Map record) =>
    readSessionTree(record, record['pgn'] as String);

List<String> savedGameMoves(Map record) =>
    savedGameTree(record).uciMoves.toList();

List<String> savedGamePositions(Map record) =>
    savedGameTree(record).playedNodes.map((node) => node.position.fen).toList();
