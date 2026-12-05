part of '../main.dart';

enum PlayerSide { white, black, random }

enum TimePreset {
  unlimited,
  bullet,
  bulletTwo,
  blitzThree,
  blitz,
  blitzFiveZero,
  blitzFive,
  rapid,
  rapidFive,
  classical,
  classicalThirty,
  classicalThirtyTwenty,
  custom,
}

extension TimePresetDetails on TimePreset {
  String get label => switch (this) {
    TimePreset.unlimited => 'Unlimited',
    TimePreset.bullet => '1 + 0',
    TimePreset.bulletTwo => '2 + 1',
    TimePreset.blitzThree => '3 + 0',
    TimePreset.blitz => '3 + 2',
    TimePreset.blitzFiveZero => '5 + 0',
    TimePreset.blitzFive => '5 + 3',
    TimePreset.rapid => '10 + 0',
    TimePreset.rapidFive => '10 + 5',
    TimePreset.classical => '15 + 10',
    TimePreset.classicalThirty => '30 + 0',
    TimePreset.classicalThirtyTwenty => '30 + 20',
    TimePreset.custom => 'Custom',
  };

  int get minutes => switch (this) {
    TimePreset.bullet => 1,
    TimePreset.bulletTwo => 2,
    TimePreset.blitzThree => 3,
    TimePreset.blitz => 3,
    TimePreset.blitzFiveZero => 5,
    TimePreset.blitzFive => 5,
    TimePreset.rapid => 10,
    TimePreset.rapidFive => 10,
    TimePreset.classical => 15,
    TimePreset.classicalThirty => 30,
    TimePreset.classicalThirtyTwenty => 30,
    _ => 0,
  };

  int get increment => switch (this) {
    TimePreset.bulletTwo => 1,
    TimePreset.blitz => 2,
    TimePreset.blitzFive => 3,
    TimePreset.rapidFive => 5,
    TimePreset.classical => 10,
    TimePreset.classicalThirtyTwenty => 20,
    _ => 0,
  };
}

const maiaDrawEndgamePhaseLimit = 8;
const maiaDrawAcceptanceCentipawns = 30;

/// A deterministic material-phase measure for draw offers.
///
/// Queens count 4, rooks 2, and bishops/knights 1 across both sides.
/// Kings and pawns do not contribute. The initial position has phase 24.
int maiaMaterialPhase(String fen) {
  final board = fen.split(RegExp(r'\s+')).first;
  var phase = 0;
  for (final piece in board.codeUnits) {
    phase += switch (piece) {
      81 || 113 => 4, // Q/q
      82 || 114 => 2, // R/r
      66 || 98 || 78 || 110 => 1, // B/b/N/n
      _ => 0,
    };
  }
  return phase;
}

bool isMaiaDrawOfferEndgame(String fen) =>
    maiaMaterialPhase(fen) <= maiaDrawEndgamePhaseLimit;

bool shouldMaiaAcceptDraw({
  required String fen,
  required bool maiaIsWhite,
  required int whiteEvaluation,
  int? whiteMate,
}) {
  if (!isMaiaDrawOfferEndgame(fen)) return false;
  if (whiteMate != null) {
    final maiaMate = maiaIsWhite ? whiteMate : -whiteMate;
    return maiaMate < 0;
  }
  final maiaEvaluation = maiaIsWhite ? whiteEvaluation : -whiteEvaluation;
  return maiaEvaluation <= maiaDrawAcceptanceCentipawns;
}
