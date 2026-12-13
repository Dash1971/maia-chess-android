import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart' as crypto;
import 'package:dynamic_color/dynamic_color.dart';
import 'package:chessground/chessground.dart' as cg;
import 'package:dartchess/dartchess.dart' as dc;
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart'
    show
        LicenseRegistry,
        LicenseEntryWithLineBreaks,
        mapEquals,
        listEquals,
        ValueListenable,
        visibleForTesting;
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:multistockfish/multistockfish.dart';
import 'package:image_picker/image_picker.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart' as sql;
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sound_effect/sound_effect.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'l10n/app_localizations.dart';
import 'src/brilliant_exchange.dart';
import 'src/lichess/widgets/clock.dart';
import 'src/lichess/widgets/filter.dart';
import 'src/lichess/widgets/move_list.dart';
import 'src/lichess/widgets/settings.dart';
import 'src/lichess/utils/focus_detector.dart';
import 'src/lichess/widgets/pgn_annotations.dart';
import 'src/lichess/widgets/yes_no_dialog.dart';

import 'src/endgame_positions.dart';
export 'src/endgame_positions.dart';

import 'src/lichess/model/common/chess.dart';
import 'src/lichess/model/common/local_game_clock.dart';
import 'src/lichess/model/common/speed.dart';
import 'src/lichess/model/common/node.dart' as nt;
import 'src/lichess/model/common/uci.dart';
import 'src/pgn_parser.dart' as pg;

import 'package:fast_immutable_collections/fast_immutable_collections.dart';

import 'src/standard_chess.dart';
export 'src/lichess/model/common/chess.dart';
export 'src/lichess/model/common/local_game_clock.dart';
export 'src/standard_chess.dart';
import 'src/offline_rules.dart';
export 'src/offline_rules.dart';

part 'src/engine_queue.dart';
part 'src/session_repository.dart';
part 'src/session_history.dart';
part 'src/pgn_files.dart';
part 'src/share.dart';
part 'src/pgn_analysis.dart';

part 'src/maia_queue.dart';
part 'src/sampling_capture.dart';
part 'src/sampling_capture_settings.dart';
part 'src/settings_widgets.dart';
part 'src/adaptive_layout.dart';
part 'src/sampling_report.dart';
part 'src/sampling_report_format.dart';
part 'src/diagnostics.dart';
part 'src/dev_diagnostics.dart';
part 'src/session_types.dart';
part 'src/native_tree.dart';
part 'src/game_clocks.dart';
part 'src/game_controller.dart';
part 'src/endgame_drills.dart';
part 'src/endgame_drill_page.dart';
part 'src/human_timing.dart';
part 'src/premoves.dart';
part 'src/active_session_store.dart';
part 'src/session_model.dart';
part 'src/openings.dart';
part 'src/chessnut.dart';
part 'src/electronic_board.dart';
part 'src/board_connection_session.dart';
part 'src/board_reset.dart';
part 'src/board_flow.dart';
part 'src/game_controller_board.dart';
part 'src/game_controller_commands.dart';
part 'src/game_controller_drills.dart';
part 'src/game_controller_reset.dart';
part 'src/game_presentation.dart';
part 'src/history_navigation.dart';
part 'src/game_feedback.dart';
part 'src/play.dart';
part 'src/play_localization.dart';
part 'src/analysis_board.dart';
part 'src/board_editor.dart';
part 'src/board_scan.dart';
part 'src/review.dart';
part 'src/review_widgets.dart';
part 'src/screen_wake_lock.dart';
part 'src/stockfish.dart';
part 'src/maia.dart';
part 'src/maia_score.dart';
part 'src/maia_play_settings.dart';
part 'src/sampling_help.dart';
part 'src/app_language.dart';
part 'src/app_appearance.dart';
part 'src/board_preferences.dart';
part 'src/board_styles.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Keep Flutter's overlay regions consistent with Android's edge-to-edge layout.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Mobile Maia / Maia-3',
      'Open Brilly Finder',
    ], await rootBundle.loadString('LICENSE'));
    yield LicenseEntryWithLineBreaks([
      'Mobile Maia third-party notices',
    ], await rootBundle.loadString('THIRD_PARTY_NOTICES.md'));
    yield LicenseEntryWithLineBreaks([
      'Lichess Mobile offline code',
      'dartchess',
    ], await rootBundle.loadString('lib/src/lichess/LICENSE'));
  });
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Open Board Scanner',
    ], await rootBundle.loadString('assets/board_scanner/LICENSE.txt'));
    yield LicenseEntryWithLineBreaks([
      'Open Board Scanner model and training disclosures',
    ], await rootBundle.loadString('assets/board_scanner/MODEL-LICENSE.md'));
  });
  LicenseRegistry.addLicense(() async* {
    for (final file in [
      'lila-COPYING.md',
      'chess-art-MIT.txt',
      'chessnut-Apache-2.0.txt',
      'GPL-2.0.txt',
      'AGPL-3.0.txt',
      'CC-BY-4.0.txt',
      'CC-BY-SA-4.0.txt',
      'CC0-1.0.txt',
    ]) {
      yield LicenseEntryWithLineBreaks([
        'Mobile Maia board and piece artwork',
      ], await rootBundle.loadString('third_party/chessground/notices/$file'));
    }
  });
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    unawaited(
      AppDiagnostics.record(
        'flutter-framework',
        details.exception,
        details.stack ?? StackTrace.current,
      ),
    );
  };
  ui.PlatformDispatcher.instance.onError = (error, stackTrace) {
    unawaited(AppDiagnostics.record('unhandled-async', error, stackTrace));
    return true;
  };
  ErrorWidget.builder = (_) => const DiagnosticsErrorScreen();
  // Lichess bootstrap.dart: read settings before the first frame, so theme,
  // language and board never start at the defaults and then change.
  SharedPreferences? preferences;
  try {
    preferences = await SharedPreferences.getInstance();
  } catch (error, stackTrace) {
    unawaited(AppDiagnostics.record('preferences-load', error, stackTrace));
  }
  runApp(MaiaChessApp(preferences: preferences));
  WidgetsBinding.instance.addPostFrameCallback((_) {
    // Opening labels are useful but several taps away. Load them after the
    // first frame instead of making every cold start parse the full TSV asset.
    unawaited(
      OpeningNames.load().catchError((Object error, StackTrace stackTrace) {
        return AppDiagnostics.record('opening-names-load', error, stackTrace);
      }),
    );
  });
  unawaited(AppDiagnostics.recordEvent('app-started'));
}

final maiaRouteObserver = RouteObserver<PageRoute<dynamic>>();

const String? maiaBuildChannel =
    String.fromEnvironment('MOBILE_MAIA_CHANNEL') == ''
    ? appFlavor
    : String.fromEnvironment('MOBILE_MAIA_CHANNEL');

const mobileMaiaAppName = maiaBuildChannel == 'dev'
    ? 'Mobile Maia Preview Dev'
    : maiaBuildChannel == 'preview'
    ? 'Mobile Maia Preview'
    : 'Mobile Maia';

const maiaEngineChannel = MethodChannel('maia_chess/engine');
const maiaProjectUrl = 'https://github.com/CSSLab/maia3';
const lichessMobileProjectUrl = 'https://github.com/lichess-org/mobile';
const openBoardScannerProjectUrl =
    'https://github.com/Dash1971/open-board-scanner';
const lichessChessgroundUrl =
    'https://github.com/lichess-org/flutter-chessground';
const lichessMultistockfishUrl =
    'https://github.com/lichess-org/dart-multistockfish';
const enCroissantProjectUrl =
    'https://github.com/franciscoBSalgueiro/en-croissant';
const openBrillyFinderProjectUrl =
    'https://github.com/Dash1971/open-brilly-finder';
const mobileMaiaSourceUrl = 'https://github.com/Dash1971/maia-chess-android';
const mobileMaiaLicenseUrl = '$mobileMaiaSourceUrl/blob/main/LICENSE';
const maiaPlayEloPreferenceKey = 'maiaPlayEloV1';
const maiaPlaySidePreferenceKey = 'maiaPlaySideV1';
const maiaTimePresetPreferenceKey = 'maiaTimePresetV1';
const maiaCustomMinutesPreferenceKey = 'maiaCustomMinutesV1';
const maiaCustomIncrementPreferenceKey = 'maiaCustomIncrementV1';
const gameAnalysisQualityPreferenceKey = 'gameAnalysisQualityV1';
const secondMaiaEnabledPreferenceKey = 'secondMaiaEnabledV1';
const secondMaiaEloPreferenceKey = 'secondMaiaEloV1';

// Match the Lichess app defaults across live play, Analysis Board, and Game
// Review: magnify touch drags, lift the piece above the pointer, show the
// circular drop target, and retain the 150 ms move animation.
const mobileMaiaInteractiveBoardSettings = cg.ChessboardSettings(
  colorScheme: cg.ChessboardColorScheme.brown,
  pieceAssets: cg.PieceSet.cburnettAssets,
  enableCoordinates: true,
  animationDuration: Duration(milliseconds: 150),
  dragFeedbackScale: 2.0,
  dragFeedbackOffset: Offset(0.0, -1.0),
  dragTargetKind: cg.DragTargetKind.circle,
  enablePremoves: true,
  pieceShiftMethod: cg.PieceShiftMethod.either,
);

bool shouldRequestMaiaReply({
  required bool premovePlayed,
  required bool gameOver,
}) => premovePlayed && !gameOver;

class MaiaChessApp extends StatefulWidget {
  const MaiaChessApp({super.key, required this.preferences});

  /// Loaded before the first frame; null only if the platform store failed,
  /// in which case every setting starts at its default.
  final SharedPreferences? preferences;

  @override
  State<MaiaChessApp> createState() => _MaiaChessAppState();
}

class _MaiaChessAppState extends State<MaiaChessApp>
    with WidgetsBindingObserver {
  Timer? _maiaReleaseTimer;
  late final AppLanguageController _language = AppLanguageController(
    stored: widget.preferences?.get(appLanguagePreferenceKey),
  );
  late final AppAppearanceController _appearance = AppAppearanceController(
    stored: widget.preferences?.get(appAppearancePreferenceKey),
  );
  late final MaiaScoreController _maiaScore = MaiaScoreController(
    stored: widget.preferences?.get(maiaScorePreferenceKey),
  );
  late final BoardPreferencesController _boardPreferences =
      BoardPreferencesController(
        stored: widget.preferences?.get(boardPreferenceKey),
      );
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _language.addListener(_languageChanged);
    _appearance.addListener(_languageChanged);
    unawaited(_appearance.refreshColors());
  }

  void _languageChanged() {
    if (mounted) setState(() {});
  }

  void _setLanguage(String? code) => unawaited(_language.select(code));

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(
        StockfishAnalyzer.instance.close().catchError(
          (Object error, StackTrace stackTrace) =>
              AppDiagnostics.record('stockfish-close', error, stackTrace),
        ),
      );
      _maiaReleaseTimer?.cancel();
      _maiaReleaseTimer = Timer(const Duration(seconds: 30), _releaseMaia);
    } else if (state == AppLifecycleState.resumed) {
      _maiaReleaseTimer?.cancel();
      unawaited(_appearance.refreshColors());
    }
  }

  @override
  void didChangePlatformBrightness() {
    unawaited(_appearance.refreshColors());
  }

  void _releaseMaia() {
    unawaited(
      maiaEngineChannel
          .invokeMethod<void>('release')
          .catchError(
            (Object error, StackTrace stack) =>
                AppDiagnostics.record('maia-close', error, stack),
          ),
    );
  }

  @override
  void didHaveMemoryPressure() {
    _maiaReleaseTimer?.cancel();
    _releaseMaia();
  }

  @override
  void dispose() {
    _maiaReleaseTimer?.cancel();
    _language.removeListener(_languageChanged);
    _language.dispose();
    _appearance.removeListener(_languageChanged);
    _appearance.dispose();
    _boardPreferences.dispose();
    _maiaScore.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaiaScoreScope(
      controller: _maiaScore,
      child: BoardPreferencesScope(
        controller: _boardPreferences,
        child: AppAppearanceSettings(
          controller: _appearance,
          child: MaterialApp(
            title: mobileMaiaAppName,
            locale: _language.selectedCode == null
                ? null
                : Locale(_language.selectedCode!),
            localeListResolutionCallback: resolveAppLocale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            navigatorObservers: [maiaRouteObserver],
            debugShowCheckedModeBanner: false,
            themeMode: _appearance.value.mode,
            theme: appTheme(
              _appearance.value,
              Brightness.light,
              dynamicColors: _appearance.dynamicColors,
            ),
            darkTheme: appTheme(
              _appearance.value,
              Brightness.dark,
              dynamicColors: _appearance.dynamicColors,
            ),
            builder: (context, child) {
              final dark = Theme.of(context).brightness == Brightness.dark;
              return AnnotatedRegion<SystemUiOverlayStyle>(
                key: const ValueKey('app-system-ui-style'),
                value: SystemUiOverlayStyle(
                  statusBarColor: Colors.transparent,
                  statusBarIconBrightness: dark
                      ? Brightness.light
                      : Brightness.dark,
                  statusBarBrightness: dark
                      ? Brightness.dark
                      : Brightness.light,
                  systemNavigationBarColor: Theme.of(context)
                      .scaffoldBackgroundColor,
                  // Android 16 ignores navigationBarColor in edge-to-edge mode.
                  // Our Scaffold paints the safe-area background in both modes;
                  // native NormalTheme explicitly declares navigationBarColor so
                  // Android cannot override our icon brightness from its OS theme.
                  systemNavigationBarContrastEnforced: false,
                  systemNavigationBarIconBrightness: dark
                      ? Brightness.light
                      : Brightness.dark,
                ),
                child: child!,
              );
            },
            home: AppLanguageSettings(
              selectedCode: _language.selectedCode,
              persistenceFailed: _language.persistenceFailed,
              onChanged: _setLanguage,
              child: GamePage(
                recoverScannerOnStartup: true,
                preferences: widget.preferences,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
