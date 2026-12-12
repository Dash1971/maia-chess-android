import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';

void main() {
  test(
    'D68 decodes strict UTF-8 and Windows-1252 without changing PGN text',
    () {
      const utf = '[White "François"]\n\n1. e4 {“café” – €} *';
      expect(PgnFiles.decodeText(Uint8List.fromList(utf8.encode(utf))), utf);
      final legacy = Uint8List.fromList([
        ...ascii.encode('[White "Fran'),
        0xe7,
        ...ascii.encode('ois"]\n\n1. e4 {'),
        0x93,
        ...ascii.encode('caf'),
        0xe9,
        0x94,
        32,
        0x96,
        32,
        0x80,
        ...ascii.encode('} *'),
      ]);
      expect(PgnFiles.decodeText(legacy), utf);
    },
  );

  test('UTF-8 and both UTF-16 BOMs retain supplementary characters', () {
    const text = '[Event "♟ 𝄞"]\n\n1. d4 *';
    expect(
      PgnFiles.decodeText(
        Uint8List.fromList([0xef, 0xbb, 0xbf, ...utf8.encode(text)]),
      ),
      text,
    );
    for (final little in [true, false]) {
      final bytes = BytesBuilder()..add(little ? [0xff, 0xfe] : [0xfe, 0xff]);
      for (final unit in text.codeUnits) {
        bytes.add(little ? [unit & 255, unit >> 8] : [unit >> 8, unit & 255]);
      }
      expect(PgnFiles.decodeText(bytes.takeBytes()), text);
    }
  });

  test('declared malformed encodings and binary controls never fall back', () {
    for (final bytes in [
      [0xef, 0xbb, 0xbf, 0xff],
      [0xff, 0xfe, 1],
      [0xff, 0xfe, 0, 0xd8],
      [0xfe, 0xff, 0xdc, 0],
      [0x81],
      [0x8d],
      [0x9d],
      [0],
      [0x7f],
      [0xc2, 0x85],
    ]) {
      expect(
        () => PgnFiles.decodeText(Uint8List.fromList(bytes)),
        throwsFormatException,
      );
    }
  });

  test('five MiB limit applies before and after decoding', () {
    expect(
      () => PgnFiles.decodeText(Uint8List(5 * 1024 * 1024 + 1)),
      throwsFormatException,
    );
    expect(
      () => PgnFiles.decodeText(
        Uint8List.fromList(List.filled(2 * 1024 * 1024, 0x80)),
      ),
      throwsFormatException,
    );
  });
}
