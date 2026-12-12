// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hindi (`hi`).
class AppLocalizationsHi extends AppLocalizations {
  AppLocalizationsHi([String locale = 'hi']) : super(locale);

  @override
  String get about => 'के बारे में';

  @override
  String get analysisBoard => 'विश्लेषण बोर्ड';

  @override
  String get back => 'पीछे';

  @override
  String get black => 'काला';

  @override
  String get cancelPremoves => 'पहले से चुनी गयी चालें रद्द करें';

  @override
  String get disconnect => 'कनेक्शन हटाएँ';

  @override
  String get engineSettings => 'इंजन सेटिंग्स';

  @override
  String get gameReady => 'खेल तैयार है';

  @override
  String get gameSettings => 'खेल सेटिंग्स';

  @override
  String get home => 'होम';

  @override
  String get random => 'कोई भी रंग';

  @override
  String get recentGames => 'हाल के खेल';

  @override
  String get resign => 'हार मान लें';

  @override
  String get settings => 'सेटिंग्स';

  @override
  String get timeControl => 'समय नियंत्रण';

  @override
  String get white => 'सफेद';

  @override
  String get unlimited => 'असीमित';

  @override
  String get custom => 'कस्टम';

  @override
  String get seconds => 'सेकंड';

  @override
  String get yourSide => 'पक्ष';

  @override
  String get you => 'आप';

  @override
  String get systemDefault => 'सिस्टम की भाषा';

  @override
  String get language => 'भाषा';

  @override
  String get increment => 'वृद्धि';

  @override
  String get gameSounds => 'खेल की आवाज़ें';

  @override
  String get movesCapturesErrorsAndGameEnd =>
      'चालों, मोहरे मारने, त्रुटियों और खेल समाप्त होने पर';

  @override
  String get hapticFeedback => 'स्पर्श पर प्रतिक्रिया';

  @override
  String get touchFeedbackForMovesChecksErrorsAndGameEnd =>
      'चालों, शह, त्रुटियों और खेल समाप्त होने पर कंपन';

  @override
  String get premoves => 'पहले से चुनी गयी चालें';

  @override
  String get queueAMoveWhileMaiaIsThinking =>
      'Maia के सोचने के दौरान अपनी अगली चाल चुनें';

  @override
  String get oneHundredMsPremovePenalty =>
      'पहले से चुनी गयी चाल पर 100 ms समय कटौती';

  @override
  String get use01SecondsPerPremoveInTimedGames =>
      'समयबद्ध खेलों में पहले से चुनी हर चाल पर 0.1 सेकंड लगें';

  @override
  String get allowMultiplePremoves => 'कई चालें पहले से चुनने दें';

  @override
  String get queueASequenceAnIllegalMoveCancelsTheRest =>
      'चालों का क्रम पहले से चुनें; कोई चाल नियमों के विरुद्ध होने पर बाकी रद्द हो जाएँगी';

  @override
  String get humanMoveTiming => 'इंसानों जैसे समय अंतराल';

  @override
  String get variableNaturalPausesBeforeMaiaMoves =>
      'Maia की चालों से पहले अलग-अलग स्वाभाविक विराम';

  @override
  String get aboutTemperatureAndTopP => 'तापमान और Top-P के बारे में';

  @override
  String get temperature => 'तापमान';

  @override
  String get topP => 'Top-P';

  @override
  String get maxOpeningVariety => 'ओपनिंग में अधिकतम विविधता';

  @override
  String get maxOpeningVarietyHelp =>
      'डिफ़ॉल्ट रूप से चालू। दोनों पक्षों की पहली पाँच चालों में तापमान और Top-P 1.0 / 1.0 और छठी चाल से आपकी सेटिंग लागू होती है। इससे ओपनिंग में विविधता रहती है और बाद में कम संभावित चालें हटाई जा सकती हैं। खेल फिर शुरू करने या जारी रखने पर भी स्थिति की चाल संख्या का उपयोग होता है।\n\n1.0 / 1.0 पर इसकी ज़रूरत नहीं: स्विच बंद और अनुपलब्ध रहता है क्योंकि ये मान पूरे खेल में पूरी विविधता देते हैं।';

  @override
  String get addSecondMaiaEngine => 'दूसरा Maia इंजन जोड़ें';

  @override
  String get compareAnotherMaiaRatingInAnalysisAndReview =>
      'विश्लेषण और समीक्षा में Maia की दूसरी रेटिंग से तुलना करें';

  @override
  String get gameAnalysisQuality => 'खेल विश्लेषण की गुणवत्ता';

  @override
  String get resetSettingsDefaults => 'सेटिंग्स को डिफ़ॉल्ट पर रीसेट करें';

  @override
  String get boardSounds => 'बोर्ड की आवाज़ें';

  @override
  String get beepForCheckCheckmateAndCompletedIllegalMoves =>
      'शह, शहमात और नियमों के विरुद्ध चाल पूरी करने पर बीप।';

  @override
  String get copyDiagnostics => 'निदान जानकारी कॉपी करें';

  @override
  String get newGame => 'नया खेल';

  @override
  String get shareAndExport => 'साझा करें और निर्यात करें';

  @override
  String get savePgnFile => 'PGN फ़ाइल सहेजें';

  @override
  String get sharePgn => 'PGN साझा करें';

  @override
  String get copyPgn => 'PGN कॉपी करें';

  @override
  String get copyFen => 'FEN कॉपी करें';

  @override
  String get maiaErrorRetry => 'Maia में त्रुटि। फिर कोशिश करें';

  @override
  String get maiaErrorPleaseRetry => 'Maia में त्रुटि। कृपया फिर कोशिश करें।';

  @override
  String get retry => 'फिर से कोशिश करें';

  @override
  String get maiaIsThinking => 'Maia सोच रहा है…';

  @override
  String get history => 'चालों का इतिहास';

  @override
  String get start => 'शुरुआत';

  @override
  String get chessnutStatus => 'बोर्ड की स्थिति';

  @override
  String get leaveCurrentGame => 'मौजूदा खेल से बाहर जाएँ?';

  @override
  String get cancel => 'रद्द करें';

  @override
  String get continueAction => 'जारी रखें';

  @override
  String get yourCompletedGameWillRemainInRecentGames =>
      'आपका पूरा हुआ खेल हाल के खेलों में रहेगा।';

  @override
  String get thisGameWillBePermanentlyErased =>
      'यह खेल हमेशा के लिए मिटा दिया जाएगा।';

  @override
  String get reset => 'रीसेट करें';

  @override
  String get flipBoard => 'बोर्ड पलटें';

  @override
  String get offerDraw => 'ड्रॉ का प्रस्ताव दें';

  @override
  String get takeBackMove => 'चाल को वापस लें';

  @override
  String get whiteIsVictorious => 'सफेद विजयी हुआ';

  @override
  String get blackIsVictorious => 'काला विजयी हुआ';

  @override
  String get theGameIsADraw => 'खेल ड्रॉ है।';

  @override
  String get rematch => 'फिर से खेलें';

  @override
  String get fast => 'तेज़';

  @override
  String get balanced => 'संतुलित';

  @override
  String get thorough => 'गहन';

  @override
  String get continueFromHere => 'यहाँ से जारी करें';

  @override
  String get load => 'लोड करें';

  @override
  String get done => 'हो गया';

  @override
  String get whiteToMove => 'सफेद की चाल';

  @override
  String get blackToMove => 'काले की चाल';

  @override
  String get castlingRights => 'कैसलिंग के अधिकार';

  @override
  String get whiteKingside => 'सफ़ेद: राजा की ओर (O-O)';

  @override
  String get whiteQueenside => 'सफ़ेद: वज़ीर की ओर (O-O-O)';

  @override
  String get blackKingside => 'काला: राजा की ओर (O-O)';

  @override
  String get blackQueenside => 'काला: वज़ीर की ओर (O-O-O)';

  @override
  String get enPassantTarget => 'एन पासां का लक्ष्य खाना';

  @override
  String get startingPosition => 'शुरुआती स्थिति';

  @override
  String get clearBoard => 'बोर्ड साफ़ करें';

  @override
  String get loadFen => 'FEN द्वारा स्थिति लोड करें';

  @override
  String get openPgnFile => 'PGN फ़ाइल खोलें';

  @override
  String get clearMoves => 'चालें हटाएँ';

  @override
  String get boardEditor => 'बोर्ड संपादक';

  @override
  String get endPosition => 'अंतिम स्थिति';

  @override
  String get turnEngineOff => 'इंजन बंद करें';

  @override
  String get turnEngineOn => 'इंजन चालू करें';

  @override
  String get moves => 'चालें';

  @override
  String get computerAnalysis => 'कंप्यूटर विश्लेषण';

  @override
  String get backToGame => 'खेल पर लौटें।';

  @override
  String get expandVariations => 'वैकल्पिक चालक्रम दिखाएँ';

  @override
  String get collapseVariations => 'वैकल्पिक चालक्रम समेटें';

  @override
  String get promoteVariation => 'वैकल्पिक चालक्रम का स्तर बढ़ाएँ';

  @override
  String get mainLine => 'मुख्य लाइन';

  @override
  String get makeMainLine => 'मुख्य लाइन बनाएं';

  @override
  String get deleteFromHere => 'यहां से हटाओ';

  @override
  String get analyzing => 'विश्लेषण हो रहा है…';

  @override
  String get noLegalMoves => 'नियमों के अनुसार कोई चाल नहीं है';

  @override
  String get unavailable => 'उपलब्ध नहीं';

  @override
  String get analysisFailed => 'विश्लेषण विफल रहा। कृपया फिर कोशिश करें।';

  @override
  String get analysisStopped => 'कंप्यूटर विश्लेषण रोक दिया गया।';

  @override
  String get classifyingMoves => 'चालों का वर्गीकरण हो रहा है…';

  @override
  String get graphReadyClassifying =>
      'ग्राफ़ तैयार है · चालों का वर्गीकरण हो रहा है…';

  @override
  String get stopAnalysis => 'विश्लेषण रोकें';

  @override
  String get runAnalysis => 'कंप्यूटर विश्लेषण करें';

  @override
  String get analysisExplanation =>
      'मूल्यांकन ग्राफ़ और सफ़ेद/काले की सटीकता पाने के लिए कंप्यूटर विश्लेषण करें।';

  @override
  String get pgnCopied => 'PGN कॉपी हो गया';

  @override
  String get rawProbabilitiesExplanation =>
      'मॉडल की मूल चाल-चयन प्रायिकताएँ, जिन्हें सभी वैध चालों पर सामान्यीकृत किया गया है। तापमान और Top-P लागू नहीं किए गए हैं।';

  @override
  String get showRawProbabilities =>
      'मॉडल की सभी मूल चाल-चयन प्रायिकताएँ दिखाएँ';

  @override
  String get pasteFen => 'FEN को यहा रखें (paste)';

  @override
  String get pastePgn => 'PGN को यहा रखें (paste)';

  @override
  String get invalidPosition => 'स्थिति अमान्य है। बोर्ड और FEN जाँचें।';

  @override
  String get pgnLoadFailed =>
      'PGN खेल लोड नहीं हो सका। फ़ाइल या पेस्ट किया गया पाठ जाँचें।';

  @override
  String get goToNext => 'अगला';

  @override
  String tapForNext(String label) {
    return '$label · अगले के लिए टैप करें';
  }

  @override
  String get notEnoughMoves => 'पर्याप्त चालें नहीं हैं';

  @override
  String get accuracy => 'सटीकता';

  @override
  String get analysisGraph => 'कंप्यूटर विश्लेषण ग्राफ़';

  @override
  String maiaMoveProbabilities(int elo) {
    return 'Maia $elo: चाल चुनने की प्रायिकताएँ';
  }

  @override
  String otherProbability(String probability) {
    return 'अन्य $probability';
  }

  @override
  String otherLegalProbability(String probability) {
    return 'अन्य वैध चालें $probability';
  }

  @override
  String maiaProbabilitySemantics(String title, String moves) {
    return '$title। $moves।';
  }

  @override
  String analysisProgress(int completed, int total) {
    return 'विश्लेषण जारी है · पूरी हुई स्थितियाँ: $completed / $total…';
  }

  @override
  String graphPosition(int position, int total, String score) {
    return 'स्थिति $position / $total  ·  $score';
  }

  @override
  String positionNumber(int position) {
    return 'स्थिति $position';
  }

  @override
  String classificationCount(int count, String side, String classification) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$side · $classification: $count चालें',
      one: '$side · $classification: $count चाल',
      zero: '$side · $classification: $count चालें',
    );
    return '$_temp0';
  }

  @override
  String get classificationBrilliant => 'अद्भुत चाल';

  @override
  String get classificationGood => 'अच्छी चाल';

  @override
  String get classificationInteresting => 'दिलचस्प चाल';

  @override
  String get classificationDubious => 'संदिग्ध चाल';

  @override
  String get classificationMistake => 'ग़लती';

  @override
  String get classificationBlunder => 'भयंकर गलती';

  @override
  String get gameReview => 'खेल की समीक्षा';

  @override
  String materialPawn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count प्यादे',
      one: '$count प्यादा',
      zero: '$count प्यादे',
    );
    return '$_temp0';
  }

  @override
  String materialKnight(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count घोड़े',
      one: '$count घोड़ा',
      zero: '$count घोड़े',
    );
    return '$_temp0';
  }

  @override
  String materialBishop(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ऊँट',
      one: '$count ऊँट',
    );
    return '$_temp0';
  }

  @override
  String materialRook(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count हाथी',
      one: '$count हाथी',
    );
    return '$_temp0';
  }

  @override
  String materialQueen(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count वज़ीर',
      one: '$count वज़ीर',
    );
    return '$_temp0';
  }

  @override
  String materialAdvantage(String score) {
    return 'मोहरों के मूल्य में $score की बढ़त';
  }

  @override
  String materialDescription(String side, String description) {
    return 'मोहरों का अंतर ($side): $description';
  }

  @override
  String get previousMove => 'पिछली चाल';

  @override
  String get nextMove => 'अगली चाल';

  @override
  String get beginning => 'शुरुआत';

  @override
  String get latestPosition => 'नवीनतम स्थिति';

  @override
  String holdForDestination(String destination) {
    return 'यहाँ जाने के लिए दबाए रखें: $destination';
  }

  @override
  String get phaseOpening => 'ओपनिंग';

  @override
  String get phaseMiddlegame => 'मिडलगेम';

  @override
  String get phaseEndgame => 'एंडगेम';

  @override
  String get pieceQueen => 'वज़ीर';

  @override
  String get pieceRook => 'हाथी';

  @override
  String get pieceBishop => 'ऊँट';

  @override
  String get pieceKnight => 'घोड़ा';

  @override
  String get recentIncomplete => 'अधूरा';

  @override
  String get recentCompleted => 'पूरा हुआ';

  @override
  String get recentDeleteFailed =>
      'सहेजे गए खेल हटाए नहीं जा सके। कृपया फिर कोशिश करें।';

  @override
  String get recentOpenFailed =>
      'सहेजा गया खेल खुल नहीं सका। कृपया फिर कोशिश करें।';

  @override
  String recentDeleteTitle(num count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString खेल हटाएँ?',
      one: 'सहेजा गया खेल हटाएँ?',
      zero: 'कोई खेल नहीं चुना गया',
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
      other: 'ये $countString सहेजे गए खेल हमेशा के लिए हटा दिए जाएँगे।',
      one: 'यह सहेजा गया खेल हमेशा के लिए हटा दिया जाएगा।',
      zero: 'कोई खेल नहीं चुना गया है।',
    );
    return '$_temp0';
  }

  @override
  String get deleteAction => 'हटाएँ';

  @override
  String get recentUpdating => 'सहेजे गए खेल अपडेट हो रहे हैं';

  @override
  String get recentClearSelection => 'चयन हटाएँ';

  @override
  String get recentSelectAll => 'सभी खेल चुनें';

  @override
  String get recentSelectGames => 'खेल चुनें';

  @override
  String get recentDeleteAll => 'सभी खेल हटाएँ';

  @override
  String recentSelectedCount(num count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'चुने गए खेल: $countString';
  }

  @override
  String get recentLoadFailed =>
      'सहेजे गए खेल लोड नहीं हो सके। कृपया फिर कोशिश करें।';

  @override
  String get recentEmpty =>
      'पूरे हुए खेल और होम पर लौटते समय सहेजे गए अधूरे खेल यहाँ दिखाई देंगे।';

  @override
  String get diagnosticsScreenError => 'Mobile Maia की स्क्रीन में त्रुटि आई।';

  @override
  String get diagnosticsScreenInstructions =>
      'निदान जानकारी कॉपी करें और उसे इस स्क्रीन के आने से ठीक पहले आपने कहाँ टैप किया था, उसके विवरण के साथ भेजें।';

  @override
  String get pgnSaved => 'PGN सहेज लिया गया';

  @override
  String pgnFilesSaved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count PGN फ़ाइलें सहेज ली गईं',
      one: '$count PGN फ़ाइल सहेज ली गई',
    );
    return '$_temp0';
  }

  @override
  String get pgnExportFailed =>
      'PGN निर्यात नहीं हो सका। आपका खेल अब भी इस डिवाइस पर सहेजा हुआ है।';

  @override
  String get languagePreferenceError =>
      'भाषा सहेजी या बहाल नहीं की जा सकी। आपके खेल सुरक्षित हैं। कृपया भाषा फिर चुनें।';

  @override
  String playRatingValue(String rating) {
    return 'खेलने के लिए Maia की रेटिंग: $rating';
  }

  @override
  String minutesValue(String minutes) {
    return 'मिनट: $minutes';
  }

  @override
  String incrementSecondsValue(String seconds) {
    return 'हर चाल पर अतिरिक्त समय: $seconds सेकंड';
  }

  @override
  String get chooseSettings => 'अपनी सेटिंग्स चुनें और खेल शुरू करें।';

  @override
  String get gameRestored => 'खेल बहाल हो गया।';

  @override
  String get reconnectChessnut => 'जारी रखने के लिए Chessnut फिर जोड़ें।';

  @override
  String get chessnutConnectionError => 'Chessnut के कनेक्शन में त्रुटि।';

  @override
  String get searchingChessnut => 'Chessnut खोजा जा रहा है…';

  @override
  String get couldNotConnectChessnut => 'Chessnut से कनेक्शन नहीं हो सका।';

  @override
  String get chessnutAndroidOnly =>
      'इलेक्ट्रॉनिक बोर्ड Android पर इस्तेमाल किए जा सकते हैं।';

  @override
  String get chessnutIsDisconnected => 'Chessnut का कनेक्शन हट गया है।';

  @override
  String get yourMove => 'आपकी चाल।';

  @override
  String get yourMoveChessnut => 'Chessnut पर आपकी चाल।';

  @override
  String get chessnutReady => 'Chessnut तैयार है।';

  @override
  String get chessnutStartingPosition =>
      'Chessnut पर मानक शुरुआती स्थिति बनाएँ।';

  @override
  String get takebackCompleteYourMove =>
      'चालें वापस ले ली गईं। Chessnut पर आपकी चाल।';

  @override
  String get takebackCompleteThinking =>
      'चालें वापस ले ली गईं। Maia सोच रहा है…';

  @override
  String get restoreLitSquares =>
      'चालें वापस लें: Chessnut के रोशन खानों पर मोहरे पहले जैसे रखें।';

  @override
  String get completeMaiaLitMove =>
      'Chessnut पर रोशनी से दिखाई गई Maia की चाल पूरी करें।';

  @override
  String get illegalChessnutPosition =>
      'यह स्थिति किसी वैध चाल से नहीं बनती। रोशन खानों को ठीक करें।';

  @override
  String get completeYourChessnutMove => 'Chessnut पर अपनी चाल पूरी करें।';

  @override
  String get connectChessnutFirst => 'शुरू करने से पहले Chessnut जोड़ें।';

  @override
  String get gameInProgress => 'खेल चल रहा है।';

  @override
  String get timeoutInsufficientMaterial =>
      'ड्रॉ — समय समाप्त हुआ, लेकिन प्रतिद्वंद्वी के पास मात देने के लिए पर्याप्त मोहरे नहीं हैं।';

  @override
  String get whiteOutOfTime => 'सफ़ेद का समय समाप्त हो गया।';

  @override
  String get blackOutOfTime => 'काले का समय समाप्त हो गया।';

  @override
  String get makeMaiaLitMove =>
      'Chessnut पर रोशनी से दिखाई गई Maia की चाल चलें।';

  @override
  String get checkmateMaiaWins => 'शहमात — Maia जीता।';

  @override
  String get checkmateYouWin => 'शहमात — आप जीत गए!';

  @override
  String get drawResult => 'ड्रॉ';

  @override
  String get drawByAgreement => 'आपसी सहमति से ड्रॉ';

  @override
  String get youWin => 'आप जीत गए।';

  @override
  String get maiaWins => 'Maia जीता।';

  @override
  String get consideringDraw => 'Maia ड्रॉ के प्रस्ताव पर विचार कर रहा है…';

  @override
  String get maiaDeclinedDraw => 'Maia ने ड्रॉ का प्रस्ताव अस्वीकार कर दिया।';

  @override
  String get couldNotEvaluateDraw =>
      'ड्रॉ के प्रस्ताव का मूल्यांकन नहीं हो सका।';

  @override
  String get youResigned => 'आपने हार मान ली — Maia जीता।';

  @override
  String get moveTakenBack => 'चालें वापस ले ली गईं। आपकी चाल।';

  @override
  String get connectingChessnut => 'Chessnut से कनेक्शन हो रहा है…';

  @override
  String get chessnutUnavailable => 'Chessnut उपलब्ध नहीं';

  @override
  String get reconnect => 'फिर जोड़ें';

  @override
  String get playInApp => 'ऐप में खेलें';

  @override
  String get continueGameOnScreen => 'यह खेल स्क्रीन पर जारी रखें';

  @override
  String get checkCheckmateIllegalMoves =>
      'शह, शहमात और नियमों के विरुद्ध चालें';

  @override
  String get premoveLimit => 'अधिकतम 64 चालें पहले से चुनी जा सकती हैं।';

  @override
  String get chessnutGameRestriction =>
      'Chessnut पर खेलों में समय सीमा नहीं होती।';

  @override
  String get samplingTitle => 'तापमान और Top-P';

  @override
  String get samplingResearch => 'शोध का पूरा डेटा (JSONL)';

  @override
  String get samplingResearchLink =>
      'चित्रों वाली मार्गदर्शिका और शोध (अंग्रेज़ी)';

  @override
  String get close => 'बंद करें';

  @override
  String get unknownVersion => 'संस्करण अज्ञात';

  @override
  String get maiaProjectSource => 'Maia-3 परियोजना और स्रोत कोड';

  @override
  String get enCroissantProjectSource => 'En Croissant परियोजना और स्रोत कोड';

  @override
  String get mobileMaiaSource => 'Mobile Maia का स्रोत कोड';

  @override
  String get aboutPoweredBy =>
      'Maia-3 पर आधारित, इंसानों की तरह खेलने वाला शतरंज इंजन जिसे University of Toronto Computational Social Science Lab ने विकसित किया है।';

  @override
  String get aboutOffline =>
      'Maia-3 पूरी तरह आपके फ़ोन पर चलता है। किसी खाते या नेटवर्क कनेक्शन की ज़रूरत नहीं है।';

  @override
  String get aboutBoardCredits =>
      'बोर्ड इंटरफ़ेस, मूल भूरी थीम और Cburnett मोहरे Lichess Flutter Chessground से लिए गए हैं। स्थानीय Stockfish समर्थन Lichess multistockfish का उपयोग करता है।';

  @override
  String get aboutReviewCredits =>
      'चालों का वर्गीकरण En Croissant पर आधारित है। अद्भुत चालों की पहचान के लिए Open Brilly Finder (AGPL-3.0-only) का उपयोग होता है।';

  @override
  String get aboutLicence =>
      'Mobile Maia, AGPL-3.0-only के तहत वितरित मुक्त सॉफ़्टवेयर है, जिसकी कोई वारंटी नहीं है। आप इस लाइसेंस की शर्तों के तहत इसे दोबारा वितरित और संशोधित कर सकते हैं। पूरा स्रोत कोड परियोजना की रिपॉज़िटरी में उपलब्ध है।';

  @override
  String get aboutIndependent =>
      'यह समुदाय का स्वतंत्र ऐप है। यह Maia-3, University of Toronto, Lichess या En Croissant का आधिकारिक ऐप नहीं है।';

  @override
  String get samplingRecommendationWarning =>
      'ओपनिंग में अधिकतम विविधता बंद होने पर Maia की ओपनिंग के विकल्प अधिक सीमित हो सकते हैं।';

  @override
  String get couldNotOpenPgn => 'PGN खुल नहीं सका।';

  @override
  String get analysisRating => 'Maia की विश्लेषण रेटिंग';

  @override
  String get secondAnalysisRating => 'दूसरे Maia इंजन की विश्लेषण रेटिंग';

  @override
  String premovesList(String moves) {
    return 'पहले से चुनी गयी चालें: $moves';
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

    return 'गहराई $depth · हर स्थिति पर अधिकतम $secondsString सेकंड।';
  }

  @override
  String chessnutBattery(String percent, String charging) {
    String _temp0 = intl.Intl.selectLogic(charging, {'yes': ' ⚡', 'other': ''});
    return '$percent%$_temp0';
  }

  @override
  String get chessnutBluetoothUnavailable =>
      'इस डिवाइस पर Bluetooth उपलब्ध नहीं है।';

  @override
  String get chessnutPermissionPending =>
      'Bluetooth की अनुमति दें, फिर बोर्ड दोबारा जोड़ें।';

  @override
  String get chessnutBluetoothDisabled =>
      'Bluetooth चालू करें, फिर बोर्ड दोबारा जोड़ें।';

  @override
  String get whiteShort => 'स';

  @override
  String get blackShort => 'क';

  @override
  String get dateUnknown => 'तारीख अज्ञात';

  @override
  String get savedGameVersionUnsupported =>
      'यह सहेजा गया डेटा असमर्थित प्रारूप में है। इसे खोलने के लिए Mobile Maia को अपडेट करें। डेटा सुरक्षित रखा गया है।';

  @override
  String get gameStorageFailed =>
      'सहेजे गए खेलों के संग्रहण तक पहुँचा नहीं जा सका। कृपया दोबारा कोशिश करें।';

  @override
  String get savedGamesUpdating => 'आपके सहेजे गए खेल अपडेट हो रहे हैं…';

  @override
  String get savedGamesUpdateFailed =>
      'कुछ सहेजे गए खेल अपडेट नहीं हो सके। वे सुरक्षित हैं और अगली बार फिर से कोशिश की जाएगी।';

  @override
  String get savedGamesSetAside =>
      'कुछ सहेजे गए खेल अपडेट नहीं हो सके। उनकी फ़ाइलें रखी गई हैं।';

  @override
  String recentWinResult(String result) {
    return 'जीत ($result)';
  }

  @override
  String recentLossResult(String result) {
    return 'हार ($result)';
  }

  @override
  String recentDrawResult(String result) {
    return 'ड्रॉ ($result)';
  }

  @override
  String get electronicBoard => 'इलेक्ट्रॉनिक शतरंज बोर्ड';

  @override
  String get connectBoard => 'बोर्ड कनेक्ट करें';

  @override
  String get chooseBoard => 'बोर्ड चुनें';

  @override
  String get chooseAnotherBoard => 'दूसरा बोर्ड चुनें';

  @override
  String get boardSearching => 'बोर्ड खोजे जा रहे हैं…';

  @override
  String get boardConnecting => 'बोर्ड से कनेक्ट हो रहा है…';

  @override
  String get boardConnectionError =>
      'कनेक्ट नहीं हो पाया। ब्लूटूथ और बोर्ड की जाँच करके फिर कोशिश करें।';

  @override
  String get boardStartingPosition =>
      'अपने बोर्ड पर मानक शुरुआती स्थिति में मोहरे रखें।';

  @override
  String get boardGameRestriction =>
      'इलेक्ट्रॉनिक बोर्ड पर खेलों में समय सीमा नहीं होती।';

  @override
  String get boardConfirmSetup => 'मैंने शुरुआती स्थिति में मोहरे रख दिए हैं';

  @override
  String get boardConfirmSetupHelp =>
      'शुरू करने से पहले हर मोहरे की जाँच करें। यह बोर्ड मोहरे का प्रकार नहीं पहचान सकता।';

  @override
  String get boardChooseMove => 'बोर्ड पर चली गई चाल की पुष्टि करें';

  @override
  String get boardAmbiguousMove =>
      'बोर्ड इन चालों में अंतर नहीं कर सकता। अपनी चली हुई चाल चुनें।';

  @override
  String get boardUnavailable =>
      'बोर्ड तैयार नहीं है। फिर से कनेक्ट करें या फ़ोन पर खेल जारी रखें।';

  @override
  String get boardNewGameConfirmInstruction =>
      'पुष्टि के लिए 2.5 सेकंड के भीतर NEW GAME दोबारा दबाएँ या नीचे दिए बटन इस्तेमाल करें।';

  @override
  String get boardNewGameConfirmationExpired =>
      'बोर्ड पर पुष्टि के लिए 2.5 सेकंड के भीतर NEW GAME दो बार दबाएँ।';

  @override
  String get boardPhysicalMove => 'अपने बोर्ड पर चाल पूरी करें।';

  @override
  String get boardResetPhysical =>
      'आगे बढ़ने से पहले बोर्ड पर स्क्रीन में दिखाई गई स्थिति बहाल करें।';

  @override
  String get boardNoResults =>
      'कोई समर्थित बोर्ड नहीं मिला। बोर्ड को सक्रिय करके फिर कोशिश करें।';

  @override
  String get boardWaitingForSelection => 'कनेक्ट करने के लिए बोर्ड चुनें।';

  @override
  String get boardReconnect => 'बोर्ड फिर से कनेक्ट करें';

  @override
  String get boardMotorRecovery =>
      'फ़ोन पर खेल जारी रखें। बोर्ड की मोटर की स्थिति सुरक्षित रूप से बहाल नहीं की जा सकती।';

  @override
  String get boardConfirmPosition => 'वास्तविक बोर्ड की स्थिति की पुष्टि करें';

  @override
  String get boardConfirmPositionHelp =>
      'जाँचें कि हर मोहरा स्क्रीन पर दिखाई गई स्थिति से मेल खाता है।';

  @override
  String get maiaHistorySetting => 'पिछली स्थितियों का उपयोग करें';

  @override
  String get maiaHistoryHelp =>
      'Maia को चाल चुनते समय पिछली अधिकतम सात स्थितियों का उपयोग करने दें। 79M मॉडल के साथ हमारे परीक्षणों में इससे इंसानी चालों के अनुमान की सटीकता लगभग 2 प्रतिशत अंक बढ़ी, लेकिन कम रेटिंग वाली ओपनिंग में कभी-कभी प्रतिद्वंद्वी की चालों की बार-बार नकल भी होने लगी। फ़िलहाल इसे बंद रखने की सलाह है।';

  @override
  String get maiaHistoryResearch =>
      'पिछली स्थितियों पर शोध पढ़ें (अंग्रेज़ी में)';

  @override
  String get maiaHistoryOn => 'पिछली स्थितियाँ: चालू';

  @override
  String get maiaHistoryOff => 'पिछली स्थितियाँ: बंद';

  @override
  String get chessboardDeviceName => 'शतरंज बोर्ड';

  @override
  String namedBoardConnected(String boardName) {
    return '$boardName से कनेक्ट हो गया';
  }

  @override
  String namedBoardDisconnected(String boardName) {
    return '$boardName से कनेक्शन नहीं है';
  }

  @override
  String get saveMaiaSamplingData => 'Maia के चाल चयन का डेटा सहेजें';

  @override
  String get samplingDataHelp =>
      'Maia कैसे खेलता है, यह जानने के लिए उसकी चालों की संभावनाएँ, सेटिंग्स और चुनी गई चालें इस डिवाइस पर सहेजें।\n\nनिर्यात की गई फ़ाइलों में बोर्ड की स्थितियाँ, चालों का इतिहास और मॉडल के इनपुट व निर्णय शामिल होते हैं।\n\nरिकॉर्ड किए गए डेटा वाली पिछली 10 बाज़ियाँ सहेजी जाती हैं और सबसे नई बाज़ी पहले दिखाई जाती है। स्टोरेज की सीमा तक पहुँचने पर पुरानी बाज़ियों का डेटा इससे पहले भी हट सकता है। यह “हाल के खेल” से अलग है।\n\nअगर आप Maia के काम करने के तकनीकी विवरण का अध्ययन करना चाहते हैं, तो इस सुविधा का इस्तेमाल करें। डेटा ऐप के अंदर नहीं देखा जा सकता। इसे आसानी से देखी जा सकने वाली HTML फ़ाइल में निर्यात किया जाता है, जिसमें डेटा का कुछ हिस्सा होता है, या JSONL फ़ाइल में, जिसमें रिकॉर्ड किया गया पूरा डेटा होता है।\n\nयह सुविधा डिफ़ॉल्ट रूप से बंद है। जब तक आप Maia के काम करने के तरीके पर शोध नहीं करना चाहते, हम इसे बंद रखने की सलाह देते हैं।';

  @override
  String get clearSamplingData => 'चाल चयन का डेटा मिटाएँ';

  @override
  String samplingDataStatus(int count) {
    return 'सहेजे गए निर्णय: $count';
  }

  @override
  String get samplingDataError =>
      'चाल चयन के डेटा तक पहुँच नहीं हो सकी। खेल पर कोई असर नहीं पड़ता।';

  @override
  String get samplingSave => 'सहेजें…';

  @override
  String get samplingShare => 'साझा करें…';

  @override
  String get samplingSummary => 'Maia की चालों का चयन';

  @override
  String get samplingReadable => 'पढ़ने योग्य रिपोर्ट (HTML)';

  @override
  String get samplingReadableHint =>
      'चालें, संभावनाएँ और बिसात के चित्र। ब्राउज़र में खुलती है।';

  @override
  String get samplingResearchHint =>
      'तकनीकी विश्लेषण के लिए मॉडल के मूल इनपुट और आउटपुट।';

  @override
  String get samplingReportExplanation =>
      'प्रतिशत बताते हैं कि आपकी तापमान और Top-P सेटिंग लागू होने के बाद हर चाल के चुने जाने की संभावना कितनी थी। ये जीतने की संभावना या चाल की गुणवत्ता के अंक नहीं हैं।';

  @override
  String get samplingReportPartial =>
      'केवल Maia के दर्ज किए गए निर्णय दिखाए जाते हैं, पूरी बाज़ी नहीं। चाल वापस लेने या दोबारा कोशिश करने पर चाल संख्या दोहराई जा सकती है।';

  @override
  String get samplingReportMissing =>
      'कुछ डेटा हटा दिया गया या सहेजा नहीं जा सका। रिपोर्ट में कुछ जानकारी छूटी हो सकती है।';

  @override
  String get samplingPlayed => 'खेली गई चाल';

  @override
  String get samplingNotPlayed => 'खेली गई चाल के रूप में दर्ज नहीं';

  @override
  String get samplingAlternatives => 'अन्य संभावित चालें';

  @override
  String samplingGame(String number) {
    return 'बाज़ी $number';
  }

  @override
  String samplingRecords(String count) {
    return 'दर्ज निर्णय: $count';
  }

  @override
  String get samplingMostProbable => 'सबसे संभावित चाल';

  @override
  String get samplingPlayedMostProbable => 'सबसे संभावित चाल खेली गई';

  @override
  String samplingChance(String move, String odds) {
    return '$move के चुने जाने की संभावना लगभग $odds में 1 थी।';
  }

  @override
  String samplingCertain(String move) {
    return '$move का चुना जाना निश्चित था (100%)।';
  }

  @override
  String samplingAlmostCertain(String move) {
    return '$move का चुना जाना लगभग निश्चित था।';
  }

  @override
  String get samplingReportRetention =>
      'दर्ज की गई पिछली 10 बाज़ियाँ सहेजी जाती हैं और सबसे नई बाज़ी से शुरू करके दिखाई जाती हैं। स्टोरेज की सीमा पूरी होने पर पुरानी बाज़ियाँ इससे पहले भी हटाई जा सकती हैं।';

  @override
  String get samplingJumpToGame => 'बाज़ी पर जाएँ';

  @override
  String get samplingBackToGames => 'बाज़ियों की सूची पर लौटें';

  @override
  String get samplingIncomplete => 'अधूरी';

  @override
  String get samplingUnknownResult => 'परिणाम अज्ञात';

  @override
  String get samplingOpeningUnknown => 'ओपनिंग अज्ञात';

  @override
  String get samplingTimeUnknown => 'समय अज्ञात';

  @override
  String get samplingWin => 'जीत!';

  @override
  String get samplingLoss => 'हार';

  @override
  String get samplingDraw => 'ड्रॉ';

  @override
  String get samplingDeleteData => 'डेटा हटाएँ';

  @override
  String get samplingClearConfirmation =>
      'क्या Maia के चाल चयन का सारा डेटा हटाना है? इसे वापस नहीं पाया जा सकेगा।';

  @override
  String get analysisSettings => 'विश्लेषण की सेटिंग';

  @override
  String get samplingData => 'चाल चयन का डेटा';

  @override
  String get resetSettingsDefaultsScope =>
      'इन सेटिंग्स और एंडगेम अभ्यास की सेटिंग्स को रीसेट करता है। सहेजी गई बाज़ियाँ, फिर शुरू किए जा सकने वाले अभ्यास और चाल चयन का डेटा सुरक्षित रहते हैं।';

  @override
  String get settingsResetError =>
      'कुछ सेटिंग्स रीसेट नहीं हो सकीं। कृपया फिर कोशिश करें।';

  @override
  String get resetSettingsConfirmation =>
      'सभी सेटिंग्स को डिफ़ॉल्ट पर रीसेट करें?';

  @override
  String get resetSettingsKeepData =>
      'सहेजी गई बाज़ियाँ, फिर शुरू किए जा सकने वाले अभ्यास और चाल चयन का डेटा सुरक्षित रहते हैं।';

  @override
  String get resetSettingsAction => 'सेटिंग्स रीसेट करें';

  @override
  String get samplingHelpIntro =>
      'तापमान और Top-P मिलकर Maia के खेल में विविधता की मात्रा तय करते हैं।\n\nहम तापमान 1.0, Top-P 0.95 और ओपनिंग में अधिकतम विविधता चालू रखने की सलाह देते हैं। यही डिफ़ॉल्ट सेटिंग हैं। हमारे शोध के अनुसार, इनसे इंसानों जैसा खेल, ओपनिंग में विविधता और असामान्य बड़ी गलतियों में कमी के बीच अच्छा संतुलन मिलता है।\n\nये सेटिंग कैसे काम करती हैं, यह जानने के लिए आगे पढ़ें।';

  @override
  String get samplingHelpVariety =>
      'तापमान\n\nतापमान 0 पर Maia हमेशा वही चाल खेलता है जिसे उसके अनुमान में चुने गए Elo वाला खिलाड़ी सबसे अधिक संभावना से खेलेगा। इसे तकनीकी भाषा में argmax कहते हैं।\n\nतापमान 1 पर Maia उन सभी चालों पर विचार करता है जिन्हें उसके अनुमान में चुने गए Elo वाला खिलाड़ी खेल सकता है, और उनकी संभावनाओं के अनुसार उनमें से एक चुनता है।\n\nतापमान 0 और 1 के बीच होने पर Maia उन चालों को ज़्यादा वज़न देता है जिन्हें वह सबसे अधिक संभावित मानता है। तापमान जितना कम होगा, Maia के चुनाव का अनुमान लगाना उतना ही आसान होगा।\n\nउदाहरण के लिए, 79M मॉडल के साथ हमारे परीक्षणों में, जब दोनों खिलाड़ियों की रेटिंग इनपुट 1600 थी, तो सफ़ेद मोहरों से Maia की पहली चाल की संभावनाएँ लगभग ये थीं:\n\n• 1. e4: 64%\n• 1. d4: 25%\n• 1. c4: 3%\n• बाकी सभी चालें मिलाकर: 8%\n\nतापमान 0 पर Maia ने हमेशा 1. e4 खेला।\n\nतापमान 0.5 पर उसने लगभग 86% बार 1. e4 और लगभग 13% बार 1. d4 खेला। बाकी चालें भी संभव थीं, लेकिन कुल मिलाकर उनका हिस्सा 1% से कम था।\n\nतापमान 1 पर Maia ने ऊपर दी गई मूल संभावनाओं के अनुसार चालें चुनीं।';

  @override
  String get samplingHelpDefaults =>
      'Top-P\n\nतापमान से संभावनाएँ बदलने के बाद Top-P उपलब्ध चालों की छँटाई करता है।\n\nTop-P 1 पर कोई छँटाई नहीं होती। सभी उपलब्ध चालें तापमान से बदली हुई अपनी संभावनाओं के अनुसार खेली जा सकती हैं।\n\nTop-P 0.95 पर Maia सबसे अधिक संभावित चालों को तब तक रखता है जब तक उनकी कुल संभावना कम से कम 95% न हो जाए, फिर उनमें से एक चुनता है। हटाई गई चालों की कुल संभावना अधिकतम 5% होती है।\n\nTop-P 0 पर Maia हमेशा सबसे अधिक संभावित चाल चुनता है। इसका असर तापमान 0 जैसा ही है: दोनों में से किसी एक को 0 करना argmax के लिए काफ़ी है।\n\nहमारे ओपनिंग उदाहरण में, तापमान 1 और Top-P 0.60 पर Maia हमेशा 1. e4 खेलेगा। अकेली इस चाल की संभावना लगभग 64% है, इसलिए 60% की सीमा तक पहुँचने के लिए किसी दूसरी चाल की ज़रूरत नहीं है।';

  @override
  String get samplingHelpStrength =>
      'इन सेटिंग से Maia के खेल पर क्या असर पड़ता है?\n\nTop-P को आप Maia के कंधे पर बैठे फ़रिश्ते की तरह समझ सकते हैं। 0 पर फ़रिश्ता Maia को कम संभावना वाली चालों को नज़रअंदाज़ करने को कहता है, जिनमें बड़ी गलतियाँ या कमज़ोर चालें भी हो सकती हैं। 1.0 पर फ़रिश्ता चला जाता है, और Maia सबसे अजीब और सबसे कम संभावित चाल भी चुन सकता है।\n\n1600 की सेटिंग पर हमारे सीधे मुकाबलों के परीक्षणों में argmax ने तापमान 1.0 / Top-P 1.0 के मुकाबले लगभग 300 Elo अंकों के बराबर बेहतर प्रदर्शन किया। हालांकि, argmax ने ओपनिंग के विकल्प भी सीमित कर दिए और वे ज़्यादातर मुख्य लाइनों तक सिमट गए।';

  @override
  String get samplingHelpArgmax =>
      'इसलिए हमने ओपनिंग में अधिकतम विविधता की सुविधा जोड़ी: एक स्विच जो दोनों पक्षों की अपनी-अपनी पहली पाँच चालों तक Maia को तापमान 1.0 और Top-P 1.0 पर खिलाता है। ओपनिंग में आपको कुछ अजीबोगरीब चालें दिख सकती हैं! छठी चाल से Maia आपकी तय की गई सेटिंग पर लौट आता है।';

  @override
  String get samplingHelpTopP =>
      'हम ओपनिंग में अधिकतम विविधता चालू रखने और तापमान 1.0 तथा Top-P 0.95 रखने की सलाह देते हैं। यह एक रचनात्मक खिलाड़ी के कंधे पर बैठे फ़रिश्ते जैसा है, जो कम से कम उसे बिल्कुल बेतुकी चालें खेलने से रोकता है—यानी सबसे कम संभावित चालें, जिनकी कुल संभावना अधिकतम 5% होती है। ये चालें शानदार हो सकती हैं, लेकिन बेवकूफ़ी भरी बड़ी गलतियाँ भी हो सकती हैं। इससे ओपनिंग में विविधता, मध्य खेल में रचनात्मकता और बहुत कम संभावना वाली कुछ बड़ी गलतियों को हटाकर अधिक मज़बूत खेल के बीच अच्छा संतुलन मिलना चाहिए।\n\nअगर आप चुनौती के लिए तैयार हैं, तो हमारे परीक्षणों में तापमान 0 से सबसे मज़बूत खेल मिला। शुभकामनाएँ!';

  @override
  String get samplingHelpResearchIntro =>
      'इन विकल्पों के पीछे का शोध और पूरे परिणामों के लिंक चित्रों वाली मार्गदर्शिका में देखें।';

  @override
  String get samplingFullVarietyNotice =>
      'तापमान और Top-P 1.0 / 1.0 पर Maia अधिक असामान्य बड़ी गलतियाँ कर सकता है।';

  @override
  String get samplingArgmaxNotice =>
      'तापमान या Top-P 0 पर Maia अधिक मज़बूती से खेल सकता है। शुभकामनाएँ!';

  @override
  String get topPNotUsedTitle => 'Top-P का उपयोग क्यों नहीं होता';

  @override
  String get topPNotUsedHelp =>
      'तापमान 0 पर Maia हमेशा सबसे अधिक संभावना वाली चाल चुनता है, इसलिए Top-P का कोई प्रभाव नहीं होता। आपका Top-P मान सुरक्षित रहता है और तापमान बढ़ाने पर फिर उपलब्ध होता है। ओपनिंग विविधता चालू हो तो दोनों पक्षों की पहली पाँच चालें अभी भी 1.0 / 1.0 का उपयोग करती हैं।';

  @override
  String get samplingLowerNotice =>
      'तापमान या Top-P कम रखने पर Maia अधिक मज़बूती से खेल सकता है।';

  @override
  String get appearance => 'थीम';

  @override
  String get appearanceSystemColors => 'सिस्टम कलर्स का उपयोग करें';

  @override
  String get appearanceSystemColorsHelp => 'Android की रंग योजना का उपयोग करें';

  @override
  String get appearanceSystemColorsUnavailable =>
      'इस डिवाइस पर उपलब्ध नहीं है। Android 12 या नया संस्करण चाहिए।';

  @override
  String get appearancePureBlack => 'पूरी तरह काली पृष्ठभूमि';

  @override
  String get appearancePureBlackHelp =>
      'डार्क मोड में काली पृष्ठभूमि का उपयोग करें';

  @override
  String get appearancePreferenceError =>
      'दिखावट बदल गई है, लेकिन सहेजी नहीं जा सकी। कृपया फिर से कोशिश करें।';

  @override
  String get appearanceTheme => 'पृष्ठभूमि';

  @override
  String get appearanceLight => 'हल्के रंग वाली थीम';

  @override
  String get appearanceDark => 'गहरे रंग वाली थीम';

  @override
  String get appearanceSystemDefault => 'सिस्टम डिफ़ॉल्ट';

  @override
  String get boardSettings => 'बोर्ड';

  @override
  String get boardCoordinates => 'बोर्ड के निर्देशांक';

  @override
  String get boardLegalMoves => 'वैध चालों के गंतव्य';

  @override
  String get boardLastMove => 'पिछली चाल को उभारें';

  @override
  String get boardAnimation => 'मोहरों का एनीमेशन';

  @override
  String get boardMagnify => 'खींचे जा रहे मोहरे को बड़ा दिखाएँ';

  @override
  String get boardDragTarget => 'खींचे जा रहे मोहरे का लक्ष्य';

  @override
  String get boardTargetCircle => 'घेरा';

  @override
  String get boardTargetSquare => 'वर्ग';

  @override
  String get boardTargetNone => 'कोई नहीं';

  @override
  String get boardPreferenceError =>
      'बोर्ड की सेटिंग सहेजी नहीं जा सकीं। कृपया फिर से प्रयास करें।';

  @override
  String get boardDesign => 'बोर्ड की डिज़ाइन';

  @override
  String get boardPieceSet => 'मोहरे';

  @override
  String get showMaiaScore => 'Maia की जीत (स्कोर) का % दिखाएँ';

  @override
  String get maiaScore => 'Maia स्कोर';

  @override
  String get maiaScoreEqual => 'बराबरी';

  @override
  String get maiaScoreHelp =>
      'स्क्रीन के ऊपर Maia का जीतने (अंक पाने) की संभावना का आकलन दिखाता है।\nसफेद या काला बिंदु बताता है कि प्रतिशत किस पक्ष के लिए है।';

  @override
  String get maiaScoreExpectedHelp =>
      'उदाहरण के लिए, सफेद 60% का मतलब है कि Maia के अनुमान में इस स्थिति से शुरू होने वाली 100 बाज़ियों में सफेद लगभग 60 अंक पाएगा। जीत पर 1 अंक और ड्रॉ पर ½ अंक मिलता है।';

  @override
  String get maiaScoreInputsHelp =>
      'यह अनुमान दोनों खिलाड़ियों के लिए चुनी हुई Maia विश्लेषण रेटिंग का उपयोग करता है। दो Maia चालू होने पर, हर Maia अपनी रेटिंग के अनुसार अपना अनुमान दिखाता है।';

  @override
  String get maiaScorePreferenceError =>
      'Maia स्कोर की सेटिंग सहेजी नहीं जा सकीं। कृपया फिर से प्रयास करें।';

  @override
  String get maiaScoreResearchLink =>
      'Maia के स्कोर पर कितना भरोसा किया जा सकता है? (अंग्रेज़ी में)';

  @override
  String get maiaScoreStockfishHelp =>
      'इसकी तुलना Stockfish के मूल्यांकन से करना उपयोगी हो सकता है। Stockfish किसी पक्ष को बेहतर मानता है, तो इसका मतलब यह नहीं कि इंसान के लिए उस बढ़त को जीत में बदलने वाली सही चालें खोजना आसान है!';

  @override
  String get editorMoveTool => 'मोहरे चलाएँ';

  @override
  String get editorEraseTool => 'मोहरे हटाएँ';

  @override
  String get editorEmptySquare => 'खाली';

  @override
  String get editorPositionSettings => 'स्थिति की सेटिंग';

  @override
  String get editorShareFen => 'FEN साझा करें';

  @override
  String get editorHalfmoveClock => 'आधी चालों की गिनती';

  @override
  String get editorFullmoveNumber => 'चाल संख्या';

  @override
  String get editorWhitePawn => 'सफेद प्यादा';

  @override
  String get editorWhiteKnight => 'सफेद घोड़ा';

  @override
  String get editorWhiteBishop => 'सफेद ऊँट';

  @override
  String get editorWhiteRook => 'सफेद हाथी';

  @override
  String get editorWhiteQueen => 'सफेद वज़ीर';

  @override
  String get editorWhiteKing => 'सफेद राजा';

  @override
  String get editorBlackPawn => 'काला प्यादा';

  @override
  String get editorBlackKnight => 'काला घोड़ा';

  @override
  String get editorBlackBishop => 'काला ऊँट';

  @override
  String get editorBlackRook => 'काला हाथी';

  @override
  String get editorBlackQueen => 'काला वज़ीर';

  @override
  String get editorBlackKing => 'काला राजा';

  @override
  String get continuationUseBoard => 'इलेक्ट्रॉनिक बोर्ड का उपयोग करें';

  @override
  String get continuationConnectHelp => 'समर्थित बोर्ड कनेक्ट करें।';

  @override
  String get continuationBoardUntimed =>
      'इलेक्ट्रॉनिक बोर्ड पर खेलों में समय सीमा नहीं होती।';

  @override
  String get continuationSetUpBoard => 'बोर्ड पर मोहरे रखें';

  @override
  String get continuationSetupHelp =>
      'स्क्रीन पर दिखाई गई स्थिति के अनुसार अपने बोर्ड पर मोहरे रखें। मोहरों की स्थिति मेल खाने पर खेल शुरू होगा।';

  @override
  String get continuationBoardUnsupported =>
      'किसी स्थिति से आगे खेलने के लिए फ़िलहाल केवल Chessnut बोर्ड समर्थित हैं।';

  @override
  String get saveDevDiagnostics => 'Dev की निदान जानकारी सहेजें…';

  @override
  String get devDiagnosticsHelp =>
      'Dev हाल की ऐप गतिविधियों और Grand Kingdom की चालों व बोर्ड संदेशों का विस्तृत रिकॉर्ड इसी डिवाइस पर रखता है। पुराना डेटा अपने आप हटा दिया जाता है। फ़ोटो और ब्लूटूथ पते रिकॉर्ड नहीं किए जाते। कुछ भी अपने आप अपलोड नहीं होता। साझा करना चाहें तभी डेटा एक्सपोर्ट करें।';

  @override
  String get devDiagnosticsExportFailed =>
      'Dev की निदान जानकारी सहेजी नहीं जा सकी।';

  @override
  String get boardPromotionTitle => 'Maia के प्यादे की पदोन्नति की पुष्टि करें';

  @override
  String boardPromotionMove(String square, String piece) {
    return '$square: $piece। प्यादा बदलें।';
  }

  @override
  String get boardPromotionHelp =>
      'मोटर रुकने तक प्रतीक्षा करें। प्यादे को बताए गए मोहरे से बदलें और बिसात की पूरी स्थिति का स्क्रीन से मिलान करें। चाल अधूरी है या संदेह है तो ऐप में खेल जारी रखें।';

  @override
  String get boardPromotionReplaced =>
      'सभी मोटर रुक गई हैं, मैंने प्यादा बदल दिया है और हर मोहरा स्क्रीन से मेल खाता है।';

  @override
  String get recentExportGames => 'खेल को निर्यात (एक्सपोर्ट) करें';

  @override
  String pgnCollectionImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'हाल के खेलों में $count खेल जोड़े गए।',
      one: 'हाल के खेलों में $count खेल जोड़ा गया।',
      zero: 'हाल के खेलों में $count खेल जोड़े गए।',
    );
    return '$_temp0';
  }

  @override
  String get recentExportGameTooLarge =>
      'चुना गया खेल, प्रति खेल 5 MB की सीमा से बड़ा है।';

  @override
  String recentExportGameFailed(String game, String date) {
    return '“$game” ($date) निर्यात नहीं किया जा सका। सहेजे गए खेलों में कोई बदलाव नहीं हुआ।';
  }

  @override
  String get recentExportFailed =>
      'चुने गए खेल निर्यात नहीं किए जा सके। सहेजे गए खेलों में कोई बदलाव नहीं हुआ।';

  @override
  String get settingsDiagnostics => 'निदान';

  @override
  String get pgnImportProgress => 'खेल आयात हो रहे हैं…';

  @override
  String pgnCollectionImportSummary(int imported, int duplicates) {
    String _temp0 = intl.Intl.pluralLogic(
      imported,
      locale: localeName,
      other: '$imported खेल आयात हुए',
      one: '$imported खेल आयात हुआ',
      zero: '$imported खेल आयात हुए',
    );
    String _temp1 = intl.Intl.pluralLogic(
      duplicates,
      locale: localeName,
      other: '$duplicates डुप्लिकेट छोड़े गए',
      one: '$duplicates डुप्लिकेट छोड़ा गया',
      zero: '$duplicates डुप्लिकेट छोड़े गए',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String pgnCollectionSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count खेल आयात नहीं हो सके',
      one: '$count खेल आयात नहीं हो सका',
      zero: '$count खेल आयात नहीं हो सके',
    );
    return '$_temp0';
  }

  @override
  String get includeAnalysisAnnotations => 'विश्लेषण शामिल करें';

  @override
  String get analysisSaveFailed =>
      'विश्लेषण सहेजा नहीं जा सका। बाज़ी में कोई बदलाव नहीं हुआ।';

  @override
  String get scanBoard => 'बिसात स्कैन करें';

  @override
  String get scanCamera => 'कैमरा';

  @override
  String get scanTakePhoto => 'फ़ोटो लें';

  @override
  String get scanChoosePhoto => 'फ़ोटो चुनें';

  @override
  String get scanReadingBoard => 'बिसात पढ़ी जा रही है…';

  @override
  String get scanReadFailed => 'इस फ़ोटो से बिसात नहीं पढ़ी जा सकी।';

  @override
  String get scanNoBoard => 'पूरी बिसात नहीं मिली। दूसरी फ़ोटो आज़माएँ।';

  @override
  String get scanImageTooLarge => '16 MiB से छोटी छवि चुनें।';

  @override
  String get scanSourceUnavailable =>
      'इस स्रोत से फ़ोटो लेने के लिए कोई ऐप उपलब्ध नहीं है।';

  @override
  String get editorRotatePosition => 'स्थिति को 180° घुमाएँ';

  @override
  String get endgameDrills => 'एंडगेम अभ्यास';

  @override
  String get drill => 'अभ्यास';

  @override
  String get drillIncludePawns => 'प्यादे शामिल करें';

  @override
  String get drillQueen => 'वज़ीर बनाम राजा';

  @override
  String get drillTwoQueens => 'दो वज़ीर बनाम राजा';

  @override
  String get drillQueenRook => 'वज़ीर और हाथी बनाम राजा';

  @override
  String get drillTwoRooks => 'दो हाथी बनाम राजा';

  @override
  String get drillRook => 'हाथी बनाम राजा';

  @override
  String get drillBishops => 'दो ऊँट बनाम राजा';

  @override
  String get drillBishopKnight => 'ऊँट और घोड़ा बनाम राजा';

  @override
  String get drillTwoPawns => 'दो जुड़े प्यादे बनाम राजा';

  @override
  String get drillRookPawn => 'हाथी और प्यादा बनाम राजा';

  @override
  String get drillRookThreePawns => 'हाथी और तीन जुड़े प्यादे बनाम हाथी';

  @override
  String get drillLucena => 'लुसेना स्थिति';

  @override
  String get drillPhilidor => 'फ़िलिडोर स्थिति';

  @override
  String get drillCheckmateGoal => 'Maia को शह और मात दें';

  @override
  String get drillWinGoal => 'बाज़ी जीतें';

  @override
  String get drillDrawGoal => 'बाज़ी बराबर रखें';

  @override
  String drillRatingValue(String rating) {
    return 'Maia की रेटिंग · $rating';
  }

  @override
  String get drillResume => 'फिर से शुरू करें';

  @override
  String get drillNewPosition => 'नई स्थिति';

  @override
  String get drillCheckmate => 'शह और मात';

  @override
  String get drillCheckmated => 'आपको शह और मात हुई';

  @override
  String get drillDrawHeld => 'बराबरी बनाए रखी';

  @override
  String get drillDraw => 'ड्रॉ';

  @override
  String get drillPositionUnavailable =>
      'स्थिति उपलब्ध नहीं है। आपका मौजूदा अभ्यास सुरक्षित है।';

  @override
  String get drillSaveGame => 'सहेजें';

  @override
  String get drillSaved => 'हाल के खेलों में सहेजा गया';

  @override
  String get drillStorageError =>
      'अभ्यास सहेजा नहीं जा सका। जारी रखने से पहले फिर कोशिश करें।';

  @override
  String get drillTimeInvalid =>
      '1–3600 सेकंड और प्रति चाल 0–30 सेकंड की वृद्धि चुनें।';

  @override
  String get drillPawnWin => 'प्यादा एंडगेम: जीतें';

  @override
  String get drillPawnDraw => 'प्यादा एंडगेम: ड्रॉ बचाएँ';

  @override
  String get drillMoveToStart => 'शुरू करने के लिए एक चाल खेलें।';

  @override
  String get drillClockSummary =>
      'आपकी पहली चाल से दोनों घड़ियाँ शुरू होती हैं · Maia को 30 सेकंड अतिरिक्त मिलते हैं';

  @override
  String get drillLeaveUnsaved =>
      'हाल की चालें सहेजी नहीं जा सकीं। फिर भी बाहर निकलें?';

  @override
  String get drillQueenPieces => 'राजा और वज़ीर के साथ अतिरिक्त मोहरे';

  @override
  String get drillTwoQueensPieces => 'दो वज़ीरों के साथ अतिरिक्त मोहरे';

  @override
  String get drillReturnToMenu => 'अभ्यास मेन्यू';

  @override
  String get drillTechnique => 'लक्ष्य और तकनीक';

  @override
  String get drillPracticeTips => 'अभ्यास के सुझाव';

  @override
  String get drillPracticeMaster => 'समय की कमी में एंडगेम के उस्ताद बनें!';

  @override
  String get drillPracticeRepetition =>
      'इन पैटर्न का इतना अभ्यास करें कि इन्हें आँखें बंद करके, नींद में भी कर सकें।';

  @override
  String get drillPracticePremoves =>
      'हम सेटिंग्स में कई चालें पहले से चुनने का विकल्प चालू करने, अभ्यास में अधिक से अधिक चालें पहले से चुनने और धीरे-धीरे अपना समय कुछ सेकंड तक घटाने की सलाह देते हैं।';

  @override
  String get drillTechniquePawnWin =>
      'राजा और ऑपोज़िशन का उपयोग करके पास्ड प्यादा बनाएँ या उसे आगे बढ़ाएँ। पदोन्नति के बाद मात दें।';

  @override
  String get drillTechniquePawnDraw =>
      'ऑपोज़िशन, महत्वपूर्ण खानों और सक्रिय राजा से पदोन्नति रोकें और ड्रॉ बचाएँ।';

  @override
  String get drillTechniqueQueen =>
      'राजा और वज़ीर को साथ रखें; वज़ीर के छोड़े हुए खाने पर राजा लाएँ। विरोधी राजा को कोने में धकेलें और स्टेलमेट से बचकर मात दें।';

  @override
  String get drillTechniqueQueenPieces =>
      'वज़ीर से सुरक्षित क्षेत्र बनाएँ। पहले से चुनी गई चालों से अतिरिक्त मोहरे और प्यादे उसके पीछे हटाएँ, अतिरिक्त ऊँटों के विकर्ण रोकें, फिर राजा और वज़ीर से मात दें।';

  @override
  String get drillTechniqueTwoQueens =>
      'सुरक्षित वज़ीरों को बारी-बारी सीढ़ी के ढंग से चलाएँ। स्टेलमेट रोकने के लिए ज़रूरत पड़ने पर अंतिम शह से पहले उन्हें जोड़ें।';

  @override
  String get drillTechniqueTwoQueensPieces =>
      'पहले से चुनी गई चालों से राजा, अतिरिक्त मोहरे और प्यादे वज़ीरों के रास्ते से हटाएँ। सुरक्षित वज़ीरों की सीढ़ी बनाएँ और अंतिम शह से पहले उन्हें जोड़कर स्टेलमेट से बचें।';

  @override
  String get drillTechniqueTwoPawns =>
      'प्यादों को जुड़ा रखें और राजा की सहायता से बढ़ाएँ। पदोन्नति सुनिश्चित करके मात दें।';

  @override
  String get drillTechniqueQueenRook =>
      'हाथी को विरोधी राजा के पास और वज़ीर को उसके पीछे रखें। दोनों को बारी-बारी सुरक्षित सीढ़ी में आगे बढ़ाएँ।';

  @override
  String get drillTechniqueTwoRooks =>
      'हाथियों की सीढ़ी बनाएँ और हमले वाले हाथी को सुरक्षित हटाएँ। राजा की सहायता से हाथी–राजा–हाथी पैटर्न का अभ्यास करें।';

  @override
  String get drillTechniqueRook =>
      'विरोधी राजा का क्षेत्र छोटा करें और अपना राजा पास लाएँ। केवल शह देकर पीछा करने के बजाय ऑपोज़िशन और प्रतीक्षा चालें चलें।';

  @override
  String get drillTechniqueRookPawn =>
      'पहले से चुनी गई चालों से सुरक्षित राजा–हाथी–प्यादा संरचना आगे बढ़ाएँ। पदोन्नति के बाद वज़ीर और हाथी की सीढ़ी बनाएँ।';

  @override
  String get drillTechniqueRookThreePawns =>
      'जुड़े प्यादों को राजा और हाथी की सहायता से बढ़ाएँ। विरोधी हाथी के सामने वाला प्यादा बढ़ाकर पदोन्नति के लिए स्थिति सरल करें।';

  @override
  String get drillTechniqueBishops =>
      'राजा और ऊँटों से विरोधी राजा को किनारे, फिर कोने में धकेलें। अंतिम शह के क्रम तक बचने की एक चाल छोड़ें।';

  @override
  String get drillTechniqueBishopKnight =>
      'घोड़े के W आकार के रास्ते और तीनों मोहरों के तालमेल से राजा को अपने ऊँट के रंग वाले कोने में धकेलें।';

  @override
  String get drillTechniqueLucena =>
      'शह से राजा को बचाने के लिए हाथी का पुल बनाएँ। प्यादे के सामने से राजा हटाएँ और हाथी की आड़ में पदोन्नति करें।';

  @override
  String get drillTechniquePhilidor =>
      'प्यादा पीछे रहने तक बचाव वाला हाथी अपनी तीसरी पंक्ति पर रखें। प्यादा बढ़े तो पीछे से शह देना शुरू करें।';

  @override
  String drillMoveCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count चालें',
      one: '$count चाल',
      zero: '$count चालें',
    );
    return '$_temp0';
  }

  @override
  String get scanPreparingPhoto => 'फ़ोटो तैयार की जा रही है…';

  @override
  String get scanLoadingScanner => 'स्कैनर लोड हो रहा है…';

  @override
  String get scanFindingBoard => 'बिसात खोजी जा रही है…';

  @override
  String get scanPreparingBoard => 'बिसात तैयार की जा रही है…';

  @override
  String get scanReadingPieces => 'मोहरों को पहचाना जा रहा है…';

  @override
  String scanStageProgress(int current, int total) {
    return 'चरण $current/$total';
  }

  @override
  String scanElapsed(int seconds) {
    return 'बीता समय: $seconds सेकंड';
  }

  @override
  String get scanStillProcessing => 'आपके डिवाइस पर प्रक्रिया जारी है…';

  @override
  String get claimADraw => 'बराबरी का दावा करें';

  @override
  String get threefoldRepetition => 'तीन बार दोहराव';

  @override
  String get fiftyMovesWithoutProgress => 'पचास चालें बिना किसी प्रगति के';

  @override
  String pgnGameCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count खेल',
      one: '$count खेल',
    );
    return '$_temp0';
  }

  @override
  String get tenthsOfSeconds => 'सेकेंड का दसवाँ हिस्सा';

  @override
  String get whenTimeRemainingLessThanTenSeconds =>
      'जब बचा हुआ समय < 10 सेकेंड';

  @override
  String get always => 'हमेशा';

  @override
  String get never => 'कभी नहीं';

  @override
  String get savedPositionRecoveryLimited =>
      'सहेजी गई स्थिति बहाल नहीं हो सकी। उपलब्ध बाज़ियाँ हाल की बाज़ियों में हैं। विश्लेषण, संपादन योग्य विकल्प या अभ्यास की प्रगति खो सकती है। आप खेलना जारी रख सकते हैं।';

  @override
  String get importPgn => 'PGN आयात करें';

  @override
  String get menu => 'मेनू';

  @override
  String get copied => 'कॉपी हो गया';

  @override
  String get gameOver => 'खेल समाप्त';

  @override
  String get play => 'खेलें';

  @override
  String get gameSaveFailed => 'हाल की चालें सहेजी नहीं जा सकीं।';

  @override
  String get boardPermissionSettings =>
      'Android की ऐप्लिकेशन सेटिंग में आस-पास मौजूद डिवाइस या जगह की अनुमति दें, फिर अपना बोर्ड दोबारा कनेक्ट करें।';

  @override
  String get openSettings => 'सेटिंग खोलें';

  @override
  String get openSettingsFailed => 'Android ऐप्लिकेशन की सेटिंग नहीं खुल सकीं।';

  @override
  String get help => 'सहायता';

  @override
  String get stalemate => 'गतिरोध (स्टेलमेट)';

  @override
  String get insufficientMaterial => 'मात के लिए  मोहरे  की अपर्याप्तता';

  @override
  String get seventyFiveMoveRule => '75 चालों का नियम';

  @override
  String get fivefoldRepetition => 'पाँच बार स्थिति की पुनरावृत्ति';

  @override
  String get noAppCanOpenLink => 'इस लिंक को खोलने वाला कोई ऐप नहीं है।';

  @override
  String get drillInitialTimeSeconds => 'शुरुआती समय (सेकंड)';

  @override
  String confirmPgnImport(int count) {
    return 'हाल के खेलों में $count खेल आयात करें?';
  }

  @override
  String get importAction => 'आयात करें';

  @override
  String get clearAnalysisConfirmation => 'सभी चालें और विविधताएँ साफ़ करें?';

  @override
  String get aboutLichessCredits =>
      'स्क्रीन फ़ोकस, शतरंज की घड़ियों और चालों के पेड़ के लिए Lichess Mobile का अनुकूलित कोड शामिल है (GPL-3.0)।';

  @override
  String get aboutScannerCredits =>
      'ऑफ़लाइन बिसात पहचान में Open Board Scanner का कोड और मॉडल उपयोग होते हैं (AGPL-3.0-only)। मॉडल और प्रशिक्षण डेटा के स्रोतों की जानकारी लाइसेंस देखें में उपलब्ध है।';

  @override
  String get classificationBook => 'ओपनिंग सिद्धांत';

  @override
  String get classificationBookHelp => 'ओपनिंग सिद्धांत की एक ज्ञात चाल।';

  @override
  String bookMoveCountAction(String side, String count) {
    return 'अगली ओपनिंग सिद्धांत की चाल ($side, $count)';
  }

  @override
  String get expandAnalysis => 'विश्लेषण बड़ा करें';

  @override
  String get yes => 'हाँ';

  @override
  String get no => 'नहीं';

  @override
  String get mobileAreYouSure => 'पक्का?';

  @override
  String get recentImported => 'आयातित';

  @override
  String recentVsMaia(String rating) {
    return 'बनाम Maia $rating';
  }

  @override
  String get filterGames => 'खेलों को छानें (फ़िल्टर करें)';

  @override
  String get side => 'पक्ष';

  @override
  String get apply => 'लागू करें';

  @override
  String get wins => 'जीतें';

  @override
  String get losses => 'हारें';

  @override
  String get draws => 'ड्रा';

  @override
  String get games => 'खेल';

  @override
  String get noGameFound => 'कोई गेम नहीं मिला';

  @override
  String get results => 'परिणाम';

  @override
  String get recentFinished => 'समाप्त';

  @override
  String get claimDrawOnThreefoldRepetitionAutomatically =>
      'दावा तीन बार दोहराव पर स्वचालित रूप से ड्रा';
}
