// Deterministic authoring corpus for cross-checking the runtime generator.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:maia_chess/src/endgame_positions.dart';

void main() {
  final output = <String, List<String>>{};
  for (final kind in EndgameKind.values.where((k) => k.optionalPawns)) {
    final generator = EndgamePositions(
      random: Random(18285 + kind.matingIndex),
    );
    output[kind.name] = [
      for (var i = 0; i < 32; i++) generator.choose(kind, noPawns: true).fen,
    ];
  }
  stdout.write(jsonEncode(output));
}
