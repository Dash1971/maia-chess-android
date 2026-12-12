// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class AppLocalizationsKo extends AppLocalizations {
  AppLocalizationsKo([String locale = 'ko']) : super(locale);

  @override
  String get about => '앱 정보';

  @override
  String get analysisBoard => '분석';

  @override
  String get back => '뒤로';

  @override
  String get black => '흑';

  @override
  String get cancelPremoves => '미리두기 취소';

  @override
  String get disconnect => '연결 해제';

  @override
  String get engineSettings => '엔진 설정';

  @override
  String get gameReady => '대국 준비 완료';

  @override
  String get gameSettings => '대국 설정';

  @override
  String get home => '홈';

  @override
  String get random => '무작위';

  @override
  String get recentGames => '최근 대국';

  @override
  String get resign => '기권하기';

  @override
  String get settings => '설정';

  @override
  String get timeControl => '시간 제한';

  @override
  String get white => '백';

  @override
  String get unlimited => '제한 없음';

  @override
  String get custom => '사용자 지정';

  @override
  String get seconds => '초';

  @override
  String get yourSide => '색';

  @override
  String get you => '나';

  @override
  String get systemDefault => '시스템 기본값';

  @override
  String get language => '언어';

  @override
  String get increment => '추가 시간';

  @override
  String get gameSounds => '대국 소리';

  @override
  String get movesCapturesErrorsAndGameEnd => '기물 이동, 잡기, 오류 및 대국 종료 시 소리';

  @override
  String get hapticFeedback => '터치 피드백';

  @override
  String get touchFeedbackForMovesChecksErrorsAndGameEnd =>
      '수, 체크, 오류 및 대국 종료 시 진동';

  @override
  String get premoves => '미리두기';

  @override
  String get queueAMoveWhileMaiaIsThinking => 'Maia가 생각하는 동안 다음 수를 미리 입력';

  @override
  String get oneHundredMsPremovePenalty => '미리두기 1회당 100ms 차감';

  @override
  String get use01SecondsPerPremoveInTimedGames =>
      '시간 제한이 있는 대국에서 미리두기 1회당 0.1초 차감';

  @override
  String get allowMultiplePremoves => '여러 수 미리두기 허용';

  @override
  String get queueASequenceAnIllegalMoveCancelsTheRest =>
      '여러 수를 미리 입력합니다. 규칙에 맞지 않는 수가 나오면 그 수와 이후의 수가 취소됩니다';

  @override
  String get humanMoveTiming => '자연스러운 착수 간격';

  @override
  String get variableNaturalPausesBeforeMaiaMoves =>
      'Maia가 수를 두기 전 대기 시간을 자연스럽게 조절합니다';

  @override
  String get aboutTemperatureAndTopP => '온도와 Top-P 정보';

  @override
  String get temperature => '온도';

  @override
  String get topP => 'Top-P';

  @override
  String get maxOpeningVariety => '오프닝 다양성 최대화';

  @override
  String get maxOpeningVarietyHelp =>
      '기본으로 켜져 있습니다. 양쪽의 처음 다섯 수에는 온도와 Top-P 1.0 / 1.0을 사용하고, 여섯 번째 수부터 설정값을 사용합니다. 오프닝 선택은 넓게 유지하고 이후에는 낮은 확률의 수를 걸러낼 수 있습니다. 저장 대국을 재개하거나 특정 위치에서 이어 두어도 해당 위치의 수 번호를 따릅니다.\n\n1.0 / 1.0에서는 이미 대국 내내 모든 후보를 유지하므로 스위치가 꺼진 채 비활성화됩니다.';

  @override
  String get addSecondMaiaEngine => '두 번째 Maia 엔진 추가';

  @override
  String get compareAnotherMaiaRatingInAnalysisAndReview =>
      '분석과 복기에서 다른 Maia 레이팅 비교';

  @override
  String get gameAnalysisQuality => '대국 분석 품질';

  @override
  String get resetSettingsDefaults => '설정을 기본값으로 초기화';

  @override
  String get boardSounds => '전자 보드 알림음';

  @override
  String get beepForCheckCheckmateAndCompletedIllegalMoves =>
      '체크, 체크메이트 또는 규칙에 어긋나는 수를 뒀을 때 알림음을 냅니다.';

  @override
  String get copyDiagnostics => '진단 정보 복사';

  @override
  String get newGame => '새 게임';

  @override
  String get shareAndExport => '공유 및 내보내기';

  @override
  String get savePgnFile => 'PGN 파일 저장';

  @override
  String get sharePgn => 'PGN 공유';

  @override
  String get copyPgn => 'PGN 복사';

  @override
  String get copyFen => 'FEN 복사';

  @override
  String get maiaErrorRetry => 'Maia 오류: 다시 시도';

  @override
  String get maiaErrorPleaseRetry => 'Maia에 오류가 발생했습니다. 다시 시도해 주세요.';

  @override
  String get retry => '재시도';

  @override
  String get maiaIsThinking => 'Maia가 생각하는 중…';

  @override
  String get history => '기록';

  @override
  String get start => '시작';

  @override
  String get chessnutStatus => '체스보드 상태';

  @override
  String get leaveCurrentGame => '현재 대국을 나가시겠습니까?';

  @override
  String get cancel => '취소';

  @override
  String get continueAction => '계속';

  @override
  String get yourCompletedGameWillRemainInRecentGames => '완료된 대국은 최근 대국에 남습니다.';

  @override
  String get thisGameWillBePermanentlyErased => '이 대국은 영구적으로 삭제됩니다.';

  @override
  String get reset => '초기화';

  @override
  String get flipBoard => '보드 돌리기';

  @override
  String get offerDraw => '무승부 요청';

  @override
  String get takeBackMove => '무르기';

  @override
  String get whiteIsVictorious => '백 승리';

  @override
  String get blackIsVictorious => '흑 승리';

  @override
  String get theGameIsADraw => '무승부 대국입니다.';

  @override
  String get rematch => '재대결';

  @override
  String get fast => '빠름';

  @override
  String get balanced => '균형';

  @override
  String get thorough => '정밀';

  @override
  String get continueFromHere => '여기서부터 시작';

  @override
  String get load => '불러오기';

  @override
  String get done => '완료';

  @override
  String get whiteToMove => '백 차례';

  @override
  String get blackToMove => '흑 차례';

  @override
  String get castlingRights => '캐슬링 권리';

  @override
  String get whiteKingside => '백 킹사이드';

  @override
  String get whiteQueenside => '백 퀸사이드';

  @override
  String get blackKingside => '흑 킹사이드';

  @override
  String get blackQueenside => '흑 퀸사이드';

  @override
  String get enPassantTarget => '앙파상 대상 칸';

  @override
  String get startingPosition => '시작 포지션';

  @override
  String get clearBoard => '보드 지우기';

  @override
  String get loadFen => 'FEN으로 포지션 가져오기';

  @override
  String get openPgnFile => 'PGN 파일 열기';

  @override
  String get clearMoves => '수 삭제';

  @override
  String get boardEditor => '보드 편집기';

  @override
  String get endPosition => '마지막 포지션';

  @override
  String get turnEngineOff => '엔진 끄기';

  @override
  String get turnEngineOn => '엔진 켜기';

  @override
  String get moves => '수 목록';

  @override
  String get computerAnalysis => '컴퓨터 분석';

  @override
  String get backToGame => '대국으로 돌아가기';

  @override
  String get expandVariations => '라인 펼치기';

  @override
  String get collapseVariations => '라인 접기';

  @override
  String get promoteVariation => '라인 승격하기';

  @override
  String get mainLine => '주 라인';

  @override
  String get makeMainLine => '주 라인으로 하기';

  @override
  String get deleteFromHere => '여기서부터 삭제';

  @override
  String get analyzing => '분석 중…';

  @override
  String get noLegalMoves => '합법적인 수 없음';

  @override
  String get unavailable => '사용 불가';

  @override
  String get analysisFailed => '분석에 실패했습니다. 다시 시도해 주세요.';

  @override
  String get analysisStopped => '컴퓨터 분석이 중지되었습니다.';

  @override
  String get classifyingMoves => '수를 분류하는 중…';

  @override
  String get graphReadyClassifying => '그래프 준비 완료 · 수 분류 중…';

  @override
  String get stopAnalysis => '중지';

  @override
  String get runAnalysis => '컴퓨터 분석 실행';

  @override
  String get analysisExplanation => '컴퓨터 분석을 실행하면 평가 그래프와 백·흑의 정확도가 표시됩니다.';

  @override
  String get pgnCopied => 'PGN 복사 완료.';

  @override
  String get rawProbabilitiesExplanation =>
      '모든 합법적인 수에 대해 정규화한 모델의 원시 확률입니다. 온도와 Top-P 설정은 적용되지 않습니다.';

  @override
  String get showRawProbabilities => '전체 모델 원시 확률 표시';

  @override
  String get pasteFen => 'FEN값을 붙여 넣으세요';

  @override
  String get pastePgn => 'PGN값을 붙여 넣으세요';

  @override
  String get invalidPosition => '유효하지 않은 포지션입니다. 보드와 FEN을 확인해 주세요.';

  @override
  String get pgnLoadFailed => 'PGN 기보를 불러올 수 없습니다. 파일 또는 붙여넣은 텍스트를 확인해 주세요.';

  @override
  String get goToNext => '다음으로';

  @override
  String tapForNext(String label) {
    return '$label · 탭하여 다음으로';
  }

  @override
  String get notEnoughMoves => '수가 부족합니다';

  @override
  String get accuracy => '정확도';

  @override
  String get analysisGraph => '컴퓨터 분석 그래프';

  @override
  String maiaMoveProbabilities(int elo) {
    return 'Maia $elo 수 확률';
  }

  @override
  String otherProbability(String probability) {
    return '기타 $probability';
  }

  @override
  String otherLegalProbability(String probability) {
    return '기타 합법적인 수 $probability';
  }

  @override
  String maiaProbabilitySemantics(String title, String moves) {
    return '$title. $moves.';
  }

  @override
  String analysisProgress(int completed, int total) {
    return '분석 중… $total개 포지션 중 $completed개 완료';
  }

  @override
  String graphPosition(int position, int total, String score) {
    return '포지션 $position/$total, $score';
  }

  @override
  String positionNumber(int position) {
    return '포지션 $position';
  }

  @override
  String classificationCount(int count, String side, String classification) {
    return '$side $classification: $count수';
  }

  @override
  String get classificationBrilliant => '매우 좋은 수';

  @override
  String get classificationGood => '좋은 수';

  @override
  String get classificationInteresting => '흥미로운 수';

  @override
  String get classificationDubious => '애매한 수';

  @override
  String get classificationMistake => '실수';

  @override
  String get classificationBlunder => '블런더';

  @override
  String get gameReview => '대국 복기';

  @override
  String materialPawn(int count) {
    return '폰 $count개';
  }

  @override
  String materialKnight(int count) {
    return '나이트 $count개';
  }

  @override
  String materialBishop(int count) {
    return '비숍 $count개';
  }

  @override
  String materialRook(int count) {
    return '룩 $count개';
  }

  @override
  String materialQueen(int count) {
    return '퀸 $count개';
  }

  @override
  String materialAdvantage(String score) {
    return '기물 우위 $score';
  }

  @override
  String materialDescription(String side, String description) {
    return '$side 기물 차이: $description';
  }

  @override
  String get previousMove => '이전 수';

  @override
  String get nextMove => '다음 수';

  @override
  String get beginning => '시작';

  @override
  String get latestPosition => '최신 포지션';

  @override
  String holdForDestination(String destination) {
    return '길게 누르면 $destination 위치로 이동합니다';
  }

  @override
  String get phaseOpening => '오프닝';

  @override
  String get phaseMiddlegame => '미들게임';

  @override
  String get phaseEndgame => '엔드게임';

  @override
  String get pieceQueen => '퀸';

  @override
  String get pieceRook => '룩';

  @override
  String get pieceBishop => '비숍';

  @override
  String get pieceKnight => '나이트';

  @override
  String get recentIncomplete => '미완료';

  @override
  String get recentCompleted => '완료';

  @override
  String get recentDeleteFailed => '저장된 대국을 삭제하지 못했습니다. 다시 시도해 주세요.';

  @override
  String get recentOpenFailed => '저장된 대국을 열지 못했습니다. 다시 시도해 주세요.';

  @override
  String recentDeleteTitle(num count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '저장된 대국 $countString개를 삭제할까요?';
  }

  @override
  String recentDeleteWarning(num count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '저장된 대국 $countString개가 영구적으로 삭제됩니다.';
  }

  @override
  String get deleteAction => '삭제';

  @override
  String get recentUpdating => '저장된 대국 업데이트 중';

  @override
  String get recentClearSelection => '선택 해제';

  @override
  String get recentSelectAll => '모든 대국 선택';

  @override
  String get recentSelectGames => '대국 선택';

  @override
  String get recentDeleteAll => '모든 대국 삭제';

  @override
  String recentSelectedCount(num count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString개 선택됨';
  }

  @override
  String get recentLoadFailed => '저장된 대국을 불러오지 못했습니다. 다시 시도해 주세요.';

  @override
  String get recentEmpty => '완료된 대국과 홈으로 돌아갈 때 저장한 미완료 대국이 여기에 표시됩니다.';

  @override
  String get diagnosticsScreenError => 'Mobile Maia 화면에 오류가 발생했습니다.';

  @override
  String get diagnosticsScreenInstructions =>
      '진단 정보를 복사하고 이 화면이 나타나기 직전에 무엇을 눌렀는지 설명과 함께 보내 주세요.';

  @override
  String get pgnSaved => 'PGN 저장됨';

  @override
  String pgnFilesSaved(int count) {
    return 'PGN 파일 $count개를 저장했습니다';
  }

  @override
  String get pgnExportFailed => 'PGN을 내보내지 못했습니다. 대국은 기기에 계속 저장되어 있습니다.';

  @override
  String get languagePreferenceError =>
      '언어 설정을 저장하거나 복원하지 못했습니다. 대국 데이터에는 영향이 없습니다. 언어를 다시 선택해 주세요.';

  @override
  String playRatingValue(String rating) {
    return '상대 Maia 레이팅: $rating';
  }

  @override
  String minutesValue(String minutes) {
    return '분: $minutes';
  }

  @override
  String incrementSecondsValue(String seconds) {
    return '추가 시간: $seconds초';
  }

  @override
  String get chooseSettings => '설정을 선택하고 대국을 시작하세요.';

  @override
  String get gameRestored => '대국을 복원했습니다.';

  @override
  String get reconnectChessnut => '계속하려면 Chessnut에 다시 연결하세요.';

  @override
  String get chessnutConnectionError => 'Chessnut 연결 오류입니다.';

  @override
  String get searchingChessnut => 'Chessnut 검색 중…';

  @override
  String get couldNotConnectChessnut => 'Chessnut에 연결할 수 없습니다.';

  @override
  String get chessnutAndroidOnly => '전자 체스보드는 Android에서 사용할 수 있습니다.';

  @override
  String get chessnutIsDisconnected => 'Chessnut이 연결되지 않았습니다.';

  @override
  String get yourMove => '내 차례입니다.';

  @override
  String get yourMoveChessnut => 'Chessnut에서 수를 두세요.';

  @override
  String get chessnutReady => 'Chessnut이 준비되었습니다.';

  @override
  String get chessnutStartingPosition => 'Chessnut에 표준 시작 포지션대로 기물을 배치하세요.';

  @override
  String get takebackCompleteYourMove => '무르기가 완료되었습니다. Chessnut에서 수를 두세요.';

  @override
  String get takebackCompleteThinking => '무르기가 완료되었습니다. Maia가 생각 중…';

  @override
  String get restoreLitSquares => '무르기: Chessnut에서 불이 켜진 칸의 기물을 원래 위치로 되돌리세요.';

  @override
  String get completeMaiaLitMove => 'Chessnut에서 불빛으로 표시된 Maia의 수를 완료하세요.';

  @override
  String get illegalChessnutPosition =>
      '규칙에 맞는 수가 아닙니다. 불이 켜진 칸의 기물 배치를 바로잡으세요.';

  @override
  String get completeYourChessnutMove => 'Chessnut에서 두던 수를 마저 두세요.';

  @override
  String get connectChessnutFirst => '시작하기 전에 Chessnut을 연결하세요.';

  @override
  String get gameInProgress => '대국 진행 중입니다.';

  @override
  String get timeoutInsufficientMaterial =>
      '무승부 — 시간이 초과되었지만 시간이 남은 쪽에 체크메이트할 기물이 부족합니다.';

  @override
  String get whiteOutOfTime => '백 시간 초과';

  @override
  String get blackOutOfTime => '흑 시간 초과';

  @override
  String get makeMaiaLitMove => 'Chessnut에서 불빛으로 표시된 Maia의 수를 두세요.';

  @override
  String get checkmateMaiaWins => '체크메이트 — Maia가 이겼습니다.';

  @override
  String get checkmateYouWin => '체크메이트 — 승리했습니다!';

  @override
  String get drawResult => '무승부';

  @override
  String get drawByAgreement => '상호 동의에 의한 무승부';

  @override
  String get youWin => '승리했습니다.';

  @override
  String get maiaWins => 'Maia가 이겼습니다.';

  @override
  String get consideringDraw => 'Maia가 무승부 제안을 검토 중…';

  @override
  String get maiaDeclinedDraw => 'Maia가 무승부 제안을 거절했습니다.';

  @override
  String get couldNotEvaluateDraw => '무승부 제안을 평가할 수 없습니다.';

  @override
  String get youResigned => '기권했습니다 — Maia가 이겼습니다.';

  @override
  String get moveTakenBack => '수를 물렀습니다. 내 차례입니다.';

  @override
  String get connectingChessnut => 'Chessnut 연결 중…';

  @override
  String get chessnutUnavailable => 'Chessnut을 사용할 수 없음';

  @override
  String get reconnect => '다시 연결';

  @override
  String get playInApp => '앱에서 대국';

  @override
  String get continueGameOnScreen => '화면에서 이 대국 계속하기';

  @override
  String get checkCheckmateIllegalMoves => '체크, 체크메이트, 규칙에 맞지 않는 수';

  @override
  String get premoveLimit => '최대 64수까지 미리 입력할 수 있습니다.';

  @override
  String get chessnutGameRestriction => 'Chessnut 대국에는 시간 제한이 없습니다.';

  @override
  String get samplingTitle => '온도와 Top-P';

  @override
  String get samplingResearch => '전체 연구 데이터 (JSONL)';

  @override
  String get samplingResearchLink => '시각적 가이드와 연구(영어)';

  @override
  String get close => '닫기';

  @override
  String get unknownVersion => '버전 알 수 없음';

  @override
  String get maiaProjectSource => 'Maia-3 프로젝트 및 소스 코드';

  @override
  String get enCroissantProjectSource => 'En Croissant 프로젝트 및 소스 코드';

  @override
  String get mobileMaiaSource => 'Mobile Maia 소스 코드';

  @override
  String get aboutPoweredBy =>
      '토론토 대학교 계산사회과학 연구실이 개발한 사람처럼 두는 체스 엔진 Maia-3를 사용합니다.';

  @override
  String get aboutOffline =>
      'Maia-3는 휴대폰에서 완전히 실행됩니다. 계정이나 네트워크 연결이 필요하지 않습니다.';

  @override
  String get aboutBoardCredits =>
      '보드 인터페이스, 기본 갈색 테마와 Cburnett 기물은 Lichess Flutter Chessground에서 제공합니다. 로컬 Stockfish 지원에는 Lichess multistockfish를 사용합니다.';

  @override
  String get aboutReviewCredits =>
      '수의 등급은 En Croissant를 기반으로 합니다. 매우 좋은 수 판정에는 Open Brilly Finder(AGPL-3.0-only)를 사용합니다.';

  @override
  String get aboutLicence =>
      'Mobile Maia는 AGPL-3.0-only로 배포되는 자유 소프트웨어이며 어떠한 보증도 없습니다. 해당 라이선스에 따라 재배포하고 수정할 수 있습니다. 전체 소스 코드는 프로젝트 저장소에서 확인할 수 있습니다.';

  @override
  String get aboutIndependent =>
      '이 앱은 독립적인 커뮤니티 앱이며 Maia-3, 토론토 대학교, Lichess 또는 En Croissant의 공식 앱이 아닙니다.';

  @override
  String get samplingRecommendationWarning =>
      '오프닝 다양성 최대화를 끄면 Maia의 오프닝 선택이 더 좁아질 수 있습니다.';

  @override
  String get couldNotOpenPgn => 'PGN을 열 수 없습니다.';

  @override
  String get analysisRating => 'Maia 분석 레이팅';

  @override
  String get secondAnalysisRating => '두 번째 Maia 분석 레이팅';

  @override
  String premovesList(String moves) {
    return '미리두기: $moves';
  }

  @override
  String maiaOpponentRating(String rating) {
    return 'Maia3 $rating Elo';
  }

  @override
  String analysisQualityDetails(String depth, num seconds) {
    final intl.NumberFormat secondsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String secondsString = secondsNumberFormat.format(seconds);

    return '깊이 $depth · 포지션당 최대 $secondsString초.';
  }

  @override
  String chessnutBattery(String percent, String charging) {
    String _temp0 = intl.Intl.selectLogic(charging, {'yes': ' ⚡', 'other': ''});
    return '$percent%$_temp0';
  }

  @override
  String get chessnutBluetoothUnavailable => '이 기기에서 Bluetooth를 사용할 수 없습니다.';

  @override
  String get chessnutPermissionPending => 'Bluetooth 권한을 허용한 다음 보드에 다시 연결하세요.';

  @override
  String get chessnutBluetoothDisabled => 'Bluetooth를 켠 다음 보드에 다시 연결하세요.';

  @override
  String get whiteShort => '백';

  @override
  String get blackShort => '흑';

  @override
  String get dateUnknown => '대국 날짜 알 수 없음';

  @override
  String get savedGameVersionUnsupported =>
      '지원하지 않는 형식의 저장 데이터입니다. Mobile Maia를 업데이트한 후 열어 주세요. 이 데이터는 보존되어 있습니다.';

  @override
  String get gameStorageFailed => '저장된 대국에 접근할 수 없습니다. 다시 시도해 주세요.';

  @override
  String get savedGamesUpdating => '저장된 대국을 업데이트하는 중…';

  @override
  String get savedGamesUpdateFailed =>
      '일부 저장된 대국을 업데이트하지 못했습니다. 대국은 안전하며 다음에 다시 시도합니다.';

  @override
  String get savedGamesSetAside => '일부 저장된 대국을 업데이트하지 못했습니다. 파일은 보관되어 있습니다.';

  @override
  String recentWinResult(String result) {
    return '승리 ($result)';
  }

  @override
  String recentLossResult(String result) {
    return '패배 ($result)';
  }

  @override
  String recentDrawResult(String result) {
    return '무승부 ($result)';
  }

  @override
  String get electronicBoard => '전자 체스보드';

  @override
  String get connectBoard => '체스보드 연결';

  @override
  String get chooseBoard => '체스보드 선택';

  @override
  String get chooseAnotherBoard => '다른 체스보드 선택';

  @override
  String get boardSearching => '체스보드 검색 중…';

  @override
  String get boardConnecting => '체스보드 연결 중…';

  @override
  String get boardConnectionError => '연결하지 못했습니다. 블루투스와 체스보드를 확인한 뒤 다시 시도하세요.';

  @override
  String get boardStartingPosition => '체스보드에 표준 시작 포지션을 배치하세요.';

  @override
  String get boardGameRestriction => '전자 체스보드 대국에는 시간 제한이 없습니다.';

  @override
  String get boardConfirmSetup => '시작 포지션을 배치했습니다';

  @override
  String get boardConfirmSetupHelp =>
      '시작 전에 모든 기물을 확인하세요. 이 체스보드는 기물의 종류를 식별할 수 없습니다.';

  @override
  String get boardChooseMove => '체스보드에서 둔 수 확인';

  @override
  String get boardAmbiguousMove => '체스보드가 이 수들을 구별할 수 없습니다. 실제로 둔 수를 선택하세요.';

  @override
  String get boardUnavailable => '체스보드가 준비되지 않았습니다. 다시 연결하거나 휴대전화에서 계속하세요.';

  @override
  String get boardNewGameConfirmInstruction =>
      '2.5초 안에 NEW GAME을 다시 눌러 확인하거나 아래 버튼을 사용하세요.';

  @override
  String get boardNewGameConfirmationExpired =>
      '체스보드에서 확인하려면 2.5초 안에 NEW GAME을 두 번 누르세요.';

  @override
  String get boardPhysicalMove => '체스보드에서 수를 완성하세요.';

  @override
  String get boardResetPhysical => '계속하기 전에 체스보드를 화면에 표시된 포지션으로 되돌리세요.';

  @override
  String get boardNoResults => '지원되는 체스보드를 찾지 못했습니다. 체스보드를 깨운 뒤 다시 시도하세요.';

  @override
  String get boardWaitingForSelection => '연결할 체스보드를 선택하세요.';

  @override
  String get boardReconnect => '체스보드 다시 연결';

  @override
  String get boardMotorRecovery =>
      '휴대전화에서 계속하세요. 체스보드의 모터 상태를 안전하게 복원할 수 없습니다.';

  @override
  String get boardConfirmPosition => '실제 체스보드 포지션 확인';

  @override
  String get boardConfirmPositionHelp => '모든 기물이 화면에 표시된 포지션과 일치하는지 확인하세요.';

  @override
  String get maiaHistorySetting => '이전 포지션 사용';

  @override
  String get maiaHistoryHelp =>
      'Maia가 수를 선택할 때 이전 포지션을 최대 7개까지 활용하도록 합니다. 79M 모델을 사용한 저희 테스트에서는 사람의 수를 예측하는 정확도가 약 2%포인트 높아졌지만, 낮은 레이팅의 오프닝에서 상대의 수를 반복해서 따라 하기도 했습니다. 현재는 꺼 두는 것을 권장합니다.';

  @override
  String get maiaHistoryResearch => '이전 포지션 연구 읽기 (영어)';

  @override
  String get maiaHistoryOn => '이전 포지션: 켜짐';

  @override
  String get maiaHistoryOff => '이전 포지션: 꺼짐';

  @override
  String get chessboardDeviceName => '체스보드';

  @override
  String namedBoardConnected(String boardName) {
    return '$boardName 연결됨';
  }

  @override
  String namedBoardDisconnected(String boardName) {
    return '$boardName 연결 끊김';
  }

  @override
  String get saveMaiaSamplingData => 'Maia 수 선택 데이터 저장';

  @override
  String get samplingDataHelp =>
      'Maia가 어떻게 두는지 살펴볼 수 있도록 수별 확률, 설정, 선택한 수를 이 기기에 저장합니다.\n\n내보낸 파일에는 보드 포지션, 수 기록, 모델 입력 및 선택 결과가 포함됩니다.\n\n데이터가 기록된 최근 대국 10개를 저장하고 최신 대국부터 보여 줍니다. 저장 용량 한도에 도달하면 이전 대국 데이터가 더 일찍 삭제될 수 있습니다. 이 데이터는 최근 대국과 별개입니다.\n\nMaia의 작동 원리를 기술적으로 자세히 연구하고 싶다면 이 기능을 사용하세요. 데이터는 앱 안에서 볼 수 없습니다. 일부 데이터를 보기 쉽게 정리한 HTML 파일이나 기록된 모든 데이터가 담긴 JSONL 파일로 내보낼 수 있습니다.\n\n기본값은 꺼짐이며, Maia의 작동 원리를 연구하려는 경우가 아니라면 꺼 두는 것을 권장합니다.';

  @override
  String get clearSamplingData => '수 선택 데이터 삭제';

  @override
  String samplingDataStatus(int count) {
    return '판단 $count개 저장됨';
  }

  @override
  String get samplingDataError => '수 선택 데이터에 접근할 수 없습니다. 대국에는 영향이 없습니다.';

  @override
  String get samplingSave => '저장하기…';

  @override
  String get samplingShare => '공유…';

  @override
  String get samplingSummary => 'Maia의 수 선택';

  @override
  String get samplingReadable => '읽기 쉬운 보고서 (HTML)';

  @override
  String get samplingReadableHint => '브라우저에서 수, 확률, 보드 그림을 볼 수 있습니다.';

  @override
  String get samplingResearchHint => '기술 분석을 위한 모델의 원시 입력과 출력입니다.';

  @override
  String get samplingReportExplanation =>
      '백분율은 당시 온도와 Top-P 설정을 적용한 뒤 각 수가 선택될 확률입니다. 승률이나 수의 좋고 나쁨을 나타내는 점수가 아닙니다.';

  @override
  String get samplingReportPartial =>
      '기록된 Maia의 판단만 표시하며, 전체 기보는 아닙니다. 무르기나 재시도로 같은 수 번호가 반복될 수 있습니다.';

  @override
  String get samplingReportMissing =>
      '일부 기록이 삭제되었거나 저장되지 않았습니다. 보고서에 누락된 내용이 있을 수 있습니다.';

  @override
  String get samplingPlayed => '둔 수';

  @override
  String get samplingNotPlayed => '실제로 둔 기록 없음';

  @override
  String get samplingAlternatives => '선택 가능성이 높은 다른 수';

  @override
  String samplingGame(String number) {
    return '대국 $number';
  }

  @override
  String samplingRecords(String count) {
    return '기록된 판단: $count';
  }

  @override
  String get samplingMostProbable => '선택 확률이 가장 높은 수';

  @override
  String get samplingPlayedMostProbable => '선택 확률이 가장 높은 수를 두었습니다';

  @override
  String samplingChance(String move, String odds) {
    return '$move 선택 확률은 약 $odds분의 1이었습니다.';
  }

  @override
  String samplingCertain(String move) {
    return '$move 선택 확률은 100%였습니다.';
  }

  @override
  String samplingAlmostCertain(String move) {
    return '$move 선택 확률은 거의 100%였습니다.';
  }

  @override
  String get samplingReportRetention =>
      '최근 기록한 10개 대국을 저장하고 최신순으로 표시합니다. 저장 용량 한도에 도달하면 이전 대국이 더 일찍 삭제될 수 있습니다.';

  @override
  String get samplingJumpToGame => '대국으로 이동';

  @override
  String get samplingBackToGames => '대국 목록으로 돌아가기';

  @override
  String get samplingIncomplete => '미완료';

  @override
  String get samplingUnknownResult => '결과 알 수 없음';

  @override
  String get samplingOpeningUnknown => '오프닝 알 수 없음';

  @override
  String get samplingTimeUnknown => '시간 알 수 없음';

  @override
  String get samplingWin => '승리';

  @override
  String get samplingLoss => '패배';

  @override
  String get samplingDraw => '무승부';

  @override
  String get samplingDeleteData => '데이터 삭제';

  @override
  String get samplingClearConfirmation =>
      'Maia의 수 선택 데이터를 모두 삭제할까요? 복구할 수 없습니다.';

  @override
  String get analysisSettings => '분석 설정';

  @override
  String get samplingData => '수 선택 데이터';

  @override
  String get resetSettingsDefaultsScope =>
      '이 설정과 엔드게임 연습 설정을 초기화합니다. 저장된 대국, 이어 할 수 있는 연습과 수 선택 데이터는 유지됩니다.';

  @override
  String get settingsResetError => '일부 설정을 초기화하지 못했습니다. 다시 시도해 주세요.';

  @override
  String get resetSettingsConfirmation => '모든 설정을 기본값으로 되돌릴까요?';

  @override
  String get resetSettingsKeepData => '저장된 대국, 이어 할 수 있는 연습과 수 선택 데이터는 유지됩니다.';

  @override
  String get resetSettingsAction => '설정 초기화';

  @override
  String get samplingHelpIntro =>
      '온도와 Top-P는 함께 Maia의 플레이가 얼마나 다양한지를 결정합니다.\n\n온도 1.0, Top-P 0.95로 설정하고 오프닝 다양성 최대화를 켜 두는 것을 권장합니다. 이것이 기본 설정입니다. 저희 연구에 따르면 사람다운 플레이, 다양한 오프닝, 뜻밖의 블런더 감소 사이에서 좋은 균형을 이룹니다.\n\n아래에서 각 설정의 작동 방식을 설명합니다.';

  @override
  String get samplingHelpVariety =>
      '온도\n\n온도가 0이면 Maia는 선택한 Elo의 플레이어가 가장 많이 둘 것으로 예측한 수를 항상 둡니다. 이를 기술적으로 argmax라고 합니다.\n\n온도가 1이면 Maia는 선택한 Elo의 플레이어가 둘 수 있다고 예측한 모든 수를 고려하고, 각 수의 확률에 따라 선택합니다.\n\n온도가 0과 1 사이이면 Maia는 더 가능성이 높다고 판단한 수에 더 큰 비중을 둡니다. 온도가 낮을수록 Maia의 선택을 예측하기 쉬워집니다.\n\n예를 들어, 79M 모델에서 양쪽 플레이어의 레이팅 입력을 모두 1600으로 설정한 저희 테스트에서 Maia가 백으로 두는 첫 수의 확률은 대략 다음과 같았습니다.\n\n• 1. e4: 64%\n• 1. d4: 25%\n• 1. c4: 3%\n• 나머지 모든 수의 합계: 8%\n\n온도가 0이면 Maia는 항상 1. e4를 두었습니다.\n\n온도가 0.5이면 약 86%는 1. e4, 약 13%는 1. d4를 두었습니다. 다른 수도 가능했지만, 모두 합쳐 1% 미만이었습니다.\n\n온도가 1이면 Maia는 위에 나열된 원래 확률을 따랐습니다.';

  @override
  String get samplingHelpDefaults =>
      'Top-P\n\nTop-P는 온도로 확률을 조정한 뒤 선택할 수 있는 수를 걸러 냅니다.\n\nTop-P가 1이면 필터링하지 않습니다. 모든 후보 수가 온도로 조정된 확률에 따라 선택될 수 있습니다.\n\nTop-P가 0.95이면 Maia는 확률이 높은 수부터 합계 확률이 95% 이상이 될 때까지 남긴 다음, 그중에서 선택합니다. 제외된 수들의 합계 확률은 최대 5%입니다.\n\nTop-P가 0이면 Maia는 항상 가장 확률이 높은 수를 선택합니다. 온도 0과 효과가 같습니다. 둘 중 하나만 0으로 설정해도 argmax가 됩니다.\n\n앞의 오프닝 예에서 온도 1, Top-P 0.60으로 설정하면 Maia는 항상 1. e4를 둡니다. 이 수 하나만으로 확률의 약 64%를 차지하므로, 60% 기준에 도달하는 데 다른 수가 필요하지 않습니다.';

  @override
  String get samplingHelpStrength =>
      '이 설정들은 Maia의 플레이에 어떤 영향을 줄까요?\n\nTop-P는 Maia의 어깨 위에 앉은 천사라고 생각하면 됩니다. 0에서는 천사가 Maia에게 확률이 낮은 수를 무시하라고 말합니다. 여기에는 블런더나 무리한 수도 포함될 수 있습니다. 1.0에서는 천사가 떠나고, Maia는 가장 엉뚱하고 나올 가능성이 낮은 수까지 고를 수 있습니다.\n\n레이팅 설정 1600에서 진행한 직접 대결 테스트에서는 argmax가 온도 1.0 / Top-P 1.0보다 약 300 Elo에 해당하는 우위를 보였습니다. 하지만 argmax는 오프닝 선택도 주로 메인라인 위주의 좁은 범위로 제한했습니다.';

  @override
  String get samplingHelpArgmax =>
      '그래서 오프닝 다양성 최대화를 도입했습니다. 이 스위치를 켜면 양쪽이 각각 두는 처음 다섯 수 동안 Maia가 온도 1.0, Top-P 1.0으로 둡니다. 오프닝에서 놀라운 수를 볼 수도 있습니다! 여섯 번째 수부터는 지정한 설정으로 돌아갑니다.';

  @override
  String get samplingHelpTopP =>
      '오프닝 다양성 최대화를 켜 둔 채 온도는 1.0, Top-P는 0.95로 유지하는 것을 권장합니다. 창의적인 플레이어의 어깨 위에 천사가 앉아 적어도 지나치게 엉뚱한 수는 두지 않도록 말려 주는 셈입니다. 제외되는 것은 확률이 가장 낮은 수들 중 합계 확률이 최대 5%인 부분입니다. 이런 수는 묘수일 수도 있지만, 어이없는 블런더일 수도 있습니다. 따라서 오프닝의 다양성, 미들게임의 창의성, 그리고 확률이 매우 낮은 블런더 일부를 제외해 얻는 더 강한 플레이 사이에서 좋은 균형을 기대할 수 있습니다.\n\n도전할 자신이 있다면 온도 0을 선택해 보세요. 저희 테스트에서 가장 강한 플레이를 보였습니다. 행운을 빕니다!';

  @override
  String get samplingHelpResearchIntro =>
      '이 선택의 근거가 된 연구와 전체 결과 링크를 시각적 가이드에서 확인하세요.';

  @override
  String get samplingFullVarietyNotice =>
      '온도와 Top-P가 1.0 / 1.0이면 Maia가 뜻밖의 블런더를 더 자주 둘 수 있습니다.';

  @override
  String get samplingArgmaxNotice =>
      '온도 또는 Top-P가 0이면 Maia가 더 강해질 수 있습니다. 행운을 빕니다!';

  @override
  String get topPNotUsedTitle => 'Top-P를 사용하지 않는 이유';

  @override
  String get topPNotUsedHelp =>
      '온도가 0이면 Maia는 항상 가장 확률 높은 수를 골라 Top-P가 영향을 주지 않습니다. Top-P 값은 저장되며 온도를 높이면 다시 사용할 수 있습니다. 오프닝 다양성을 켠 경우 양쪽의 처음 다섯 수에는 여전히 1.0 / 1.0을 사용합니다.';

  @override
  String get samplingLowerNotice => '온도나 Top-P를 낮추면 Maia가 더 강하게 둘 수 있습니다.';

  @override
  String get appearance => '테마';

  @override
  String get appearanceSystemColors => '시스템 색상 사용';

  @override
  String get appearanceSystemColorsHelp => 'Android 색상 팔레트에 맞추기';

  @override
  String get appearanceSystemColorsUnavailable =>
      '이 기기에서는 사용할 수 없습니다. Android 12 이상이 필요합니다.';

  @override
  String get appearancePureBlack => '완전한 검정 배경';

  @override
  String get appearancePureBlackHelp => '다크 모드에서 배경을 완전한 검정으로 표시';

  @override
  String get appearancePreferenceError =>
      '화면 모양을 변경했지만 저장하지 못했습니다. 다시 시도해 주세요.';

  @override
  String get appearanceTheme => '배경';

  @override
  String get appearanceLight => '밝게';

  @override
  String get appearanceDark => '어둡게';

  @override
  String get appearanceSystemDefault => '기기 테마';

  @override
  String get boardSettings => '보드';

  @override
  String get boardCoordinates => '보드 좌표';

  @override
  String get boardLegalMoves => '합법적인 이동 칸';

  @override
  String get boardLastMove => '마지막 수 강조';

  @override
  String get boardAnimation => '기물 움직임 애니메이션';

  @override
  String get boardMagnify => '드래그 중 기물 확대';

  @override
  String get boardDragTarget => '드래그 중 착지점 강조';

  @override
  String get boardTargetCircle => '원';

  @override
  String get boardTargetSquare => '사각형';

  @override
  String get boardTargetNone => '없음';

  @override
  String get boardPreferenceError => '보드 설정을 저장하지 못했습니다. 다시 시도해 주세요.';

  @override
  String get boardDesign => '보드';

  @override
  String get boardPieceSet => '기물 세트';

  @override
  String get showMaiaScore => 'Maia 승리(득점) % 표시';

  @override
  String get maiaScore => 'Maia 점수';

  @override
  String get maiaScoreEqual => '대등';

  @override
  String get maiaScoreHelp =>
      '화면 상단에 Maia가 평가한 승리(득점) 가능성을 표시합니다.\n흰색 또는 검은색 점은 이 백분율이 어느 쪽을 나타내는지 알려 줍니다.';

  @override
  String get maiaScoreExpectedHelp =>
      '예를 들어 “백 60%”는 이 포지션에서 100판을 두면 백이 약 60점을 얻을 것으로 Maia가 추정한다는 뜻입니다. 승리는 1점, 무승부는 ½점입니다.';

  @override
  String get maiaScoreInputsHelp =>
      '추정치는 선택한 Maia 분석 레이팅을 양쪽 선수에 적용합니다. Maia 두 개를 활성화하면 각각 자신의 레이팅에 따른 추정치를 표시합니다.';

  @override
  String get maiaScorePreferenceError => 'Maia 점수 설정을 저장하지 못했습니다. 다시 시도해 주세요.';

  @override
  String get maiaScoreResearchLink => 'Maia 점수는 얼마나 믿을 수 있을까요? (영문)';

  @override
  String get maiaScoreStockfishHelp =>
      'Stockfish 평가와 비교하면 도움이 될 수 있습니다. Stockfish가 한쪽이 더 낫다고 평가하더라도, 사람이 그 이점을 승리로 연결할 올바른 수를 찾기 쉽다는 뜻은 아닙니다!';

  @override
  String get editorMoveTool => '기물 이동';

  @override
  String get editorEraseTool => '기물 지우기';

  @override
  String get editorEmptySquare => '빈 칸';

  @override
  String get editorPositionSettings => '포지션 설정';

  @override
  String get editorShareFen => 'FEN 공유';

  @override
  String get editorHalfmoveClock => '반수 카운터';

  @override
  String get editorFullmoveNumber => '수 번호';

  @override
  String get editorWhitePawn => '백 폰';

  @override
  String get editorWhiteKnight => '백 나이트';

  @override
  String get editorWhiteBishop => '백 비숍';

  @override
  String get editorWhiteRook => '백 룩';

  @override
  String get editorWhiteQueen => '백 퀸';

  @override
  String get editorWhiteKing => '백 킹';

  @override
  String get editorBlackPawn => '흑 폰';

  @override
  String get editorBlackKnight => '흑 나이트';

  @override
  String get editorBlackBishop => '흑 비숍';

  @override
  String get editorBlackRook => '흑 룩';

  @override
  String get editorBlackQueen => '흑 퀸';

  @override
  String get editorBlackKing => '흑 킹';

  @override
  String get continuationUseBoard => '전자 체스보드 사용';

  @override
  String get continuationConnectHelp => '지원되는 체스보드를 연결하세요.';

  @override
  String get continuationBoardUntimed => '전자 체스보드 대국에는 시간 제한이 없습니다.';

  @override
  String get continuationSetUpBoard => '기물 배치';

  @override
  String get continuationSetupHelp =>
      '화면에 표시된 포지션을 체스보드에 배치하세요. 기물 배치가 일치하면 대국이 시작됩니다.';

  @override
  String get continuationBoardUnsupported =>
      '현재 특정 포지션에서 이어서 두는 기능은 Chessnut 체스보드만 지원합니다.';

  @override
  String get saveDevDiagnostics => 'Dev 진단 정보 저장…';

  @override
  String get devDiagnosticsHelp =>
      'Dev는 최근 앱 동작과 Grand Kingdom의 수 및 보드 통신 세부 정보를 이 기기에 기록합니다. 오래된 데이터는 자동으로 삭제됩니다. 사진과 블루투스 주소는 기록하지 않으며 자동으로 업로드하지 않습니다. 공유하려는 경우에만 내보내세요.';

  @override
  String get devDiagnosticsExportFailed => 'Dev 진단 정보를 저장하지 못했습니다.';

  @override
  String get boardPromotionTitle => 'Maia의 승진 확인';

  @override
  String boardPromotionMove(String square, String piece) {
    return '$square: $piece. 폰을 교체하세요.';
  }

  @override
  String get boardPromotionHelp =>
      '모터가 멈출 때까지 기다리세요. 폰을 지정된 기물로 교체하고 실제 체스판의 모든 기물이 화면과 일치하는지 확인하세요. 이동이 끝나지 않았거나 확실하지 않으면 앱에서 대국을 계속하세요.';

  @override
  String get boardPromotionReplaced => '모터가 멈췄고 폰을 교체했으며 모든 기물이 화면과 일치합니다.';

  @override
  String get recentExportGames => '대국 내보내기';

  @override
  String pgnCollectionImported(int count) {
    return '최근 대국에 $count개 대국을 추가했습니다.';
  }

  @override
  String get recentExportGameTooLarge => '선택한 대국이 대국당 5 MB 제한을 초과합니다.';

  @override
  String recentExportGameFailed(String game, String date) {
    return '“$game”($date)을(를) 내보낼 수 없습니다. 저장된 대국은 변경되지 않았습니다.';
  }

  @override
  String get recentExportFailed => '선택한 대국을 내보낼 수 없습니다. 저장된 대국은 변경되지 않았습니다.';

  @override
  String get settingsDiagnostics => '진단';

  @override
  String get pgnImportProgress => '기보를 가져오는 중…';

  @override
  String pgnCollectionImportSummary(int imported, int duplicates) {
    return '기보 $imported개 가져옴 · 중복 $duplicates개 건너뜀';
  }

  @override
  String pgnCollectionSkipped(int count) {
    return '대국 $count개를 가져오지 못했습니다';
  }

  @override
  String get includeAnalysisAnnotations => '분석 포함';

  @override
  String get analysisSaveFailed => '분석을 저장하지 못했습니다. 대국은 변경되지 않았습니다.';

  @override
  String get scanBoard => '체스판 스캔';

  @override
  String get scanCamera => '카메라';

  @override
  String get scanTakePhoto => '사진 촬영';

  @override
  String get scanChoosePhoto => '이미지 선택';

  @override
  String get scanReadingBoard => '체스판을 읽는 중…';

  @override
  String get scanReadFailed => '이 사진에서 체스판을 읽을 수 없습니다.';

  @override
  String get scanNoBoard => '전체 체스판을 찾을 수 없습니다. 다른 사진을 사용해 보세요.';

  @override
  String get scanImageTooLarge => '16 MiB보다 작은 이미지를 선택하세요.';

  @override
  String get scanSourceUnavailable => '이 방식으로 사진을 가져올 수 있는 앱이 없습니다.';

  @override
  String get editorRotatePosition => '기물 배치 180° 회전';

  @override
  String get endgameDrills => '엔드게임 연습';

  @override
  String get drill => '연습';

  @override
  String get drillIncludePawns => '폰 포함';

  @override
  String get drillQueen => '퀸 대 킹';

  @override
  String get drillTwoQueens => '퀸 둘 대 킹';

  @override
  String get drillQueenRook => '퀸과 룩 대 킹';

  @override
  String get drillTwoRooks => '룩 둘 대 킹';

  @override
  String get drillRook => '룩 대 킹';

  @override
  String get drillBishops => '비숍 둘 대 킹';

  @override
  String get drillBishopKnight => '비숍과 나이트 대 킹';

  @override
  String get drillTwoPawns => '연결된 폰 둘 대 킹';

  @override
  String get drillRookPawn => '룩과 폰 대 킹';

  @override
  String get drillRookThreePawns => '룩 + 서로 연결된 폰 세 개 대 룩';

  @override
  String get drillLucena => '루세나 포지션';

  @override
  String get drillPhilidor => '필리도어 포지션';

  @override
  String get drillCheckmateGoal => 'Maia 체크메이트하기';

  @override
  String get drillWinGoal => '대국에서 승리하기';

  @override
  String get drillDrawGoal => '무승부 지키기';

  @override
  String drillRatingValue(String rating) {
    return 'Maia 레이팅 · $rating';
  }

  @override
  String get drillResume => '재개';

  @override
  String get drillNewPosition => '새 포지션';

  @override
  String get drillCheckmate => '체크메이트';

  @override
  String get drillCheckmated => '체크메이트당함';

  @override
  String get drillDrawHeld => '무승부를 지켰습니다';

  @override
  String get drillDraw => '무승부';

  @override
  String get drillPositionUnavailable => '포지션을 준비할 수 없습니다. 현재 연습은 유지됩니다.';

  @override
  String get drillSaveGame => '저장하기';

  @override
  String get drillSaved => '최근 대국에 저장했습니다';

  @override
  String get drillStorageError => '연습을 저장할 수 없습니다. 다시 시도한 후 계속하세요.';

  @override
  String get drillTimeInvalid => '제한 시간은 1~3600초, 추가 시간은 0~30초로 설정하세요.';

  @override
  String get drillPawnWin => '폰 엔드게임: 승리';

  @override
  String get drillPawnDraw => '폰 엔드게임: 무승부 지키기';

  @override
  String get drillMoveToStart => '기물을 움직이면 시작';

  @override
  String get drillClockSummary => '첫 수를 두면 양쪽 시계가 시작됩니다 · Maia에게 30초가 추가됩니다';

  @override
  String get drillLeaveUnsaved => '최근 수를 저장하지 못했습니다. 그래도 나가시겠습니까?';

  @override
  String get drillQueenPieces => '퀸과 킹 + 추가 기물';

  @override
  String get drillTwoQueensPieces => '퀸 두 개 + 추가 기물';

  @override
  String get drillReturnToMenu => '연습 메뉴';

  @override
  String get drillTechnique => '목표와 기법';

  @override
  String get drillPracticeTips => '연습 도움말';

  @override
  String get drillPracticeMaster => '시간 압박 속 엔드게임의 달인이 되세요!';

  @override
  String get drillPracticeRepetition =>
      '눈을 감고도, 잠결에도 할 수 있을 만큼 패턴을 반복해서 연습하세요.';

  @override
  String get drillPracticePremoves =>
      '설정에서 여러 수 미리두기를 켜고, 연습에서 최대한 미리두기를 사용하며, 제한 시간을 서서히 몇 초까지 줄이는 것을 권장합니다.';

  @override
  String get drillTechniquePawnWin =>
      '킹과 오포지션으로 패스드 폰을 만들거나 호위하세요. 승진한 뒤 체크메이트하세요.';

  @override
  String get drillTechniquePawnDraw =>
      '오포지션, 중요한 칸과 적극적인 킹으로 승진을 막고 무승부를 지키세요.';

  @override
  String get drillTechniqueQueen =>
      '퀸이 떠난 칸으로 킹을 옮기며 함께 전진하세요. 상대 킹을 구석으로 몰고 스테일메이트를 피하며 메이트하세요.';

  @override
  String get drillTechniqueQueenPieces =>
      '퀸으로 안전한 구역을 만드세요. 미리두기로 여분의 기물과 폰을 그 뒤로 옮기고, 여분의 비숍 대각선을 막은 뒤 킹과 퀸으로 메이트하세요.';

  @override
  String get drillTechniqueTwoQueens =>
      '보호되는 두 퀸을 번갈아 전진시켜 사다리 메이트를 만드세요. 필요하면 마지막 연속 체크 전에 두 퀸이 서로 지키게 해 스테일메이트를 피하세요.';

  @override
  String get drillTechniqueTwoQueensPieces =>
      '미리두기로 킹, 여분의 기물과 폰을 퀸의 길에서 치우세요. 보호되는 두 퀸으로 사다리 메이트를 만들고 마지막 연속 체크 전에 두 퀸이 서로 지키게 해 스테일메이트를 피하세요.';

  @override
  String get drillTechniqueTwoPawns =>
      '폰을 연결한 채 킹의 지원으로 전진하세요. 승진을 이룬 뒤 메이트하세요.';

  @override
  String get drillTechniqueQueenRook =>
      '룩을 상대 킹 가까이에 두고 퀸이 뒤에서 지원하게 하세요. 두 기물을 번갈아 전진시켜 사다리를 만드세요.';

  @override
  String get drillTechniqueTwoRooks =>
      '룩 사다리를 사용하고 공격받는 룩은 안전한 쪽으로 옮기세요. 킹이 참여하면 룩–킹–룩 패턴을 연습하세요.';

  @override
  String get drillTechniqueRook =>
      '상대 킹의 공간을 줄이고 내 킹을 가까이 보내세요. 체크로 쫓기보다 오포지션과 대기 수를 사용하세요.';

  @override
  String get drillTechniqueRookPawn =>
      '서로 보호하는 킹–룩–폰 대형을 미리두기로 전진시키세요. 승진 후에는 퀸과 룩의 사다리를 사용하세요.';

  @override
  String get drillTechniqueRookThreePawns =>
      '킹과 룩으로 연결된 폰을 지원하며 전진하세요. 상대 룩 맞은편의 폰을 밀고 승진할 수 있도록 단순화하세요.';

  @override
  String get drillTechniqueBishops =>
      '킹과 비숍이 협력해 상대 킹을 가장자리에서 구석으로 모세요. 마지막 연속 체크 전까지 탈출 수를 남기세요.';

  @override
  String get drillTechniqueBishopKnight =>
      '나이트의 W자 경로와 세 기물의 협력으로 상대 킹을 비숍과 같은 색 구석으로 모세요.';

  @override
  String get drillTechniqueLucena =>
      '룩으로 다리를 만들어 킹을 체크에서 보호하세요. 킹을 폰 앞에서 빼고 룩을 방패로 승진하세요.';

  @override
  String get drillTechniquePhilidor =>
      '폰이 전진하기 전에는 수비 룩을 내 쪽 세 번째 랭크에 두세요. 폰이 전진하면 뒤에서 체크하세요.';

  @override
  String drillMoveCount(int count) {
    return '$count수';
  }

  @override
  String get scanPreparingPhoto => '사진 준비 중…';

  @override
  String get scanLoadingScanner => '스캐너 불러오는 중…';

  @override
  String get scanFindingBoard => '체스판 찾는 중…';

  @override
  String get scanPreparingBoard => '체스판 준비 중…';

  @override
  String get scanReadingPieces => '기물 읽는 중…';

  @override
  String scanStageProgress(int current, int total) {
    return '$total단계 중 $current단계';
  }

  @override
  String scanElapsed(int seconds) {
    return '경과 시간: $seconds초';
  }

  @override
  String get scanStillProcessing => '기기에서 계속 처리하고 있습니다…';

  @override
  String get claimADraw => '무승부 처리';

  @override
  String get threefoldRepetition => '3회 동형반복';

  @override
  String get fiftyMovesWithoutProgress => '진전 없이 50수 소모';

  @override
  String pgnGameCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count개의 대국',
    );
    return '$_temp0';
  }

  @override
  String get tenthsOfSeconds => '남은 시간을 0.1초 단위로 표시';

  @override
  String get whenTimeRemainingLessThanTenSeconds => '남은 시간이 10초 미만일 때';

  @override
  String get always => '항상';

  @override
  String get never => '안 함';

  @override
  String get savedPositionRecoveryLimited =>
      '저장된 포지션을 복원하지 못했습니다. 보존 가능한 대국은 최근 대국에 있습니다. 분석, 편집 가능한 변화 수순 또는 드릴 진행 상황이 손실될 수 있습니다. 계속 플레이할 수 있습니다.';

  @override
  String get importPgn => 'PGN 가져오기';

  @override
  String get menu => '메뉴';

  @override
  String get copied => '복사 완료.';

  @override
  String get gameOver => '대국 종료';

  @override
  String get play => '플레이';

  @override
  String get gameSaveFailed => '최근 수를 저장하지 못했습니다.';

  @override
  String get boardPermissionSettings =>
      'Android 앱 설정에서 근처 기기 또는 위치 권한을 허용한 후 보드를 다시 연결하세요.';

  @override
  String get openSettings => '설정 열기';

  @override
  String get openSettingsFailed => 'Android 앱 설정을 열 수 없습니다.';

  @override
  String get help => '도움말:';

  @override
  String get stalemate => '스테일메이트';

  @override
  String get insufficientMaterial => '기물 부족';

  @override
  String get seventyFiveMoveRule => '75수 규칙';

  @override
  String get fivefoldRepetition => '다섯 번 동형반복';

  @override
  String get noAppCanOpenLink => '이 링크를 열 수 있는 앱이 없습니다.';

  @override
  String get drillInitialTimeSeconds => '초기 제한 시간(초)';

  @override
  String confirmPgnImport(int count) {
    return '최근 게임에 $count개 게임을 가져올까요?';
  }

  @override
  String get importAction => '가져오기';

  @override
  String get clearAnalysisConfirmation => '모든 수와 변화 수순을 지울까요?';

  @override
  String get aboutLichessCredits =>
      '화면 포커스 처리, 체스 시계 및 기보 트리에 Lichess Mobile의 코드를 수정하여 사용합니다(GPL-3.0).';

  @override
  String get aboutScannerCredits =>
      '오프라인 체스판 인식은 Open Board Scanner의 코드와 모델을 사용합니다(AGPL-3.0-only). 모델 및 학습 데이터 출처는 라이선스 보기에서 확인할 수 있습니다.';

  @override
  String get classificationBook => '정석';

  @override
  String get classificationBookHelp => '알려진 오프닝 이론의 수입니다.';

  @override
  String bookMoveCountAction(String side, String count) {
    return '다음 정석 수 ($side, $count)';
  }

  @override
  String get expandAnalysis => '분석 확대';

  @override
  String get yes => '예';

  @override
  String get no => '아니오';

  @override
  String get mobileAreYouSure => '확실하십니까?';

  @override
  String get recentImported => '가져옴';

  @override
  String recentVsMaia(String rating) {
    return 'vs Maia $rating';
  }

  @override
  String get filterGames => '대국 필터';

  @override
  String get side => '색';

  @override
  String get apply => '저장';

  @override
  String get wins => '승리';

  @override
  String get losses => '패배';

  @override
  String get draws => '무승부';

  @override
  String get games => '대국';

  @override
  String get noGameFound => '대국을 찾을 수 없습니다';

  @override
  String get results => '결과';

  @override
  String get recentFinished => '종료됨';

  @override
  String get claimDrawOnThreefoldRepetitionAutomatically =>
      '3회 동형반복 시 자동으로 무승부 요청';
}
