// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get about => '关于';

  @override
  String get analysisBoard => '分析面板';

  @override
  String get back => '返回';

  @override
  String get black => '黑方';

  @override
  String get cancelPremoves => '取消预走棋';

  @override
  String get disconnect => '断开连接';

  @override
  String get engineSettings => '引擎设置';

  @override
  String get gameReady => '对局已准备就绪';

  @override
  String get gameSettings => '对局设置';

  @override
  String get home => '首页';

  @override
  String get random => '随机';

  @override
  String get recentGames => '最近对局';

  @override
  String get resign => '认输';

  @override
  String get settings => '设置';

  @override
  String get timeControl => '时间限制';

  @override
  String get white => '白方';

  @override
  String get unlimited => '无限制';

  @override
  String get custom => '自定义';

  @override
  String get seconds => '秒';

  @override
  String get yourSide => '执棋方';

  @override
  String get you => '你';

  @override
  String get systemDefault => '跟随系统';

  @override
  String get language => '语言';

  @override
  String get increment => '每步加秒';

  @override
  String get gameSounds => '对局音效';

  @override
  String get movesCapturesErrorsAndGameEnd => '走棋、吃子、错误及对局结束时的音效';

  @override
  String get hapticFeedback => '触控反馈';

  @override
  String get touchFeedbackForMovesChecksErrorsAndGameEnd => '走棋、将军、错误及对局结束时的振动';

  @override
  String get premoves => '预走棋';

  @override
  String get queueAMoveWhileMaiaIsThinking => '在 Maia 思考时预设下一步棋';

  @override
  String get oneHundredMsPremovePenalty => '每次预走棋扣除 100 毫秒';

  @override
  String get use01SecondsPerPremoveInTimedGames => '计时对局中每步预走棋扣除 0.1 秒';

  @override
  String get allowMultiplePremoves => '允许多步预走棋';

  @override
  String get queueASequenceAnIllegalMoveCancelsTheRest =>
      '可预设多步棋；若某一步无法合法走出，将取消该步及之后的预走棋';

  @override
  String get humanMoveTiming => '走棋前随机停顿';

  @override
  String get variableNaturalPausesBeforeMaiaMoves => 'Maia 走棋前加入时长不一的自然停顿';

  @override
  String get aboutTemperatureAndTopP => '关于温度和 Top-P';

  @override
  String get temperature => '温度';

  @override
  String get topP => 'Top-P';

  @override
  String get maxOpeningVariety => '开局多样性最大化';

  @override
  String get maxOpeningVarietyHelp =>
      '默认开启。双方前五步使用温度和Top-P 1.0 / 1.0，从第六步开始使用你配置的设置。这样可保留广泛的开局选择，同时在之后去掉部分低概率走法。恢复对局或从某局面继续时，也按该局面的回合数执行。\n\n在1.0 / 1.0时无需此选项：这些设置已在全局保留完整多样性，因此开关显示为关闭且不可选。';

  @override
  String get addSecondMaiaEngine => '添加第二个 Maia 引擎';

  @override
  String get compareAnotherMaiaRatingInAnalysisAndReview =>
      '在分析和复盘中比较另一等级分的 Maia';

  @override
  String get gameAnalysisQuality => '对局分析质量';

  @override
  String get resetSettingsDefaults => '恢复默认设置';

  @override
  String get boardSounds => '电子棋盘提示音';

  @override
  String get beepForCheckCheckmateAndCompletedIllegalMoves =>
      '将军、将杀或走完不合规则的一步棋时发出提示音。';

  @override
  String get copyDiagnostics => '复制诊断信息';

  @override
  String get newGame => '新的对局';

  @override
  String get shareAndExport => '分享与导出';

  @override
  String get savePgnFile => '保存 PGN 文件';

  @override
  String get sharePgn => '分享 PGN';

  @override
  String get copyPgn => '复制 PGN';

  @override
  String get copyFen => '复制 FEN';

  @override
  String get maiaErrorRetry => 'Maia 出错。重试';

  @override
  String get maiaErrorPleaseRetry => 'Maia 出错。请重试。';

  @override
  String get retry => '重试';

  @override
  String get maiaIsThinking => 'Maia 正在思考…';

  @override
  String get history => '历史局面';

  @override
  String get start => '初始局面';

  @override
  String get chessnutStatus => '棋盘状态';

  @override
  String get leaveCurrentGame => '离开当前对局？';

  @override
  String get cancel => '取消';

  @override
  String get continueAction => '继续';

  @override
  String get yourCompletedGameWillRemainInRecentGames => '已结束的对局仍会保留在“最近对局”中。';

  @override
  String get thisGameWillBePermanentlyErased => '该对局将被永久删除。';

  @override
  String get reset => '重置';

  @override
  String get flipBoard => '翻转棋盘';

  @override
  String get offerDraw => '提出和棋';

  @override
  String get takeBackMove => '悔棋';

  @override
  String get whiteIsVictorious => '白方胜局';

  @override
  String get blackIsVictorious => '黑方胜局';

  @override
  String get theGameIsADraw => '对局和棋。';

  @override
  String get rematch => '重赛';

  @override
  String get fast => '快速';

  @override
  String get balanced => '均衡';

  @override
  String get thorough => '详细';

  @override
  String get continueFromHere => '从此处继续';

  @override
  String get load => '加载';

  @override
  String get done => '完成';

  @override
  String get whiteToMove => '白方走棋';

  @override
  String get blackToMove => '黑方走棋';

  @override
  String get castlingRights => '王车易位权';

  @override
  String get whiteKingside => '白方短易位';

  @override
  String get whiteQueenside => '白方长易位';

  @override
  String get blackKingside => '黑方短易位';

  @override
  String get blackQueenside => '黑方长易位';

  @override
  String get enPassantTarget => '吃过路兵目标格';

  @override
  String get startingPosition => '起始局面';

  @override
  String get clearBoard => '清空棋盘';

  @override
  String get loadFen => '从 FEN 加载局面';

  @override
  String get openPgnFile => '打开 PGN 文件';

  @override
  String get clearMoves => '清除着法';

  @override
  String get boardEditor => '棋盘编辑器';

  @override
  String get endPosition => '最终局面';

  @override
  String get turnEngineOff => '关闭引擎';

  @override
  String get turnEngineOn => '开启引擎';

  @override
  String get moves => '着法列表';

  @override
  String get computerAnalysis => '电脑分析';

  @override
  String get backToGame => '返回对局';

  @override
  String get expandVariations => '展开变着';

  @override
  String get collapseVariations => '折叠变着';

  @override
  String get promoteVariation => '提升变着';

  @override
  String get mainLine => '主线';

  @override
  String get makeMainLine => '设为主线';

  @override
  String get deleteFromHere => '从此处开始删除';

  @override
  String get analyzing => '分析中…';

  @override
  String get noLegalMoves => '无合法着法';

  @override
  String get unavailable => '不可用';

  @override
  String get analysisFailed => '分析失败，请重试。';

  @override
  String get analysisStopped => '电脑分析已停止。';

  @override
  String get classifyingMoves => '正在对着法分类…';

  @override
  String get graphReadyClassifying => '图表已就绪 · 正在对着法分类…';

  @override
  String get stopAnalysis => '停止';

  @override
  String get runAnalysis => '运行电脑分析';

  @override
  String get analysisExplanation => '运行电脑分析以生成评估图表和白方、黑方的准确度。';

  @override
  String get pgnCopied => 'PGN 复制成功！';

  @override
  String get rawProbabilitiesExplanation => '模型原始概率已在所有合法着法间归一化，未应用温度和 Top-P。';

  @override
  String get showRawProbabilities => '显示所有模型原始概率';

  @override
  String get pasteFen => '在此处粘贴 FEN 文本';

  @override
  String get pastePgn => '在此处粘贴 PGN 文本';

  @override
  String get invalidPosition => '局面无效，请检查棋盘和 FEN。';

  @override
  String get pgnLoadFailed => '无法加载 PGN 棋谱，请检查文件或粘贴的文本。';

  @override
  String get goToNext => '转到下一个';

  @override
  String tapForNext(String label) {
    return '$label · 点击转到下一个';
  }

  @override
  String get notEnoughMoves => '着法数量不足';

  @override
  String get accuracy => '准确度';

  @override
  String get analysisGraph => '电脑分析图表';

  @override
  String maiaMoveProbabilities(int elo) {
    return 'Maia $elo 着法概率';
  }

  @override
  String otherProbability(String probability) {
    return '其他 $probability';
  }

  @override
  String otherLegalProbability(String probability) {
    return '其他合法着法 $probability';
  }

  @override
  String maiaProbabilitySemantics(String title, String moves) {
    return '$title。$moves。';
  }

  @override
  String analysisProgress(int completed, int total) {
    return '正在分析…已完成 $completed/$total 个局面';
  }

  @override
  String graphPosition(int position, int total, String score) {
    return '局面 $position/$total，$score';
  }

  @override
  String positionNumber(int position) {
    return '局面 $position';
  }

  @override
  String classificationCount(int count, String side, String classification) {
    return '$side的$classification：$count 步';
  }

  @override
  String get classificationBrilliant => '妙着';

  @override
  String get classificationGood => '好着';

  @override
  String get classificationInteresting => '趣味着法';

  @override
  String get classificationDubious => '可疑着法';

  @override
  String get classificationMistake => '错着';

  @override
  String get classificationBlunder => '败着';

  @override
  String get gameReview => '对局复盘';

  @override
  String materialPawn(int count) {
    return '$count 个兵';
  }

  @override
  String materialKnight(int count) {
    return '$count 个马';
  }

  @override
  String materialBishop(int count) {
    return '$count 个象';
  }

  @override
  String materialRook(int count) {
    return '$count 个车';
  }

  @override
  String materialQueen(int count) {
    return '$count 个后';
  }

  @override
  String materialAdvantage(String score) {
    return '子力优势 $score';
  }

  @override
  String materialDescription(String side, String description) {
    return '$side子力差距：$description';
  }

  @override
  String get previousMove => '上一步';

  @override
  String get nextMove => '下一步';

  @override
  String get beginning => '起始局面';

  @override
  String get latestPosition => '最新局面';

  @override
  String holdForDestination(String destination) {
    return '长按前往$destination';
  }

  @override
  String get phaseOpening => '开局';

  @override
  String get phaseMiddlegame => '中局';

  @override
  String get phaseEndgame => '残局';

  @override
  String get pieceQueen => '后';

  @override
  String get pieceRook => '车';

  @override
  String get pieceBishop => '象';

  @override
  String get pieceKnight => '马';

  @override
  String get recentIncomplete => '未完成';

  @override
  String get recentCompleted => '已完成';

  @override
  String get recentDeleteFailed => '无法删除已保存的对局。请重试。';

  @override
  String get recentOpenFailed => '无法打开已保存的对局。请重试。';

  @override
  String recentDeleteTitle(num count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '删除 $countString 局已保存的对局？';
  }

  @override
  String recentDeleteWarning(num count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '这 $countString 局已保存的对局将被永久删除。';
  }

  @override
  String get deleteAction => '删除';

  @override
  String get recentUpdating => '正在更新已保存的对局';

  @override
  String get recentClearSelection => '清除选择';

  @override
  String get recentSelectAll => '选择所有对局';

  @override
  String get recentSelectGames => '选择对局';

  @override
  String get recentDeleteAll => '删除所有对局';

  @override
  String recentSelectedCount(num count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '已选择 $countString 局';
  }

  @override
  String get recentLoadFailed => '无法加载已保存的对局。请重试。';

  @override
  String get recentEmpty => '已完成的对局，以及返回首页时保存的未完成对局，会显示在这里。';

  @override
  String get diagnosticsScreenError => 'Mobile Maia 的界面出现了错误。';

  @override
  String get diagnosticsScreenInstructions => '请复制诊断信息，并在发送时说明出现此界面前点击了什么。';

  @override
  String get pgnSaved => 'PGN 已保存';

  @override
  String pgnFilesSaved(int count) {
    return '已保存 $count 个 PGN 文件';
  }

  @override
  String get pgnExportFailed => '无法导出 PGN。你的对局仍保存在本机。';

  @override
  String get languagePreferenceError => '无法保存或恢复语言设置。对局数据不受影响，请重新选择语言。';

  @override
  String playRatingValue(String rating) {
    return '对手 Maia 的等级分：$rating';
  }

  @override
  String minutesValue(String minutes) {
    return '分钟：$minutes';
  }

  @override
  String incrementSecondsValue(String seconds) {
    return '每步加秒：$seconds 秒';
  }

  @override
  String get chooseSettings => '选择设置并开始对局。';

  @override
  String get gameRestored => '已恢复对局。';

  @override
  String get reconnectChessnut => '请重新连接 Chessnut 以继续。';

  @override
  String get chessnutConnectionError => 'Chessnut 连接出错。';

  @override
  String get searchingChessnut => '正在搜索 Chessnut…';

  @override
  String get couldNotConnectChessnut => '无法连接 Chessnut。';

  @override
  String get chessnutAndroidOnly => '电子棋盘功能仅支持Android。';

  @override
  String get chessnutIsDisconnected => 'Chessnut 未连接。';

  @override
  String get yourMove => '轮到你走棋。';

  @override
  String get yourMoveChessnut => '请在 Chessnut 上走棋。';

  @override
  String get chessnutReady => 'Chessnut 已就绪。';

  @override
  String get chessnutStartingPosition => '请在 Chessnut 上摆好标准初始局面。';

  @override
  String get takebackCompleteYourMove => '悔棋完成。请在 Chessnut 上走棋。';

  @override
  String get takebackCompleteThinking => '悔棋完成。Maia 正在思考…';

  @override
  String get restoreLitSquares => '悔棋：请还原 Chessnut 亮灯格上的棋子。';

  @override
  String get completeMaiaLitMove => '请在 Chessnut 上完成亮灯指示的 Maia 着法。';

  @override
  String get illegalChessnutPosition => '这不是合法走棋后的局面。请纠正亮灯格上的棋子。';

  @override
  String get completeYourChessnutMove => '请在 Chessnut 上完成你的走棋。';

  @override
  String get connectChessnutFirst => '开始前请连接 Chessnut。';

  @override
  String get gameInProgress => '对局进行中。';

  @override
  String get timeoutInsufficientMaterial => '和棋——虽然超时，但对方子力不足以将杀。';

  @override
  String get whiteOutOfTime => '白方超时';

  @override
  String get blackOutOfTime => '黑方超时';

  @override
  String get makeMaiaLitMove => '请在 Chessnut 上按亮灯指示走出 Maia 的着法。';

  @override
  String get checkmateMaiaWins => '将杀——Maia 获胜。';

  @override
  String get checkmateYouWin => '将杀——你获胜！';

  @override
  String get drawResult => '平局';

  @override
  String get drawByAgreement => '双方同意和棋';

  @override
  String get youWin => '你获胜。';

  @override
  String get maiaWins => 'Maia 获胜。';

  @override
  String get consideringDraw => 'Maia 正在考虑和棋提议…';

  @override
  String get maiaDeclinedDraw => 'Maia 拒绝了和棋提议。';

  @override
  String get couldNotEvaluateDraw => '无法评估和棋提议。';

  @override
  String get youResigned => '你已认输——Maia 获胜。';

  @override
  String get moveTakenBack => '已悔棋。轮到你走棋。';

  @override
  String get connectingChessnut => '正在连接 Chessnut…';

  @override
  String get chessnutUnavailable => 'Chessnut 不可用';

  @override
  String get reconnect => '重新连接';

  @override
  String get playInApp => '在应用中下棋';

  @override
  String get continueGameOnScreen => '在屏幕上继续此对局';

  @override
  String get checkCheckmateIllegalMoves => '将军、将杀和非法走法';

  @override
  String get premoveLimit => '最多可设置 64 步预走棋。';

  @override
  String get chessnutGameRestriction => 'Chessnut 对局不限时。';

  @override
  String get samplingTitle => '温度和 Top-P';

  @override
  String get samplingResearch => '完整研究数据（JSONL）';

  @override
  String get samplingResearchLink => '图解指南与研究（英文）';

  @override
  String get close => '关闭';

  @override
  String get unknownVersion => '版本未知';

  @override
  String get maiaProjectSource => 'Maia-3 项目与源代码';

  @override
  String get enCroissantProjectSource => 'En Croissant 项目与源代码';

  @override
  String get mobileMaiaSource => 'Mobile Maia 源代码';

  @override
  String get aboutPoweredBy => '由多伦多大学计算社会科学实验室开发、模仿人类棋风的国际象棋引擎 Maia-3 提供支持。';

  @override
  String get aboutOffline => 'Maia-3 完全在手机上运行，无需账户或网络连接。';

  @override
  String get aboutBoardCredits =>
      '棋盘界面、默认棕色主题和 Cburnett 棋子由 Lichess Flutter Chessground 提供。本地 Stockfish 支持使用 Lichess multistockfish。';

  @override
  String get aboutReviewCredits =>
      '着法评级基于 En Croissant，妙着判定使用 Open Brilly Finder（AGPL-3.0-only）。';

  @override
  String get aboutLicence =>
      'Mobile Maia 是依照 AGPL-3.0-only 分发的自由软件，不提供任何担保。你可以按照该许可证的条款重新分发和修改。完整源代码可在项目仓库中获取。';

  @override
  String get aboutIndependent =>
      '这是一款独立的社区应用，并非 Maia-3、多伦多大学、Lichess 或 En Croissant 的官方应用。';

  @override
  String get samplingRecommendationWarning => '关闭开局多样性最大化后，Maia的开局选择可能更有限。';

  @override
  String get couldNotOpenPgn => '无法打开 PGN。';

  @override
  String get analysisRating => 'Maia 分析等级分';

  @override
  String get secondAnalysisRating => '第二个 Maia 的分析等级分';

  @override
  String premovesList(String moves) {
    return '预走棋：$moves';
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

    return '搜索深度 $depth · 每个局面最多分析 $secondsString 秒。';
  }

  @override
  String chessnutBattery(String percent, String charging) {
    String _temp0 = intl.Intl.selectLogic(charging, {'yes': ' ⚡', 'other': ''});
    return '$percent%$_temp0';
  }

  @override
  String get chessnutBluetoothUnavailable => '此设备无法使用蓝牙。';

  @override
  String get chessnutPermissionPending => '请允许蓝牙权限，然后重新连接棋盘。';

  @override
  String get chessnutBluetoothDisabled => '请开启蓝牙，然后重新连接棋盘。';

  @override
  String get whiteShort => '白';

  @override
  String get blackShort => '黑';

  @override
  String get dateUnknown => '对局日期未知';

  @override
  String get savedGameVersionUnsupported =>
      '此保存数据使用尚不支持的格式。请更新 Mobile Maia 后再打开。此数据已保留。';

  @override
  String get gameStorageFailed => '无法访问对局存储。请重试。';

  @override
  String get savedGamesUpdating => '正在更新已保存的对局…';

  @override
  String get savedGamesUpdateFailed => '部分已保存的对局无法更新。它们是安全的，下次会再次尝试。';

  @override
  String get savedGamesSetAside => '部分已保存的对局无法更新。它们的文件已保留。';

  @override
  String recentWinResult(String result) {
    return '获胜（$result）';
  }

  @override
  String recentLossResult(String result) {
    return '落败（$result）';
  }

  @override
  String recentDrawResult(String result) {
    return '和棋（$result）';
  }

  @override
  String get electronicBoard => '电子棋盘';

  @override
  String get connectBoard => '连接棋盘';

  @override
  String get chooseBoard => '选择棋盘';

  @override
  String get chooseAnotherBoard => '选择其他棋盘';

  @override
  String get boardSearching => '正在搜索棋盘…';

  @override
  String get boardConnecting => '正在连接棋盘…';

  @override
  String get boardConnectionError => '无法连接。请检查蓝牙和棋盘，然后重试。';

  @override
  String get boardStartingPosition => '请在棋盘上摆好标准起始局面。';

  @override
  String get boardGameRestriction => '电子棋盘对局不限时。';

  @override
  String get boardConfirmSetup => '我已摆好起始局面';

  @override
  String get boardConfirmSetupHelp => '开始前请检查每个棋子。此棋盘无法识别棋子种类。';

  @override
  String get boardChooseMove => '确认棋盘上的走法';

  @override
  String get boardAmbiguousMove => '棋盘无法区分这些走法。请选择你实际走出的那一步。';

  @override
  String get boardUnavailable => '棋盘尚未就绪。请重新连接，或在手机上继续。';

  @override
  String get boardNewGameConfirmInstruction =>
      '请在2.5秒内再次按下NEW GAME以确认，或使用下方按钮。';

  @override
  String get boardNewGameConfirmationExpired => '如需在棋盘上确认，请在2.5秒内按两次NEW GAME。';

  @override
  String get boardPhysicalMove => '请在棋盘上完成这一步。';

  @override
  String get boardResetPhysical => '继续前，请将棋盘恢复为屏幕上显示的局面。';

  @override
  String get boardNoResults => '未找到支持的棋盘。请唤醒棋盘后重试。';

  @override
  String get boardWaitingForSelection => '请选择要连接的棋盘。';

  @override
  String get boardReconnect => '重新连接棋盘';

  @override
  String get boardMotorRecovery => '请在手机上继续。无法安全恢复棋盘的电机状态。';

  @override
  String get boardConfirmPosition => '确认实体棋盘局面';

  @override
  String get boardConfirmPositionHelp => '请确认每个棋子的位置都与屏幕上显示的局面一致。';

  @override
  String get maiaHistorySetting => '使用历史局面';

  @override
  String get maiaHistoryHelp =>
      '让Maia在选择走法时参考最多七个先前局面。在我们使用79M模型的测试中，这使人类走法的预测准确率提高了约2个百分点，但有时也会导致低等级分的开局中反复模仿对手的走法。目前建议保持关闭。';

  @override
  String get maiaHistoryResearch => '阅读历史局面研究（英文）';

  @override
  String get maiaHistoryOn => '历史局面：开启';

  @override
  String get maiaHistoryOff => '历史局面：关闭';

  @override
  String get chessboardDeviceName => '棋盘';

  @override
  String namedBoardConnected(String boardName) {
    return '已连接$boardName';
  }

  @override
  String namedBoardDisconnected(String boardName) {
    return '$boardName已断开连接';
  }

  @override
  String get saveMaiaSamplingData => '保存 Maia 选招数据';

  @override
  String get samplingDataHelp =>
      '将 Maia 的走法概率、设置和所选走法保存在此设备上，以便研究它如何下棋。\n\n导出的文件包含棋盘局面、走法历史，以及模型的输入和决策。\n\n最近 10 局有记录的对局数据会被保存，并按从新到旧的顺序呈现。如果达到存储上限，较早的对局数据可能会提前删除。这些数据与“最近对局”分开保存。\n\n如果你想研究 Maia 工作原理的技术细节，可以使用此功能。数据无法在应用内查看。你可以导出包含部分数据、便于查看的 HTML 文件，或包含所有已记录数据的 JSONL 文件。\n\n此功能默认关闭。除非你想研究 Maia 的工作原理，否则我们建议保持关闭。';

  @override
  String get clearSamplingData => '清除选招数据';

  @override
  String samplingDataStatus(int count) {
    return '已保存 $count 条决策';
  }

  @override
  String get samplingDataError => '无法访问选招数据。不影响对局。';

  @override
  String get samplingSave => '保存…';

  @override
  String get samplingShare => '分享…';

  @override
  String get samplingSummary => 'Maia 的选择';

  @override
  String get samplingReadable => '易读报告（HTML）';

  @override
  String get samplingReadableHint => '在浏览器中查看走法、概率和棋盘图。';

  @override
  String get samplingResearchHint => '供技术分析使用的模型原始输入和输出。';

  @override
  String get samplingReportExplanation =>
      '百分比表示应用当时的温度和 Top-P 设置后，每步棋被选中的概率，并非获胜概率或走法质量评分。';

  @override
  String get samplingReportPartial =>
      '仅显示已记录的 Maia 决策，并非完整棋谱。悔棋或重试可能导致同一回合出现多条记录。';

  @override
  String get samplingReportMissing => '部分记录已被删除或未能保存。此报告可能存在缺失。';

  @override
  String get samplingPlayed => '实际走法';

  @override
  String get samplingNotPlayed => '未记录为已走';

  @override
  String get samplingAlternatives => '其他可能走法';

  @override
  String samplingGame(String number) {
    return '对局 $number';
  }

  @override
  String samplingRecords(String count) {
    return '已记录决策：$count';
  }

  @override
  String get samplingMostProbable => '最可能的走法';

  @override
  String get samplingPlayedMostProbable => '下出了最可能的走法';

  @override
  String samplingChance(String move, String odds) {
    return '$move 被选中的概率约为 $odds 分之一。';
  }

  @override
  String samplingCertain(String move) {
    return '$move 必定会被选中（100%）。';
  }

  @override
  String samplingAlmostCertain(String move) {
    return '$move 几乎必定会被选中。';
  }

  @override
  String get samplingReportRetention =>
      '保存最近记录的10局棋，并按从新到旧的顺序显示。达到存储上限时，较早的对局可能会提前删除。';

  @override
  String get samplingJumpToGame => '跳转到对局';

  @override
  String get samplingBackToGames => '返回对局列表';

  @override
  String get samplingIncomplete => '未完成';

  @override
  String get samplingUnknownResult => '结果未知';

  @override
  String get samplingOpeningUnknown => '开局未知';

  @override
  String get samplingTimeUnknown => '时间未知';

  @override
  String get samplingWin => '胜局';

  @override
  String get samplingLoss => '负局';

  @override
  String get samplingDraw => '平局';

  @override
  String get samplingDeleteData => '删除数据';

  @override
  String get samplingClearConfirmation => '要删除所有 Maia 选招数据吗？删除后无法恢复。';

  @override
  String get analysisSettings => '分析设置';

  @override
  String get samplingData => '选招数据';

  @override
  String get resetSettingsDefaultsScope =>
      '重置此处设置和残局练习设置。保留已保存的对局、可继续的练习及选招数据。';

  @override
  String get settingsResetError => '部分设置未能重置，请重试。';

  @override
  String get resetSettingsConfirmation => '将所有设置恢复为默认值？';

  @override
  String get resetSettingsKeepData => '保留已保存的对局、可继续的练习及选招数据。';

  @override
  String get resetSettingsAction => '重置设置';

  @override
  String get samplingHelpIntro =>
      '温度和Top-P共同决定Maia走法的多样性。\n\n我们建议将温度设为1.0、Top-P设为0.95，并开启“开局多样性最大化”。这些就是默认设置。根据我们的研究，这些设置能在拟人化的走法、开局多样性和减少不寻常的败着之间取得良好的平衡。\n\n下面介绍这些设置的工作原理。';

  @override
  String get samplingHelpVariety =>
      '温度\n\n温度为0时，Maia总是选择它预测所选Elo等级分的棋手最有可能走的一步。这在技术上称为argmax。\n\n温度为1时，Maia会考虑它预测所选Elo等级分的棋手可能采用的全部走法，并按各自的概率从中选择。\n\n温度介于0和1之间时，Maia会更偏重它认为最可能的走法。温度越低，Maia的选择就越容易预测。\n\n例如，在我们使用79M模型、将双方等级分输入均设为1600的测试中，Maia执白时的第一步走法概率大致如下：\n\n• 1. e4：64%\n• 1. d4：25%\n• 1. c4：3%\n• 其他所有走法合计：8%\n\n温度为0时，Maia总是走1. e4。\n\n温度为0.5时，约86%的时候走1. e4，约13%的时候走1. d4。其他走法仍有可能出现，但合计不到1%。\n\n温度为1时，Maia按上面列出的原始概率选择走法。';

  @override
  String get samplingHelpDefaults =>
      'Top-P\n\nTop-P在温度调整概率之后，筛选可供选择的走法。\n\nTop-P为1时，不进行筛选。所有候选走法都可以按温度调整后的概率被选中。\n\nTop-P为0.95时，Maia按概率从高到低保留走法，直到累计概率达到至少95%，然后从中选择。被排除走法的累计概率最多为5%。\n\nTop-P为0时，Maia总是选择概率最高的走法。这与温度为0的效果相同：只要其中一个设为0，就会使用argmax。\n\n在前面的开局示例中，温度为1、Top-P为0.60时，Maia总是会走1. e4。仅这一步就占约64%的概率，因此无需其他走法便能达到60%的阈值。';

  @override
  String get samplingHelpStrength =>
      '这些设置会怎样影响Maia的走法？\n\n你可以把Top-P想象成Maia肩上的天使。设为0时，天使会告诉Maia忽略概率较低的走法，其中可能包括败着或不合理的走法。设为1.0时，天使离开了，Maia甚至可能选择最疯狂、最不可能出现的走法。\n\n在等级分设置为1600的直接对局测试中，argmax的表现优于温度1.0 / Top-P 1.0，相当于约300个Elo等级分的差距。不过，argmax也把开局选择限制在以主线为主的较小范围内。';

  @override
  String get samplingHelpArgmax =>
      '因此，我们加入了“开局多样性最大化”：开启后，Maia会在双方各自的前五步使用温度1.0和Top-P 1.0。你可能会在开局阶段看到一些疯狂的走法！从第六步起，Maia就会切换回你配置的设置。';

  @override
  String get samplingHelpTopP =>
      '我们建议保持“开局多样性最大化”开启，温度保持为1.0，Top-P保持为0.95。这就像一位富有创造力的棋手肩上有个天使，至少能劝它放弃那些特别离谱的走法——也就是概率最低、合计概率不超过5%的那些走法。它们可能是妙着，没错，但也可能是愚蠢的败着。因此，这应该能在开局的多样性、中局的创造力，以及通过排除部分极低概率的败着所获得的更强表现之间，取得良好的平衡。\n\n如果你勇于挑战，温度0在我们的测试中表现最强。祝你好运！';

  @override
  String get samplingHelpResearchIntro => '查看图解指南，了解这些选择背后的研究，并访问完整结果。';

  @override
  String get samplingFullVarietyNotice =>
      '温度和Top-P为1.0 / 1.0时，Maia可能走出更多不寻常的败着。';

  @override
  String get samplingArgmaxNotice => '温度或Top-P为0时，Maia可能更强。祝你好运！';

  @override
  String get topPNotUsedTitle => '为什么不使用Top-P';

  @override
  String get topPNotUsedHelp =>
      '温度为0时，Maia总是选择一个概率最高的走法，因此Top-P不起作用。你的Top-P值会保留，提高温度后可再次使用。如果开启开局多样性，双方的前五步仍使用1.0 / 1.0。';

  @override
  String get samplingLowerNotice => '降低温度或Top-P后，Maia可能会下得更强。';

  @override
  String get appearance => '主题';

  @override
  String get appearanceSystemColors => '使用系统颜色';

  @override
  String get appearanceSystemColorsHelp => '使用 Android 的配色';

  @override
  String get appearanceSystemColorsUnavailable => '此设备不支持。需要 Android 12 或更高版本。';

  @override
  String get appearancePureBlack => '纯黑背景';

  @override
  String get appearancePureBlackHelp => '在深色模式下使用纯黑背景';

  @override
  String get appearancePreferenceError => '外观已更改，但无法保存。请重试。';

  @override
  String get appearanceTheme => '背景';

  @override
  String get appearanceLight => '浅色';

  @override
  String get appearanceDark => '深色';

  @override
  String get appearanceSystemDefault => '跟随系统';

  @override
  String get boardSettings => '棋盘';

  @override
  String get boardCoordinates => '棋盘坐标';

  @override
  String get boardLegalMoves => '合法走法落点';

  @override
  String get boardLastMove => '上一步高亮';

  @override
  String get boardAnimation => '棋子动画';

  @override
  String get boardMagnify => '放大拖动的棋子';

  @override
  String get boardDragTarget => '拖动棋子落点标记';

  @override
  String get boardTargetCircle => '圆形';

  @override
  String get boardTargetSquare => '方形';

  @override
  String get boardTargetNone => '无';

  @override
  String get boardPreferenceError => '无法保存棋盘设置。请重试。';

  @override
  String get boardDesign => '棋盘';

  @override
  String get boardPieceSet => '棋子样式';

  @override
  String get showMaiaScore => '显示 Maia 胜率（得分率）';

  @override
  String get maiaScore => 'Maia 得分';

  @override
  String get maiaScoreEqual => '均势';

  @override
  String get maiaScoreHelp => '在屏幕顶部显示 Maia 对获胜（得分）机会的评估。\n白色或黑色圆点表示该百分比对应哪一方。';

  @override
  String get maiaScoreExpectedHelp =>
      '例如，“白方 60%”表示 Maia 估计，从此局面开始下100盘棋，白方大约能得到60分。获胜得1分，和棋得½分。';

  @override
  String get maiaScoreInputsHelp =>
      '该估计将所选的 Maia 分析等级分应用于双方。启用两个 Maia 时，每个 Maia 都会按各自的等级分显示自己的估计。';

  @override
  String get maiaScorePreferenceError => '无法保存 Maia 得分设置。请重试。';

  @override
  String get maiaScoreResearchLink => 'Maia的得分预测有多可靠？（英文）';

  @override
  String get maiaScoreStockfishHelp =>
      '与 Stockfish 的评估对照来看可能会很有用。Stockfish 认为某一方更好，并不意味着人类就能轻易找到将优势转化为胜利的正确着法！';

  @override
  String get editorMoveTool => '移动棋子';

  @override
  String get editorEraseTool => '移除棋子';

  @override
  String get editorEmptySquare => '空';

  @override
  String get editorPositionSettings => '局面设置';

  @override
  String get editorShareFen => '分享 FEN';

  @override
  String get editorHalfmoveClock => '半回合计数';

  @override
  String get editorFullmoveNumber => '回合数';

  @override
  String get editorWhitePawn => '白兵';

  @override
  String get editorWhiteKnight => '白马';

  @override
  String get editorWhiteBishop => '白象';

  @override
  String get editorWhiteRook => '白车';

  @override
  String get editorWhiteQueen => '白后';

  @override
  String get editorWhiteKing => '白王';

  @override
  String get editorBlackPawn => '黑兵';

  @override
  String get editorBlackKnight => '黑马';

  @override
  String get editorBlackBishop => '黑象';

  @override
  String get editorBlackRook => '黑车';

  @override
  String get editorBlackQueen => '黑后';

  @override
  String get editorBlackKing => '黑王';

  @override
  String get continuationUseBoard => '使用电子棋盘';

  @override
  String get continuationConnectHelp => '请连接受支持的棋盘。';

  @override
  String get continuationBoardUntimed => '电子棋盘对局不限时。';

  @override
  String get continuationSetUpBoard => '摆好棋盘';

  @override
  String get continuationSetupHelp => '请在棋盘上摆出屏幕所示的局面。棋子位置一致后，对局即开始。';

  @override
  String get continuationBoardUnsupported => '目前仅支持使用 Chessnut 棋盘从指定局面继续对局。';

  @override
  String get saveDevDiagnostics => '保存Dev诊断信息…';

  @override
  String get devDiagnosticsHelp =>
      'Dev会在此设备上记录最近的应用事件，以及Grand Kingdom走棋和棋盘通信的详细信息。旧数据会自动删除。不记录照片或蓝牙地址，也不会自动上传。仅在愿意分享时导出。';

  @override
  String get devDiagnosticsExportFailed => '无法保存Dev诊断信息。';

  @override
  String get boardPromotionTitle => '确认 Maia 升变';

  @override
  String boardPromotionMove(String square, String piece) {
    return '$square：$piece。请替换兵。';
  }

  @override
  String get boardPromotionHelp =>
      '请等电机停止后，将兵替换为指定棋子，并检查实体棋盘上的所有棋子是否与屏幕一致。如果移动未完成或无法确认，请在应用中继续对局。';

  @override
  String get boardPromotionReplaced => '电机已停止，我已替换兵，所有棋子均与屏幕一致。';

  @override
  String get recentExportGames => '导出对局';

  @override
  String pgnCollectionImported(int count) {
    return '已将$count局对局添加到最近的对局。';
  }

  @override
  String get recentExportGameTooLarge => '所选对局超过了单局5 MB的限制。';

  @override
  String recentExportGameFailed(String game, String date) {
    return '无法导出“$game”（$date）。已保存的对局未被更改。';
  }

  @override
  String get recentExportFailed => '无法导出所选对局。已保存的对局未被更改。';

  @override
  String get settingsDiagnostics => '诊断';

  @override
  String get pgnImportProgress => '正在导入棋谱…';

  @override
  String pgnCollectionImportSummary(int imported, int duplicates) {
    return '已导入 $imported 局 · 跳过 $duplicates 个重复项';
  }

  @override
  String pgnCollectionSkipped(int count) {
    return '$count 局无法导入';
  }

  @override
  String get includeAnalysisAnnotations => '包含分析';

  @override
  String get analysisSaveFailed => '无法保存分析。对局未更改。';

  @override
  String get scanBoard => '扫描棋盘';

  @override
  String get scanCamera => '相机';

  @override
  String get scanTakePhoto => '拍照';

  @override
  String get scanChoosePhoto => '选择图像';

  @override
  String get scanReadingBoard => '正在识别棋盘…';

  @override
  String get scanReadFailed => '无法从这张照片识别棋盘。';

  @override
  String get scanNoBoard => '未找到完整棋盘，请尝试其他照片。';

  @override
  String get scanImageTooLarge => '请选择小于16 MiB的图片。';

  @override
  String get scanSourceUnavailable => '没有可用于获取此照片的应用。';

  @override
  String get editorRotatePosition => '将局面旋转180°';

  @override
  String get endgameDrills => '残局练习';

  @override
  String get drill => '练习';

  @override
  String get drillIncludePawns => '包含兵';

  @override
  String get drillQueen => '后对王';

  @override
  String get drillTwoQueens => '双后对王';

  @override
  String get drillQueenRook => '后车对王';

  @override
  String get drillTwoRooks => '双车对王';

  @override
  String get drillRook => '车对王';

  @override
  String get drillBishops => '双象对王';

  @override
  String get drillBishopKnight => '象马对王';

  @override
  String get drillTwoPawns => '双连兵对王';

  @override
  String get drillRookPawn => '车兵对王';

  @override
  String get drillRookThreePawns => '车与三连兵对车';

  @override
  String get drillLucena => '卢塞纳局面';

  @override
  String get drillPhilidor => '菲利多尔局面';

  @override
  String get drillCheckmateGoal => '将杀 Maia';

  @override
  String get drillWinGoal => '赢下对局';

  @override
  String get drillDrawGoal => '守和';

  @override
  String drillRatingValue(String rating) {
    return 'Maia 等级分 · $rating';
  }

  @override
  String get drillResume => '继续';

  @override
  String get drillNewPosition => '新局面';

  @override
  String get drillCheckmate => '将杀';

  @override
  String get drillCheckmated => '被将杀';

  @override
  String get drillDrawHeld => '守和成功';

  @override
  String get drillDraw => '平局';

  @override
  String get drillPositionUnavailable => '无法生成局面，已保留当前练习。';

  @override
  String get drillSaveGame => '保存';

  @override
  String get drillSaved => '已保存到最近对局';

  @override
  String get drillStorageError => '无法保存练习，请重试后继续。';

  @override
  String get drillTimeInvalid => '用时须为 1–3600 秒，每步加秒须为 0–30 秒。';

  @override
  String get drillPawnWin => '兵残局：争胜';

  @override
  String get drillPawnDraw => '兵残局：守和';

  @override
  String get drillMoveToStart => '走一步棋以开始';

  @override
  String get drillClockSummary => '走出第一步后，双方开始计时 · Maia 额外获得 30 秒';

  @override
  String get drillLeaveUnsaved => '最近的着法未能保存。仍要退出吗？';

  @override
  String get drillQueenPieces => '后和王＋其他棋子';

  @override
  String get drillTwoQueensPieces => '双后＋其他棋子';

  @override
  String get drillReturnToMenu => '练习菜单';

  @override
  String get drillTechnique => '目标与技巧';

  @override
  String get drillPracticeTips => '练习提示';

  @override
  String get drillPracticeMaster => '成为时间紧迫时的残局高手！';

  @override
  String get drillPracticeRepetition => '反复练习，直到闭着眼睛、睡梦中都能完成这些模式。';

  @override
  String get drillPracticePremoves => '建议在设置中启用多步预走棋，在练习中尽量使用预走棋，并逐渐将用时缩短到几秒。';

  @override
  String get drillTechniquePawnWin => '利用王和对王制造或护送通路兵。升变后完成将杀。';

  @override
  String get drillTechniquePawnDraw => '利用对王、关键格和积极的王阻止升变，守住和棋。';

  @override
  String get drillTechniqueQueen => '王后协同，王走到后刚离开的格子。把对方王逼向角落，避免逼和并完成将杀。';

  @override
  String get drillTechniqueQueenPieces =>
      '用后划出安全区域，用预走棋把多余棋子和兵移到区域内，挡住多余象的斜线，再用王后将杀。';

  @override
  String get drillTechniqueTwoQueens =>
      '用受到保护的双后交替推进，形成阶梯式将杀。必要时在最后的连续将军前，让双后互相保护，避免逼和。';

  @override
  String get drillTechniqueTwoQueensPieces =>
      '用预走棋将王、多余棋子和兵移出双后的路线。用受到保护的双后形成阶梯式将杀，并在最后的连续将军前让双后互相保护，避免逼和。';

  @override
  String get drillTechniqueTwoPawns => '保持双兵相连，用王支援推进。确保升变后完成将杀。';

  @override
  String get drillTechniqueQueenRook => '车更靠近对方王，后在车后方支援。两子交替推进，形成受保护的阶梯。';

  @override
  String get drillTechniqueTwoRooks => '用双车阶梯推进，被攻击的车移至安全一侧。王参与时，练习车—王—车的配合。';

  @override
  String get drillTechniqueRook => '缩小对方王的活动范围，并让己方王靠近。使用对王和等着，不要只顾将军追赶。';

  @override
  String get drillTechniqueRookPawn => '用预走棋推进互相保护的王、车、兵阵形。升变后用后车阶梯将杀。';

  @override
  String get drillTechniqueRookThreePawns => '用王车支援相连兵推进。推进与对方车相对的兵，简化局面以实现升变。';

  @override
  String get drillTechniqueBishops => '王和双象协同，把对方王逼到边线再逼到角落。最后的连续将军前保留逃生格。';

  @override
  String get drillTechniqueBishopKnight => '运用马的W形路线，协调王、象、马，把对方王逼向与象同色的角落。';

  @override
  String get drillTechniqueLucena => '用车搭桥，掩护王躲避将军。王离开兵的前方，用车作掩护完成升变。';

  @override
  String get drillTechniquePhilidor => '对方兵未推进时，将守方车放在己方第三横线。兵推进后，改为从后方将军。';

  @override
  String drillMoveCount(int count) {
    return '$count步';
  }

  @override
  String get scanPreparingPhoto => '正在准备照片…';

  @override
  String get scanLoadingScanner => '正在加载扫描器…';

  @override
  String get scanFindingBoard => '正在查找棋盘…';

  @override
  String get scanPreparingBoard => '正在准备棋盘…';

  @override
  String get scanReadingPieces => '正在识别棋子…';

  @override
  String scanStageProgress(int current, int total) {
    return '第 $current 步，共 $total 步';
  }

  @override
  String scanElapsed(int seconds) {
    return '已用时：$seconds 秒';
  }

  @override
  String get scanStillProcessing => '仍在你的设备上处理…';

  @override
  String get claimADraw => '宣布和棋';

  @override
  String get threefoldRepetition => '三次重复局面';

  @override
  String get fiftyMovesWithoutProgress => '五十步规则';

  @override
  String pgnGameCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 场对局',
    );
    return '$_temp0';
  }

  @override
  String get tenthsOfSeconds => '显示十分之一秒';

  @override
  String get whenTimeRemainingLessThanTenSeconds => '当剩余时间小于 10 秒时';

  @override
  String get always => '总是';

  @override
  String get never => '从不';

  @override
  String get savedPositionRecoveryLimited =>
      '无法恢复已保存的局面。可保留的棋局在“最近的棋局”中。分析、可编辑的变着或练习进度可能已丢失。你可以继续下棋。';

  @override
  String get importPgn => '导入 PGN';

  @override
  String get menu => '菜单';

  @override
  String get copied => '复制成功！';

  @override
  String get gameOver => '对局结束';

  @override
  String get play => '对弈';

  @override
  String get gameSaveFailed => '无法保存最近的着法。';

  @override
  String get boardPermissionSettings =>
      '请在 Android 应用设置中允许“附近的设备”或“位置信息”权限，然后重新连接棋盘。';

  @override
  String get openSettings => '打开设置';

  @override
  String get openSettingsFailed => '无法打开 Android 应用设置。';

  @override
  String get help => '帮助：';

  @override
  String get stalemate => '逼和';

  @override
  String get insufficientMaterial => '子力不足';

  @override
  String get seventyFiveMoveRule => '75 回合规则';

  @override
  String get fivefoldRepetition => '五次重复局面';

  @override
  String get noAppCanOpenLink => '没有可打开此链接的应用。';

  @override
  String get drillInitialTimeSeconds => '初始用时（秒）';

  @override
  String confirmPgnImport(int count) {
    return '将 $count 局棋导入最近对局？';
  }

  @override
  String get importAction => '导入';

  @override
  String get clearAnalysisConfirmation => '清除所有着法和变着？';

  @override
  String get aboutLichessCredits =>
      '界面焦点处理、棋钟和棋谱树使用了改编自 Lichess Mobile 的代码（GPL-3.0）。';

  @override
  String get aboutScannerCredits =>
      '离线棋盘识别使用 Open Board Scanner 的代码和模型（AGPL-3.0-only）。模型和训练数据来源说明见“查看许可”。';

  @override
  String get classificationBook => '定式';

  @override
  String get classificationBookHelp => '已知的开局理论着法。';

  @override
  String bookMoveCountAction(String side, String count) {
    return '下一个定式着法（$side，$count）';
  }

  @override
  String get expandAnalysis => '展开分析';

  @override
  String get yes => '是';

  @override
  String get no => '否';

  @override
  String get mobileAreYouSure => '您确定吗？';

  @override
  String get recentImported => '已导入';

  @override
  String recentVsMaia(String rating) {
    return 'vs Maia $rating';
  }

  @override
  String get filterGames => '筛选对局';

  @override
  String get side => '执棋方';

  @override
  String get apply => '应用';

  @override
  String get wins => '胜局';

  @override
  String get losses => '负局';

  @override
  String get draws => '和局';

  @override
  String get games => '对局';

  @override
  String get noGameFound => '未找到对局';

  @override
  String get results => '结果';

  @override
  String get recentFinished => '已结束';

  @override
  String get claimDrawOnThreefoldRepetitionAutomatically => '在三次重复局面时自动提和';
}
