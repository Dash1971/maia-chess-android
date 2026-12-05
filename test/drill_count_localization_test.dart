import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/l10n/app_localizations.dart';

void main() {
  test(
    'analysis time limits inflect singular seconds in English and Spanish',
    () async {
      for (final (code, one, many) in [
        ('en', '1 second per', '2 seconds per'),
        ('es', '1 segundo por', '2 segundos por'),
      ]) {
        final strings = await AppLocalizations.delegate.load(Locale(code));
        expect(strings.analysisQualityDetails('12', 1.0, 1.0), contains(one));
        expect(strings.analysisQualityDetails('12', 2, 3), contains(many));
        expect(
          strings.analysisQualityDetails('12', 1.5, 3),
          contains(code == 'en' ? '1.5 seconds per' : '1,5 segundos por'),
        );
      }
      final german = await AppLocalizations.delegate.load(const Locale('de'));
      expect(german.analysisQualityDetails('12', 0.5, 3), contains('0,5 s'));
      for (final (code, duration) in [
        ('en', '30\u00a0s'),
        ('de', '30\u00a0s'),
        ('fr', '30\u00a0s'),
        ('es', '30\u00a0s'),
        ('pt', '30\u00a0s'),
        ('ru', '30\u00a0с'),
        ('hi', '30\u00a0सेकंड'),
        ('zh', '30\u00a0秒'),
        ('ja', '30秒'),
        ('ko', '30초'),
      ]) {
        final strings = await AppLocalizations.delegate.load(Locale(code));
        expect(strings.drillClockSummary, contains(duration));
      }
    },
  );

  for (final (code, singular, plural) in [
    ('pt', 'lance', 'lances'),
    ('hi', 'चाल', 'चालें'),
  ]) {
    test('$code drill counts use plural for a fresh zero-move drill', () async {
      final strings = await AppLocalizations.delegate.load(Locale(code));
      expect(strings.drillMoveCount(0), '0 $plural');
      expect(strings.drillMoveCount(1), '1 $singular');
      expect(strings.drillMoveCount(2), '2 $plural');
    });
  }
}
