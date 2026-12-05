// Adapted from Lichess Mobile d675ab834b246d1fffdb8b4e7ee770738929533d.
// GPL-3.0; source and adaptations: ../UPSTREAM.md.
//
// Symbol slice of widgets/pgn.dart. Maia retains its existing classification
// colors; unknown NAGs are preserved in PGN and have no displayed symbol.
const _nagSymbols = <int, String>{
  1: '!',
  2: '?',
  3: '!!',
  4: '??',
  5: '!?',
  6: '?!',
  8: '□',
  10: '=',
  11: '=',
  13: '∞',
  14: '⩲',
  15: '⩱',
  16: '±',
  17: '∓',
  18: '+-',
  19: '-+',
  22: '⨀',
  32: '⟳',
  36: '↑',
  44: '=∞',
  132: '⇆',
  138: '⊕',
  140: '∆',
  146: 'N',
};

String moveAnnotationChar(Iterable<int> nags) =>
    nags.map((nag) => _nagSymbols[nag] ?? '').join();
