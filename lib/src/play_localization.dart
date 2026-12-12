part of '../main.dart';

/// Presentation state is persisted using stable codes and migrated from old saves.
enum _PlayMessage {
  chessnutBluetoothUnavailable,
  chessnutPermissionPending,
  boardPermissionSettings,
  boardNoResults,
  chessnutBluetoothDisabled,
  chooseSettings,
  gameRestored,
  reconnectChessnut,
  chessnutConnectionError,
  searchingChessnut,
  connectingChessnut,
  couldNotConnectChessnut,
  chessnutAndroidOnly,
  chessnutIsDisconnected,
  yourMove,
  yourMoveChessnut,
  chessnutReady,
  chessnutStartingPosition,
  takebackCompleteYourMove,
  takebackCompleteThinking,
  restoreLitSquares,
  completeMaiaLitMove,
  illegalChessnutPosition,
  completeYourChessnutMove,
  connectChessnutFirst,
  gameInProgress,
  timeoutInsufficientMaterial,
  whiteOutOfTime,
  blackOutOfTime,
  makeMaiaLitMove,
  checkmateMaiaWins,
  checkmateYouWin,
  drawResult,
  stalemate,
  insufficientMaterial,
  fiftyMoveRule,
  threefoldRepetition,
  seventyFiveMoveRule,
  fivefoldRepetition,
  drawByAgreement,
  youWin,
  maiaWins,
  gameEnded,
  consideringDraw,
  maiaDeclinedDraw,
  couldNotEvaluateDraw,
  youResigned,
  moveTakenBack,
  maiaIsThinking,
  maiaErrorPleaseRetry,
  drillSaved,
  drillPositionUnavailable,
  premoveLimit,
  invalidPosition,
  gameSaveFailed,
  savedPositionRecoveryLimited;

  String text(BuildContext context) => switch (this) {
    _PlayMessage.gameSaveFailed => l10n(context).gameSaveFailed,
    _PlayMessage.savedPositionRecoveryLimited => l10n(
      context,
    ).savedPositionRecoveryLimited,
    _PlayMessage.invalidPosition => l10n(context).invalidPosition,
    _PlayMessage.connectingChessnut => l10n(context).connectingChessnut,
    _PlayMessage.chessnutBluetoothDisabled => l10n(
      context,
    ).chessnutBluetoothDisabled,
    _PlayMessage.chessnutPermissionPending => l10n(
      context,
    ).chessnutPermissionPending,
    _PlayMessage.boardPermissionSettings => l10n(
      context,
    ).boardPermissionSettings,
    _PlayMessage.boardNoResults => l10n(context).boardNoResults,
    _PlayMessage.chessnutBluetoothUnavailable => l10n(
      context,
    ).chessnutBluetoothUnavailable,
    _PlayMessage.chooseSettings => l10n(context).chooseSettings,
    _PlayMessage.gameRestored => l10n(context).gameRestored,
    _PlayMessage.reconnectChessnut => l10n(context).reconnectChessnut,
    _PlayMessage.chessnutConnectionError => l10n(
      context,
    ).chessnutConnectionError,
    _PlayMessage.searchingChessnut => l10n(context).searchingChessnut,
    _PlayMessage.couldNotConnectChessnut => l10n(
      context,
    ).couldNotConnectChessnut,
    _PlayMessage.chessnutAndroidOnly => l10n(context).chessnutAndroidOnly,
    _PlayMessage.chessnutIsDisconnected => l10n(context).chessnutIsDisconnected,
    _PlayMessage.yourMove => l10n(context).yourMove,
    _PlayMessage.yourMoveChessnut => l10n(context).yourMoveChessnut,
    _PlayMessage.chessnutReady => l10n(context).chessnutReady,
    _PlayMessage.chessnutStartingPosition => l10n(
      context,
    ).chessnutStartingPosition,
    _PlayMessage.takebackCompleteYourMove => l10n(
      context,
    ).takebackCompleteYourMove,
    _PlayMessage.takebackCompleteThinking => l10n(
      context,
    ).takebackCompleteThinking,
    _PlayMessage.restoreLitSquares => l10n(context).restoreLitSquares,
    _PlayMessage.completeMaiaLitMove => l10n(context).completeMaiaLitMove,
    _PlayMessage.illegalChessnutPosition => l10n(
      context,
    ).illegalChessnutPosition,
    _PlayMessage.completeYourChessnutMove => l10n(
      context,
    ).completeYourChessnutMove,
    _PlayMessage.connectChessnutFirst => l10n(context).connectChessnutFirst,
    _PlayMessage.gameInProgress => l10n(context).gameInProgress,
    _PlayMessage.timeoutInsufficientMaterial => l10n(
      context,
    ).timeoutInsufficientMaterial,
    _PlayMessage.whiteOutOfTime => l10n(context).whiteOutOfTime,
    _PlayMessage.blackOutOfTime => l10n(context).blackOutOfTime,
    _PlayMessage.makeMaiaLitMove => l10n(context).makeMaiaLitMove,
    _PlayMessage.checkmateMaiaWins => l10n(context).checkmateMaiaWins,
    _PlayMessage.checkmateYouWin => l10n(context).checkmateYouWin,
    _PlayMessage.stalemate =>
      '${l10n(context).stalemate} • ${l10n(context).drawResult}',
    _PlayMessage.insufficientMaterial =>
      '${l10n(context).insufficientMaterial} • ${l10n(context).drawResult}',
    _PlayMessage.fiftyMoveRule =>
      '${l10n(context).fiftyMovesWithoutProgress} • ${l10n(context).drawResult}',
    _PlayMessage.threefoldRepetition =>
      '${l10n(context).threefoldRepetition} • ${l10n(context).drawResult}',
    _PlayMessage.seventyFiveMoveRule =>
      '${l10n(context).seventyFiveMoveRule} • ${l10n(context).drawResult}',
    _PlayMessage.fivefoldRepetition =>
      '${l10n(context).fivefoldRepetition} • ${l10n(context).drawResult}',
    _PlayMessage.drawResult => l10n(context).drawResult,
    _PlayMessage.drawByAgreement => l10n(context).drawByAgreement,
    _PlayMessage.youWin => l10n(context).youWin,
    _PlayMessage.maiaWins => l10n(context).maiaWins,
    _PlayMessage.gameEnded => l10n(context).gameOver,
    _PlayMessage.consideringDraw => l10n(context).consideringDraw,
    _PlayMessage.maiaDeclinedDraw => l10n(context).maiaDeclinedDraw,
    _PlayMessage.couldNotEvaluateDraw => l10n(context).couldNotEvaluateDraw,
    _PlayMessage.youResigned => l10n(context).youResigned,
    _PlayMessage.moveTakenBack => l10n(context).moveTakenBack,
    _PlayMessage.maiaIsThinking => l10n(context).maiaIsThinking,
    _PlayMessage.maiaErrorPleaseRetry => l10n(context).maiaErrorPleaseRetry,
    _PlayMessage.drillSaved => l10n(context).drillSaved,
    _PlayMessage.premoveLimit => l10n(context).premoveLimit,
    _PlayMessage.drillPositionUnavailable => l10n(
      context,
    ).drillPositionUnavailable,
  };

  static _PlayMessage fromPlatformError(String code) => switch (code) {
    'bluetooth_unavailable' => _PlayMessage.chessnutBluetoothUnavailable,
    'permission_pending' ||
    'permission_denied' ||
    'bluetooth_permission_denied' ||
    'permission_revoked' => _PlayMessage.chessnutPermissionPending,
    'permission_denied_permanently' => _PlayMessage.boardPermissionSettings,
    'no_results' => _PlayMessage.boardNoResults,
    'bluetooth_disabled' => _PlayMessage.chessnutBluetoothDisabled,
    _ => _PlayMessage.couldNotConnectChessnut,
  };

  static _PlayMessage? restore(Object? saved) {
    for (final message in values) {
      if (saved == message.name) return message;
    }
    return null;
  }

  static _PlayMessage fromConnection(
    ElectronicBoardConnectionState state,
  ) => switch (state) {
    ElectronicBoardConnectionState.disconnected =>
      _PlayMessage.chessnutIsDisconnected,
    ElectronicBoardConnectionState.scanning ||
    ElectronicBoardConnectionState.choosing => _PlayMessage.searchingChessnut,
    ElectronicBoardConnectionState.connecting ||
    ElectronicBoardConnectionState.connected => _PlayMessage.connectingChessnut,
    ElectronicBoardConnectionState.ready => _PlayMessage.chessnutReady,
    ElectronicBoardConnectionState.error =>
      _PlayMessage.chessnutConnectionError,
  };
}

String localizedTimePreset(
  BuildContext context,
  TimePreset preset,
) => switch (preset) {
  TimePreset.unlimited => l10n(context).unlimited,
  TimePreset.custom => l10n(context).custom,
  _ =>
    '${displayNumber(context, preset.minutes)} + ${displayNumber(context, preset.increment)}',
};

String localizedAnalysisQuality(
  BuildContext context,
  GameAnalysisQuality quality,
) => switch (quality) {
  GameAnalysisQuality.fast => l10n(context).fast,
  GameAnalysisQuality.balanced => l10n(context).balanced,
  GameAnalysisQuality.thorough => l10n(context).thorough,
};

String localizedAnalysisQualityDescription(
  BuildContext context,
  GameAnalysisQuality quality,
) => l10n(context).analysisQualityDetails(
  displayNumber(context, quality.depth),
  quality.moveTimeMs / 1000,
);
