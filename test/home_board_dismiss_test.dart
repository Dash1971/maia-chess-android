import 'fixtures/view.dart';

import 'package:dartchess/dartchess.dart' as dc;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/l10n/app_localizations.dart';
import 'package:maia_chess/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'board_connection_widget_test.dart' show DiscoveryBoard;
import 'fixtures/electronic_board.dart';
import 'fixtures/home_board_setup.dart';
import 'fixtures/pump_io.dart';
import 'fixtures/widget_actions.dart';

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  expect(target.hitTestable(), findsOneWidget);
  await tester.tapAndSettle(target);
  expect(tester.takeException(), isNull);
}

Finder _key(String key) => find.byKey(ValueKey(key));

void main() {
  for (final size in [
    const Size(390, 844),
    const Size(844, 390),
    const Size(1024, 768),
  ]) {
    for (final (locale, scale) in [
      for (final locale in AppLocalizations.supportedLocales) (locale, 2.0),
      (const Locale('en'), 1.0),
    ]) {
      testWidgets('Home board dismiss: $size $locale $scale', (tester) async {
        setTestView(tester, size);
        final preferredTime = scale == 1
            ? TimePreset.blitzFive
            : TimePreset.custom;
        SharedPreferences.setMockInitialValues({
          maiaTimePresetPreferenceKey: preferredTime.name,
          maiaCustomMinutesPreferenceKey: 7,
          maiaCustomIncrementPreferenceKey: 3,
        });
        final board = DiscoveryBoard();
        addTearDown(board.controller.close);
        final strings = await AppLocalizations.delegate.load(locale);
        const capture = bool.fromEnvironment('CAPTURE_HOME_DISMISS');
        if (capture && locale.languageCode == 'en' && scale == 1) {
          const root = String.fromEnvironment('FLUTTER_ROOT');
          for (final (family, name) in [
            ('Roboto', 'Roboto-Regular.ttf'),
            ('MaterialIcons', 'MaterialIcons-Regular.otf'),
          ]) {
            await (FontLoader(family)..addFont(
                  Future.value(
                    ByteData.sublistView(
                      File('$root/bin/cache/artifacts/material_fonts/$name')
                          .readAsBytesSync(),
                    ),
                  ),
                ))
                .load();
          }
        }
        final boundary = GlobalKey();
        await tester.pumpWidgetAndSettle(
          RepaintBoundary(
            key: boundary,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: appTheme(const AppAppearance(), Brightness.dark),
              locale: locale,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: GamePage(
                electronicBoardTransport: board,
                maiaEvaluator: (_, _) async => Float32List(4352),
              ),
            ),
          ),
        );
        final dismiss = _key('home-board-dismiss');
        final notice = _key('home-board-status');
        final start = _key('home-start-game');
        expect(dismiss, findsNothing);
        await openHomeBoardSetup(tester);
        await _tap(tester, _key('chessnut-connect-button'));
        board.status(BoardKind.squareOff);
        await tester.pumpAndSettle();
        await closeHomeBoardSetup(tester);
        // A connected board needing setup retains its existing safety controls.
        expect(notice, findsOneWidget);
        expect(dismiss, findsNothing);
        await _tap(tester, notice);
        expect(_key('board-confirm-setup'), findsOneWidget);
        await closeHomeBoardSetup(tester);
        board.status(BoardKind.chessnut);
        await tester.pumpAndSettle();
        expect(dismiss, findsNothing);
        board.controller.add(
          ElectronicBoardEvent(
            type: 'position',
            connectionSession: 'session-selected-board',
            position: ChessnutProtocol.pieceMapFromFen(dc.kInitialFEN),
          ),
        );
        await tester.pumpAndSettle();
        expect(notice, findsNothing);
        board.controller.add(
          const ElectronicBoardEvent(
            type: 'status',
            connectionState: ElectronicBoardConnectionState.disconnected,
            boardKind: BoardKind.chessnut,
            connectionSession: 'session-selected-board',
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.widget<FilledButton>(start).onPressed, isNull);
        await tester.ensureVisible(dismiss);
        await tester.pumpAndSettle();
        expect(tester.getSize(dismiss).shortestSide, greaterThanOrEqualTo(48));
        expect(tester.widget<IconButton>(dismiss).tooltip, strings.playInApp);
        Future<void> captureFrame(String phase) async {
          if (!capture || locale.languageCode != 'en' || scale != 1) return;
          await tester.runAsync(() async {
            const directory = String.fromEnvironment(
              'HOME_DISMISS_CAPTURE_DIR',
            );
            Directory(directory).createSync(recursive: true);
            final image =
                await (boundary.currentContext!.findRenderObject()
                        as RenderRepaintBoundary)
                    .toImage();
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            File(
              '$directory/$phase-${size.width.toInt()}-${size.height.toInt()}.png',
            ).writeAsBytesSync(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }

        await captureFrame('disconnected');
        await _tap(tester, dismiss);
        expect(_key('home-board-setup'), findsNothing);
        expect(find.byType(AlertDialog), findsNothing);
        expect(notice, findsNothing);
        expect(dismiss, findsNothing);
        expect(tester.widget<FilledButton>(start).onPressed, isNotNull);
        expect(_key('time-preset-${preferredTime.name}'), findsOneWidget);
        if (preferredTime == TimePreset.custom) {
          final sliders = tester.widgetList<Slider>(find.byType(Slider));
          expect(sliders.map((s) => s.value), containsAll([7.0, 3.0]));
        }
        expect(board.disconnects, 1);
        // Stale Bluetooth events must not re-enable board mode after dismissal.
        board.status(BoardKind.chessnut);
        await tester.pumpAndSettle();
        expect(notice, findsNothing);
        expect(tester.widget<FilledButton>(start).onPressed, isNotNull);
        await captureFrame('on-screen');
        await tester.pumpWidgetAndSettle(const SizedBox());
      });
    }
  }

  testWidgets('dismiss after a finished board game preserves the saved game', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'humanTiming': false,
      maiaTimePresetPreferenceKey: TimePreset.blitzFive.name,
    });
    final directory = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('maia-home-dismiss-store-'),
    ))!;
    final repository = SessionRepository(directory);
    ActiveSessionStore.setTestRepository(repository);
    addTearDown(() async {
      ActiveSessionStore.setTestRepository(null);
      await tester.runAsync(() => directory.delete(recursive: true));
    });
    Future<void> until(bool Function() ready) async {
      final deadline = Stopwatch()..start();
      while (!ready() && deadline.elapsed < const Duration(seconds: 10)) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump(const Duration(milliseconds: 10));
      }
      expect(ready(), isTrue);
    }

    final board = SimulatedElectronicBoard();
    addTearDown(board.close);
    await tester.pumpWidgetAndSettle(
      MaterialApp(
        home: GamePage(
          electronicBoardTransport: board,
          maiaEvaluator: (_, _) async => Float32List(4352),
        ),
      ),
    );
    await until(
      () =>
          tester.widget<FilledButton>(_key('home-start-game')).onPressed !=
          null,
    );
    await openHomeBoardSetup(tester);
    await _tap(tester, _key('chessnut-connect-button'));
    await closeHomeBoardSetup(tester);
    await _tap(tester, _key('home-start-game'));
    await until(
      () =>
          _key('game-actions-menu').evaluate().isNotEmpty &&
          tester.widget<IconButton>(_key('game-actions-menu')).onPressed !=
              null,
    );
    final position = playSan(dc.Chess.initial, 'e4');
    board.position(position.fen);
    await until(() => find.text('e4').evaluate().isNotEmpty);
    await tester.pumpAndSettle();
    await _tap(tester, _key('quick-resign-button'));
    await _tap(tester, find.widgetWithText(FilledButton, 'Resign'));
    expect(_key('game-conclusion-dialog'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await _tap(tester, _key('game-home-button'));
    await until(() => _key('home-start-game').evaluate().isNotEmpty);
    board.status(ElectronicBoardConnectionState.disconnected);
    await tester.pumpAndSettle();
    final before = await pumpIo(tester, repository.recent);
    expect(before, hasLength(1));
    await _tap(tester, _key('home-board-dismiss'));
    final after = await pumpIo(tester, repository.recent);
    expect(after.map((g) => g.id), before.map((g) => g.id));
    expect(after.map((g) => g.data), before.map((g) => g.data));
    expect(_key('home-board-setup'), findsNothing);
    expect(_key('time-preset-blitzFive'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(_key('home-start-game')).onPressed,
      isNotNull,
    );
    await tester.pumpWidgetAndSettle(const SizedBox());
  });
}
