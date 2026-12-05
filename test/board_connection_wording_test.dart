import 'fixtures/view.dart';

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/l10n/app_localizations.dart';
import 'package:maia_chess/main.dart';

import 'board_connection_widget_test.dart' show DiscoveryBoard;
import 'fixtures/immediate_maia_preferences.dart';
import 'fixtures/home_board_setup.dart';

class FailingDiscoveryBoard extends DiscoveryBoard {
  Object? failure;
  Object? startFailure;
  Completer<void>? permission;

  @override
  Future<void> startBoardGame(String player, String session) async {
    await super.startBoardGame(player, session);
    if (startFailure case final error?) throw error;
  }

  @override
  Future<void> discoverBoards() async {
    if (permission case final pending?) await pending.future;
    if (failure case final error?) throw error;
    await super.discoverBoards();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FailingDiscoveryBoard board;
  final settingsCalls = <String>[];
  var settingsFail = false;
  const settingsChannel = MethodChannel('maia_chess/chessnut');
  setUp(() {
    setImmediateMaiaPreferences({});
    board = FailingDiscoveryBoard();
    settingsCalls.clear();
    settingsFail = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(settingsChannel, (call) async {
          settingsCalls.add(call.method);
          if (settingsFail) {
            throw PlatformException(code: 'settings_unavailable');
          }
          return null;
        });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, (_) async => null);
  });
  tearDown(() async {
    if (board.permission case final pending? when !pending.isCompleted) {
      pending.complete();
    }
    await board.controller.close();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(maiaEngineChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(settingsChannel, null);
  });

  Future<void> mount(
    WidgetTester tester,
    Locale locale, {
    bool compact = true,
  }) async {
    setTestView(
      tester,
      compact ? const Size(320, 640) : const Size(1000, 1600),
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(compact ? 2 : 1)),
          child: child!,
        ),
        home: GamePage(
          electronicBoardTransport: board,
          maiaEvaluator: (_, _) async => Float32List(4352),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await openHomeBoardSetup(tester);
    final toggle = find.byKey(const ValueKey('chessnut-connect-button'));
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
  }

  Future<void> dispose(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  }

  for (final locale in AppLocalizations.supportedLocales) {
    for (final failure in [
      'permission_pending',
      'permission_denied',
      'permission_denied_permanently',
      'bluetooth_disabled',
      'no_results',
      'plugin',
    ]) {
      testWidgets(
        '${locale.languageCode} $failure recovery is board-neutral at 200% text',
        (tester) async {
          board.failure = failure == 'plugin'
              ? MissingPluginException()
              : PlatformException(code: failure);
          await mount(tester, locale);
          final strings = await AppLocalizations.delegate.load(locale);
          final message = switch (failure) {
            'permission_pending' ||
            'permission_denied' => strings.chessnutPermissionPending,
            'permission_denied_permanently' => strings.boardPermissionSettings,
            'bluetooth_disabled' => strings.chessnutBluetoothDisabled,
            'no_results' => strings.boardNoResults,
            _ => strings.chessnutAndroidOnly,
          };
          expect(message, isNot(contains('Chessnut')));
          expect(message, isNot(contains('Pegasus')));
          final status = find.byKey(const ValueKey('chessnut-setup-status'));
          await tester.ensureVisible(status);
          await tester.pumpAndSettle();
          expect(
            find.descendant(of: status, matching: find.text(message)),
            findsOneWidget,
          );
          if (failure != 'plugin') {
            // Native status can arrive after its failed method completion.
            for (final code in [failure, null]) {
              board.controller.add(
                ElectronicBoardEvent(
                  type: 'status',
                  connectionState: ElectronicBoardConnectionState.error,
                  errorCode: code,
                ),
              );
              await tester.pumpAndSettle();
              expect(
                find.descendant(of: status, matching: find.text(message)),
                findsOneWidget,
              );
            }
          }
          final settings = find.byKey(const ValueKey('board-open-settings'));
          if (failure.startsWith('permission_')) {
            await tester.ensureVisible(settings);
            await tester.tap(settings);
            await tester.pumpAndSettle();
            expect(settingsCalls, ['openAppSettings']);
            settingsFail = true;
            await tester.tap(settings);
            await tester.pumpAndSettle();
            expect(find.text(strings.openSettingsFailed), findsOneWidget);
          } else {
            expect(settings, findsNothing);
          }
          expect(tester.takeException(), isNull);
          await dispose(tester);
        },
      );
    }

    testWidgets(
      '${locale.languageCode} Grand Kingdom supported labels and status are board-neutral',
      (tester) async {
        await mount(tester, locale, compact: false);
        board.status(BoardKind.squareOff);
        await tester.pumpAndSettle();
        final supported = await AppLocalizations.delegate.load(locale);
        expect(find.text(supported.electronicBoard), findsWidgets);
        final qualifier = RegExp(switch (locale.languageCode) {
          'ja' => '試験',
          'zh' => '实验',
          'ko' => '실험',
          'hi' => 'प्रायोगिक',
          'ru' => 'эксперимент',
          'fr' => 'expériment',
          _ => 'experiment',
        }, caseSensitive: false);
        for (final label in [
          supported.electronicBoard,
          supported.boardMotorRecovery,
        ]) {
          expect(qualifier.hasMatch(label), isFalse);
        }
        expect(
          tester
              .widgetList<Text>(find.byType(Text))
              .map((t) => t.data)
              .whereType<String>()
              .any(qualifier.hasMatch),
          isFalse,
        );
        expect(
          find.byKey(const ValueKey('board-confirm-setup')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('board-confirm-setup')));
        await tester.pumpAndSettle();
        final strings = await AppLocalizations.delegate.load(locale);
        await closeHomeBoardSetup(tester);
        await tester.tap(find.widgetWithText(FilledButton, strings.play));
        await tester.pumpAndSettle();
        final button = tester.widget<IconButton>(
          find.byKey(const ValueKey('chessnut-status-button')),
        );
        expect(button.tooltip, strings.chessnutStatus);
        expect(button.tooltip, isNot(contains('Chessnut')));
        expect(board.starts, ['white']);
        expect(board.motorMoves, isEmpty);
        expect(tester.takeException(), isNull);
        await dispose(tester);
      },
    );
  }

  testWidgets('motor recovery stays visible after a coded permission failure', (
    tester,
  ) async {
    board.startFailure = PlatformException(code: 'permission_revoked');
    await mount(tester, const Locale('en'), compact: false);
    board.status(BoardKind.squareOff);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('board-confirm-setup')));
    await tester.pumpAndSettle();
    await closeHomeBoardSetup(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Play'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('chessnut-status-button')));
    await tester.pumpAndSettle();
    final strings = await AppLocalizations.delegate.load(const Locale('en'));
    expect(find.text(strings.boardMotorRecovery), findsOneWidget);
    expect(find.text(strings.chessnutPermissionPending), findsNothing);
    expect(tester.takeException(), isNull);
    await dispose(tester);
  });

  testWidgets(
    'a long permission prompt has a handled timeout and late denial',
    (tester) async {
      board.permission = Completer<void>();
      await mount(tester, const Locale('en'));
      await tester.pump(const Duration(seconds: 15));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      board.failure = PlatformException(code: 'permission_denied');
      board.permission!.complete();
      board.controller.add(
        const ElectronicBoardEvent(
          type: 'status',
          connectionState: ElectronicBoardConnectionState.error,
          errorCode: 'permission_denied',
        ),
      );
      await tester.pumpAndSettle();
      final strings = await AppLocalizations.delegate.load(const Locale('en'));
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('chessnut-setup-status')),
          matching: find.text(strings.chessnutPermissionPending),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await dispose(tester);
    },
  );
}
