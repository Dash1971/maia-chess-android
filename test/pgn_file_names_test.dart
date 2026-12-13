import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';

void main() {
  setUp(() => PgnFiles.today = () => DateTime(2026, 12, 12, 23, 59));
  tearDown(() => PgnFiles.today = DateTime.now);

  test('one game is named as Lichess names a game PGN: date and players', () {
    const played =
        '[Event "Mobile Maia Game"]\n[Site "Mobile Maia"]\n'
        '[Date "2026.12.11"]\n[White "Player"]\n'
        '[Black "Maia-3 79M (1600)"]\n[Result "*"]\n\n1. e4 *';
    expect(
      PgnFiles.gameFileName(played),
      'mobile-maia_pgn_2026.12.11_Player_vs_Maia-3_79M_(1600).pgn',
    );
  });

  test('a game without a date or players gets today and Anonymous', () {
    for (final pgn in [
      '1. e4 e5 *',
      '[Date "????.??.??"]\n[White "?"]\n[Black ""]\n\n1. e4 *',
    ]) {
      expect(
        PgnFiles.gameFileName(pgn),
        'mobile-maia_pgn_2026.12.12_Anonymous_vs_Anonymous.pgn',
      );
    }
  });

  test('characters a file name cannot hold become _', () {
    const pgn =
        '[Date "2019.02.14"]\n[White "Doe, J. / \\"Jr\\""]\n'
        '[Black "a:b*c?d<e>f|g\\\\h"]\n\n1. e4 *';
    expect(
      PgnFiles.gameFileName(pgn),
      'mobile-maia_pgn_2019.02.14_Doe__J.____Jr__vs_a_b_c_d_e_f_g_h.pgn',
    );
  });

  test('a long player name is cut to 40 characters', () {
    final pgn = '[White "${'x' * 100}"]\n[Black "B"]\n\n1. e4 *';
    expect(
      PgnFiles.gameFileName(pgn),
      'mobile-maia_pgn_2026.12.12_${'x' * 40}_vs_B.pgn',
    );
  });

  test('long Unicode names fit a real filename without splitting characters', () async {
    final directory = await Directory.systemTemp.createTemp('pgn-filename-');
    addTearDown(() => directory.delete(recursive: true));
    for (final character in ['棋', '😀', 'é']) {
      final player = character * 100;
      final name = PgnFiles.gameFileName(
        '[Date "2026.12.13"]\n[White "$player"]\n[Black "$player"]\n\n*',
      );
      expect(utf8.encode(name).length, lessThanOrEqualTo(255));
      expect(utf8.decode(utf8.encode(name)), name);
      expect(name, isNot(contains('\uFFFD')));
      final count = character == '棋'
          ? 33
          : character == '😀'
          ? 25
          : 40;
      expect(
        name,
        'mobile-maia_pgn_2026.12.13_${character * count}_vs_${character * count}.pgn',
      );
      final file = File('${directory.path}/$name');
      await file.writeAsString('*');
      expect(await file.readAsString(), '*');
    }
  });

  test('control characters are removed from filename components', () {
    final name = PgnFiles.gameFileName('[White "A\u0000B\u007fC"]\n\n*');
    expect(name, 'mobile-maia_pgn_2026.12.12_A_B_C_vs_Anonymous.pgn');
  });

  test('a Recent export is named with the export date, as Lichess', () {
    final date = DateTime(2026, 1, 5);
    expect(PgnFiles.exportName(0, 1, date), 'mobile-maia_2026-01-05.pgn');
    expect(
      [for (var i = 0; i < 3; i++) PgnFiles.exportName(i, 3, date)],
      [
        'mobile-maia_2026-01-05_1-of-3.pgn',
        'mobile-maia_2026-01-05_2-of-3.pgn',
        'mobile-maia_2026-01-05_3-of-3.pgn',
      ],
    );
  });
}
