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
  String get analysisBoard => 'विश्लेषण पट';

  @override
  String get back => 'पीछे';

  @override
  String get black => 'काला';

  @override
  String get cancelPremoves => 'पहले से चुनी गयी चालें रद्द करें';

  @override
  String get chessnutBoard => 'Chessnut';

  @override
  String get connectChessnut => 'Chessnut जोड़ें';

  @override
  String get disconnect => 'कनेक्शन हटाएँ';

  @override
  String get engineSettings => 'इंजन सेटिंग्स';

  @override
  String get gameMenu => 'खेल मेन्यू';

  @override
  String get gameReady => 'खेल तैयार है';

  @override
  String get gameSettings => 'खेल सेटिंग्स';

  @override
  String get home => 'होम';

  @override
  String get playMaia => 'Maia के साथ खेलें';

  @override
  String get random => 'कोई भी रंग';

  @override
  String get recentGames => 'हाल के खेल';

  @override
  String get resign => 'हार मान लें';

  @override
  String get settings => 'व्यवस्था (सेटिंग्स)';

  @override
  String get startGame => 'खेल शुरू करें';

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
  String get yourSide => 'आपका पक्ष';

  @override
  String get you => 'आप';

  @override
  String get systemDefault => 'सिस्टम की भाषा';

  @override
  String get language => 'भाषा';

  @override
  String get playMaiaRating => 'खेलने के लिए Maia की रेटिंग';

  @override
  String get minutes => 'मिनट';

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
  String get maiaAnalysisRating => 'Maia की विश्लेषण रेटिंग';

  @override
  String get addSecondMaiaEngine => 'दूसरा Maia इंजन जोड़ें';

  @override
  String get compareAnotherMaiaRatingInAnalysisAndReview =>
      'विश्लेषण और समीक्षा में Maia की दूसरी रेटिंग से तुलना करें';

  @override
  String get secondMaiaAnalysisRating => 'दूसरे Maia इंजन की विश्लेषण रेटिंग';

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
  String get diagnosticsCopied => 'निदान जानकारी कॉपी हो गई';

  @override
  String get newGame => 'नया खेल ';

  @override
  String get resetGame => 'खेल रीसेट करें';

  @override
  String get shareAndExport => 'साझा करें और निर्यात करें';

  @override
  String get savePgnFile => 'PGN फ़ाइल सहेजें';

  @override
  String get sharePgn => 'पीजीएन शेयर करें';

  @override
  String get copyPgn => 'पीजीएन की नकल लें';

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
  String get yourGameWillBeKeptInRecentGames =>
      'आपका खेल हाल के खेलों में सहेजा जाएगा।';

  @override
  String get cancel => 'रद्द करें';

  @override
  String get continueAction => 'जारी रखें';

  @override
  String get startANewGame => 'नया खेल शुरू करें?';

  @override
  String get resetGameQuestion => 'खेल रीसेट करें?';

  @override
  String get yourCompletedGameWillRemainInRecentGames =>
      'आपका पूरा हुआ खेल हाल के खेलों में रहेगा।';

  @override
  String get thisGameWillBePermanentlyErased =>
      'यह खेल हमेशा के लिए मिटा दिया जाएगा।';

  @override
  String get startNewGame => 'नया खेल शुरू करें';

  @override
  String get reset => 'फिर से स्थापित (रीसेट) करें';

  @override
  String get flipBoard => 'बोर्ड पलटें';

  @override
  String get offerDraw => 'खेल को बराबरी पर समाप्त करने का प्रस्ताव दें';

  @override
  String get takeBackMove => 'चाल को वापस लें';

  @override
  String get whiteIsVictorious => 'सफेद विजयी हुआ';

  @override
  String get blackIsVictorious => 'काला विजयी हुआ';

  @override
  String get theGameIsADraw => 'खेल ड्रॉ है ।';

  @override
  String get theGameHasEnded => 'खेल समाप्त हो गया है';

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
  String get editBoard => 'बोर्ड संपादित करें';

  @override
  String get done => 'हो गया';

  @override
  String get whitePieces => 'सफ़ेद मोहरे';

  @override
  String get blackPieces => 'काले मोहरे';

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
  String get startingPosition => 'शुरू करने की स्थिति:';

  @override
  String get clearBoard => 'बोर्ड साफ़ करें';

  @override
  String get loadFen => 'FEN लोड करें';

  @override
  String get loadPgn => 'PGN लोड करें';

  @override
  String get openPgnFile => 'PGN फ़ाइल खोलें';

  @override
  String get clearMoves => 'चालें हटाएँ';

  @override
  String get boardEditor => 'बोर्ड संपादक';

  @override
  String get endPosition => 'अंतिम स्थिति';

  @override
  String get analysisMenu => 'विश्लेषण मेन्यू';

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
  String get runAnalysisAgain => 'कंप्यूटर विश्लेषण फिर करें';

  @override
  String get runAnalysis => 'कंप्यूटर विश्लेषण करें';

  @override
  String get analysisExplanation =>
      'मूल्यांकन ग्राफ़ और सफ़ेद/काले की सटीकता पाने के लिए कंप्यूटर विश्लेषण करें।';

  @override
  String get pgnCopied => 'PGN कॉपी हो गया';

  @override
  String get fenCopied => 'FEN कॉपी हो गया';

  @override
  String get rawProbabilitiesExplanation =>
      'मॉडल की मूल चाल-चयन प्रायिकताएँ, जिन्हें सभी वैध चालों पर सामान्यीकृत किया गया है। तापमान और Top-P लागू नहीं किए गए हैं।';

  @override
  String get showRawProbabilities =>
      'मॉडल की सभी मूल चाल-चयन प्रायिकताएँ दिखाएँ';

  @override
  String get pasteFen => 'पूरे छह फ़ील्ड वाला FEN पेस्ट करें';

  @override
  String get pastePgn => 'PGN खेल पेस्ट करें';

  @override
  String get invalidPosition => 'स्थिति अमान्य है। बोर्ड और FEN जाँचें।';

  @override
  String get pgnLoadFailed =>
      'PGN खेल लोड नहीं हो सका। फ़ाइल या पेस्ट किया गया पाठ जाँचें।';

  @override
  String get goToNext => 'अगले पर जाएँ';

  @override
  String tapForNext(String label) {
    return '$label · अगले के लिए टैप करें';
  }

  @override
  String get notEnoughMoves => 'पर्याप्त चालें नहीं हैं';

  @override
  String get gameAccuracy => 'खेल की सटीकता';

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
  String get pieceKing => 'राजा';

  @override
  String get pieceQueen => 'वज़ीर';

  @override
  String get pieceRook => 'हाथी';

  @override
  String get pieceBishop => 'ऊँट';

  @override
  String get pieceKnight => 'घोड़ा';

  @override
  String get piecePawn => 'प्यादा';

  @override
  String recentPlayerMaia(String rating) {
    return 'खिलाड़ी — Maia $rating';
  }

  @override
  String recentMaiaPlayer(String rating) {
    return 'Maia $rating — खिलाड़ी';
  }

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
  String get recentCancelSelection => 'चयन रद्द करें';

  @override
  String get recentClearSelection => 'चयन हटाएँ';

  @override
  String get recentSelectAll => 'सभी खेल चुनें';

  @override
  String get recentDeleteSelected => 'चुने गए खेल हटाएँ';

  @override
  String get recentSelectGames => 'खेल चुनें';

  @override
  String get recentDeleteAll => 'सभी खेल हटाएँ';

  @override
  String get recentDeleteOne => 'सहेजा गया खेल हटाएँ';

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
  String recentGameSummary(String result, String date) {
    return '$result · $date';
  }

  @override
  String get diagnosticsScreenError => 'Mobile Maia की स्क्रीन में त्रुटि आई।';

  @override
  String get diagnosticsScreenInstructions =>
      'निदान जानकारी कॉपी करें और उसे इस स्क्रीन के आने से ठीक पहले आपने कहाँ टैप किया था, उसके विवरण के साथ भेजें।';

  @override
  String get pgnSaved => 'PGN सहेज लिया गया';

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
  String get drawResult => 'खेल बराबरी पे समाप्त';

  @override
  String get drawByAgreement => 'आपसी सहमति से ड्रॉ';

  @override
  String get youWin => 'आप जीत गए।';

  @override
  String get maiaWins => 'Maia जीता।';

  @override
  String get gameEnded => 'खेल समाप्त हो गया।';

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
  String get chessnutDisconnected => 'Chessnut का कनेक्शन हट गया';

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
  String get offerDrawQuestion => 'ड्रॉ का प्रस्ताव दें?';

  @override
  String get resignGameQuestion => 'हार मान लें?';

  @override
  String get resignEndsImmediately => 'इससे खेल तुरंत समाप्त हो जाएगा।';

  @override
  String get premoveLimit => 'अधिकतम 64 चालें पहले से चुनी जा सकती हैं।';

  @override
  String get chessnutGameRestriction =>
      'Chessnut पर खेलों में समय सीमा नहीं होती।';

  @override
  String get samplingTitle => 'तापमान और Top-P';

  @override
  String get samplingDefaultsQuestion =>
      'तय करें कि चालों में कितनी विविधता चाहिए';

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
  String get licence => 'लाइसेंस';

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
      'खेल की समीक्षा में चालों का वर्गीकरण और मोहरों के बलिदान की पहचान के अनुमान आधारित तरीके En Croissant के खुले स्रोत वाले शतरंज GUI से अनुकूलित किए गए हैं।';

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
  String temperatureValue(String value) {
    return 'तापमान: $value';
  }

  @override
  String topPValue(String value) {
    return 'Top-P: $value';
  }

  @override
  String analysisRatingValue(String rating) {
    return 'Maia की विश्लेषण रेटिंग: $rating';
  }

  @override
  String secondAnalysisRatingValue(String rating) {
    return 'दूसरे Maia इंजन की विश्लेषण रेटिंग: $rating';
  }

  @override
  String premovesList(String moves) {
    return 'पहले से चुनी गयी चालें: $moves';
  }

  @override
  String maiaOpponentRating(String rating) {
    return 'Maia3 ${rating}elo';
  }

  @override
  String analysisQualityDetails(
    String depth,
    String seconds,
    String extraSeconds,
  ) {
    return 'गहराई $depth · हर स्थिति पर अधिकतम $seconds सेकंड, और उल्लेखनीय चालें जाँचने के लिए अधिकतम $extraSeconds अतिरिक्त सेकंड।';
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
  String get boardDisconnected => 'बोर्ड का कनेक्शन टूट गया';

  @override
  String get boardConnectionError =>
      'कनेक्ट नहीं हो पाया। ब्लूटूथ और बोर्ड की जाँच करके फिर कोशिश करें।';

  @override
  String get boardStartingPosition =>
      'अपने बोर्ड पर मानक शुरुआती स्थिति में मोहरे रखें।';

  @override
  String get boardReady => 'बोर्ड तैयार है';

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
  String get samplingDraw => 'खेल बराबरी पे समाप्त';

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
      'इस स्क्रीन की सभी सेटिंग्स डिफ़ॉल्ट पर लौट जाती हैं। सहेजी गई बाज़ियाँ और चाल चयन का डेटा बने रहते हैं।';

  @override
  String get settingsResetError =>
      'कुछ सेटिंग्स रीसेट नहीं हो सकीं। कृपया फिर कोशिश करें।';

  @override
  String get resetSettingsConfirmation =>
      'सभी सेटिंग्स को डिफ़ॉल्ट पर रीसेट करें?';

  @override
  String get resetSettingsKeepData =>
      'आपकी सहेजी गई बाज़ियाँ और चाल चयन का डेटा बने रहेंगे।';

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
  String get topPNotUsed => 'Top-P: उपयोग नहीं होता';

  @override
  String get topPNotUsedTitle => 'Top-P का उपयोग क्यों नहीं होता';

  @override
  String get topPNotUsedHelp =>
      'तापमान 0 पर Maia हमेशा सबसे अधिक संभावना वाली चाल चुनता है, इसलिए Top-P का कोई प्रभाव नहीं होता। आपका Top-P मान सुरक्षित रहता है और तापमान बढ़ाने पर फिर उपलब्ध होता है। ओपनिंग विविधता चालू हो तो दोनों पक्षों की पहली पाँच चालें अभी भी 1.0 / 1.0 का उपयोग करती हैं।';

  @override
  String get samplingLowerNotice =>
      'तापमान या Top-P कम रखने पर Maia अधिक मज़बूती से खेल सकता है।';

  @override
  String get appearance => 'दिखावट';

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
  String get appearanceTheme => 'थीम';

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
  String get boardMagnify => 'घसीटते वक्त पीस बड़ा दिखाएं';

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
      'यह अनुमान दोनों खिलाड़ियों के लिए चुनी हुई Maia विश्लेषण रेटिंग का उपयोग करता है। दो Maia चालू होने पर, हर Maia अपनी रेटिंग के अनुसार अपना अनुमान दिखाती है।';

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
  String get editorEmptySquare => 'खाली खाना';

  @override
  String get editorPositionSettings => 'स्थिति की सेटिंग';

  @override
  String get editorShareFen => 'FEN साझा करें';

  @override
  String get editorFenMetadata => 'FEN की अतिरिक्त जानकारी';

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
  String get sessionRecovery =>
      'ऐप क्रैश होने का कारण रहे संभावित सत्र को दोबारा खोलने के बजाय Mobile Maia ने होम स्क्रीन खोली है। आपके सहेजे गए खेल और सेटिंग्स सुरक्षित हैं।';

  @override
  String get saveDevDiagnostics => 'Dev की निदान जानकारी सहेजें…';

  @override
  String get devDiagnosticsHelp =>
      'Dev हाल की ऐप गतिविधियों और Grand Kingdom की चालों व बोर्ड संदेशों का विस्तृत रिकॉर्ड इसी डिवाइस पर रखता है। पुराना डेटा अपने आप हटा दिया जाता है। फ़ोटो और ब्लूटूथ पते रिकॉर्ड नहीं किए जाते। कुछ भी अपने आप अपलोड नहीं होता। साझा करना चाहें तभी डेटा एक्सपोर्ट करें।';

  @override
  String get devDiagnosticsExportFailed =>
      'Dev की निदान जानकारी सहेजी नहीं जा सकी।';

  @override
  String get boardPromotionTitle => 'Maia के पदोन्नयन की पुष्टि करें';

  @override
  String boardPromotionMove(String square, String piece) {
    return '$square: $piece। प्यादा बदलें।';
  }

  @override
  String get boardPromotionHelp =>
      'मोटर रुकने तक प्रतीक्षा करें। प्यादे को बताई गई गोटी से बदलें और बिसात की पूरी स्थिति का स्क्रीन से मिलान करें। चाल अधूरी है या संदेह है तो ऐप में खेल जारी रखें।';

  @override
  String get boardPromotionReplaced =>
      'मोटर रुक गई है, मैंने प्यादा बदल दिया है और सभी गोटियाँ स्क्रीन से मेल खाती हैं।';

  @override
  String get recentExportGames => 'खेल को निर्यात (एक्सपोर्ट) करें';

  @override
  String get recentExportTooLarge =>
      'चुने गए खेल 5 MB की निर्यात सीमा से अधिक हैं। कम खेल चुनें और फिर से प्रयास करें।';

  @override
  String pgnCollectionImported(int count) {
    return 'हाल के खेलों में $count खेल जोड़े गए।';
  }

  @override
  String get recentExportGameTooLarge =>
      'चुना गया खेल, प्रति खेल 5 MB की सीमा से बड़ा है।';

  @override
  String get recentExportFailed =>
      'चुने गए खेल निर्यात नहीं किए जा सके। सहेजे गए खेलों में कोई बदलाव नहीं हुआ।';

  @override
  String get recentDateColumn => 'तारीख';

  @override
  String get recentGameColumn => 'बाज़ी';

  @override
  String get recentResultColumn => 'परिणाम';

  @override
  String get settingsDiagnostics => 'निदान';

  @override
  String get pgnImportProgress => 'बाज़ियाँ आयात हो रही हैं…';

  @override
  String pgnCollectionImportSummary(int imported, int duplicates) {
    String _temp0 = intl.Intl.pluralLogic(
      imported,
      locale: localeName,
      other: '$imported बाज़ियाँ आयात हुईं',
      one: '$imported बाज़ी आयात हुई',
    );
    String _temp1 = intl.Intl.pluralLogic(
      duplicates,
      locale: localeName,
      other: '$duplicates डुप्लिकेट छोड़े गए',
      one: '$duplicates डुप्लिकेट छोड़ा गया',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String get recentImportGames => 'PGN आयात करें';

  @override
  String get pgnFirstGameOnly =>
      'केवल पहली बाज़ी खोली गई है। सभी बाज़ियाँ आयात करने के लिए हाल के खेल → PGN आयात करें चुनें।';

  @override
  String get includeAnalysisAnnotations => 'विश्लेषण शामिल करें';

  @override
  String get analysisSaveFailed =>
      'विश्लेषण सहेजा नहीं जा सका। बाज़ी में कोई बदलाव नहीं हुआ।';

  @override
  String get drills => 'ड्रिल';

  @override
  String get drillSettings => 'ड्रिल सेटिंग्स';

  @override
  String get drillSettingsHelp =>
      'आगे जोड़ी जाने वाली ड्रिल पर लागू होता है। बदलने के लिए चुनी गई ड्रिल पर टैप करें।';

  @override
  String drillMovesValue(String moves) {
    return 'प्रति ड्रिल चालें: $moves';
  }

  @override
  String get drillMovesUnlimited => 'प्रति ड्रिल चालें: खेल समाप्त होने तक';

  @override
  String drillMovesCompact(String moves) {
    return 'चालें: $moves';
  }

  @override
  String get drillMovesCompactUnlimited => 'चालें: अंत तक';

  @override
  String drillPositionsValue(String count) {
    return 'स्थितियाँ: $count';
  }

  @override
  String drillPositionsCompact(String count) {
    return '$count स्थितियाँ';
  }

  @override
  String drillSelectedCount(String count) {
    return 'चुनी गई ड्रिल: $count';
  }

  @override
  String get drillQueueEmpty => 'नीचे ओपनिंग, एंडगेम या कस्टम स्थिति जोड़ें।';

  @override
  String drillQueueFull(String count) {
    return 'आप अधिकतम $count ड्रिल चुन सकते हैं।';
  }

  @override
  String get drillClearAll => 'सभी हटाएँ';

  @override
  String drillStart(String count) {
    return 'ड्रिल शुरू करें ($count)';
  }

  @override
  String get drillOpenings => 'ओपनिंग';

  @override
  String get drillEndgames => 'एंडगेम';

  @override
  String get drillCustom => 'कस्टम';

  @override
  String get drillSearchOpenings => 'ओपनिंग खोजें';

  @override
  String drillLineCount(String count) {
    return 'लाइनें: $count';
  }

  @override
  String get drillMainLine => 'मुख्य लाइन';

  @override
  String get drillAllPositions => 'सभी स्थितियाँ';

  @override
  String get drillPositionTypes => 'स्थिति के प्रकार';

  @override
  String get drillAdd => 'जोड़ें';

  @override
  String get drillCustomHelp =>
      'PGN या FEN पेस्ट करें, या बोर्ड पर स्थिति बनाएँ। ड्रिल अंतिम चाल के बाद शुरू होती है।';

  @override
  String get drillCustomInput => 'PGN या FEN';

  @override
  String get drillCustomInvalid =>
      'इस PGN या FEN से खेलने योग्य स्थिति नहीं पढ़ी जा सकी।';

  @override
  String get drillCustomPosition => 'कस्टम स्थिति';

  @override
  String get drillSideToMove => 'चाल वाला पक्ष';

  @override
  String get drillPresets => 'प्रीसेट';

  @override
  String get drillSavePreset => 'प्रीसेट के रूप में सहेजें';

  @override
  String get drillPresetName => 'प्रीसेट का नाम';

  @override
  String get drillNoPresets => 'कोई सहेजा गया प्रीसेट नहीं';

  @override
  String get drillSave => 'सहेजें';

  @override
  String get drillHistory => 'ड्रिल इतिहास';

  @override
  String get drillHistoryEmpty => 'पूरी की गई ड्रिल यहाँ दिखेंगी।';

  @override
  String get drillClearHistory => 'इतिहास हटाएँ';

  @override
  String get drillLoadFailed => 'ड्रिल लोड नहीं हो सकीं।';

  @override
  String get drillNoPlayable => 'इनमें से कोई ड्रिल शुरू नहीं हो सकी।';

  @override
  String drillProgress(String current, String total) {
    return 'ड्रिल $current / $total';
  }

  @override
  String drillPlayingAs(String side, String rating) {
    return 'Maia $rating के विरुद्ध $side से खेल रहे हैं';
  }

  @override
  String drillPlayerMovesValue(String played, String target) {
    return 'आपकी चालें: $played/$target';
  }

  @override
  String drillPlayerMovesUnlimited(String played) {
    return 'आपकी चालें: $played';
  }

  @override
  String get drillRestart => 'ड्रिल फिर से शुरू करें';

  @override
  String get drillEnd => 'ड्रिल समाप्त करें';

  @override
  String get drillEndTarget => 'लक्ष्य चालें पूरी हुईं।';

  @override
  String get drillEndStalemate => 'स्टेलमेट से ड्रॉ।';

  @override
  String get drillEndRepetition => 'तीन बार दोहराव से ड्रॉ।';

  @override
  String get drillEndInsufficientMaterial => 'अपर्याप्त सामग्री से ड्रॉ।';

  @override
  String get drillEndFiftyMoves => '50-चाल नियम से ड्रॉ।';

  @override
  String get drillEndManual => 'ड्रिल समाप्त हुई।';

  @override
  String get drillComplete => 'ड्रिल पूरी हुई';

  @override
  String get drillKeepPlaying => 'खेलना जारी रखें';

  @override
  String get drillViewReport => 'रिपोर्ट देखें';

  @override
  String get drillNext => 'अगली ड्रिल';

  @override
  String get drillFinish => 'समाप्त करें';

  @override
  String get drillSessionComplete => 'ड्रिल पूरी हुईं';

  @override
  String drillCompletedCount(String count) {
    return 'पूरी की गई ड्रिल: $count';
  }

  @override
  String get drillReport => 'ड्रिल रिपोर्ट';

  @override
  String get drillYourAccuracy => 'आपकी सटीकता';

  @override
  String get drillEstimatedRating => 'अनुमानित रेटिंग';

  @override
  String drillEstimatedRatingValue(String rating) {
    return 'आपकी चालें Maia $rating से सबसे अधिक मेल खाती हैं';
  }

  @override
  String drillEstimatedRatingShort(String rating) {
    return 'अनुमानित रेटिंग: $rating';
  }

  @override
  String drillEstimatingRating(String completed, String total) {
    return 'रेटिंग का अनुमान लगाया जा रहा है… $completed/$total';
  }

  @override
  String get drillRatingUnavailable =>
      'इस ड्रिल के लिए रेटिंग अनुमान उपलब्ध नहीं है।';

  @override
  String get drillRatingHelp =>
      'हर बार दिखाता है कि उस रेटिंग पर Maia के आपकी चालें खेलने की कितनी संभावना थी। छोटी ड्रिल से मोटा अनुमान मिलता है।';

  @override
  String get drillKeyMoments => 'मुख्य क्षण';

  @override
  String get drillNoMistakes =>
      'आपकी चालों में कोई अशुद्धि, ग़लती या भारी भूल नहीं।';

  @override
  String drillBestMove(String move) {
    return 'सर्वश्रेष्ठ: $move';
  }

  @override
  String get drillQueenEndgames => 'वज़ीर एंडगेम';

  @override
  String get drillRookEndgames => 'हाथी एंडगेम';

  @override
  String get drillBishopEndgames => 'ऊँट एंडगेम';

  @override
  String get drillKnightEndgames => 'घोड़ा एंडगेम';

  @override
  String get drillPawnEndgames => 'राजा और प्यादा एंडगेम';

  @override
  String get drillTraitMultiPawns => 'दोनों के कई प्यादे';

  @override
  String get drillTraitNoPawns => 'कोई प्यादा नहीं';

  @override
  String get drillTraitOnePawnEach => 'दोनों का एक-एक प्यादा';

  @override
  String get drillTraitOnePawnTotal => 'कुल एक प्यादा';

  @override
  String get drillTraitPhilidor => 'फ़िलिडोर स्थिति';

  @override
  String get drillTraitLucena => 'लुसेना स्थिति';

  @override
  String get drillPawnsFlank => 'पार्श्व प्यादे';

  @override
  String get drillPawnsNoFlank => 'पार्श्व प्यादे नहीं';

  @override
  String get drillPawnsBalanced => 'बराबर प्यादे';

  @override
  String get drillPawnsMajority => 'प्यादा बहुमत';

  @override
  String get drillPawnsMinority => 'प्यादा अल्पसंख्या';
}
