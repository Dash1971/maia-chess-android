import 'package:maia_chess/main.dart';

Future<Map<String, dynamic>?> loadActiveSession() async =>
    (await ActiveSessionStore.repository).load();

NativeTree savedGameTree(Map record) =>
    readSessionTree(record, record['pgn'] as String?);

/// The saved game's PGN as export builds it (#461): from its tree when it has
/// one, otherwise the stored text.
String savedGamePgn(Map record) => record['tree'] is Map
    ? savedGameTree(record).exportPlayed()
    : record['pgn'] as String;

List<String> savedGameMoves(Map record) =>
    savedGameTree(record).uciMoves.toList();

List<String> savedGamePositions(Map record) =>
    savedGameTree(record).playedNodes.map((node) => node.position.fen).toList();
