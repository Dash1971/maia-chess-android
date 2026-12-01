part of '../main.dart';

// Opening and endgame drill data adapted from the Maia Platform frontend
// (GPL-3.0). See THIRD_PARTY_NOTICES.md for the pinned source and changes.
const drillOpeningsAsset = 'assets/drills/maia_openings.json';
const drillEndgamesAsset = 'assets/drills/maia_endgames.json';

enum DrillKind { opening, endgame, custom }

enum EndgameTrait {
  multiPawnsEach('multi_pawns_each'),
  noPawns('no_pawns'),
  onePawnEach('one_pawn_each'),
  onePawnTotal('one_pawn_total'),
  philidor('philidor'),
  lucena('lucena');

  const EndgameTrait(this.key);

  final String key;

  static EndgameTrait? fromKey(Object? key) =>
      values.where((trait) => trait.key == key).firstOrNull;
}

/// One playable opening line: the opening's main line or a named variation.
class DrillOpeningLine {
  const DrillOpeningLine({
    required this.id,
    required this.openingName,
    required this.pgn,
    this.variationName,
  });

  final String id;
  final String openingName;
  final String? variationName;
  final String pgn;
}

class DrillOpening {
  const DrillOpening({
    required this.id,
    required this.name,
    required this.pgn,
    required this.variations,
  });

  final String id;
  final String name;
  final String pgn;
  final List<DrillOpeningLine> variations;

  DrillOpeningLine get mainLine =>
      DrillOpeningLine(id: id, openingName: name, pgn: pgn);

  List<DrillOpeningLine> get lines => [mainLine, ...variations];
}

class DrillEndgameMotif {
  const DrillEndgameMotif({required this.code, required this.positions});

  /// The dataset key, for example `BRvQ` or `pawn_only_subtype__flank_balanced`.
  final String code;
  final Map<EndgameTrait, List<String>> positions;

  List<EndgameTrait> get traits => [
    for (final trait in EndgameTrait.values)
      if (positions[trait]?.isNotEmpty == true) trait,
  ];
}

class DrillEndgameCategory {
  const DrillEndgameCategory({
    required this.id,
    required this.name,
    required this.motifs,
  });

  final String id;
  final String name;
  final List<DrillEndgameMotif> motifs;

  DrillEndgameMotif? motif(String? code) =>
      motifs.where((motif) => motif.code == code).firstOrNull;

  List<EndgameTrait> get traits => [
    for (final trait in EndgameTrait.values)
      if (motifs.any((motif) => motif.positions[trait]?.isNotEmpty == true))
        trait,
  ];

  /// Distinct raw positions for [traits] in one motif, or in every motif when
  /// [motifCode] is null.
  List<({String fen, String motif, EndgameTrait trait})> positionsFor(
    String? motifCode,
    Iterable<EndgameTrait> traits,
  ) {
    final selected = motifCode == null
        ? motifs
        : motifs.where((motif) => motif.code == motifCode);
    final seen = <String>{};
    return [
      for (final motif in selected)
        for (final trait in traits)
          for (final fen in motif.positions[trait] ?? const <String>[])
            if (seen.add(fen)) (fen: fen, motif: motif.code, trait: trait),
    ];
  }
}

class DrillCatalog {
  const DrillCatalog({required this.openings, required this.endgames});

  final List<DrillOpening> openings;
  final List<DrillEndgameCategory> endgames;

  static Future<DrillCatalog>? _loading;

  static Future<DrillCatalog> load() async {
    final loading = _loading ??= _load();
    try {
      return await loading;
    } catch (_) {
      // A failed asset read must not poison later attempts.
      if (identical(_loading, loading)) _loading = null;
      rethrow;
    }
  }

  static Future<DrillCatalog> _load() async {
    final openings = await rootBundle.loadString(drillOpeningsAsset);
    final endgames = await rootBundle.loadString(drillEndgamesAsset);
    return parse(openings, endgames);
  }

  DrillOpeningLine? openingLine(String id) {
    for (final opening in openings) {
      for (final line in opening.lines) {
        if (line.id == id) return line;
      }
    }
    return null;
  }

  DrillEndgameCategory? endgameCategory(String id) =>
      endgames.where((category) => category.id == id).firstOrNull;

  static DrillCatalog parse(String openingsJson, String endgamesJson) {
    final openings = <DrillOpening>[];
    for (final raw in jsonDecode(openingsJson) as List<dynamic>) {
      final item = raw as Map<String, dynamic>;
      final name = item['name'] as String;
      openings.add(
        DrillOpening(
          id: item['id'] as String,
          name: name,
          pgn: item['pgn'] as String,
          variations: [
            for (final variation in item['variations'] as List<dynamic>)
              DrillOpeningLine(
                id: (variation as Map<String, dynamic>)['id'] as String,
                openingName: name,
                variationName: variation['name'] as String,
                pgn: variation['pgn'] as String,
              ),
          ],
        ),
      );
    }
    final endgames = <DrillEndgameCategory>[];
    final rawEndgames = jsonDecode(endgamesJson) as Map<String, dynamic>;
    for (final category in rawEndgames.entries) {
      final motifs = <DrillEndgameMotif>[];
      for (final motif in (category.value as Map<String, dynamic>).entries) {
        final positions = <EndgameTrait, List<String>>{};
        final value = motif.value;
        if (value is List) {
          // King and pawn motifs are stored as plain position lists.
          positions[EndgameTrait.multiPawnsEach] = value.cast<String>();
        } else if (value is Map) {
          for (final entry in value.entries) {
            final trait = EndgameTrait.fromKey(entry.key);
            if (trait != null && entry.value is List) {
              positions[trait] = (entry.value as List).cast<String>();
            }
          }
        }
        if (positions.values.any((list) => list.isNotEmpty)) {
          motifs.add(DrillEndgameMotif(code: motif.key, positions: positions));
        }
      }
      if (motifs.isNotEmpty) {
        endgames.add(
          DrillEndgameCategory(
            id: drillSlug(category.key),
            name: category.key,
            motifs: motifs,
          ),
        );
      }
    }
    return DrillCatalog(
      openings: List.unmodifiable(openings),
      endgames: List.unmodifiable(endgames),
    );
  }
}

String drillSlug(String value) => value
    .toLowerCase()
    .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
    .replaceAll(RegExp(r'^-+|-+$'), '');

/// Endgame positions are synthetic study positions. Drop clocks, castling and
/// en-passant data so the 50-move rule or stale rights cannot end or reject a
/// drill before it begins. Returns null for positions the app cannot play.
String? normalizeDrillEndgameFen(String raw) {
  final fields = raw.trim().split(RegExp(r'\s+'));
  if (fields.length < 2 || (fields[1] != 'w' && fields[1] != 'b')) {
    return null;
  }
  final fen = '${fields[0]} ${fields[1]} - - 0 1';
  try {
    AnalysisSession.validateFen(fen);
    if (chess.Chess.fromFEN(fen).game_over) return null;
  } catch (_) {
    return null;
  }
  return fen;
}

/// Language-neutral figurine label for material codes such as `BRvQ`.
String? drillMaterialLabel(String code) {
  final sides = code.split('v');
  if (sides.length != 2 || sides.any((side) => side.isEmpty)) return null;
  const white = {'K': '♔', 'Q': '♕', 'R': '♖', 'B': '♗', 'N': '♘', 'P': '♙'};
  const black = {'K': '♚', 'Q': '♛', 'R': '♜', 'B': '♝', 'N': '♞', 'P': '♟'};
  String figurines(String side, Map<String, String> glyphs) {
    final buffer = StringBuffer();
    for (final letter in side.split('')) {
      final glyph = glyphs[letter];
      if (glyph == null) return '';
      buffer.write(glyph);
    }
    return buffer.toString();
  }

  final first = figurines(sides[0], white);
  final second = figurines(sides[1], black);
  if (first.isEmpty || second.isEmpty) return null;
  return '$first – $second';
}

/// Parsed King and pawn motif such as `pawn_only_subtype__flank_majority`.
({bool flank, String balance})? drillPawnMotif(String code) {
  const prefix = 'pawn_only_subtype__';
  if (!code.startsWith(prefix)) return null;
  final parts = code.substring(prefix.length).split('_');
  if (parts.length != 2) return null;
  final flank = switch (parts[0]) {
    'flank' => true,
    'noflank' => false,
    _ => null,
  };
  if (flank == null ||
      !const {'balanced', 'majority', 'minority'}.contains(parts[1])) {
    return null;
  }
  return (flank: flank, balance: parts[1]);
}
