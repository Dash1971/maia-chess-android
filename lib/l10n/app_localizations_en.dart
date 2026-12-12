// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get about => 'About';

  @override
  String get analysisBoard => 'Analysis Board';

  @override
  String get back => 'Back';

  @override
  String get black => 'Black';

  @override
  String get cancelPremoves => 'Cancel premoves';

  @override
  String get disconnect => 'Disconnect';

  @override
  String get engineSettings => 'Engine settings';

  @override
  String get gameReady => 'Game ready';

  @override
  String get gameSettings => 'Game settings';

  @override
  String get home => 'Home';

  @override
  String get random => 'Random';

  @override
  String get recentGames => 'Recent games';

  @override
  String get resign => 'Resign';

  @override
  String get settings => 'Settings';

  @override
  String get timeControl => 'Time control';

  @override
  String get white => 'White';

  @override
  String get unlimited => 'Unlimited';

  @override
  String get custom => 'Custom';

  @override
  String get seconds => 'seconds';

  @override
  String get yourSide => 'Side';

  @override
  String get you => 'You';

  @override
  String get systemDefault => 'System default';

  @override
  String get language => 'Language';

  @override
  String get increment => 'Increment';

  @override
  String get gameSounds => 'Game sounds';

  @override
  String get movesCapturesErrorsAndGameEnd =>
      'Moves, captures, errors, and game end';

  @override
  String get hapticFeedback => 'Touch feedback';

  @override
  String get touchFeedbackForMovesChecksErrorsAndGameEnd =>
      'Touch feedback for moves, checks, errors, and game end';

  @override
  String get premoves => 'Premoves';

  @override
  String get queueAMoveWhileMaiaIsThinking =>
      'Queue a move while Maia is thinking';

  @override
  String get oneHundredMsPremovePenalty => '100 ms premove penalty';

  @override
  String get use01SecondsPerPremoveInTimedGames =>
      'Use 0.1 seconds per premove in timed games';

  @override
  String get allowMultiplePremoves => 'Allow multiple premoves';

  @override
  String get queueASequenceAnIllegalMoveCancelsTheRest =>
      'Queue a sequence; an illegal move cancels the rest';

  @override
  String get humanMoveTiming => 'Human move timing';

  @override
  String get variableNaturalPausesBeforeMaiaMoves =>
      'Variable natural pauses before Maia moves';

  @override
  String get aboutTemperatureAndTopP => 'About Temperature and Top-P';

  @override
  String get temperature => 'Temperature';

  @override
  String get topP => 'Top-P';

  @override
  String get maxOpeningVariety => 'Max variety in opening';

  @override
  String get maxOpeningVarietyHelp =>
      'On by default. Uses Temperature and Top-P 1.0 / 1.0 for the first five moves by each side, then your configured settings from move 6. This keeps broad opening choices while allowing you to trim low-probability moves later. It follows the position’s move number, including when resuming or continuing a game.\n\nNot needed at 1.0 / 1.0: the switch is off and unavailable because those settings already give full variety throughout.';

  @override
  String get addSecondMaiaEngine => 'Add second Maia engine';

  @override
  String get compareAnotherMaiaRatingInAnalysisAndReview =>
      'Compare another Maia rating in analysis and review';

  @override
  String get gameAnalysisQuality => 'Game analysis quality';

  @override
  String get resetSettingsDefaults => 'Reset settings to default';

  @override
  String get boardSounds => 'Board sounds';

  @override
  String get beepForCheckCheckmateAndCompletedIllegalMoves =>
      'Beep for check, checkmate, and completed illegal moves.';

  @override
  String get copyDiagnostics => 'Copy diagnostics';

  @override
  String get newGame => 'New game';

  @override
  String get shareAndExport => 'Share and export';

  @override
  String get savePgnFile => 'Save PGN file';

  @override
  String get sharePgn => 'Share PGN';

  @override
  String get copyPgn => 'Copy PGN';

  @override
  String get copyFen => 'Copy FEN';

  @override
  String get maiaErrorRetry => 'Maia error. Retry';

  @override
  String get maiaErrorPleaseRetry => 'Maia error. Please retry.';

  @override
  String get retry => 'Retry';

  @override
  String get maiaIsThinking => 'Maia is thinking…';

  @override
  String get history => 'HISTORY';

  @override
  String get start => 'START';

  @override
  String get chessnutStatus => 'Board status';

  @override
  String get leaveCurrentGame => 'Leave current game?';

  @override
  String get cancel => 'Cancel';

  @override
  String get continueAction => 'Continue';

  @override
  String get yourCompletedGameWillRemainInRecentGames =>
      'Your completed game will remain in Recent Games.';

  @override
  String get thisGameWillBePermanentlyErased =>
      'This game will be permanently erased.';

  @override
  String get reset => 'Reset';

  @override
  String get flipBoard => 'Flip board';

  @override
  String get offerDraw => 'Offer draw';

  @override
  String get takeBackMove => 'Takeback';

  @override
  String get whiteIsVictorious => 'White is victorious';

  @override
  String get blackIsVictorious => 'Black is victorious';

  @override
  String get theGameIsADraw => 'The game is a draw';

  @override
  String get rematch => 'Rematch';

  @override
  String get fast => 'Fast';

  @override
  String get balanced => 'Balanced';

  @override
  String get thorough => 'Thorough';

  @override
  String get continueFromHere => 'Continue from here';

  @override
  String get load => 'Load';

  @override
  String get done => 'Done';

  @override
  String get whiteToMove => 'White to move';

  @override
  String get blackToMove => 'Black to move';

  @override
  String get castlingRights => 'Castling rights';

  @override
  String get whiteKingside => 'White kingside';

  @override
  String get whiteQueenside => 'White queenside';

  @override
  String get blackKingside => 'Black kingside';

  @override
  String get blackQueenside => 'Black queenside';

  @override
  String get enPassantTarget => 'En-passant target';

  @override
  String get startingPosition => 'Starting position';

  @override
  String get clearBoard => 'Clear board';

  @override
  String get loadFen => 'Load a position from FEN';

  @override
  String get openPgnFile => 'Open PGN file';

  @override
  String get clearMoves => 'Clear moves';

  @override
  String get boardEditor => 'Board Editor';

  @override
  String get endPosition => 'end position';

  @override
  String get turnEngineOff => 'Turn engine off';

  @override
  String get turnEngineOn => 'Turn engine on';

  @override
  String get moves => 'Move list';

  @override
  String get computerAnalysis => 'Computer analysis';

  @override
  String get backToGame => 'Back to game';

  @override
  String get expandVariations => 'Expand variations';

  @override
  String get collapseVariations => 'Collapse variations';

  @override
  String get promoteVariation => 'Promote variation';

  @override
  String get mainLine => 'main line';

  @override
  String get makeMainLine => 'Make main line';

  @override
  String get deleteFromHere => 'Delete from here';

  @override
  String get analyzing => 'Analyzing…';

  @override
  String get noLegalMoves => 'No legal moves';

  @override
  String get unavailable => 'Unavailable';

  @override
  String get analysisFailed => 'Analysis failed. Please retry.';

  @override
  String get analysisStopped => 'Computer analysis stopped.';

  @override
  String get classifyingMoves => 'Classifying moves…';

  @override
  String get graphReadyClassifying => 'Graph ready · classifying moves…';

  @override
  String get stopAnalysis => 'Stop';

  @override
  String get runAnalysis => 'Run computer analysis';

  @override
  String get analysisExplanation =>
      'Run computer analysis to generate the evaluation graph and White/Black accuracy.';

  @override
  String get pgnCopied => 'PGN copied';

  @override
  String get rawProbabilitiesExplanation =>
      'Raw model probabilities normalized across every legal move. Temperature and Top-P are not applied.';

  @override
  String get showRawProbabilities => 'Show full raw model probabilities';

  @override
  String get pasteFen => 'Paste the FEN text here';

  @override
  String get pastePgn => 'Paste the PGN text here';

  @override
  String get invalidPosition => 'Invalid position. Check the board and FEN.';

  @override
  String get pgnLoadFailed =>
      'Could not load the PGN game. Check the file or pasted text.';

  @override
  String get goToNext => 'Next';

  @override
  String tapForNext(String label) {
    return '$label · tap for next';
  }

  @override
  String get notEnoughMoves => 'Not enough moves';

  @override
  String get accuracy => 'Accuracy';

  @override
  String get analysisGraph => 'Computer analysis graph';

  @override
  String maiaMoveProbabilities(int elo) {
    return 'Maia $elo move probabilities';
  }

  @override
  String otherProbability(String probability) {
    return 'Other $probability';
  }

  @override
  String otherLegalProbability(String probability) {
    return 'other legal moves $probability';
  }

  @override
  String maiaProbabilitySemantics(String title, String moves) {
    return '$title. $moves.';
  }

  @override
  String analysisProgress(int completed, int total) {
    return 'Analyzing $completed of $total positions…';
  }

  @override
  String graphPosition(int position, int total, String score) {
    return 'Position $position of $total  ·  $score';
  }

  @override
  String positionNumber(int position) {
    return 'Position $position';
  }

  @override
  String classificationCount(int count, String side, String classification) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $side $classification moves',
      one: '$count $side $classification move',
    );
    return '$_temp0';
  }

  @override
  String get classificationBrilliant => 'Brilliant';

  @override
  String get classificationGood => 'Good';

  @override
  String get classificationInteresting => 'Interesting';

  @override
  String get classificationDubious => 'Dubious';

  @override
  String get classificationMistake => 'Mistake';

  @override
  String get classificationBlunder => 'Blunder';

  @override
  String get gameReview => 'Game review';

  @override
  String materialPawn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pawns',
      one: '$count pawn',
    );
    return '$_temp0';
  }

  @override
  String materialKnight(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count knights',
      one: '$count knight',
    );
    return '$_temp0';
  }

  @override
  String materialBishop(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bishops',
      one: '$count bishop',
    );
    return '$_temp0';
  }

  @override
  String materialRook(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rooks',
      one: '$count rook',
    );
    return '$_temp0';
  }

  @override
  String materialQueen(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count queens',
      one: '$count queen',
    );
    return '$_temp0';
  }

  @override
  String materialAdvantage(String score) {
    return '$score material advantage';
  }

  @override
  String materialDescription(String side, String description) {
    return '$side material difference: $description';
  }

  @override
  String get previousMove => 'Previous move';

  @override
  String get nextMove => 'Next move';

  @override
  String get beginning => 'beginning';

  @override
  String get latestPosition => 'latest position';

  @override
  String holdForDestination(String destination) {
    return 'Hold for $destination';
  }

  @override
  String get phaseOpening => 'Opening';

  @override
  String get phaseMiddlegame => 'Middlegame';

  @override
  String get phaseEndgame => 'Endgame';

  @override
  String get pieceQueen => 'Queen';

  @override
  String get pieceRook => 'Rook';

  @override
  String get pieceBishop => 'Bishop';

  @override
  String get pieceKnight => 'Knight';

  @override
  String get recentIncomplete => 'Unfinished';

  @override
  String get recentCompleted => 'Completed';

  @override
  String get recentDeleteFailed =>
      'Could not delete saved games. Please try again.';

  @override
  String get recentOpenFailed => 'Could not open saved game. Please try again.';

  @override
  String recentDeleteTitle(num count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $countString games?',
      one: 'Delete saved game?',
    );
    return '$_temp0';
  }

  @override
  String recentDeleteWarning(num count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'These $countString saved games will be permanently deleted.',
      one: 'This saved game will be permanently deleted.',
    );
    return '$_temp0';
  }

  @override
  String get deleteAction => 'Delete';

  @override
  String get recentUpdating => 'Updating saved games';

  @override
  String get recentClearSelection => 'Clear selection';

  @override
  String get recentSelectAll => 'Select all games';

  @override
  String get recentSelectGames => 'Select games';

  @override
  String get recentDeleteAll => 'Delete all games';

  @override
  String recentSelectedCount(num count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString selected';
  }

  @override
  String get recentLoadFailed =>
      'Could not load saved games. Please try again.';

  @override
  String get recentEmpty =>
      'Completed games and incomplete games saved from Home will appear here.';

  @override
  String get diagnosticsScreenError =>
      'Mobile Maia encountered a screen error.';

  @override
  String get diagnosticsScreenInstructions =>
      'Copy the diagnostics and send them with a description of what you tapped immediately before this screen appeared.';

  @override
  String get pgnSaved => 'PGN saved';

  @override
  String pgnFilesSaved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count PGN files saved',
      one: '$count PGN file saved',
    );
    return '$_temp0';
  }

  @override
  String get pgnExportFailed =>
      'Could not export PGN. Your game is still saved locally.';

  @override
  String get languagePreferenceError =>
      'The language could not be saved or restored. Your games are unaffected. Please try selecting the language again.';

  @override
  String playRatingValue(String rating) {
    return 'Play Maia rating: $rating';
  }

  @override
  String minutesValue(String minutes) {
    return 'Minutes: $minutes';
  }

  @override
  String incrementSecondsValue(String seconds) {
    return 'Increment: $seconds seconds';
  }

  @override
  String get chooseSettings => 'Choose your settings and start a game.';

  @override
  String get gameRestored => 'Game restored.';

  @override
  String get reconnectChessnut => 'Reconnect Chessnut to continue.';

  @override
  String get chessnutConnectionError => 'Chessnut connection error.';

  @override
  String get searchingChessnut => 'Searching for Chessnut…';

  @override
  String get couldNotConnectChessnut => 'Could not connect Chessnut.';

  @override
  String get chessnutAndroidOnly =>
      'Electronic-board support is available on Android.';

  @override
  String get chessnutIsDisconnected => 'Chessnut is disconnected.';

  @override
  String get yourMove => 'Your turn.';

  @override
  String get yourMoveChessnut => 'Your turn on Chessnut.';

  @override
  String get chessnutReady => 'Chessnut is ready.';

  @override
  String get chessnutStartingPosition =>
      'Set up the standard starting position on Chessnut.';

  @override
  String get takebackCompleteYourMove =>
      'Takeback complete. Your turn on Chessnut.';

  @override
  String get takebackCompleteThinking => 'Takeback complete. Maia is thinking…';

  @override
  String get restoreLitSquares =>
      'Takeback: restore the lit squares on Chessnut.';

  @override
  String get completeMaiaLitMove => 'Complete Maia’s lit move on Chessnut.';

  @override
  String get illegalChessnutPosition =>
      'That position is not a legal move. Correct the lit squares.';

  @override
  String get completeYourChessnutMove => 'Complete your move on Chessnut.';

  @override
  String get connectChessnutFirst => 'Connect Chessnut before starting.';

  @override
  String get gameInProgress => 'Game in progress.';

  @override
  String get timeoutInsufficientMaterial =>
      'Draw — timeout against insufficient material.';

  @override
  String get whiteOutOfTime => 'White ran out of time.';

  @override
  String get blackOutOfTime => 'Black ran out of time.';

  @override
  String get makeMaiaLitMove => 'Make Maia’s lit move on Chessnut.';

  @override
  String get checkmateMaiaWins => 'Checkmate — Maia wins.';

  @override
  String get checkmateYouWin => 'Checkmate — you win!';

  @override
  String get drawResult => 'Draw.';

  @override
  String get drawByAgreement => 'Draw by agreement.';

  @override
  String get youWin => 'You win.';

  @override
  String get maiaWins => 'Maia wins.';

  @override
  String get consideringDraw => 'Maia is considering the draw offer…';

  @override
  String get maiaDeclinedDraw => 'Maia declined the draw.';

  @override
  String get couldNotEvaluateDraw => 'Could not evaluate the draw offer.';

  @override
  String get youResigned => 'You resigned — Maia wins.';

  @override
  String get moveTakenBack => 'Move taken back. Your turn.';

  @override
  String get connectingChessnut => 'Connecting to Chessnut…';

  @override
  String get chessnutUnavailable => 'Chessnut unavailable';

  @override
  String get reconnect => 'Reconnect';

  @override
  String get playInApp => 'Play in app';

  @override
  String get continueGameOnScreen => 'Continue this game on screen';

  @override
  String get checkCheckmateIllegalMoves =>
      'Check, checkmate, and illegal moves';

  @override
  String get premoveLimit => 'Up to 64 premoves can be queued.';

  @override
  String get chessnutGameRestriction => 'Chessnut games use unlimited time.';

  @override
  String get samplingTitle => 'Temperature and Top-P';

  @override
  String get samplingResearch => 'Full research data (JSONL)';

  @override
  String get samplingResearchLink => 'Visual guide and research';

  @override
  String get close => 'Close';

  @override
  String get unknownVersion => 'Unknown version';

  @override
  String get maiaProjectSource => 'Maia-3 project and source code';

  @override
  String get enCroissantProjectSource => 'En Croissant project and source code';

  @override
  String get mobileMaiaSource => 'Mobile Maia source code';

  @override
  String get aboutPoweredBy =>
      'Powered by Maia-3, the human-like chess engine developed by the University of Toronto Computational Social Science Lab.';

  @override
  String get aboutOffline =>
      'Maia-3 runs entirely on your phone. No account or network connection is required.';

  @override
  String get aboutBoardCredits =>
      'Board interface, default brown theme, and Cburnett pieces are provided by Lichess Flutter Chessground. Local Stockfish support uses Lichess multistockfish.';

  @override
  String get aboutReviewCredits =>
      'Move grades build on En Croissant. Brilliant moves use Open Brilly Finder (AGPL-3.0-only).';

  @override
  String get aboutLicence =>
      'Mobile Maia is free software distributed under AGPL-3.0-only, without any warranty. You may redistribute and modify it under the terms of that license. The complete source code is available from the project repository.';

  @override
  String get aboutIndependent =>
      'This independent community app is not an official Maia-3 or University of Toronto, Lichess, or En Croissant application.';

  @override
  String get samplingRecommendationWarning =>
      'Maia may play a more limited opening repertoire with Max variety in opening disabled.';

  @override
  String get couldNotOpenPgn => 'Could not open PGN.';

  @override
  String get analysisRating => 'Maia analysis rating';

  @override
  String get secondAnalysisRating => 'Second Maia analysis rating';

  @override
  String premovesList(String moves) {
    return 'Premoves: $moves';
  }

  @override
  String maiaOpponentRating(String rating) {
    return 'Maia3 ${rating}elo';
  }

  @override
  String analysisQualityDetails(String depth, num seconds) {
    final intl.NumberFormat secondsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String secondsString = secondsNumberFormat.format(seconds);

    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: '$secondsString seconds',
      one: '$secondsString second',
    );
    return 'Depth $depth · up to $_temp0 per position.';
  }

  @override
  String chessnutBattery(String percent, String charging) {
    String _temp0 = intl.Intl.selectLogic(charging, {'yes': ' ⚡', 'other': ''});
    return '$percent%$_temp0';
  }

  @override
  String get chessnutBluetoothUnavailable =>
      'Bluetooth is unavailable on this device.';

  @override
  String get chessnutPermissionPending =>
      'Allow Bluetooth permissions, then reconnect your board.';

  @override
  String get chessnutBluetoothDisabled =>
      'Turn on Bluetooth, then reconnect your board.';

  @override
  String get whiteShort => 'W';

  @override
  String get blackShort => 'B';

  @override
  String get dateUnknown => 'Date unknown';

  @override
  String get savedGameVersionUnsupported =>
      'This saved data uses an unsupported format. Update Mobile Maia to open it. This data has been preserved.';

  @override
  String get gameStorageFailed =>
      'Could not access saved-game storage. Please try again.';

  @override
  String get savedGamesUpdating => 'Updating your saved games…';

  @override
  String get savedGamesUpdateFailed =>
      'Some saved games couldn\'t be updated. They\'re safe and will be tried again next time.';

  @override
  String get savedGamesSetAside =>
      'Some saved games couldn\'t be updated. Their files are kept.';

  @override
  String recentWinResult(String result) {
    return 'Win ($result)';
  }

  @override
  String recentLossResult(String result) {
    return 'Loss ($result)';
  }

  @override
  String recentDrawResult(String result) {
    return 'Draw ($result)';
  }

  @override
  String get electronicBoard => 'Electronic board';

  @override
  String get connectBoard => 'Connect board';

  @override
  String get chooseBoard => 'Choose a board';

  @override
  String get chooseAnotherBoard => 'Choose another board';

  @override
  String get boardSearching => 'Searching for boards…';

  @override
  String get boardConnecting => 'Connecting to board…';

  @override
  String get boardConnectionError =>
      'Could not connect. Check Bluetooth and the board, then retry.';

  @override
  String get boardStartingPosition =>
      'Set up the standard starting position on your board.';

  @override
  String get boardGameRestriction =>
      'Electronic-board games use unlimited time.';

  @override
  String get boardConfirmSetup => 'I have set up the starting position';

  @override
  String get boardConfirmSetupHelp =>
      'Check every piece before starting. This board cannot verify piece identity.';

  @override
  String get boardChooseMove => 'Confirm your board move';

  @override
  String get boardAmbiguousMove =>
      'The board cannot distinguish these moves. Choose the move you played.';

  @override
  String get boardUnavailable =>
      'This board is not ready. Reconnect, or continue on your phone.';

  @override
  String get boardNewGameConfirmInstruction =>
      'Press NEW GAME again within 2.5 seconds to confirm, or use the buttons below.';

  @override
  String get boardNewGameConfirmationExpired =>
      'To confirm on the board, press NEW GAME twice within 2.5 seconds.';

  @override
  String get boardPhysicalMove => 'Complete the move on your board.';

  @override
  String get boardResetPhysical =>
      'Restore the position shown on screen before continuing.';

  @override
  String get boardNoResults =>
      'No supported board found. Wake your board and try again.';

  @override
  String get boardWaitingForSelection => 'Choose a board to connect.';

  @override
  String get boardReconnect => 'Reconnect board';

  @override
  String get boardMotorRecovery =>
      'Continue on your phone. The board’s motor state cannot be safely restored.';

  @override
  String get boardConfirmPosition => 'Confirm the physical position';

  @override
  String get boardConfirmPositionHelp =>
      'Check that every piece matches the position on screen.';

  @override
  String get maiaHistorySetting => 'Use move history';

  @override
  String get maiaHistoryHelp =>
      'Let Maia use up to seven previous positions when choosing a move. In our tests with the 79M model, this improved prediction of human moves by about 2 percentage points, but sometimes led to repeated copying in lower-rated openings. We recommend leaving this off for now.';

  @override
  String get maiaHistoryResearch => 'Read the move-history research';

  @override
  String get maiaHistoryOn => 'Move history: on';

  @override
  String get maiaHistoryOff => 'Move history: off';

  @override
  String get chessboardDeviceName => 'Chessboard';

  @override
  String namedBoardConnected(String boardName) {
    return '$boardName connected';
  }

  @override
  String namedBoardDisconnected(String boardName) {
    return '$boardName disconnected';
  }

  @override
  String get saveMaiaSamplingData => 'Save Maia sampling data';

  @override
  String get samplingDataHelp =>
      'Save Maia’s move probabilities, settings and selected moves on this device to explore how it plays.\n\nExported files contain board positions, move history and model inputs and decisions.\n\nThe last 10 recorded games are saved and presented newest first. Older games may be removed sooner if the storage limit is reached. This is separate from Recent Games.\n\nUse this feature if you are interested in studying the technical details of how Maia works. Data cannot be viewed in the app. It is exported to an easy-to-view HTML file containing a subset of the data, or a JSONL file containing all the recorded data.\n\nThis is off by default, and we recommend keeping it off unless you are interested in researching how Maia works.';

  @override
  String get clearSamplingData => 'Clear sampling data';

  @override
  String samplingDataStatus(int count) {
    return '$count decisions saved';
  }

  @override
  String get samplingDataError =>
      'Could not access sampling data. Playing is unaffected.';

  @override
  String get samplingSave => 'Save…';

  @override
  String get samplingShare => 'Share…';

  @override
  String get samplingSummary => 'Maia’s choices';

  @override
  String get samplingReadable => 'Readable report (HTML)';

  @override
  String get samplingReadableHint =>
      'Moves, probabilities and board diagrams. Opens in a browser.';

  @override
  String get samplingResearchHint =>
      'Raw model inputs and outputs for technical analysis.';

  @override
  String get samplingReportExplanation =>
      'Percentages show the chance of each move being selected after your Temperature and Top-P settings were applied. They are not winning chances or move-quality scores.';

  @override
  String get samplingReportPartial =>
      'Only recorded Maia decisions are shown, not a complete game. Takebacks and retries can repeat a move number.';

  @override
  String get samplingReportMissing =>
      'Some capture data was removed or could not be saved. This report may have gaps.';

  @override
  String get samplingPlayed => 'Played';

  @override
  String get samplingNotPlayed => 'Not recorded as played';

  @override
  String get samplingAlternatives => 'Likely alternatives';

  @override
  String samplingGame(String number) {
    return 'Game $number';
  }

  @override
  String samplingRecords(String count) {
    return 'Recorded decisions: $count';
  }

  @override
  String get samplingMostProbable => 'Most probable';

  @override
  String get samplingPlayedMostProbable => 'Played the most probable move';

  @override
  String samplingChance(String move, String odds) {
    return '$move had about a 1 in $odds chance of being played.';
  }

  @override
  String samplingCertain(String move) {
    return '$move was certain to be selected (100%).';
  }

  @override
  String samplingAlmostCertain(String move) {
    return '$move was almost certain to be selected.';
  }

  @override
  String get samplingReportRetention =>
      'The last 10 recorded games are saved and presented newest first. Older games may be removed sooner if the storage limit is reached.';

  @override
  String get samplingJumpToGame => 'Jump to game';

  @override
  String get samplingBackToGames => 'Back to game list';

  @override
  String get samplingIncomplete => 'Incomplete';

  @override
  String get samplingUnknownResult => 'Unknown result';

  @override
  String get samplingOpeningUnknown => 'Unknown opening';

  @override
  String get samplingTimeUnknown => 'Unknown time';

  @override
  String get samplingWin => 'Victory';

  @override
  String get samplingLoss => 'Defeat';

  @override
  String get samplingDraw => 'Draw';

  @override
  String get samplingDeleteData => 'Delete data';

  @override
  String get samplingClearConfirmation =>
      'Delete all Maia sampling data? It cannot be recovered.';

  @override
  String get analysisSettings => 'Analysis settings';

  @override
  String get samplingData => 'Sampling data';

  @override
  String get resetSettingsDefaultsScope =>
      'Resets these settings and endgame drill settings. Saved games, resumable drills and sampling data are kept.';

  @override
  String get settingsResetError =>
      'Some settings could not be reset. Please try again.';

  @override
  String get resetSettingsConfirmation => 'Reset all settings to default?';

  @override
  String get resetSettingsKeepData =>
      'Saved games, resumable drills and sampling data are kept.';

  @override
  String get resetSettingsAction => 'Reset settings';

  @override
  String get samplingHelpIntro =>
      'Temperature and Top-P combine to set the amount of variety in Maia’s play.\n\nWe recommend Temperature 1.0, Top-P 0.95, and Max variety in opening enabled. These are the default settings. Based on our research, they offer a good balance of human-like play, opening variety and fewer unusual blunders.\n\nRead on to learn how these settings work.';

  @override
  String get samplingHelpVariety =>
      'Temperature\n\nAt Temperature 0, Maia always plays the move it predicts a player at the selected Elo is most likely to play. This is technically called argmax.\n\nAt Temperature 1, Maia considers the full range of moves it predicts a player at the selected Elo might play, choosing among them according to their probabilities.\n\nAt a Temperature between 0 and 1, Maia puts more weight on the moves it considers most likely. Lower Temperature values make Maia\'s choices more predictable.\n\nFor example, in our tests with the 79M model at rating inputs of 1600 for both players, Maia’s opening probabilities as White were approximately:\n\n• 1. e4: 64%\n• 1. d4: 25%\n• 1. c4: 3%\n• All other moves combined: 8%\n\nAt Temperature 0, Maia always played 1. e4\n\nAt Temperature 0.5, it played 1. e4 about 86% of the time and 1. d4 about 13% of the time. Other moves remained possible, but together accounted for less than 1%.\n\nAt Temperature 1, Maia followed the original probabilities listed above.';

  @override
  String get samplingHelpDefaults =>
      'Top-P\n\nTop-P filters the available moves after Temperature adjusts their probabilities.\n\nAt Top-P 1, no filtering is applied. All available moves can be played according to their temperature-adjusted probabilities.\n\nAt Top-P 0.95, Maia keeps the most likely moves whose combined probability reaches at least 95%, then chooses among them. The excluded moves account for at most 5% of the probability.\n\nAt Top-P 0, Maia always chooses the most likely move. This has the same effect as Temperature 0: either setting is sufficient to produce argmax.\n\nIn our opening example, Temperature 1 and Top-P 0.60 would make Maia always play 1. e4. That move alone accounts for about 64% of the probability, so no other moves are needed to reach the 60% threshold.';

  @override
  String get samplingHelpStrength =>
      'How do these settings affect Maia’s play?\n\nYou can think of Top-P as an angel on Maia’s shoulder. At 0, the angel tells Maia to ignore lower-probability moves, which can include blunders or unsound moves. At 1.0, the angel has gone, and Maia could select even the craziest, most improbable move.\n\nIn our direct-match tests at the 1600 setting, argmax outperformed Temperature 1.0 / Top-P 1.0 by the equivalent of about 300 Elo points. However, argmax also limited opening choices to a narrow range of mainly main lines.';

  @override
  String get samplingHelpArgmax =>
      'So, we introduced Max variety in opening: a toggle which sets Maia to play with Temperature 1.0 and Top-P 1.0 for the first five moves by each side. You might see some crazy things in the opening phase! From move six, Maia switches to your configured settings.';

  @override
  String get samplingHelpTopP =>
      'We recommend keeping max opening variety on and Temperature set to 1.0 and Top-P set to 0.95. This is like having a creative player with an angel on its shoulder that at least talks it out of playing the totally far-out moves—the least likely moves whose combined probability is up to 5%. These might be brilliant, true, but they can also be silly blunders. So this should make for a good balance of variety in the opening, creativity in the middle game, and stronger play through the exclusion of some very low-probability blunders.\n\nFor those feeling brave, Temperature 0 produced the strongest play in our tests. Good luck!';

  @override
  String get samplingHelpResearchIntro =>
      'See the visual guide for the research behind these choices, with links to the full results.';

  @override
  String get samplingFullVarietyNotice =>
      'Maia may play more unusual blunders with Temperature and Top-P at 1.0 / 1.0.';

  @override
  String get samplingArgmaxNotice =>
      'Maia may play stronger with Temperature or Top-P at 0. Good luck!';

  @override
  String get topPNotUsedTitle => 'Why Top-P is not used';

  @override
  String get topPNotUsedHelp =>
      'At Temperature 0, Maia always chooses a most likely move, so Top-P has no effect. Your Top-P value is kept and becomes available again when you raise Temperature. If Max variety in opening is on, the first five moves by each side still use 1.0 / 1.0.';

  @override
  String get samplingLowerNotice =>
      'Maia may play stronger with lower Temperature or Top-P.';

  @override
  String get appearance => 'Theme';

  @override
  String get appearanceSystemColors => 'Use system colors';

  @override
  String get appearanceSystemColorsHelp => 'Match your Android color palette';

  @override
  String get appearanceSystemColorsUnavailable =>
      'Unavailable on this device. Requires Android 12 or later.';

  @override
  String get appearancePureBlack => 'Pure black background';

  @override
  String get appearancePureBlackHelp => 'Use black backgrounds in dark mode';

  @override
  String get appearancePreferenceError =>
      'Appearance changed, but could not be saved. Please try again.';

  @override
  String get appearanceTheme => 'Background';

  @override
  String get appearanceLight => 'Light';

  @override
  String get appearanceDark => 'Dark';

  @override
  String get appearanceSystemDefault => 'System default';

  @override
  String get boardSettings => 'Board';

  @override
  String get boardCoordinates => 'Board coordinates';

  @override
  String get boardLegalMoves => 'Legal-move destinations';

  @override
  String get boardLastMove => 'Last-move highlight';

  @override
  String get boardAnimation => 'Piece animation';

  @override
  String get boardMagnify => 'Magnify dragged piece';

  @override
  String get boardDragTarget => 'Dragged piece target';

  @override
  String get boardTargetCircle => 'Circle';

  @override
  String get boardTargetSquare => 'Square';

  @override
  String get boardTargetNone => 'None';

  @override
  String get boardPreferenceError =>
      'Could not save board settings. Please try again.';

  @override
  String get boardDesign => 'Board';

  @override
  String get boardPieceSet => 'Piece set';

  @override
  String get showMaiaScore => 'Show Maia win (score) %';

  @override
  String get maiaScore => 'Maia score';

  @override
  String get maiaScoreEqual => 'Equal';

  @override
  String get maiaScoreHelp =>
      'Shows Maia’s assessment of winning (scoring) chances at the top of the screen.\nThe white or black dot tells you which side the percentage describes.';

  @override
  String get maiaScoreExpectedHelp =>
      'For example, White 60% means Maia estimates White would score about 60 points across 100 games from this position. A win earns 1 point; a draw earns ½.';

  @override
  String get maiaScoreInputsHelp =>
      'The estimate uses the selected Maia analysis rating for both players. With two Maias enabled, each shows its own estimate at its own rating.';

  @override
  String get maiaScorePreferenceError =>
      'Could not save Maia score settings. Please try again.';

  @override
  String get maiaScoreResearchLink => 'How reliable is Maia’s score?';

  @override
  String get maiaScoreStockfishHelp =>
      'It can be useful to contrast with Stockfish evaluation. Just because Stockfish thinks one side is better, does not mean that it is easy for a human to find the right moves to convert!';

  @override
  String get editorMoveTool => 'Move pieces';

  @override
  String get editorEraseTool => 'Erase pieces';

  @override
  String get editorEmptySquare => 'Empty';

  @override
  String get editorPositionSettings => 'Position settings';

  @override
  String get editorShareFen => 'Share FEN';

  @override
  String get editorHalfmoveClock => 'Halfmove clock';

  @override
  String get editorFullmoveNumber => 'Move number';

  @override
  String get editorWhitePawn => 'White pawn';

  @override
  String get editorWhiteKnight => 'White knight';

  @override
  String get editorWhiteBishop => 'White bishop';

  @override
  String get editorWhiteRook => 'White rook';

  @override
  String get editorWhiteQueen => 'White queen';

  @override
  String get editorWhiteKing => 'White king';

  @override
  String get editorBlackPawn => 'Black pawn';

  @override
  String get editorBlackKnight => 'Black knight';

  @override
  String get editorBlackBishop => 'Black bishop';

  @override
  String get editorBlackRook => 'Black rook';

  @override
  String get editorBlackQueen => 'Black queen';

  @override
  String get editorBlackKing => 'Black king';

  @override
  String get continuationUseBoard => 'Use electronic board';

  @override
  String get continuationConnectHelp => 'Connect a supported board.';

  @override
  String get continuationBoardUntimed => 'Electronic-board games are untimed.';

  @override
  String get continuationSetUpBoard => 'Set up board';

  @override
  String get continuationSetupHelp =>
      'Set up the position shown on your board. The game starts when the pieces match.';

  @override
  String get continuationBoardUnsupported =>
      'Continuing from a position currently supports Chessnut boards only.';

  @override
  String get saveDevDiagnostics => 'Save Dev diagnostics…';

  @override
  String get devDiagnosticsHelp =>
      'Dev records recent app events and detailed Grand Kingdom moves and board messages on this device. Older data is removed automatically. Photos and Bluetooth addresses are not recorded. Nothing is uploaded automatically. Export only if you want to share it.';

  @override
  String get devDiagnosticsExportFailed => 'Could not save Dev diagnostics.';

  @override
  String get boardPromotionTitle => 'Confirm Maia promotion';

  @override
  String boardPromotionMove(String square, String piece) {
    return '$square: $piece. Replace the pawn.';
  }

  @override
  String get boardPromotionHelp =>
      'Wait until the motors have stopped. Replace the pawn with the indicated piece and check the entire physical position against the screen. If the move is incomplete or uncertain, continue in the app instead.';

  @override
  String get boardPromotionReplaced =>
      'The motors are stopped, I replaced the pawn, and every piece matches.';

  @override
  String get recentExportGames => 'Export games';

  @override
  String pgnCollectionImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count games added to Recent games.',
      one: '$count game added to Recent games.',
    );
    return '$_temp0';
  }

  @override
  String get recentExportGameTooLarge =>
      'A selected game exceeds the 5 MB limit per game.';

  @override
  String recentExportGameFailed(String game, String date) {
    return 'Could not export “$game” ($date). Saved games were not changed.';
  }

  @override
  String get recentExportFailed =>
      'Could not export the selected games. Saved games were not changed.';

  @override
  String get settingsDiagnostics => 'Diagnostics';

  @override
  String get pgnImportProgress => 'Importing games…';

  @override
  String pgnCollectionImportSummary(int imported, int duplicates) {
    String _temp0 = intl.Intl.pluralLogic(
      imported,
      locale: localeName,
      other: '$imported games imported',
      one: '$imported game imported',
    );
    String _temp1 = intl.Intl.pluralLogic(
      duplicates,
      locale: localeName,
      other: '$duplicates duplicates skipped',
      one: '$duplicates duplicate skipped',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String pgnCollectionSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count games couldn’t be imported',
      one: '$count game couldn’t be imported',
    );
    return '$_temp0';
  }

  @override
  String get includeAnalysisAnnotations => 'Include analysis';

  @override
  String get analysisSaveFailed =>
      'Could not save analysis. The game is unchanged.';

  @override
  String get scanBoard => 'Scan board';

  @override
  String get scanCamera => 'Camera';

  @override
  String get scanTakePhoto => 'Take a photo';

  @override
  String get scanChoosePhoto => 'Choose a photo';

  @override
  String get scanReadingBoard => 'Reading the board…';

  @override
  String get scanReadFailed => 'Could not read the board from this photo.';

  @override
  String get scanNoBoard => 'No complete board found. Try another photo.';

  @override
  String get scanImageTooLarge => 'Choose an image smaller than 16 MiB.';

  @override
  String get scanSourceUnavailable =>
      'No app is available for this photo source.';

  @override
  String get editorRotatePosition => 'Rotate position 180°';

  @override
  String get endgameDrills => 'Endgame drills';

  @override
  String get drill => 'Drill';

  @override
  String get drillIncludePawns => 'Include pawns';

  @override
  String get drillQueen => 'Queen vs. king';

  @override
  String get drillTwoQueens => 'Two queens vs. king';

  @override
  String get drillQueenRook => 'Queen and rook vs. king';

  @override
  String get drillTwoRooks => 'Two rooks vs. king';

  @override
  String get drillRook => 'Rook vs. king';

  @override
  String get drillBishops => 'Two bishops vs. king';

  @override
  String get drillBishopKnight => 'Bishop and knight vs. king';

  @override
  String get drillTwoPawns => 'Two connected pawns vs. king';

  @override
  String get drillRookPawn => 'Rook and pawn vs. king';

  @override
  String get drillRookThreePawns => 'Rook and three connected pawns vs. rook';

  @override
  String get drillLucena => 'Lucena';

  @override
  String get drillPhilidor => 'Philidor';

  @override
  String get drillCheckmateGoal => 'Checkmate Maia';

  @override
  String get drillWinGoal => 'Win the game';

  @override
  String get drillDrawGoal => 'Hold the draw';

  @override
  String drillRatingValue(String rating) {
    return 'Maia rating · $rating';
  }

  @override
  String get drillResume => 'Resume';

  @override
  String get drillNewPosition => 'New position';

  @override
  String get drillCheckmate => 'Checkmate';

  @override
  String get drillCheckmated => 'Checkmated';

  @override
  String get drillDrawHeld => 'Draw held';

  @override
  String get drillDraw => 'Draw';

  @override
  String get drillPositionUnavailable =>
      'Position unavailable. Your current drill has been kept.';

  @override
  String get drillSaveGame => 'Save';

  @override
  String get drillSaved => 'Saved to Recent games';

  @override
  String get drillStorageError =>
      'Could not save the drill. Retry before continuing.';

  @override
  String get drillTimeInvalid =>
      'Use 1–3600 seconds and an increment of 0–30 seconds.';

  @override
  String get drillPawnWin => 'Pawn endgames: Win';

  @override
  String get drillPawnDraw => 'Pawn endgames: Hold a draw';

  @override
  String get drillMoveToStart => 'Move to start';

  @override
  String get drillClockSummary =>
      'Clocks start on your first move · Maia gets 30 s extra';

  @override
  String get drillLeaveUnsaved =>
      'The latest moves couldn\'t be saved. Leave anyway?';

  @override
  String get drillQueenPieces => 'Queen + king with pieces';

  @override
  String get drillTwoQueensPieces => 'Two queens with pieces';

  @override
  String get drillReturnToMenu => 'Drill menu';

  @override
  String get drillTechnique => 'Goal & technique';

  @override
  String get drillPracticeTips => 'Practice tips';

  @override
  String get drillPracticeMaster => 'Become a time-scramble endgame master!';

  @override
  String get drillPracticeRepetition =>
      'Practice until you can do the patterns blindfolded, in your sleep.';

  @override
  String get drillPracticePremoves =>
      'We recommend enabling Multiple premoves in Settings, premoving as much as possible in the drills, and gradually reducing your time to a few seconds.';

  @override
  String get drillTechniquePawnWin =>
      'Use your king and opposition to create or escort a passed pawn. Promote, then finish the mate.';

  @override
  String get drillTechniquePawnDraw =>
      'Use opposition, key squares and an active king to stop promotion and hold the draw.';

  @override
  String get drillTechniqueQueen =>
      'Keep king and queen together, stepping into the square the queen leaves. Drive the king toward a corner, then finish without stalemate.';

  @override
  String get drillTechniqueQueenPieces =>
      'Fence off a safe area with the queen. Premove your spare pieces and pawns behind it, block spare bishops’ diagonals, then mate with king and queen.';

  @override
  String get drillTechniqueTwoQueens =>
      'Alternate protected queens in a ladder. Connect them before the final checks when needed to avoid stalemate.';

  @override
  String get drillTechniqueTwoQueensPieces =>
      'Premove your king, spare pieces and pawns out of the queens’ way. Use a protected queen ladder and connect the queens before the final checks to avoid stalemate.';

  @override
  String get drillTechniqueTwoPawns =>
      'Keep the pawns connected and advance them with king support. Force promotion, then finish the mate.';

  @override
  String get drillTechniqueQueenRook =>
      'Keep the rook closer to the opposing king, with the queen behind it. Alternate the two pieces in a protected ladder.';

  @override
  String get drillTechniqueTwoRooks =>
      'Use a rook ladder and move an attacked rook to safety. With your king involved, practice the rook–king–rook pattern.';

  @override
  String get drillTechniqueRook =>
      'Shrink the king’s box and bring your king closer. Use opposition and waiting moves rather than chasing with checks.';

  @override
  String get drillTechniqueRookPawn =>
      'Advance a protected king–rook–pawn formation with premoves. After promotion, use the queen-and-rook ladder.';

  @override
  String get drillTechniqueRookThreePawns =>
      'Advance connected pawns with king and rook support. Push the pawn opposite the enemy rook and simplify into promotion.';

  @override
  String get drillTechniqueBishops =>
      'Use king and bishops together to force the king to an edge, then a corner. Keep an escape move until the final checking sequence.';

  @override
  String get drillTechniqueBishopKnight =>
      'Use the knight’s W pattern and coordinate all three pieces to drive the king toward a corner matching your bishop.';

  @override
  String get drillTechniqueLucena =>
      'Build a rook bridge to shelter your king from checks. Bring the king clear of the pawn and use the rook as cover to promote.';

  @override
  String get drillTechniquePhilidor =>
      'Keep your defending rook on your third rank while the pawn stays back. When it advances, switch to checks from behind.';

  @override
  String drillMoveCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count moves',
      one: '$count move',
    );
    return '$_temp0';
  }

  @override
  String get scanPreparingPhoto => 'Preparing photo…';

  @override
  String get scanLoadingScanner => 'Loading scanner…';

  @override
  String get scanFindingBoard => 'Finding board…';

  @override
  String get scanPreparingBoard => 'Preparing board…';

  @override
  String get scanReadingPieces => 'Reading pieces…';

  @override
  String scanStageProgress(int current, int total) {
    return 'Stage $current of $total';
  }

  @override
  String scanElapsed(int seconds) {
    return 'Elapsed: $seconds s';
  }

  @override
  String get scanStillProcessing => 'Still processing on your device…';

  @override
  String get claimADraw => 'Claim a draw';

  @override
  String get threefoldRepetition => 'Threefold repetition';

  @override
  String get fiftyMovesWithoutProgress => 'Fifty moves without progress';

  @override
  String pgnGameCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count games',
      one: '$count game',
    );
    return '$_temp0';
  }

  @override
  String get tenthsOfSeconds => 'Tenths of seconds';

  @override
  String get whenTimeRemainingLessThanTenSeconds =>
      'When time remaining < 10 seconds';

  @override
  String get always => 'Always';

  @override
  String get never => 'Never';

  @override
  String get savedPositionRecoveryLimited =>
      'A saved position could not be restored. Any available game is in Recent games. Analysis, editable variations or drill progress may be lost. You can continue playing.';

  @override
  String get importPgn => 'Import PGN';

  @override
  String get menu => 'Menu';

  @override
  String get copied => 'Copied.';

  @override
  String get gameOver => 'Game Over';

  @override
  String get play => 'Play';

  @override
  String get gameSaveFailed => 'Could not save the latest moves.';

  @override
  String get boardPermissionSettings =>
      'In Android app settings, allow Nearby devices or Location, then reconnect your board.';

  @override
  String get openSettings => 'Open settings';

  @override
  String get openSettingsFailed => 'Could not open Android app settings.';

  @override
  String get help => 'Help:';

  @override
  String get stalemate => 'Stalemate';

  @override
  String get insufficientMaterial => 'Insufficient material';

  @override
  String get seventyFiveMoveRule => '75-move rule';

  @override
  String get fivefoldRepetition => 'Fivefold repetition';

  @override
  String get noAppCanOpenLink => 'No app can open this link.';

  @override
  String get drillInitialTimeSeconds => 'Initial time (seconds)';

  @override
  String confirmPgnImport(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Import $count games into Recent games?',
      one: 'Import $count game into Recent games?',
    );
    return '$_temp0';
  }

  @override
  String get importAction => 'Import';

  @override
  String get clearAnalysisConfirmation => 'Clear all moves and variations?';

  @override
  String get aboutLichessCredits =>
      'Includes adapted Lichess Mobile code for focus handling, clocks and move trees (GPL-3.0).';

  @override
  String get aboutScannerCredits =>
      'Offline board recognition uses Open Board Scanner code and models (AGPL-3.0-only). Model and training-source disclosures are in View licenses.';

  @override
  String get classificationBook => 'Book';

  @override
  String get classificationBookHelp => 'A known opening theory move.';

  @override
  String bookMoveCountAction(String side, String count) {
    return 'Next Book move ($side, $count)';
  }

  @override
  String get expandAnalysis => 'Expand analysis';

  @override
  String get yes => 'Yes';

  @override
  String get no => 'No';

  @override
  String get mobileAreYouSure => 'Are you sure?';

  @override
  String get recentImported => 'Imported';

  @override
  String recentVsMaia(String rating) {
    return 'vs Maia $rating';
  }

  @override
  String get filterGames => 'Filter games';

  @override
  String get side => 'Side';

  @override
  String get apply => 'Submit';

  @override
  String get wins => 'Wins';

  @override
  String get losses => 'Losses';

  @override
  String get draws => 'Draws';

  @override
  String get games => 'Games';

  @override
  String get noGameFound => 'No games found';

  @override
  String get results => 'Results';

  @override
  String get recentFinished => 'Finished';

  @override
  String get claimDrawOnThreefoldRepetitionAutomatically =>
      'Claim draw on threefold repetition automatically';
}
