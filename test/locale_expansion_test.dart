import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/l10n/app_localizations.dart';
import 'package:maia_chess/main.dart';

void main() {
  test(
    'Brazilian Portuguese zero and one counts use natural agreement',
    () async {
      final strings = await AppLocalizations.delegate.load(const Locale('pt'));
      for (final (count, pawn, selected) in [
        (0, 'peões', 'selecionadas'),
        (1, 'peão', 'selecionada'),
        (2, 'peões', 'selecionadas'),
      ]) {
        expect(strings.materialPawn(count), '$count $pawn');
        expect(strings.recentSelectedCount(count), '$count $selected');
      }
    },
  );

  test('Hindi zero counts do not use singular pawn wording', () async {
    final strings = await AppLocalizations.delegate.load(const Locale('hi'));
    for (final (count, pawn) in [(0, 'प्यादे'), (1, 'प्यादा'), (2, 'प्यादे')]) {
      expect(strings.materialPawn(count), '$count $pawn');
      expect(strings.recentSelectedCount(count), 'चुने गए खेल: $count');
    }
  });

  for (final (code, games, duplicates) in [
    (
      'pt',
      ['partidas importadas', 'partida importada', 'partidas importadas'],
      ['duplicatas ignoradas', 'duplicata ignorada', 'duplicatas ignoradas'],
    ),
    (
      'hi',
      ['बाज़ियाँ आयात हुईं', 'बाज़ी आयात हुई', 'बाज़ियाँ आयात हुईं'],
      ['डुप्लिकेट छोड़े गए', 'डुप्लिकेट छोड़ा गया', 'डुप्लिकेट छोड़े गए'],
    ),
  ]) {
    test('$code import counts handle zero added games and no duplicates', () async {
      final strings = await AppLocalizations.delegate.load(Locale(code));
      for (var count = 0; count <= 2; count++) {
        // An all-duplicate import adds zero games; a new collection skips none.
        expect(
          strings.pgnCollectionImportSummary(count, 0),
          '$count ${games[count]} · 0 ${duplicates[0]}',
        );
        expect(
          strings.pgnCollectionImportSummary(0, count),
          '0 ${games[0]} · $count ${duplicates[count]}',
        );
      }
      expect(
        strings.pgnCollectionImported(0),
        code == 'pt'
            ? '0 partidas adicionadas às partidas recentes.'
            : 'हाल के खेलों में 0 खेल जोड़े गए।',
      );
      expect(
        strings.pgnCollectionImported(1),
        code == 'pt'
            ? '1 partida adicionada às partidas recentes.'
            : 'हाल के खेलों में 1 खेल जोड़ा गया।',
      );
      expect(
        strings.pgnCollectionImported(2),
        code == 'pt'
            ? '2 partidas adicionadas às partidas recentes.'
            : 'हाल के खेलों में 2 खेल जोड़े गए।',
      );
    });
  }

  test(
    'Russian counts select one, few and many across teen boundaries',
    () async {
      final strings = await AppLocalizations.delegate.load(const Locale('ru'));
      for (final (count, pawn, game, selected) in [
        (0, 'пешек', 'сохранённых партий', 'Выбрано 0 партий'),
        (1, 'пешка', 'сохранённую партию', 'Выбрана 1 партия'),
        (2, 'пешки', 'сохранённые партии', 'Выбраны 2 партии'),
        (5, 'пешек', 'сохранённых партий', 'Выбрано 5 партий'),
        (11, 'пешек', 'сохранённых партий', 'Выбрано 11 партий'),
        (21, 'пешка', 'сохранённую партию', 'Выбрана 21 партия'),
        (22, 'пешки', 'сохранённые партии', 'Выбраны 22 партии'),
        (25, 'пешек', 'сохранённых партий', 'Выбрано 25 партий'),
        (111, 'пешек', 'сохранённых партий', 'Выбрано 111 партий'),
      ]) {
        expect(strings.materialPawn(count), '$count $pawn');
        expect(strings.recentDeleteTitle(count), 'Удалить $count $game?');
        expect(strings.recentSelectedCount(count), selected);
      }
    },
  );

  for (final (code, decimal) in [
    ('de', '0,95'),
    ('fr', '0,95'),
    ('ru', '0,95'),
    ('hi', '0.95'),
    ('pt', '0,95'),
  ]) {
    testWidgets('$code displays locale decimals and ungrouped chess ratings', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(code),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Builder(
            builder: (context) => Text(
              '${displayNumber(context, 0.95, decimalDigits: 2)} / '
              '${displayNumber(context, 1500)}',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('$decimal / 1500'), findsOneWidget);
    });
  }
}
