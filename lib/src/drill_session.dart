part of '../main.dart';

const drillQueuePreferenceKey = 'drillQueueV1';
const drillPresetsPreferenceKey = 'drillPresetsV1';
const drillDefaultsPreferenceKey = 'drillDefaultsV1';
const drillHistoryPreferenceKey = 'drillHistoryV1';
const drillDefaultTargetMoves = 10;
const drillMaximumTargetMoves = 20;
const drillDefaultEndgamePositions = 5;
const drillMaximumEndgamePositions = 20;
const drillMaximumPresets = 24;
const drillMaximumHistory = 50;
const drillMaximumQueue = 40;

/// Every Maia rating step, matching the website's drill rating estimate.
final drillRatingEstimateRatings = List<int>.unmodifiable([
  for (
    var rating = maiaMinimumRating;
    rating <= maiaMaximumRating;
    rating += maiaRatingStep
  )
    rating,
]);

/// One drill as configured in the setup screen. Opening and custom drills
/// carry their own PGN so saved presets survive dataset changes.
@immutable
class DrillSelection {
  const DrillSelection({
    required this.kind,
    required this.elo,
    this.side = PlayerSide.white,
    this.targetMoves = drillDefaultTargetMoves,
    this.lineId,
    this.openingName,
    this.variationName,
    this.pgn,
    this.endgameCategory,
    this.endgameMotif,
    this.endgameTraits = const [],
    this.positionCount = drillDefaultEndgamePositions,
  });

  final DrillKind kind;
  final int elo;

  /// Ignored for endgames, where the player takes the side to move.
  final PlayerSide side;

  /// Player moves before the drill ends; null plays until the game ends.
  final int? targetMoves;
  final String? lineId;
  final String? openingName;
  final String? variationName;
  final String? pgn;
  final String? endgameCategory;
  final String? endgameMotif;
  final List<EndgameTrait> endgameTraits;
  final int positionCount;

  DrillSelection copyWith({
    int? elo,
    PlayerSide? side,
    int? Function()? targetMoves,
    int? positionCount,
  }) => DrillSelection(
    kind: kind,
    elo: elo ?? this.elo,
    side: side ?? this.side,
    targetMoves: targetMoves == null ? this.targetMoves : targetMoves(),
    lineId: lineId,
    openingName: openingName,
    variationName: variationName,
    pgn: pgn,
    endgameCategory: endgameCategory,
    endgameMotif: endgameMotif,
    endgameTraits: endgameTraits,
    positionCount: positionCount ?? this.positionCount,
  );

  Map<String, Object?> toJson() => {
    'version': 1,
    'kind': kind.name,
    'elo': elo,
    'side': side.name,
    'targetMoves': targetMoves,
    if (lineId != null) 'lineId': lineId,
    if (openingName != null) 'openingName': openingName,
    if (variationName != null) 'variationName': variationName,
    if (pgn != null) 'pgn': pgn,
    if (endgameCategory != null) 'endgameCategory': endgameCategory,
    if (endgameMotif != null) 'endgameMotif': endgameMotif,
    if (endgameTraits.isNotEmpty)
      'endgameTraits': [for (final trait in endgameTraits) trait.key],
    if (kind == DrillKind.endgame) 'positionCount': positionCount,
  };

  /// Returns null for malformed or unsupported stored data.
  static DrillSelection? fromJson(Object? value) {
    if (value is! Map || value['version'] != 1) return null;
    final kind = DrillKind.values
        .where((item) => item.name == value['kind'])
        .firstOrNull;
    final elo = _decodeMaiaRating(value['elo']);
    final side = PlayerSide.values
        .where((item) => item.name == value['side'])
        .firstOrNull;
    final target = value['targetMoves'];
    if (kind == null || elo == null || side == null) return null;
    if (target != null &&
        (target is! int || target < 1 || target > drillMaximumTargetMoves)) {
      return null;
    }
    String? text(String key) {
      final item = value[key];
      return item is String && item.isNotEmpty ? item : null;
    }

    switch (kind) {
      case DrillKind.opening:
      case DrillKind.custom:
        final pgn = text('pgn');
        if (pgn == null || pgn.length > 20000) return null;
        return DrillSelection(
          kind: kind,
          elo: elo,
          side: side,
          targetMoves: target as int?,
          lineId: text('lineId'),
          openingName: text('openingName'),
          variationName: text('variationName'),
          pgn: pgn,
        );
      case DrillKind.endgame:
        final category = text('endgameCategory');
        final rawTraits = value['endgameTraits'];
        final traits = rawTraits is List
            ? [
                for (final key in rawTraits)
                  if (EndgameTrait.fromKey(key) case final trait?) trait,
              ]
            : const <EndgameTrait>[];
        final count = value['positionCount'];
        if (category == null ||
            traits.isEmpty ||
            count is! int ||
            count < 1 ||
            count > drillMaximumEndgamePositions) {
          return null;
        }
        return DrillSelection(
          kind: kind,
          elo: elo,
          side: side,
          targetMoves: target as int?,
          endgameCategory: category,
          endgameMotif: text('endgameMotif'),
          endgameTraits: List.unmodifiable(traits),
          positionCount: count,
        );
    }
  }

  /// Identity used to avoid queueing the same drill twice.
  String get signature => jsonEncode(toJson());

  @override
  bool operator ==(Object other) =>
      other is DrillSelection && other.signature == signature;

  @override
  int get hashCode => signature.hashCode;
}

/// A queued drill resolved to a concrete starting line and side.
class DrillInstance {
  const DrillInstance({
    required this.selection,
    required this.start,
    required this.playerIsWhite,
    this.endgameMotif,
    this.endgameTrait,
  });

  final DrillSelection selection;

  /// Moves played automatically before the drill begins.
  final AnalysisSession start;
  final bool playerIsWhite;
  final String? endgameMotif;
  final EndgameTrait? endgameTrait;
}

/// Resolves random sides and samples endgame positions. Invalid stored lines
/// and unplayable positions are skipped rather than failing the session.
List<DrillInstance> expandDrillSelections(
  List<DrillSelection> selections,
  DrillCatalog catalog, {
  Random? random,
}) {
  final rng = random ?? Random();
  return [
    for (final selection in selections)
      ...switch (selection.kind) {
        DrillKind.opening || DrillKind.custom => _expandLine(selection, rng),
        DrillKind.endgame => _expandEndgame(selection, catalog, rng),
      },
  ];
}

List<DrillInstance> _expandLine(DrillSelection selection, Random random) {
  try {
    final start = AnalysisSession.fromPgn(selection.pgn!);
    if (chess.Chess.fromFEN(start.positions.last).game_over) return const [];
    return [
      DrillInstance(
        selection: selection,
        start: start,
        playerIsWhite: switch (selection.side) {
          PlayerSide.white => true,
          PlayerSide.black => false,
          PlayerSide.random => random.nextBool(),
        },
      ),
    ];
  } catch (error, stackTrace) {
    unawaited(AppDiagnostics.record('drill-line', error, stackTrace));
    return const [];
  }
}

List<DrillInstance> _expandEndgame(
  DrillSelection selection,
  DrillCatalog catalog,
  Random random,
) {
  final category = catalog.endgameCategory(selection.endgameCategory!);
  if (category == null) return const [];
  final pool = category.positionsFor(
    selection.endgameMotif,
    selection.endgameTraits,
  )..shuffle(random);
  final result = <DrillInstance>[];
  for (final candidate in pool) {
    if (result.length >= selection.positionCount) break;
    final fen = normalizeDrillEndgameFen(candidate.fen);
    if (fen == null) continue;
    result.add(
      DrillInstance(
        selection: selection,
        start: AnalysisSession.fromFen(fen),
        playerIsWhite: fen.split(' ')[1] == 'w',
        endgameMotif: candidate.motif,
        endgameTrait: candidate.trait,
      ),
    );
  }
  return result;
}

enum DrillEndReason {
  target,
  checkmate,
  stalemate,
  repetition,
  insufficientMaterial,
  fiftyMoves,
  manual,
}

/// Rules state for one drill. It never talks to an engine; the page asks
/// Maia for replies and applies them through [play].
class DrillGame {
  DrillGame(this.instance)
    : _game = chess.Chess.fromFEN(instance.start.positions.last),
      positions = [...instance.start.positions],
      uciMoves = [...instance.start.uciMoves],
      sanMoves = [...instance.start.sanMoves],
      targetMoves = instance.selection.targetMoves;

  final DrillInstance instance;
  final chess.Chess _game;
  final List<String> positions;
  final List<String> uciMoves;
  final List<String> sanMoves;
  int? targetMoves;
  int playerMoves = 0;
  DrillEndReason? endReason;

  /// Index in [positions] of the first position the player and Maia play from.
  int get startPly => instance.start.uciMoves.length;
  String get fen => _game.fen;
  bool get finished => endReason != null;
  bool get whiteToMove => _game.turn == chess.Color.WHITE;
  bool get playerToMove => whiteToMove == instance.playerIsWhite;
  bool get inCheck => _game.in_check;
  chess.Chess get position => _game;

  List<chess.Move> get legalMoves =>
      _game.moves({'asObjects': true}).cast<chess.Move>().toList();

  /// Applies a legal UCI move for whichever side is to move. Returns null for
  /// an illegal move or a finished drill.
  chess.Move? play(String uci) {
    if (finished) return null;
    final normalized = normalizeDrillCastling(_game.fen, uci);
    final move = legalMoves
        .where((candidate) => MaiaEncoding.uci(candidate) == normalized)
        .firstOrNull;
    if (move == null) return null;
    final playerMoved = playerToMove;
    final san = _game.move_to_san(move);
    _game.move(move);
    uciMoves.add(normalized);
    sanMoves.add(san);
    positions.add(_game.fen);
    if (playerMoved) playerMoves++;
    endReason =
        _naturalEnd() ??
        (playerMoved && targetMoves != null && playerMoves >= targetMoves!
            ? DrillEndReason.target
            : null);
    return move;
  }

  DrillEndReason? _naturalEnd() {
    if (_game.in_checkmate) return DrillEndReason.checkmate;
    if (_game.in_stalemate) return DrillEndReason.stalemate;
    if (_game.insufficient_material) {
      return DrillEndReason.insufficientMaterial;
    }
    if (_game.in_threefold_repetition) return DrillEndReason.repetition;
    if (_game.half_moves >= 100) return DrillEndReason.fiftyMoves;
    return null;
  }

  /// Continue a drill that reached its move target.
  bool extend(int moves) {
    if (endReason != DrillEndReason.target) return false;
    targetMoves = min(playerMoves + moves, playerMoves + drillMaximumTargetMoves);
    endReason = null;
    return true;
  }

  void endManually() => endReason ??= DrillEndReason.manual;

  /// Mainline PGN from the drill's starting position, for the Analysis Board.
  String pgn({required String event, required int elo}) {
    final replay = chess.Chess.fromFEN(positions.first);
    for (final san in sanMoves) {
      if (!replay.move(san)) break;
    }
    final result = naturalGameResult(replay) ?? '*';
    replay.set_header([
      'Event',
      event,
      'White',
      instance.playerIsWhite ? 'Player' : 'Maia $elo',
      'Black',
      instance.playerIsWhite ? 'Maia $elo' : 'Player',
      'Result',
      result,
    ]);
    return replay.pgn();
  }
}

/// Chessground may report castling as king-takes-rook; chess.dart and Maia
/// use the king's two-square destination.
String normalizeDrillCastling(String fen, String uci) {
  if (uci.length != 4) return uci;
  const castles = {
    'e1h1': 'e1g1',
    'e1a1': 'e1c1',
    'e8h8': 'e8g8',
    'e8a8': 'e8c8',
  };
  final replacement = castles[uci];
  if (replacement == null) return uci;
  final piece = chess.Chess.fromFEN(fen).get(uci.substring(0, 2));
  return piece?.type == chess.PieceType.KING ? replacement : uci;
}

class DrillRatingEstimate {
  const DrillRatingEstimate({
    required this.rating,
    required this.meanLogLikelihood,
    required this.sampleSize,
  });

  final int rating;

  /// Mean log-probability of the player's moves for each Maia rating.
  final Map<int, double> meanLogLikelihood;
  final int sampleSize;
}

/// Picks the Maia rating that best explains the player's moves, as on the
/// Maia website: highest mean log-probability, floored at 0.001 per move.
DrillRatingEstimate? estimateDrillRating(
  Map<int, List<double>> moveProbabilities,
) {
  final means = <int, double>{};
  var sampleSize = 0;
  for (final entry in moveProbabilities.entries) {
    if (entry.value.isEmpty) continue;
    sampleSize = max(sampleSize, entry.value.length);
    final total = entry.value.fold<double>(
      0,
      (sum, probability) => sum + log(max(probability, 0.001)),
    );
    means[entry.key] = total / entry.value.length;
  }
  if (means.isEmpty) return null;
  final ratings = means.keys.toList()..sort();
  var best = ratings.first;
  for (final rating in ratings.skip(1)) {
    if (means[rating]! > means[best]!) best = rating;
  }
  return DrillRatingEstimate(
    rating: best,
    meanLogLikelihood: Map.unmodifiable(means),
    sampleSize: sampleSize,
  );
}

/// Engine results for the moves played after the drill's preset line.
class DrillReport {
  const DrillReport({
    required this.positions,
    required this.uciMoves,
    required this.sanMoves,
    required this.playerIsWhite,
    required this.scores,
    required this.classifications,
  });

  final List<String> positions;
  final List<String> uciMoves;
  final List<String> sanMoves;
  final bool playerIsWhite;
  final List<StockfishReview> scores;
  final List<ClassifiedMove> classifications;

  bool whiteMovedAt(int ply) => positions[ply - 1].split(' ')[1] == 'w';
  bool isPlayerPly(int ply) => whiteMovedAt(ply) == playerIsWhite;

  int get playerMoveCount => [
    for (var ply = 1; ply < positions.length; ply++)
      if (isPlayerPly(ply)) ply,
  ].length;

  double? get accuracy {
    final accuracy = GameAccuracy.fromScores(
      scores,
      startsWithWhite: positions.first.split(' ')[1] == 'w',
    );
    return playerIsWhite ? accuracy.white : accuracy.black;
  }

  List<ClassifiedMove> get playerClassifications => [
    for (final move in classifications)
      if (move.whiteMoved == playerIsWhite) move,
  ];

  int count(MoveClassification classification) => playerClassifications
      .where((move) => move.classification == classification)
      .length;
}

/// Summary of a finished drill kept for the history list.
class DrillHistoryEntry {
  const DrillHistoryEntry({
    required this.title,
    required this.completedAt,
    required this.playerMoves,
    required this.elo,
    this.accuracy,
    this.estimatedRating,
  });

  final String title;
  final DateTime completedAt;
  final int playerMoves;
  final int elo;
  final double? accuracy;
  final int? estimatedRating;

  Map<String, Object?> toJson() => {
    'title': title,
    'completedAt': completedAt.toUtc().toIso8601String(),
    'playerMoves': playerMoves,
    'elo': elo,
    if (accuracy != null) 'accuracy': accuracy,
    if (estimatedRating != null) 'estimatedRating': estimatedRating,
  };

  static DrillHistoryEntry? fromJson(Object? value) {
    if (value is! Map) return null;
    final title = value['title'];
    final completed = DateTime.tryParse('${value['completedAt']}');
    final moves = value['playerMoves'];
    final elo = _decodeMaiaRating(value['elo']);
    final accuracy = value['accuracy'];
    final rating = value['estimatedRating'];
    if (title is! String ||
        completed == null ||
        moves is! int ||
        elo == null ||
        (accuracy != null && accuracy is! num) ||
        (rating != null && _decodeMaiaRating(rating) == null)) {
      return null;
    }
    return DrillHistoryEntry(
      title: title,
      completedAt: completed,
      playerMoves: moves,
      elo: elo,
      accuracy: (accuracy as num?)?.toDouble(),
      estimatedRating: rating as int?,
    );
  }
}

class DrillPreset {
  const DrillPreset({required this.name, required this.selections});

  final String name;
  final List<DrillSelection> selections;

  Map<String, Object?> toJson() => {
    'name': name,
    'selections': [for (final selection in selections) selection.toJson()],
  };

  static DrillPreset? fromJson(Object? value) {
    if (value is! Map || value['name'] is! String) return null;
    final raw = value['selections'];
    if (raw is! List) return null;
    final selections = [
      for (final item in raw)
        if (DrillSelection.fromJson(item) case final selection?) selection,
    ];
    if (selections.isEmpty) return null;
    return DrillPreset(
      name: value['name'] as String,
      selections: List.unmodifiable(selections),
    );
  }
}

/// Default settings applied to newly added drills.
class DrillDefaults {
  const DrillDefaults({
    this.side = PlayerSide.white,
    this.elo = defaultMaiaPlayElo,
    this.targetMoves = drillDefaultTargetMoves,
    this.positionCount = drillDefaultEndgamePositions,
  });

  final PlayerSide side;
  final int elo;
  final int? targetMoves;
  final int positionCount;

  Map<String, Object?> toJson() => {
    'side': side.name,
    'elo': elo,
    'targetMoves': targetMoves,
    'positionCount': positionCount,
  };

  static DrillDefaults fromJson(Object? value) {
    if (value is! Map) return const DrillDefaults();
    final side = PlayerSide.values
        .where((item) => item.name == value['side'])
        .firstOrNull;
    final target = value['targetMoves'];
    final count = value['positionCount'];
    final int? targetMoves;
    if (target == null && value.containsKey('targetMoves')) {
      targetMoves = null;
    } else if (target is int &&
        target >= 1 &&
        target <= drillMaximumTargetMoves) {
      targetMoves = target;
    } else {
      targetMoves = drillDefaultTargetMoves;
    }
    return DrillDefaults(
      side: side ?? PlayerSide.white,
      elo: _decodeMaiaRating(value['elo']) ?? defaultMaiaPlayElo,
      targetMoves: targetMoves,
      positionCount:
          count is int && count >= 1 && count <= drillMaximumEndgamePositions
          ? count
          : drillDefaultEndgamePositions,
    );
  }
}

/// Drill preferences. Corrupt values fall back to defaults and never affect
/// saved games or other preferences.
class DrillStore {
  static Future<SharedPreferences> _preferences() =>
      SharedPreferences.getInstance();

  static Object? _decode(SharedPreferences preferences, String key) {
    try {
      final raw = preferences.getString(key);
      return raw == null ? null : jsonDecode(raw);
    } catch (error, stackTrace) {
      unawaited(AppDiagnostics.record('drill-read:$key', error, stackTrace));
      return null;
    }
  }

  static Future<List<DrillSelection>> readQueue() async {
    final value = _decode(await _preferences(), drillQueuePreferenceKey);
    if (value is! List) return const [];
    return [
      for (final item in value.take(drillMaximumQueue))
        if (DrillSelection.fromJson(item) case final selection?) selection,
    ];
  }

  static Future<void> writeQueue(List<DrillSelection> selections) async {
    await (await _preferences()).setString(
      drillQueuePreferenceKey,
      jsonEncode([for (final selection in selections) selection.toJson()]),
    );
  }

  static Future<DrillDefaults> readDefaults() async =>
      DrillDefaults.fromJson(
        _decode(await _preferences(), drillDefaultsPreferenceKey),
      );

  static Future<void> writeDefaults(DrillDefaults defaults) async {
    await (await _preferences()).setString(
      drillDefaultsPreferenceKey,
      jsonEncode(defaults.toJson()),
    );
  }

  static Future<List<DrillPreset>> readPresets() async {
    final value = _decode(await _preferences(), drillPresetsPreferenceKey);
    if (value is! List) return const [];
    return [
      for (final item in value.take(drillMaximumPresets))
        if (DrillPreset.fromJson(item) case final preset?) preset,
    ];
  }

  static Future<void> writePresets(List<DrillPreset> presets) async {
    await (await _preferences()).setString(
      drillPresetsPreferenceKey,
      jsonEncode([
        for (final preset in presets.take(drillMaximumPresets)) preset.toJson(),
      ]),
    );
  }

  static Future<List<DrillHistoryEntry>> readHistory() async {
    final value = _decode(await _preferences(), drillHistoryPreferenceKey);
    if (value is! List) return const [];
    return [
      for (final item in value.take(drillMaximumHistory))
        if (DrillHistoryEntry.fromJson(item) case final entry?) entry,
    ];
  }

  static Future<void> addHistory(DrillHistoryEntry entry) async {
    final existing = await readHistory();
    await (await _preferences()).setString(
      drillHistoryPreferenceKey,
      jsonEncode([
        entry.toJson(),
        for (final item in existing.take(drillMaximumHistory - 1))
          item.toJson(),
      ]),
    );
  }

  static Future<void> clearHistory() async {
    await (await _preferences()).remove(drillHistoryPreferenceKey);
  }
}
