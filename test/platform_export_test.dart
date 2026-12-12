import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/l10n/app_localizations.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/platform_plugins.dart';

void main() {
  for (final share in [false, true]) {
    for (final readable in [false, true]) {
      testWidgets(
        'sampling ${share ? 'share' : 'save'} ${readable ? 'HTML' : 'JSONL'} uses the plugin and keeps captured data',
        (tester) async {
          SharedPreferences.setMockInitialValues({});
          final dir = Directory.systemTemp.createTempSync(
            'maia-platform-export-',
          );
          final store = (await tester.runAsync(
            () async => SamplingCapture(directory: dir, metadata: const {}),
          ))!;
          addTearDown(() {
            store.dispose();
            if (dir.existsSync()) dir.deleteSync(recursive: true);
          });
          await tester.runAsync(() async {
            await store.setEnabled(true);
            final fen = AnalysisSession.start().positions.single;
            store
                .begin(
                  gameId: SamplingCapture.newId(),
                  generation: 0,
                  ply: 0,
                  fen: fen,
                  positions: [fen],
                  prefix: [],
                  history: false,
                  elo: 1500,
                  tokens: Float32List(6208),
                  backend: 'CPU',
                )!
                .finish('timeout');
            await store.flush();
          });
          final actions = <MethodCall>[];
          installPlatformActions((call) async {
            actions.add(call);
            return true;
          });
          await tester.pumpWidget(
            MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const Scaffold(body: SizedBox()),
            ),
          );
          final context = tester.element(find.byType(Scaffold));
          await tester.runAsync(
            () => store.saveDocument(
              context: context,
              share: share,
              readable: readable,
              text: samplingReportText(AppLocalizations.of(context)!),
            ),
          );
          expect(actions, hasLength(1));
          final action = actions.single;
          expect(action.method, share ? 'share' : 'saveFileFromStream');
          final args = action.arguments as Map;
          final content = utf8.decode(args['bytes'] as List<int>);
          if (readable) {
            expect(content.toLowerCase(), contains('<!doctype html>'));
          } else {
            expect(jsonDecode(content.split('\n').first)['type'], 'manifest');
          }
          if (!share) {
            expect(
              args['fileName'],
              'mobile-maia-sampling.${readable ? 'html' : 'jsonl'}',
            );
            expect(
              args['mimeType'],
              readable ? 'text/html' : 'application/x-ndjson',
            );
          }
          expect(store.records, 1);
          expect(store.failed, isFalse);
          expect(File('${dir.path}/export.jsonl').existsSync(), isFalse);
          expect(File('${dir.path}/report.html').existsSync(), isFalse);
        },
      );
    }
  }
}
