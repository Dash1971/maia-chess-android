// Adapted from Lichess Mobile 6970e8f4b27f82092332677a5444f7b54a60407f.
// GPL-3.0; source and adaptations: ../../UPSTREAM.md.
//
// model/common/speed.dart (Speed.fromTimeIncrement) with
// TimeIncrement.estimatedDuration from model/common/time_increment.dart,
// and the SpeedIcon map from styles/icon_extensions.dart with its glyphs from
// styles/lichess_icons.dart. Labels and JSON picking are left out.
import 'package:flutter/widgets.dart';

/// Represents a lichess rating Speed item
enum Speed {
  ultraBullet,
  bullet,
  blitz,
  rapid,
  classical,
  correspondence;

  /// [time] and [increment] in seconds, as Lichess's TimeIncrement.
  factory fromTimeIncrement(int time, int increment) {
    switch (time + increment * 40) {
      case >= 1 && <= 29:
        return Speed.ultraBullet;
      case >= 30 && <= 179:
        return Speed.bullet;
      case >= 180 && <= 479:
        return Speed.blitz;
      case >= 480 && <= 1499:
        return Speed.rapid;
      case >= 1500 && <= 21599:
        return Speed.classical;
      default:
        return Speed.correspondence;
    }
  }
}

const _kFontFam = 'LichessIcons';

/// Presentation icons for the [Speed] enum, kept out of the model layer.
extension SpeedIcon on Speed {
  IconData get icon => switch (this) {
    .ultraBullet => const IconData(0xe806, fontFamily: _kFontFam),
    .bullet => const IconData(0xe804, fontFamily: _kFontFam),
    .blitz => const IconData(0xe802, fontFamily: _kFontFam),
    .rapid => const IconData(0xe805, fontFamily: _kFontFam),
    .classical => const IconData(0xe803, fontFamily: _kFontFam),
    .correspondence => const IconData(0xe807, fontFamily: _kFontFam),
  };
}
