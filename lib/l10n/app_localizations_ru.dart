// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get about => 'О приложении';

  @override
  String get analysisBoard => 'Анализировать партию';

  @override
  String get back => 'Назад';

  @override
  String get black => 'Чёрные';

  @override
  String get cancelPremoves => 'Отменить предварительные ходы';

  @override
  String get disconnect => 'Отключить';

  @override
  String get engineSettings => 'Настройки движка';

  @override
  String get gameReady => 'Всё готово к партии';

  @override
  String get gameSettings => 'Настройки партии';

  @override
  String get home => 'Главная';

  @override
  String get random => 'Случайный цвет';

  @override
  String get recentGames => 'Недавние игры';

  @override
  String get resign => 'Сдаться';

  @override
  String get settings => 'Настройки';

  @override
  String get timeControl => 'Контроль времени';

  @override
  String get white => 'Белые';

  @override
  String get unlimited => 'Отсутствует';

  @override
  String get custom => 'Своя игра';

  @override
  String get seconds => 'секунды';

  @override
  String get yourSide => 'Сторона';

  @override
  String get you => 'Вы';

  @override
  String get systemDefault => 'Как в системе';

  @override
  String get language => 'Язык (Language)';

  @override
  String get increment => 'Добавка';

  @override
  String get gameSounds => 'Звуки игры';

  @override
  String get movesCapturesErrorsAndGameEnd =>
      'Ходы, взятия, ошибки и завершение партии';

  @override
  String get hapticFeedback => 'Реакция на касание';

  @override
  String get touchFeedbackForMovesChecksErrorsAndGameEnd =>
      'Виброотклик при ходах, шахах, ошибках и завершении партии';

  @override
  String get premoves => 'Предварительные ходы';

  @override
  String get queueAMoveWhileMaiaIsThinking =>
      'Задавайте ход заранее, пока Maia думает';

  @override
  String get oneHundredMsPremovePenalty => '100 мс на предварительный ход';

  @override
  String get use01SecondsPerPremoveInTimedGames =>
      'В партиях с часами каждый предварительный ход расходует 0,1 секунды';

  @override
  String get allowMultiplePremoves =>
      'Разрешить несколько предварительных ходов';

  @override
  String get queueASequenceAnIllegalMoveCancelsTheRest =>
      'Задавайте последовательность; невозможный ход отменяет все последующие';

  @override
  String get humanMoveTiming => 'Паузы как у человека';

  @override
  String get variableNaturalPausesBeforeMaiaMoves =>
      'Паузы разной длительности перед ходами Maia';

  @override
  String get aboutTemperatureAndTopP => 'О температуре и Top-P';

  @override
  String get temperature => 'Температура';

  @override
  String get topP => 'Top-P';

  @override
  String get maxOpeningVariety => 'Максимальное разнообразие в дебюте';

  @override
  String get maxOpeningVarietyHelp =>
      'Включено по умолчанию. На первых пяти ходах каждой стороны используются температура и Top-P 1,0 / 1,0, с шестого — ваши настройки. Это сохраняет широкий выбор дебютов и позволяет исключать маловероятные ходы позже. Учитывается номер хода позиции, в том числе при возобновлении или продолжении партии.\n\nПри 1,0 / 1,0 опция не нужна: переключатель выключен и недоступен, поскольку эти значения уже дают полное разнообразие на протяжении партии.';

  @override
  String get addSecondMaiaEngine => 'Добавить второй движок Maia';

  @override
  String get compareAnotherMaiaRatingInAnalysisAndReview =>
      'Сравнивайте с другим рейтингом Maia при анализе и разборе';

  @override
  String get gameAnalysisQuality => 'Качество анализа партии';

  @override
  String get resetSettingsDefaults => 'Восстановить настройки по умолчанию';

  @override
  String get boardSounds => 'Звуки доски';

  @override
  String get beepForCheckCheckmateAndCompletedIllegalMoves =>
      'Звуковой сигнал при шахе, мате и после выполнения невозможного хода на доске.';

  @override
  String get copyDiagnostics => 'Скопировать диагностику';

  @override
  String get newGame => 'Новая игра';

  @override
  String get shareAndExport => 'Поделиться и экспортировать';

  @override
  String get savePgnFile => 'Сохранить файл PGN';

  @override
  String get sharePgn => 'Поделиться PGN';

  @override
  String get copyPgn => 'Копировать PGN';

  @override
  String get copyFen => 'Скопировать FEN';

  @override
  String get maiaErrorRetry => 'Ошибка Maia. Повторить';

  @override
  String get maiaErrorPleaseRetry => 'Ошибка Maia. Попробуйте ещё раз.';

  @override
  String get retry => 'Повторить';

  @override
  String get maiaIsThinking => 'Maia думает…';

  @override
  String get history => 'ХОДЫ';

  @override
  String get start => 'НАЧАЛО';

  @override
  String get chessnutStatus => 'Состояние доски';

  @override
  String get leaveCurrentGame => 'Выйти из текущей партии?';

  @override
  String get cancel => 'Отменить';

  @override
  String get continueAction => 'Продолжить';

  @override
  String get yourCompletedGameWillRemainInRecentGames =>
      'Завершённая партия останется в разделе «Недавние игры».';

  @override
  String get thisGameWillBePermanentlyErased =>
      'Эта партия будет удалена без возможности восстановления.';

  @override
  String get reset => 'Сбросить';

  @override
  String get flipBoard => 'Перевернуть доску';

  @override
  String get offerDraw => 'Предложить ничью';

  @override
  String get takeBackMove => 'Вернуть ход';

  @override
  String get whiteIsVictorious => 'Победа белых';

  @override
  String get blackIsVictorious => 'Победа чёрных';

  @override
  String get theGameIsADraw => 'Игра окончилась вничью.';

  @override
  String get rematch => 'Реванш';

  @override
  String get fast => 'Быстрый';

  @override
  String get balanced => 'Сбалансированный';

  @override
  String get thorough => 'Подробный';

  @override
  String get continueFromHere => 'Продолжить с этой позиции';

  @override
  String get load => 'Загрузить';

  @override
  String get done => 'Готово';

  @override
  String get whiteToMove => 'Ход белых';

  @override
  String get blackToMove => 'Ход чёрных';

  @override
  String get castlingRights => 'Право на рокировку';

  @override
  String get whiteKingside => 'Короткая рокировка белых';

  @override
  String get whiteQueenside => 'Длинная рокировка белых';

  @override
  String get blackKingside => 'Короткая рокировка чёрных';

  @override
  String get blackQueenside => 'Длинная рокировка чёрных';

  @override
  String get enPassantTarget => 'Поле взятия на проходе';

  @override
  String get startingPosition => 'Начальная позиция';

  @override
  String get clearBoard => 'Очистить доску';

  @override
  String get loadFen => 'Загрузить позицию из FEN';

  @override
  String get openPgnFile => 'Открыть файл PGN';

  @override
  String get clearMoves => 'Очистить ходы';

  @override
  String get boardEditor => 'Редактор доски';

  @override
  String get endPosition => 'конечная позиция';

  @override
  String get turnEngineOff => 'Выключить движок';

  @override
  String get turnEngineOn => 'Включить движок';

  @override
  String get moves => 'Список ходов';

  @override
  String get computerAnalysis => 'Компьютерный анализ';

  @override
  String get backToGame => 'Вернуться к игре';

  @override
  String get expandVariations => 'Развернуть варианты';

  @override
  String get collapseVariations => 'Свернуть варианты';

  @override
  String get promoteVariation => 'Повысить приоритет варианта';

  @override
  String get mainLine => 'главный вариант';

  @override
  String get makeMainLine => 'Сделать этот вариант главным';

  @override
  String get deleteFromHere => 'Удалить с этого места';

  @override
  String get analyzing => 'Анализ…';

  @override
  String get noLegalMoves => 'Нет допустимых ходов';

  @override
  String get unavailable => 'Недоступно';

  @override
  String get analysisFailed =>
      'Не удалось выполнить анализ. Попробуйте ещё раз.';

  @override
  String get analysisStopped => 'Компьютерный анализ остановлен.';

  @override
  String get classifyingMoves => 'Классификация ходов…';

  @override
  String get graphReadyClassifying => 'График готов · классификация ходов…';

  @override
  String get stopAnalysis => 'Стоп';

  @override
  String get runAnalysis => 'Выполнить компьютерный анализ';

  @override
  String get analysisExplanation =>
      'Выполните компьютерный анализ, чтобы построить график оценки и узнать точность игры белых и чёрных.';

  @override
  String get pgnCopied => 'PGN скопирован.';

  @override
  String get rawProbabilitiesExplanation =>
      'Исходные вероятности выбора хода моделью, нормализованные по всем допустимым ходам. Температура и Top-P не применяются.';

  @override
  String get showRawProbabilities => 'Показать все исходные вероятности модели';

  @override
  String get pasteFen => 'Вставьте строку в формате FEN';

  @override
  String get pastePgn => 'Вставьте текст в формате PGN';

  @override
  String get invalidPosition => 'Недопустимая позиция. Проверьте доску и FEN.';

  @override
  String get pgnLoadFailed =>
      'Не удалось загрузить партию PGN. Проверьте файл или вставленный текст.';

  @override
  String get goToNext => 'Далее';

  @override
  String tapForNext(String label) {
    return '$label · нажмите для перехода к следующему ходу';
  }

  @override
  String get notEnoughMoves => 'Недостаточно ходов';

  @override
  String get accuracy => 'Точность';

  @override
  String get analysisGraph => 'График компьютерного анализа';

  @override
  String maiaMoveProbabilities(int elo) {
    return 'Вероятности выбора ходов Maia $elo';
  }

  @override
  String otherProbability(String probability) {
    return 'Остальные $probability';
  }

  @override
  String otherLegalProbability(String probability) {
    return 'другие допустимые ходы $probability';
  }

  @override
  String maiaProbabilitySemantics(String title, String moves) {
    return '$title. $moves.';
  }

  @override
  String analysisProgress(int completed, int total) {
    return 'Анализ позиций: $completed из $total…';
  }

  @override
  String graphPosition(int position, int total, String score) {
    return 'Позиция $position из $total · $score';
  }

  @override
  String positionNumber(int position) {
    return 'Позиция $position';
  }

  @override
  String classificationCount(int count, String side, String classification) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count хода',
      many: '$count ходов',
      few: '$count хода',
      one: '$count ход',
    );
    return '$side · $classification: $_temp0';
  }

  @override
  String get classificationBrilliant => 'Отличный ход';

  @override
  String get classificationGood => 'Хороший ход';

  @override
  String get classificationInteresting => 'Интересный ход';

  @override
  String get classificationDubious => 'Сомнительный ход';

  @override
  String get classificationMistake => 'Ошибка';

  @override
  String get classificationBlunder => 'Зевок';

  @override
  String get gameReview => 'Разбор партии';

  @override
  String materialPawn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count пешки',
      many: '$count пешек',
      few: '$count пешки',
      one: '$count пешка',
    );
    return '$_temp0';
  }

  @override
  String materialKnight(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count коня',
      many: '$count коней',
      few: '$count коня',
      one: '$count конь',
    );
    return '$_temp0';
  }

  @override
  String materialBishop(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count слона',
      many: '$count слонов',
      few: '$count слона',
      one: '$count слон',
    );
    return '$_temp0';
  }

  @override
  String materialRook(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ладьи',
      many: '$count ладей',
      few: '$count ладьи',
      one: '$count ладья',
    );
    return '$_temp0';
  }

  @override
  String materialQueen(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ферзя',
      many: '$count ферзей',
      few: '$count ферзя',
      one: '$count ферзь',
    );
    return '$_temp0';
  }

  @override
  String materialAdvantage(String score) {
    return 'материальный перевес $score';
  }

  @override
  String materialDescription(String side, String description) {
    return '$side · разница в материале: $description';
  }

  @override
  String get previousMove => 'Предыдущий ход';

  @override
  String get nextMove => 'Следующий ход';

  @override
  String get beginning => 'начало партии';

  @override
  String get latestPosition => 'последняя позиция';

  @override
  String holdForDestination(String destination) {
    return 'Удерживайте для перехода: $destination';
  }

  @override
  String get phaseOpening => 'Дебют';

  @override
  String get phaseMiddlegame => 'Миттельшпиль';

  @override
  String get phaseEndgame => 'Эндшпиль';

  @override
  String get pieceQueen => 'Ферзь';

  @override
  String get pieceRook => 'Ладья';

  @override
  String get pieceBishop => 'Слон';

  @override
  String get pieceKnight => 'Конь';

  @override
  String get recentIncomplete => 'Не завершена';

  @override
  String get recentCompleted => 'Завершена';

  @override
  String get recentDeleteFailed =>
      'Не удалось удалить сохранённые партии. Попробуйте ещё раз.';

  @override
  String get recentOpenFailed =>
      'Не удалось открыть сохранённую партию. Попробуйте ещё раз.';

  @override
  String recentDeleteTitle(num count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Удалить сохранённые партии ($countString)?',
      many: 'Удалить $countString сохранённых партий?',
      few: 'Удалить $countString сохранённые партии?',
      one: 'Удалить $countString сохранённую партию?',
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
      other:
          'Сохранённые партии ($countString) будут удалены без возможности восстановления.',
      many:
          '$countString сохранённых партий будут удалены без возможности восстановления.',
      few:
          '$countString сохранённые партии будут удалены без возможности восстановления.',
      one:
          '$countString сохранённая партия будет удалена без возможности восстановления.',
    );
    return '$_temp0';
  }

  @override
  String get deleteAction => 'Удалить';

  @override
  String get recentUpdating => 'Обновление сохранённых партий';

  @override
  String get recentClearSelection => 'Снять выделение';

  @override
  String get recentSelectAll => 'Выбрать все партии';

  @override
  String get recentSelectGames => 'Выбрать партии';

  @override
  String get recentDeleteAll => 'Удалить все партии';

  @override
  String recentSelectedCount(num count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Выбрано партий: $countString',
      many: 'Выбрано $countString партий',
      few: 'Выбраны $countString партии',
      one: 'Выбрана $countString партия',
    );
    return '$_temp0';
  }

  @override
  String get recentLoadFailed =>
      'Не удалось загрузить сохранённые партии. Попробуйте ещё раз.';

  @override
  String get recentEmpty =>
      'Здесь появятся завершённые партии и незавершённые партии, сохранённые при переходе на главную.';

  @override
  String get diagnosticsScreenError =>
      'В Mobile Maia произошла ошибка отображения экрана.';

  @override
  String get diagnosticsScreenInstructions =>
      'Скопируйте диагностику и отправьте её вместе с описанием того, на что вы нажали непосредственно перед появлением этого экрана.';

  @override
  String get pgnSaved => 'PGN сохранён';

  @override
  String pgnFilesSaved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count файла PGN сохранено',
      many: '$count файлов PGN сохранено',
      few: '$count файла PGN сохранено',
      one: '$count файл PGN сохранён',
    );
    return '$_temp0';
  }

  @override
  String get pgnExportFailed =>
      'Не удалось экспортировать PGN. Ваша партия по-прежнему сохранена на устройстве.';

  @override
  String get languagePreferenceError =>
      'Не удалось сохранить или восстановить выбранный язык. Ваши партии не затронуты. Попробуйте выбрать язык ещё раз.';

  @override
  String playRatingValue(String rating) {
    return 'Рейтинг Maia в игре: $rating';
  }

  @override
  String minutesValue(String minutes) {
    return 'Минуты: $minutes';
  }

  @override
  String incrementSecondsValue(String seconds) {
    return 'Добавка: $seconds с';
  }

  @override
  String get chooseSettings => 'Выберите настройки и начните партию.';

  @override
  String get gameRestored => 'Партия восстановлена.';

  @override
  String get reconnectChessnut =>
      'Подключите Chessnut заново, чтобы продолжить.';

  @override
  String get chessnutConnectionError => 'Ошибка подключения Chessnut.';

  @override
  String get searchingChessnut => 'Поиск Chessnut…';

  @override
  String get couldNotConnectChessnut => 'Не удалось подключить Chessnut.';

  @override
  String get chessnutAndroidOnly =>
      'Электронные доски поддерживаются на Android.';

  @override
  String get chessnutIsDisconnected => 'Chessnut отключён.';

  @override
  String get yourMove => 'Ваш ход.';

  @override
  String get yourMoveChessnut => 'Ваш ход на Chessnut.';

  @override
  String get chessnutReady => 'Chessnut готов.';

  @override
  String get chessnutStartingPosition =>
      'Расставьте фигуры в стандартной начальной позиции на Chessnut.';

  @override
  String get takebackCompleteYourMove =>
      'Возврат выполнен. Ваш ход на Chessnut.';

  @override
  String get takebackCompleteThinking => 'Возврат выполнен. Maia думает…';

  @override
  String get restoreLitSquares =>
      'Возврат: восстановите положение фигур на подсвеченных полях Chessnut.';

  @override
  String get completeMaiaLitMove =>
      'Завершите ход Maia по подсказке подсветки на Chessnut.';

  @override
  String get illegalChessnutPosition =>
      'Эта позиция не соответствует допустимому ходу. Исправьте положение фигур на подсвеченных полях.';

  @override
  String get completeYourChessnutMove => 'Завершите свой ход на Chessnut.';

  @override
  String get connectChessnutFirst =>
      'Подключите Chessnut перед началом партии.';

  @override
  String get gameInProgress => 'Партия продолжается.';

  @override
  String get timeoutInsufficientMaterial =>
      'Ничья — время истекло, но у соперника недостаточно материала для мата.';

  @override
  String get whiteOutOfTime => 'У белых закончилось время';

  @override
  String get blackOutOfTime => 'У чёрных закончилось время';

  @override
  String get makeMaiaLitMove =>
      'Выполните ход Maia по подсказке подсветки на Chessnut.';

  @override
  String get checkmateMaiaWins => 'Мат — победа Maia.';

  @override
  String get checkmateYouWin => 'Мат — вы победили!';

  @override
  String get drawResult => 'Ничья';

  @override
  String get drawByAgreement => 'Ничья по обоюдному согласию';

  @override
  String get youWin => 'Вы победили.';

  @override
  String get maiaWins => 'Победа Maia.';

  @override
  String get consideringDraw => 'Maia обдумывает предложение ничьей…';

  @override
  String get maiaDeclinedDraw => 'Maia отклонила предложение ничьей.';

  @override
  String get couldNotEvaluateDraw => 'Не удалось оценить предложение ничьей.';

  @override
  String get youResigned => 'Вы сдались — победа Maia.';

  @override
  String get moveTakenBack => 'Возврат выполнен. Ваш ход.';

  @override
  String get connectingChessnut => 'Подключение к Chessnut…';

  @override
  String get chessnutUnavailable => 'Chessnut недоступен';

  @override
  String get reconnect => 'Подключить заново';

  @override
  String get playInApp => 'Играть в приложении';

  @override
  String get continueGameOnScreen => 'Продолжить эту партию на экране';

  @override
  String get checkCheckmateIllegalMoves => 'Шах, мат и невозможные ходы';

  @override
  String get premoveLimit => 'Можно задать до 64 предварительных ходов.';

  @override
  String get chessnutGameRestriction =>
      'Партии на Chessnut идут без ограничения времени.';

  @override
  String get samplingTitle => 'Температура и Top-P';

  @override
  String get samplingResearch => 'Полные данные для исследования (JSONL)';

  @override
  String get samplingResearchLink =>
      'Наглядное руководство и исследование (на английском)';

  @override
  String get close => 'Закрыть';

  @override
  String get unknownVersion => 'Неизвестная версия';

  @override
  String get maiaProjectSource => 'Проект Maia-3 и исходный код';

  @override
  String get enCroissantProjectSource => 'Проект En Croissant и исходный код';

  @override
  String get mobileMaiaSource => 'Исходный код Mobile Maia';

  @override
  String get aboutPoweredBy =>
      'Приложение работает на Maia-3 — шахматном движке, моделирующем человеческую игру, разработанном лабораторией вычислительных социальных наук Торонтского университета.';

  @override
  String get aboutOffline =>
      'Maia-3 работает полностью на вашем телефоне. Учётная запись и подключение к сети не требуются.';

  @override
  String get aboutBoardCredits =>
      'Интерфейс доски, стандартная коричневая тема и фигуры Cburnett предоставлены Lichess Flutter Chessground. Для работы Stockfish на устройстве используется Lichess multistockfish.';

  @override
  String get aboutReviewCredits =>
      'Оценки ходов основаны на En Croissant. Для определения отличных ходов используется Open Brilly Finder (AGPL-3.0-only).';

  @override
  String get aboutLicence =>
      'Mobile Maia — свободное программное обеспечение, распространяемое по лицензии AGPL-3.0-only без каких-либо гарантий. Вы можете распространять и изменять его на условиях этой лицензии. Полный исходный код доступен в репозитории проекта.';

  @override
  String get aboutIndependent =>
      'Это независимое приложение сообщества. Оно не является официальным приложением Maia-3, Торонтского университета, Lichess или En Croissant.';

  @override
  String get samplingRecommendationWarning =>
      'Если отключить максимальное разнообразие в дебюте, дебютный репертуар Maia может сузиться.';

  @override
  String get couldNotOpenPgn => 'Не удалось открыть PGN.';

  @override
  String get analysisRating => 'Рейтинг Maia для анализа';

  @override
  String get secondAnalysisRating => 'Второй рейтинг Maia для анализа';

  @override
  String premovesList(String moves) {
    return 'Предварительные ходы: $moves';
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

    return 'Глубина $depth · до $secondsString с на позицию.';
  }

  @override
  String chessnutBattery(String percent, String charging) {
    String _temp0 = intl.Intl.selectLogic(charging, {'yes': ' ⚡', 'other': ''});
    return '$percent%$_temp0';
  }

  @override
  String get chessnutBluetoothUnavailable =>
      'Bluetooth недоступен на этом устройстве.';

  @override
  String get chessnutPermissionPending =>
      'Разрешите доступ к Bluetooth, затем подключите доску заново.';

  @override
  String get chessnutBluetoothDisabled =>
      'Включите Bluetooth, затем подключите доску заново.';

  @override
  String get whiteShort => 'Б';

  @override
  String get blackShort => 'Ч';

  @override
  String get dateUnknown => 'Дата неизвестна';

  @override
  String get savedGameVersionUnsupported =>
      'Эти сохранённые данные имеют неподдерживаемый формат. Обновите Mobile Maia, чтобы открыть их. Данные сохранены.';

  @override
  String get gameStorageFailed =>
      'Не удалось получить доступ к хранилищу сохранённых партий. Повторите попытку.';

  @override
  String get savedGamesUpdating => 'Обновляем сохранённые партии…';

  @override
  String get savedGamesUpdateFailed =>
      'Некоторые сохранённые партии не удалось обновить. Они в безопасности, попытка повторится в следующий раз.';

  @override
  String get savedGamesSetAside =>
      'Некоторые сохранённые партии не удалось обновить. Их файлы сохранены.';

  @override
  String recentWinResult(String result) {
    return 'Победа ($result)';
  }

  @override
  String recentLossResult(String result) {
    return 'Поражение ($result)';
  }

  @override
  String recentDrawResult(String result) {
    return 'Ничья ($result)';
  }

  @override
  String get electronicBoard => 'Электронная доска';

  @override
  String get connectBoard => 'Подключить доску';

  @override
  String get chooseBoard => 'Выбрать доску';

  @override
  String get chooseAnotherBoard => 'Выбрать другую доску';

  @override
  String get boardSearching => 'Поиск досок…';

  @override
  String get boardConnecting => 'Подключение к доске…';

  @override
  String get boardConnectionError =>
      'Не удалось подключиться. Проверьте Bluetooth и доску и повторите попытку.';

  @override
  String get boardStartingPosition =>
      'Расставьте фигуры на доске в стандартной начальной позиции.';

  @override
  String get boardGameRestriction =>
      'Партии на электронной доске идут без ограничения времени.';

  @override
  String get boardConfirmSetup => 'Я расставил фигуры в начальной позиции';

  @override
  String get boardConfirmSetupHelp =>
      'Перед началом проверьте каждую фигуру. Эта доска не может определять тип фигуры.';

  @override
  String get boardChooseMove => 'Подтвердите ход на доске';

  @override
  String get boardAmbiguousMove =>
      'Доска не может различить эти ходы. Выберите ход, который вы сделали.';

  @override
  String get boardUnavailable =>
      'Доска не готова. Подключите её заново или продолжите на телефоне.';

  @override
  String get boardNewGameConfirmInstruction =>
      'Для подтверждения нажмите NEW GAME ещё раз в течение 2,5 секунды или используйте кнопки ниже.';

  @override
  String get boardNewGameConfirmationExpired =>
      'Для подтверждения на доске нажмите NEW GAME дважды в течение 2,5 секунды.';

  @override
  String get boardPhysicalMove => 'Завершите ход на доске.';

  @override
  String get boardResetPhysical =>
      'Прежде чем продолжить, восстановите на доске позицию, показанную на экране.';

  @override
  String get boardNoResults =>
      'Совместимая доска не найдена. Разбудите доску и повторите попытку.';

  @override
  String get boardWaitingForSelection => 'Выберите доску для подключения.';

  @override
  String get boardReconnect => 'Подключить доску заново';

  @override
  String get boardMotorRecovery =>
      'Продолжите на телефоне. Состояние мотора доски нельзя безопасно восстановить.';

  @override
  String get boardConfirmPosition => 'Подтвердить позицию на физической доске';

  @override
  String get boardConfirmPositionHelp =>
      'Проверьте, что каждая фигура соответствует позиции на экране.';

  @override
  String get maiaHistorySetting => 'Учитывать историю позиций';

  @override
  String get maiaHistoryHelp =>
      'Позвольте Maia использовать до семи предыдущих позиций при выборе хода. В наших тестах с моделью 79M это повысило точность предсказания человеческих ходов примерно на 2 процентных пункта, но иногда приводило к многократному копированию ходов соперника в дебютах при низком рейтинге. Пока рекомендуем оставить эту настройку выключенной.';

  @override
  String get maiaHistoryResearch =>
      'Читать исследование истории позиций (на английском)';

  @override
  String get maiaHistoryOn => 'История позиций: включена';

  @override
  String get maiaHistoryOff => 'История позиций: выключена';

  @override
  String get chessboardDeviceName => 'Шахматная доска';

  @override
  String namedBoardConnected(String boardName) {
    return '$boardName: подключено';
  }

  @override
  String namedBoardDisconnected(String boardName) {
    return '$boardName: отключено';
  }

  @override
  String get saveMaiaSamplingData => 'Сохранять данные о выборе ходов Maia';

  @override
  String get samplingDataHelp =>
      'Сохраняйте вероятности ходов Maia, настройки и выбранные ходы на этом устройстве, чтобы изучать её игру.\n\nЭкспортируемые файлы содержат позиции на доске, историю ходов, входные данные и решения модели.\n\nСохраняются последние 10 партий с записанными данными, начиная с самой новой. Старые партии могут быть удалены раньше, если достигнут лимит хранилища. Эти данные хранятся отдельно от раздела «Недавние игры».\n\nИспользуйте эту функцию, если вам интересно изучить технические подробности работы Maia. Просмотреть данные в приложении нельзя. Они экспортируются в удобный для просмотра HTML-файл с частью данных или в JSONL-файл со всеми записанными данными.\n\nПо умолчанию функция выключена. Рекомендуем оставить её выключенной, если вы не планируете исследовать работу Maia.';

  @override
  String get clearSamplingData => 'Удалить данные о выборе ходов';

  @override
  String samplingDataStatus(int count) {
    return 'Сохранено решений: $count';
  }

  @override
  String get samplingDataError =>
      'Не удалось получить доступ к данным о выборе ходов. Это не мешает игре.';

  @override
  String get samplingSave => 'Сохранить…';

  @override
  String get samplingShare => 'Поделиться…';

  @override
  String get samplingSummary => 'Выбор ходов Maia';

  @override
  String get samplingReadable => 'Читаемый отчёт (HTML)';

  @override
  String get samplingReadableHint =>
      'Ходы, вероятности и диаграммы. Открывается в браузере.';

  @override
  String get samplingResearchHint =>
      'Исходные входные и выходные данные модели для технического анализа.';

  @override
  String get samplingReportExplanation =>
      'Проценты показывают вероятность выбора каждого хода после применения ваших настроек температуры и Top-P. Это не шансы на победу и не оценка качества хода.';

  @override
  String get samplingReportPartial =>
      'Показаны только записанные решения Maia, а не полная партия. Из-за отмены ходов и повторных попыток номера ходов могут повторяться.';

  @override
  String get samplingReportMissing =>
      'Часть данных удалена или не была сохранена. В отчёте могут быть пропуски.';

  @override
  String get samplingPlayed => 'Сыграно';

  @override
  String get samplingNotPlayed => 'Не записан как сыгранный';

  @override
  String get samplingAlternatives => 'Вероятные альтернативы';

  @override
  String samplingGame(String number) {
    return 'Партия $number';
  }

  @override
  String samplingRecords(String count) {
    return 'Записано решений: $count';
  }

  @override
  String get samplingMostProbable => 'Наиболее вероятный';

  @override
  String get samplingPlayedMostProbable => 'Сыгран наиболее вероятный ход';

  @override
  String samplingChance(String move, String odds) {
    return 'Вероятность выбора хода $move составляла примерно 1 из $odds.';
  }

  @override
  String samplingCertain(String move) {
    return 'Ход $move выбирался гарантированно (100%).';
  }

  @override
  String samplingAlmostCertain(String move) {
    return 'Ход $move выбирался почти наверняка.';
  }

  @override
  String get samplingReportRetention =>
      'Последние 10 записанных партий сохраняются и отображаются от новых к старым. Старые партии могут быть удалены раньше, если достигнут лимит хранилища.';

  @override
  String get samplingJumpToGame => 'Перейти к партии';

  @override
  String get samplingBackToGames => 'К списку партий';

  @override
  String get samplingIncomplete => 'Не завершена';

  @override
  String get samplingUnknownResult => 'Результат неизвестен';

  @override
  String get samplingOpeningUnknown => 'Дебют неизвестен';

  @override
  String get samplingTimeUnknown => 'Время неизвестно';

  @override
  String get samplingWin => 'Победа';

  @override
  String get samplingLoss => 'Поражение';

  @override
  String get samplingDraw => 'Ничья';

  @override
  String get samplingDeleteData => 'Удалить данные';

  @override
  String get samplingClearConfirmation =>
      'Удалить все данные о выборе ходов Maia? Восстановить их будет невозможно.';

  @override
  String get analysisSettings => 'Настройки анализа';

  @override
  String get samplingData => 'Данные о выборе ходов';

  @override
  String get resetSettingsDefaultsScope =>
      'Сбрасывает эти настройки и настройки эндшпильных упражнений. Сохранённые партии, незавершённые упражнения и данные о выборе ходов сохраняются.';

  @override
  String get settingsResetError =>
      'Не удалось сбросить некоторые настройки. Попробуйте ещё раз.';

  @override
  String get resetSettingsConfirmation =>
      'Восстановить все настройки по умолчанию?';

  @override
  String get resetSettingsKeepData =>
      'Сохранённые партии, незавершённые упражнения и данные о выборе ходов сохраняются.';

  @override
  String get resetSettingsAction => 'Сбросить настройки';

  @override
  String get samplingHelpIntro =>
      'Температура и Top-P вместе определяют разнообразие игры Maia.\n\nМы рекомендуем температуру 1,0, Top-P 0,95 и включённое «Максимальное разнообразие в дебюте». Это настройки по умолчанию. Согласно нашему исследованию, они дают хороший баланс между игрой, похожей на человеческую, разнообразием дебютов и меньшим количеством необычных зевков.\n\nНиже объясняется, как работают эти настройки.';

  @override
  String get samplingHelpVariety =>
      'Температура\n\nПри температуре 0 Maia всегда делает ход, который, по её прогнозу, с наибольшей вероятностью выбрал бы игрок с указанным Elo. Технически это называется argmax.\n\nПри температуре 1 Maia рассматривает весь набор ходов, которые, по её прогнозу, мог бы сделать игрок с указанным Elo, и выбирает из них в соответствии с их вероятностями.\n\nПри температуре между 0 и 1 Maia придаёт больший вес ходам, которые считает наиболее вероятными. Чем ниже температура, тем предсказуемее её выбор.\n\nНапример, в наших тестах модели 79M при входном рейтинге 1600 для обоих игроков вероятности первого хода Maia белыми были примерно такими:\n\n• 1. e4: 64%\n• 1. d4: 25%\n• 1. c4: 3%\n• Все остальные ходы вместе: 8%\n\nПри температуре 0 Maia всегда играла 1. e4.\n\nПри температуре 0,5 она играла 1. e4 примерно в 86% случаев, а 1. d4 — примерно в 13%. Остальные ходы оставались возможными, но в сумме составляли менее 1%.\n\nПри температуре 1 Maia следовала исходным вероятностям, приведённым выше.';

  @override
  String get samplingHelpDefaults =>
      'Top-P\n\nTop-P отфильтровывает доступные ходы после того, как температура скорректирует их вероятности.\n\nПри Top-P 1 фильтрации нет. Все доступные ходы могут быть выбраны в соответствии с вероятностями после применения температуры.\n\nПри Top-P 0,95 Maia сохраняет наиболее вероятные ходы, пока их суммарная вероятность не достигнет как минимум 95%, а затем выбирает из них. На исключённые ходы приходится не более 5% вероятности.\n\nПри Top-P 0 Maia всегда выбирает наиболее вероятный ход. Эффект тот же, что и при температуре 0: достаточно установить любой из этих двух параметров в 0, чтобы получить argmax.\n\nВ нашем примере дебюта при температуре 1 и Top-P 0,60 Maia всегда играла бы 1. e4. На этот ход приходится около 64% вероятности, поэтому для достижения порога 60% другие ходы не нужны.';

  @override
  String get samplingHelpStrength =>
      'Как эти настройки влияют на игру Maia?\n\nTop-P можно представить как ангела на плече Maia. При 0 ангел советует Maia игнорировать менее вероятные ходы, среди которых могут быть зевки или необоснованные решения. При 1,0 ангел исчезает, и Maia может выбрать даже самый безумный и маловероятный ход.\n\nВ наших тестах с прямыми матчами при настройке 1600 argmax превзошёл температуру 1,0 / Top-P 1,0 с преимуществом, эквивалентным примерно 300 пунктам Elo. Однако argmax также ограничил выбор дебютов узким набором преимущественно основных вариантов.';

  @override
  String get samplingHelpArgmax =>
      'Поэтому мы добавили «Максимальное разнообразие в дебюте»: переключатель, с которым Maia использует температуру 1,0 и Top-P 1,0 на первых пяти ходах каждой стороны. В дебюте можно увидеть что-нибудь безумное! С шестого хода Maia переходит к заданным вами настройкам.';

  @override
  String get samplingHelpTopP =>
      'Мы рекомендуем оставить «Максимальное разнообразие в дебюте» включённым, температуру — на 1,0, а Top-P — на 0,95. Это как изобретательный игрок с ангелом на плече, который хотя бы отговаривает его от совсем уж нелепых ходов — наименее вероятных, суммарная вероятность которых составляет до 5%. Конечно, они могут оказаться блестящими, но могут быть и глупыми зевками. Это должно дать хороший баланс разнообразия в дебюте, изобретательности в миттельшпиле и более сильной игры за счёт исключения некоторых крайне маловероятных зевков.\n\nДля тех, кто готов рискнуть: температура 0 дала самую сильную игру в наших тестах. Удачи!';

  @override
  String get samplingHelpResearchIntro =>
      'В наглядном руководстве объяснено исследование, на котором основан этот выбор, и приведены ссылки на полные результаты.';

  @override
  String get samplingFullVarietyNotice =>
      'При температуре и Top-P 1,0 / 1,0 Maia может чаще допускать необычные зевки.';

  @override
  String get samplingArgmaxNotice =>
      'При температуре или Top-P 0 Maia может играть сильнее. Удачи!';

  @override
  String get topPNotUsedTitle => 'Почему Top-P не используется';

  @override
  String get topPNotUsedHelp =>
      'При температуре 0 Maia всегда выбирает один из наиболее вероятных ходов, поэтому Top-P не влияет на выбор. Его значение сохраняется и снова станет доступно при повышении температуры. Если разнообразие в дебюте включено, первые пять ходов каждой стороны по-прежнему используют 1,0 / 1,0.';

  @override
  String get samplingLowerNotice =>
      'Maia может играть сильнее при более низкой температуре или Top-P.';

  @override
  String get appearance => 'Оформление';

  @override
  String get appearanceSystemColors => 'Использовать системные цвета';

  @override
  String get appearanceSystemColorsHelp =>
      'Использовать цветовую палитру Android';

  @override
  String get appearanceSystemColorsUnavailable =>
      'Недоступно на этом устройстве. Требуется Android 12 или новее.';

  @override
  String get appearancePureBlack => 'Полностью чёрный фон';

  @override
  String get appearancePureBlackHelp =>
      'Использовать чёрный фон в тёмном режиме';

  @override
  String get appearancePreferenceError =>
      'Оформление изменено, но сохранить его не удалось. Попробуйте ещё раз.';

  @override
  String get appearanceTheme => 'Тема';

  @override
  String get appearanceLight => 'Светлая';

  @override
  String get appearanceDark => 'Тёмная';

  @override
  String get appearanceSystemDefault => 'Системная';

  @override
  String get boardSettings => 'Доска';

  @override
  String get boardCoordinates => 'Координаты доски';

  @override
  String get boardLegalMoves => 'Поля допустимых ходов';

  @override
  String get boardLastMove => 'Подсветка последнего хода';

  @override
  String get boardAnimation => 'Анимация фигур';

  @override
  String get boardMagnify => 'Увеличивать перетаскиваемую фигуру';

  @override
  String get boardDragTarget => 'Цель передвинутой фигуры';

  @override
  String get boardTargetCircle => 'Круглая';

  @override
  String get boardTargetSquare => 'Квадратная';

  @override
  String get boardTargetNone => 'Нет';

  @override
  String get boardPreferenceError =>
      'Не удалось сохранить настройки доски. Повторите попытку.';

  @override
  String get boardDesign => 'Доска';

  @override
  String get boardPieceSet => 'Оформление фигур';

  @override
  String get showMaiaScore =>
      'Показывать шансы на победу (набор очков) Maia в %';

  @override
  String get maiaScore => 'Оценка Maia';

  @override
  String get maiaScoreEqual => 'Равенство';

  @override
  String get maiaScoreHelp =>
      'Вверху экрана отображается оценка Maia шансов на победу (набор очков).\nБелая или чёрная точка показывает, к какой стороне относится процент.';

  @override
  String get maiaScoreExpectedHelp =>
      'Например, «Белые 60%» означает, что, по оценке Maia, белые набрали бы около 60 очков в 100 партиях из этой позиции. Победа приносит 1 очко, ничья — ½ очка.';

  @override
  String get maiaScoreInputsHelp =>
      'Оценка использует выбранный рейтинг анализа Maia для обоих игроков. Если включены две Maia, каждая показывает свою оценку при своём рейтинге.';

  @override
  String get maiaScorePreferenceError =>
      'Не удалось сохранить настройки оценки Maia. Повторите попытку.';

  @override
  String get maiaScoreResearchLink =>
      'Насколько надёжна оценка Maia? (на английском)';

  @override
  String get maiaScoreStockfishHelp =>
      'Полезно сравнивать эту оценку с оценкой Stockfish. Даже если Stockfish считает одну сторону сильнее, человеку не обязательно легко найти правильные ходы, чтобы реализовать преимущество!';

  @override
  String get editorMoveTool => 'Перемещать фигуры';

  @override
  String get editorEraseTool => 'Удалять фигуры';

  @override
  String get editorEmptySquare => 'Пусто';

  @override
  String get editorPositionSettings => 'Настройки позиции';

  @override
  String get editorShareFen => 'Поделиться FEN';

  @override
  String get editorHalfmoveClock => 'Счётчик полуходов';

  @override
  String get editorFullmoveNumber => 'Номер хода';

  @override
  String get editorWhitePawn => 'Белая пешка';

  @override
  String get editorWhiteKnight => 'Белый конь';

  @override
  String get editorWhiteBishop => 'Белый слон';

  @override
  String get editorWhiteRook => 'Белая ладья';

  @override
  String get editorWhiteQueen => 'Белый ферзь';

  @override
  String get editorWhiteKing => 'Белый король';

  @override
  String get editorBlackPawn => 'Чёрная пешка';

  @override
  String get editorBlackKnight => 'Чёрный конь';

  @override
  String get editorBlackBishop => 'Чёрный слон';

  @override
  String get editorBlackRook => 'Чёрная ладья';

  @override
  String get editorBlackQueen => 'Чёрный ферзь';

  @override
  String get editorBlackKing => 'Чёрный король';

  @override
  String get continuationUseBoard => 'Использовать электронную доску';

  @override
  String get continuationConnectHelp => 'Подключите поддерживаемую доску.';

  @override
  String get continuationBoardUntimed =>
      'Партии на электронной доске идут без ограничения времени.';

  @override
  String get continuationSetUpBoard => 'Расставить фигуры';

  @override
  String get continuationSetupHelp =>
      'Расставьте фигуры на доске согласно позиции на экране. Партия начнётся, когда расположение фигур совпадёт.';

  @override
  String get continuationBoardUnsupported =>
      'Продолжение игры из заданной позиции пока поддерживается только на досках Chessnut.';

  @override
  String get saveDevDiagnostics => 'Сохранить диагностику Dev…';

  @override
  String get devDiagnosticsHelp =>
      'Dev записывает на этом устройстве недавние события приложения, а также подробности ходов и сообщений доски Grand Kingdom. Старые данные удаляются автоматически. Фотографии и адреса Bluetooth не записываются. Автоматической отправки нет. Экспортируйте данные, только если хотите ими поделиться.';

  @override
  String get devDiagnosticsExportFailed =>
      'Не удалось сохранить диагностику Dev.';

  @override
  String get boardPromotionTitle => 'Подтвердить превращение пешки Maia';

  @override
  String boardPromotionMove(String square, String piece) {
    return '$square: $piece. Замените пешку.';
  }

  @override
  String get boardPromotionHelp =>
      'Дождитесь остановки моторов. Замените пешку указанной фигурой и сверьте всю позицию на доске с экраном. Если движение не завершено или вы не уверены, продолжите партию в приложении.';

  @override
  String get boardPromotionReplaced =>
      'Моторы остановлены, пешка заменена, все фигуры соответствуют экрану.';

  @override
  String get recentExportGames => 'Скачать игры';

  @override
  String pgnCollectionImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count партии добавлено в раздел «Недавние игры».',
      many: '$count партий добавлено в раздел «Недавние игры».',
      few: '$count партии добавлены в раздел «Недавние игры».',
      one: '$count партия добавлена в раздел «Недавние игры».',
    );
    return '$_temp0';
  }

  @override
  String get recentExportGameTooLarge =>
      'Выбранная партия превышает лимит 5 МБ на партию.';

  @override
  String recentExportGameFailed(String game, String date) {
    return 'Не удалось экспортировать «$game» ($date). Сохранённые партии не изменены.';
  }

  @override
  String get recentExportFailed =>
      'Не удалось экспортировать выбранные партии. Сохранённые партии не изменены.';

  @override
  String get settingsDiagnostics => 'Диагностика';

  @override
  String get pgnImportProgress => 'Импорт партий…';

  @override
  String pgnCollectionImportSummary(int imported, int duplicates) {
    String _temp0 = intl.Intl.pluralLogic(
      imported,
      locale: localeName,
      other: 'Импортировано $imported партии',
      many: 'Импортировано $imported партий',
      few: 'Импортированы $imported партии',
      one: 'Импортирована $imported партия',
    );
    String _temp1 = intl.Intl.pluralLogic(
      duplicates,
      locale: localeName,
      other: 'пропущено $duplicates дубликата',
      many: 'пропущено $duplicates дубликатов',
      few: 'пропущено $duplicates дубликата',
      one: 'пропущен $duplicates дубликат',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String pgnCollectionSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count партии не удалось импортировать',
      many: '$count партий не удалось импортировать',
      few: '$count партии не удалось импортировать',
      one: '$count партию не удалось импортировать',
    );
    return '$_temp0';
  }

  @override
  String get includeAnalysisAnnotations => 'Включить анализ';

  @override
  String get analysisSaveFailed =>
      'Не удалось сохранить анализ. Партия не изменена.';

  @override
  String get scanBoard => 'Сканировать доску';

  @override
  String get scanCamera => 'Камера';

  @override
  String get scanTakePhoto => 'Сделать фото';

  @override
  String get scanChoosePhoto => 'Выбрать фото';

  @override
  String get scanReadingBoard => 'Распознавание доски…';

  @override
  String get scanReadFailed => 'Не удалось распознать доску на этом фото.';

  @override
  String get scanNoBoard => 'Полная доска не найдена. Попробуйте другое фото.';

  @override
  String get scanImageTooLarge => 'Выберите изображение размером менее 16 МиБ.';

  @override
  String get scanSourceUnavailable =>
      'Нет приложения для получения фото этим способом.';

  @override
  String get editorRotatePosition => 'Повернуть позицию на 180°';

  @override
  String get endgameDrills => 'Тренировка эндшпиля';

  @override
  String get drill => 'Упражнение';

  @override
  String get drillIncludePawns => 'С пешками';

  @override
  String get drillQueen => 'Ферзь против короля';

  @override
  String get drillTwoQueens => 'Два ферзя против короля';

  @override
  String get drillQueenRook => 'Ферзь и ладья против короля';

  @override
  String get drillTwoRooks => 'Две ладьи против короля';

  @override
  String get drillRook => 'Ладья против короля';

  @override
  String get drillBishops => 'Два слона против короля';

  @override
  String get drillBishopKnight => 'Слон и конь против короля';

  @override
  String get drillTwoPawns => 'Две связанные пешки против короля';

  @override
  String get drillRookPawn => 'Ладья и пешка против короля';

  @override
  String get drillRookThreePawns => 'Ладья и три связанные пешки против ладьи';

  @override
  String get drillLucena => 'Позиция Лусены';

  @override
  String get drillPhilidor => 'Позиция Филидора';

  @override
  String get drillCheckmateGoal => 'Поставьте мат Maia';

  @override
  String get drillWinGoal => 'Выиграйте партию';

  @override
  String get drillDrawGoal => 'Удержите ничью';

  @override
  String drillRatingValue(String rating) {
    return 'Рейтинг Maia · $rating';
  }

  @override
  String get drillResume => 'Возобновить';

  @override
  String get drillNewPosition => 'Новая позиция';

  @override
  String get drillCheckmate => 'Мат';

  @override
  String get drillCheckmated => 'Вам поставлен мат';

  @override
  String get drillDrawHeld => 'Ничья удержана';

  @override
  String get drillDraw => 'Ничья';

  @override
  String get drillPositionUnavailable =>
      'Позиция недоступна. Текущее упражнение сохранено.';

  @override
  String get drillSaveGame => 'Сохранить';

  @override
  String get drillSaved => 'Сохранено в разделе «Недавние игры»';

  @override
  String get drillStorageError =>
      'Не удалось сохранить упражнение. Повторите попытку перед продолжением.';

  @override
  String get drillTimeInvalid => 'Укажите 1–3600 секунд и добавку 0–30 секунд.';

  @override
  String get drillPawnWin => 'Пешечные эндшпили: победа';

  @override
  String get drillPawnDraw => 'Пешечные эндшпили: удержать ничью';

  @override
  String get drillMoveToStart => 'Сделайте ход, чтобы начать';

  @override
  String get drillClockSummary =>
      'Часы запускаются после вашего первого хода · У Maia на 30 с больше';

  @override
  String get drillLeaveUnsaved =>
      'Не удалось сохранить последние ходы. Всё равно выйти?';

  @override
  String get drillQueenPieces => 'Король и ферзь с другими фигурами';

  @override
  String get drillTwoQueensPieces => 'Два ферзя с другими фигурами';

  @override
  String get drillReturnToMenu => 'Меню упражнений';

  @override
  String get drillTechnique => 'Цель и техника';

  @override
  String get drillPracticeTips => 'Советы по тренировке';

  @override
  String get drillPracticeMaster => 'Станьте мастером эндшпиля в цейтноте!';

  @override
  String get drillPracticeRepetition =>
      'Повторяйте приёмы, пока не сможете выполнить их вслепую, даже во сне.';

  @override
  String get drillPracticePremoves =>
      'Рекомендуем включить несколько предварительных ходов в настройках, использовать их в упражнениях как можно чаще и постепенно сократить время до нескольких секунд.';

  @override
  String get drillTechniquePawnWin =>
      'Используйте короля и оппозицию, чтобы создать или провести проходную пешку. Превратите её и поставьте мат.';

  @override
  String get drillTechniquePawnDraw =>
      'Используйте оппозицию, ключевые поля и активного короля, чтобы помешать превращению и удержать ничью.';

  @override
  String get drillTechniqueQueen =>
      'Держите короля и ферзя рядом, переводя короля на поле, покинутое ферзём. Оттесните короля в угол и поставьте мат, избегая пата.';

  @override
  String get drillTechniqueQueenPieces =>
      'Отгородите ферзём безопасную область. Предварительными ходами уберите туда лишние фигуры и пешки, перекройте диагонали лишних слонов и поставьте мат королём и ферзём.';

  @override
  String get drillTechniqueTwoQueens =>
      'Поочерёдно двигайте защищённых ферзей лесенкой. При необходимости соедините их перед последними шахами, чтобы избежать пата.';

  @override
  String get drillTechniqueTwoQueensPieces =>
      'Предварительными ходами уберите короля, лишние фигуры и пешки с пути ферзей. Используйте защищённую лесенку и соедините ферзей перед последними шахами, чтобы избежать пата.';

  @override
  String get drillTechniqueTwoPawns =>
      'Сохраняйте пешки связанными и продвигайте их при поддержке короля. Добейтесь превращения и поставьте мат.';

  @override
  String get drillTechniqueQueenRook =>
      'Держите ладью ближе к королю соперника, а ферзя позади. Поочерёдно двигайте фигуры защищённой лесенкой.';

  @override
  String get drillTechniqueTwoRooks =>
      'Используйте ладейную лесенку и уводите атакованную ладью в безопасность. При участии короля отрабатывайте схему ладья–король–ладья.';

  @override
  String get drillTechniqueRook =>
      'Сокращайте пространство короля соперника и приближайте своего. Используйте оппозицию и выжидательные ходы, а не погоню шахами.';

  @override
  String get drillTechniqueRookPawn =>
      'Предварительными ходами продвигайте защищённую связку король–ладья–пешка. После превращения используйте лесенку ферзём и ладьёй.';

  @override
  String get drillTechniqueRookThreePawns =>
      'Продвигайте связанные пешки при поддержке короля и ладьи. Двигайте пешку напротив чужой ладьи и упрощайте позицию для превращения.';

  @override
  String get drillTechniqueBishops =>
      'Королём и слонами оттесните короля к краю, затем в угол. Оставляйте поле для отступления до заключительных шахов.';

  @override
  String get drillTechniqueBishopKnight =>
      'Используйте W-образный маршрут коня и взаимодействие трёх фигур, чтобы загнать короля в угол цвета вашего слона.';

  @override
  String get drillTechniqueLucena =>
      'Постройте мост ладьёй для защиты короля от шахов. Уведите короля с пути пешки и прикройте его ладьёй, чтобы превратить пешку.';

  @override
  String get drillTechniquePhilidor =>
      'Держите защищающуюся ладью на своей третьей горизонтали, пока пешка не продвинулась. После её продвижения переходите к шахам сзади.';

  @override
  String drillMoveCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count хода',
      many: '$count ходов',
      few: '$count хода',
      one: '$count ход',
    );
    return '$_temp0';
  }

  @override
  String get scanPreparingPhoto => 'Подготовка фотографии…';

  @override
  String get scanLoadingScanner => 'Загрузка сканера…';

  @override
  String get scanFindingBoard => 'Поиск доски…';

  @override
  String get scanPreparingBoard => 'Подготовка доски…';

  @override
  String get scanReadingPieces => 'Распознавание фигур…';

  @override
  String scanStageProgress(int current, int total) {
    return 'Этап $current из $total';
  }

  @override
  String scanElapsed(int seconds) {
    return 'Прошло: $seconds с';
  }

  @override
  String get scanStillProcessing =>
      'Обработка на вашем устройстве продолжается…';

  @override
  String get claimADraw => 'Потребовать ничью';

  @override
  String get threefoldRepetition => 'Троекратное повторение позиции';

  @override
  String get fiftyMovesWithoutProgress => 'Пятьдесят ходов без прогресса';

  @override
  String pgnGameCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count игр',
      many: '$count игр',
      few: '$count игры',
      one: '$count игра',
    );
    return '$_temp0';
  }

  @override
  String get tenthsOfSeconds => 'Десятые доли секунд';

  @override
  String get whenTimeRemainingLessThanTenSeconds =>
      'Когда остаётся меньше 10 секунд';

  @override
  String get always => 'Всегда';

  @override
  String get never => 'Никогда';

  @override
  String get savedPositionRecoveryLimited =>
      'Не удалось восстановить сохранённую позицию. Доступные партии находятся в недавних партиях. Анализ, редактируемые варианты или прогресс упражнений могут быть потеряны. Можно продолжать играть.';

  @override
  String get importPgn => 'Импорт PGN';

  @override
  String get menu => 'Меню';

  @override
  String get copied => 'Скопировано.';

  @override
  String get gameOver => 'Партия окончена';

  @override
  String get play => 'Игра';

  @override
  String get gameSaveFailed => 'Не удалось сохранить последние ходы.';

  @override
  String get boardPermissionSettings =>
      'В настройках приложения Android разрешите доступ к «Устройствам поблизости» или «Геолокации», затем подключите доску снова.';

  @override
  String get openSettings => 'Открыть настройки';

  @override
  String get openSettingsFailed =>
      'Не удалось открыть настройки приложения Android.';

  @override
  String get help => 'Помощь:';

  @override
  String get stalemate => 'Пат';

  @override
  String get insufficientMaterial => 'Недостаточно материала для мата';

  @override
  String get seventyFiveMoveRule => 'Правило 75 ходов';

  @override
  String get fivefoldRepetition => 'Пятикратное повторение';

  @override
  String get noAppCanOpenLink =>
      'Нет приложения, которое может открыть эту ссылку.';

  @override
  String get drillInitialTimeSeconds => 'Начальное время (секунды)';

  @override
  String confirmPgnImport(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Импортировать $count партии в недавние партии?',
      many: 'Импортировать $count партий в недавние партии?',
      few: 'Импортировать $count партии в недавние партии?',
      one: 'Импортировать $count партию в недавние партии?',
    );
    return '$_temp0';
  }

  @override
  String get importAction => 'Импортировать';

  @override
  String get clearAnalysisConfirmation => 'Удалить все ходы и варианты?';

  @override
  String get aboutLichessCredits =>
      'Используется адаптированный код Lichess Mobile для фокуса экрана, шахматных часов и дерева ходов (GPL-3.0).';

  @override
  String get aboutScannerCredits =>
      'Распознавание доски без интернета использует код и модели Open Board Scanner (AGPL-3.0-only). Сведения о моделях и источниках обучающих данных доступны в разделе «Лицензии».';

  @override
  String get classificationBook => 'Теория';

  @override
  String get classificationBookHelp => 'Известный ход из теории дебютов.';

  @override
  String bookMoveCountAction(String side, String count) {
    return 'Следующий теоретический ход ($side, $count)';
  }

  @override
  String get expandAnalysis => 'Развернуть анализ';

  @override
  String get yes => 'Да';

  @override
  String get no => 'Нет';

  @override
  String get mobileAreYouSure => 'Вы уверены?';

  @override
  String get recentImported => 'Импортирована';

  @override
  String recentVsMaia(String rating) {
    return 'против Maia $rating';
  }

  @override
  String get filterGames => 'Фильтр партий';

  @override
  String get side => 'Сторона';

  @override
  String get apply => 'Сохранить';

  @override
  String get wins => 'Победы';

  @override
  String get losses => 'Поражения';

  @override
  String get draws => 'Ничьих';

  @override
  String get games => 'Игры';

  @override
  String get noGameFound => 'Партий не найдено';

  @override
  String get results => 'Результаты';

  @override
  String get recentFinished => 'Завершённые';

  @override
  String get claimDrawOnThreefoldRepetitionAutomatically =>
      'Автоматически запрашивать ничью при трёхкратном повторении хода';
}
