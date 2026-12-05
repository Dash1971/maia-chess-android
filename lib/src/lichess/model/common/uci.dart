// Maia offline-core copy, adapted from Lichess Mobile d675ab8.
// GPL-3.0; adaptation inventory and upstream source: ../../UPSTREAM.md.

import 'package:dartchess/dartchess.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:maia_chess/src/lichess/model/common/san_move.dart';
import 'package:maia_chess/src/lichess/model/common/node.dart';

part 'uci.freezed.dart';

/// UciCharPair from scalachess
@Freezed(
  map: FreezedMapOptions.none,
  when: FreezedWhenOptions.none,
  copyWith: false,
  fromJson: false,
  toJson: false,
  toStringOverride: false,
)
sealed class const UciCharPair._() with _$UciCharPair {
  const factory(String a, String b) = _UciCharPair;

  factory fromStringId(String id) {
    if (id.length != 2) {
      throw ArgumentError('Invalid id $id');
    }
    return UciCharPair(id[0], id[1]);
  }

  /// Creates a UciCharPair from a UCI move.
  ///
  /// Throws an [ArgumentError] if the move is invalid.
  factory fromUci(String uci) {
    final move = Move.parse(uci);
    if (move == null) {
      throw ArgumentError('Invalid uci $uci');
    }
    return UciCharPair.fromMove(move);
  }

  factory fromMove(Move move) => switch (move) {
    NormalMove(from: final f, to: final t, promotion: final p) => UciCharPair(
      String.fromCharCode(35 + f),
      String.fromCharCode(p != null ? 35 + 64 + 8 * _promotionRoles.indexOf(p) + t.file : 35 + t),
    ),
    DropMove(to: final t, role: final r) => UciCharPair(
      String.fromCharCode(35 + t),
      String.fromCharCode(35 + 64 + 8 * 5 + _dropRoles.indexOf(r)),
    ),
  };

  /// Creates a disambiguated [UciCharPair] for duplicate variations of the same move.
  ///
  /// Nonpositive indices return the base pair. Positive indices use two
  /// non-surrogate BMP code units, preserving the two-unit native path contract.
  /// The capacity exceeds the application's 20,000-node PGN limit.
  factory disambiguated(UciCharPair base, int duplicateIndex) {
    final cleanBase = base.basePair;
    if (duplicateIndex <= 0) return cleanBase;
    RangeError.checkValueInInterval(duplicateIndex, 1, _maxDuplicateIndex, 'duplicateIndex');
    if (cleanBase.a.length != 1 || cleanBase.b.length != 1) {
      throw ArgumentError.value(base, 'base', 'Invalid native move ID');
    }
    final from = cleanBase.a.codeUnitAt(0) - 35;
    final to = cleanBase.b.codeUnitAt(0);
    if (from < 0 || from >= 64 || to > 255) {
      throw ArgumentError.value(base, 'base', 'Invalid native move ID');
    }
    // Maia: upstream's single private-use unit overflows at duplicate 32 and
    // cannot decode duplicate 25. Mixed radix preserves both original bytes.
    final payload = (duplicateIndex - 1) * _basePayloadSize + from * 256 + to;
    return UciCharPair(
      String.fromCharCode(_duplicateOffset + payload ~/ _duplicateRadix),
      String.fromCharCode(_duplicateOffset + payload % _duplicateRadix),
    );
  }

  /// Returns the original move pair without duplicate disambiguation.
  UciCharPair get basePair {
    if (a.length == 1 && b.length == 1) {
      final high = a.codeUnitAt(0) - _duplicateOffset;
      final low = b.codeUnitAt(0) - _duplicateOffset;
      if (high >= 0 && high < _duplicateRadix && low >= 0 && low < _duplicateRadix) {
        final payload = high * _duplicateRadix + low;
        return UciCharPair(
          String.fromCharCode(35 + (payload ~/ 256) % 64),
          String.fromCharCode(payload % 256),
        );
      }
    }
    return this;
  }

  @override
  String toString() => '$a$b';
}

// U+0100..U+D7FF excludes native base IDs and UTF-16 surrogate code units.
const _duplicateOffset = 0x100;
const _duplicateRadix = 0xD700;
const _basePayloadSize = 64 * 256;
const _maxDuplicateIndex = _duplicateRadix * _duplicateRadix ~/ _basePayloadSize;

const _promotionRoles = [Role.queen, Role.rook, Role.bishop, Role.knight, Role.king];

const _dropRoles = [Role.queen, Role.rook, Role.bishop, Role.knight, Role.pawn];

/// Compact representation of a path to a game node made from concatenated
/// UciCharPair strings.
@Freezed(
  map: FreezedMapOptions.none,
  when: FreezedWhenOptions.none,
  copyWith: false,
  fromJson: false,
  toJson: false,
)
sealed class const UciPath._() with _$UciPath {
  const factory(String value) = _UciPath;

  factory fromId(UciCharPair id) => UciPath(id.toString());
  factory fromIds(Iterable<UciCharPair> ids) => UciPath(ids.map((id) => id.toString()).join(''));

  factory fromNodeList(Iterable<Branch> nodeList) {
    final path = StringBuffer();
    for (final node in nodeList) {
      path.write(node.id);
    }
    return UciPath(path.toString());
  }

  factory join(UciPath a, UciPath b) => UciPath(a.value + b.value);

  /// Creates a UciPath from a list of UCI moves.
  ///
  /// Throws an [ArgumentError] if any of the moves is invalid.
  factory fromUciMoves(Iterable<UCIMove> moves) {
    final path = StringBuffer();
    for (final move in moves) {
      path.write(UciCharPair.fromUci(move));
    }
    return UciPath(path.toString());
  }

  static const empty = UciPath('');

  UciPath operator +(UciCharPair id) => UciPath(value + id.toString());

  UciCharPair operator [](int index) {
    assert(index >= 0 && index < size);
    return UciCharPair(value[index * 2], value[index * 2 + 1]);
  }

  bool contains(UciPath other) => value.startsWith(other.value);

  UciPath stripPrefix(UciPath prefix) =>
      contains(prefix) ? UciPath(value.substring(prefix.value.length)) : this;

  UciPath truncate(int maxSize) =>
      size <= maxSize ? this : UciPath(value.substring(0, maxSize * 2));

  int get size => value.length ~/ 2;

  UciCharPair? get head => value.isEmpty ? null : UciCharPair(value[0], value[1]);

  UciCharPair? get last =>
      value.isEmpty ? null : UciCharPair(value[value.length - 2], value[value.length - 1]);

  UciPath get tail => value.isEmpty ? UciPath.empty : UciPath(value.substring(2));

  UciPath get penultimate =>
      value.isEmpty ? UciPath.empty : UciPath(value.substring(0, value.length - 2));

  bool get isEmpty => value.isEmpty;
}
