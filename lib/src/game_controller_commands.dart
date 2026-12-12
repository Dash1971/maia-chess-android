part of '../main.dart';

extension GameControllerCommands on GameController {
  /// Holds Stockfish only for the evaluation, so it quits shortly after
  /// (Lichess engine_providers.dart).
  Future<StockfishReview> _evaluateDrawOffer(String fen) async {
    final stockfish = StockfishAnalyzer.instance..retain();
    try {
      return await stockfish.evaluate(
        fen,
        scope: inferenceScope,
        background: true,
      );
    } finally {
      stockfish.release();
    }
  }

  bool get canTakeBack {
    if (finished || drawOfferEvaluating || ply == 0) {
      return false;
    }
    if (_chessnutGameActive) {
      return _chessnutReady &&
          !_physicalMoveInProgress &&
          !_chessnutTakebackRestoreActive;
    }
    return !isPlayerTurn || ply >= 2;
  }

  bool get canOfferDraw =>
      drill == null &&
      _started &&
      !finished &&
      !_thinking &&
      !drawOfferEvaluating &&
      isPlayerTurn &&
      (presentation?.viewingLive() ?? true) &&
      (!_chessnutGameActive ||
          (_chessnutReady &&
              !_physicalMoveInProgress &&
              !_chessnutTakebackRestoreActive &&
              _pendingPhysicalMaiaMove == null)) &&
      isMaiaDrawOfferEndgame(position.fen) &&
      lastDrawOfferFen != position.fen;

  Future<void> commitHumanMove(String uci, {bool fromChessnut = false}) async {
    if (!_started ||
        finished ||
        _thinking ||
        drawOfferEvaluating ||
        (_claimRequest != null) ||
        !isPlayerTurn ||
        !(presentation?.viewingLive() ?? true) ||
        (presentation != null && !_focused) ||
        (!fromChessnut && _chessnutGameActive) ||
        (fromChessnut && (!_chessnutGameActive || !_chessnutReady))) {
      return;
    }
    final move = dc.Move.parse(uci);
    if (move is dc.NormalMove) {
      uci = standardCastlingMove(
        dc.Setup.parseFen(position.fen).board.pieceAt(move.from),
        move,
      ).uci;
    }
    final chosen = dc.Move.parse(uci);
    if (chosen == null || !position.isLegal(chosen)) {
      presentation?.invalidMoveFeedback();
      return;
    }

    final generation = _generation;
    if (!makeMove(chosen)) {
      if (fromChessnut) {
        _physicalMoveInProgress = false;
        final observed = _chessnutPosition;
        if (observed != null) {
          await _setChessnutLeds(
            ChessnutProtocol.mismatchSquares(
              observed,
              ChessnutProtocol.pieceMapFromFen(position.fen),
            ),
          );
        }
      }
      if (!finished) presentation?.invalidMoveFeedback();
      presentation?.syncBoard();
      return;
    }
    // The physical input is committed before the asynchronous check alert.
    if (fromChessnut) _physicalMoveInProgress = false;
    final naturalResult = finished ? _resultText : null;
    presentation?.acceptedMoveFeedback();
    await _soundChessnutCheckAlert();
    if (_disposed || generation != _generation) return;
    _updateBoardUi(() {
      _status =
          naturalResult ??
          (_chessnutGameActive
              ? _PlayMessage.maiaIsThinking
              : _PlayMessage.gameInProgress);
    });
    presentation?.syncBoard();
    unawaited(saveGame());
    if (!finished) {
      if (fromChessnut && await _finishConfirmedBoardRepetition()) return;
      unawaited(promptDrawClaim());
    }
    if (finished) {
      if (_chessnutGameActive) {
        unawaited(_setChessnutLeds(const []));
      }
      presentation?.conclusion();
    } else {
      unawaited(playMaiaMove());
    }
  }

  Future<void> playMaiaMove() async {
    if (finished ||
        _chessnutResetPending ||
        _chessnutTakebackRestoreActive ||
        isPlayerTurn ||
        clock.paused ||
        !_focused ||
        _thinking) {
      return;
    }
    if (_chessnutGameActive && !_chessnutReady) {
      if (!_disposed) {
        _updateBoardUi(() => _status = _PlayMessage.reconnectChessnut);
      }
      return;
    }
    var generation = _generation;
    final maiaUci = await _playEngineMove();
    if (_disposed || generation != _generation) return;
    if (maiaUci == null) {
      if (maiaFailed) unawaited(saveGame());
      return;
    }
    final naturalResult = finished ? _resultText : null;
    presentation?.acceptedMoveFeedback();
    // A multi-premove board already shows the queued destination. Resolve
    // the next premove before publishing a position, or Chessground animates
    // those pieces back to the real position and out to the plan again.
    final deferBoardUpdate =
        _multiplePremoves && !_chessnutGameActive && !finished;
    if (!deferBoardUpdate) presentation?.syncBoard();
    if (_chessnutGameActive) {
      // Persist guidance with the committed move even if the app pauses
      // while the check alert is waiting for Bluetooth completion.
      _pendingPhysicalMaiaMove = maiaUci;
      await _soundChessnutCheckAlert();
      if (_disposed || generation != _generation) return;
      _updateBoardUi(() {
        _thinking = false;
        _status = _PlayMessage.makeMaiaLitMove;
      });
      if (_boardKind == BoardKind.squareOff && _genericBoards) {
        await _sendMotorMove(maiaUci);
        return;
      }
      await _setChessnutLeds([
        maiaUci.substring(0, 2),
        maiaUci.substring(2, 4),
      ]);
      if (_disposed || generation != _generation) return;
      _startChessnutLedRefresh();
      if (_disposed || generation != _generation) return;
      unawaited(saveGame());
      final observed = _chessnutPosition;
      if (observed != null) _queueChessnutPosition(observed);
      return;
    }
    final claim = await promptDrawClaim();
    if (claim == true) return;
    if (claim == false) generation = _generation;
    final premovePlayed = await _playQueuedPremove();
    if (premovePlayed && !finished) unawaited(promptDrawClaim());
    if (_disposed || generation != _generation) return;
    // Successful premoves publish their resulting position themselves.
    // Empty/invalid queues must instead reveal the real board immediately.
    if (deferBoardUpdate && !premovePlayed) presentation?.syncBoard();
    _updateBoardUi(() {
      _thinking = false;
      _status =
          (finished ? _resultText : naturalResult) ??
          (premovePlayed ? _PlayMessage.gameInProgress : _PlayMessage.yourMove);
    });
    unawaited(saveGame());
    if (finished) presentation?.conclusion();
    if (shouldRequestMaiaReply(
      premovePlayed: premovePlayed,
      gameOver: finished,
    )) {
      unawaited(playMaiaMove());
    }
  }

  Future<bool> _playQueuedPremove() async {
    if (_chessnutGameActive || !_premovesEnabled) {
      clearPremoves();
      return false;
    }
    final move = _multiplePremoves
        ? _premoves.takeNext()
        : presentation?.takePremove();
    if (move is! dc.NormalMove || !isPlayerTurn || finished) {
      clearPremoves();
      return false;
    }
    final piece = dc.Setup.parseFen(position.fen).board.pieceAt(move.from);
    final normalized = piece == null
        ? move
        : PremoveSequence.normalize(piece, move);
    final chosen = normalized;
    if (!position.isLegal(chosen)) {
      clearPremoves();
      presentation?.invalidMoveFeedback();
      return false;
    }
    if (!_applyMove(chosen, penalizedPremove: _premovePenalty)) {
      clearPremoves();
      if (!finished) presentation?.invalidMoveFeedback();
      return false;
    }
    presentation?.acceptedMoveFeedback();
    presentation?.syncBoard();
    return true;
  }

  Future<void> playInApp() async {
    _cancelBoardInteractions();
    if (_disposed || !_started || !_chessnutGameActive || _startingGame) {
      return;
    }
    // The app position already includes Maia's pending physical move. Switching
    // input must neither replay it nor wait for the board to acknowledge it.
    _generation++;
    inferenceScope.invalidate();
    _stopChessnutLedRefresh();
    _updateBoardUi(() {
      _useChessnutGo = false;
      _chessnutGameActive = false;
      _pendingPhysicalMaiaMove = null;
      _chessnutTakebackRestoreActive = false;
      _chessnutResetPending = false;
      _physicalMoveInProgress = false;
      _queuedChessnutPosition = null;
      _lastChessnutIllegalPosition = null;
      _thinking = false;
      if (drawOfferEvaluating) lastDrawOfferFen = null;
      drawOfferEvaluating = false;
      drawOfferRequest = null;
      _status = finished
          ? _resultText
          : _maiaFailed
          ? _PlayMessage.maiaErrorPleaseRetry
          : isPlayerTurn
          ? _PlayMessage.yourMove
          : _PlayMessage.maiaIsThinking;
    });
    presentation?.syncBoard(animate: false, resetPremove: true);
    // Board shutdown is best effort; a missing Bluetooth callback must not
    // block on-screen play or saving the user's input-mode choice.
    unawaited(_disconnectChessnut());
    resume();
    unawaited(saveGame());
    if (finished) {
      presentation?.conclusion(playFeedback: false);
    } else {
      unawaited(promptDrawClaim());
      if (!clock.paused && !_maiaFailed && !isPlayerTurn) {
        unawaited(playMaiaMove());
      }
    }
  }

  void focusChanged(bool focused) {
    _focused = focused;
    if (focused) {
      resume();
      _resumeBoardInput();
      final observed = _chessnutPosition;
      if (_chessnutGameActive && observed != null) {
        _queueChessnutPosition(observed);
      }
    } else {
      _cancelBoardInteractions();
      pause();
    }
  }

  void pause() {
    presentation?.cancelFeedback();
    if (!_started || clock.paused || finished) {
      return;
    }
    clock.pause();
    _invalidate();
    _changed();
    presentation?.updateBoard();
  }

  void resume() {
    if (_disposed ||
        // An open draw-claim popup holds the game until it is answered.
        _claimRequest != null ||
        !_started ||
        _startingGame ||
        _chessnutResetPending ||
        _storageBlocked ||
        !_focused ||
        finished ||
        _maiaFailed ||
        !clock.paused) {
      return;
    }
    clock.resume(position.turn);
    if (drawClaimAvailable && !_chessnutGameActive) {
      unawaited(promptDrawClaim());
    }
    _changed();
    if (!isPlayerTurn) {
      unawaited(playMaiaMove());
    }
    if (_chessnutGameActive &&
        (_pendingPhysicalMaiaMove != null || _chessnutTakebackRestoreActive)) {
      _startChessnutLedRefresh(immediate: true);
    }
    presentation?.updateBoard();
  }

  void clearPremoves() {
    _premoves.clear();
    presentation?.clearPremove();
  }

  Future<void> startGame({
    bool archiveCurrent = true,
    bool resetChessnutBoard = false,
    bool waitForBoardSetup = false,
  }) async {
    if (_storageBlocked || _startingGame || _disposed) {
      return;
    }
    if (!resetChessnutBoard && startingFen != null) {
      try {
        AnalysisSession.validateFen(startingFen!);
        _validateStoredCastling({'historyPrefix': startingPositionHistory});
      } on FormatException catch (error, stack) {
        handleStorageFailure(error, stack);
        return;
      }
    }
    if (_useChessnutGo &&
        !resetChessnutBoard &&
        !waitForBoardSetup &&
        !_chessnutStartPositionReady) {
      final message = !_chessnutReady
          ? _PlayMessage.connectChessnutFirst
          : _PlayMessage.chessnutStartingPosition;
      _updateBoardUi(() => _chessnutMessage = message);
      final observed = _chessnutPosition;
      if (_chessnutReady && observed != null) {
        unawaited(
          _setChessnutLeds(
            ChessnutProtocol.mismatchSquares(
              observed,
              ChessnutProtocol.pieceMapFromFen(dc.kInitialFEN),
            ),
          ),
        );
      }
      presentation?.showMessage(message);
      return;
    }
    // Defense in depth: the toggle normally sets Unlimited and disables the
    // selector, but preference loading or a future navigation path must never
    // allow a Chessnut game to inherit a timed preset.
    if (_useChessnutGo && timePreset != TimePreset.unlimited) {
      _updateBoardUi(() => timePreset = TimePreset.unlimited);
    }
    _updateBoardUi(() => _startingGame = true);
    final gameStartedAt = DateTime.now();
    pause();
    final generation = _generation;
    try {
      // A reset has already discarded its checkpoint. Saving it again here
      // would resurrect the discarded game before the new one starts.
      if (archiveCurrent) {
        await saveGame(allowDuringStart: true, throwOnFailure: true);
      }
      if (_disposed || generation != _generation) return;
      await ActiveSessionStore.startNew(gameStartedAt: gameStartedAt);
      // Storage has committed the new identity. Finish this transition even
      // if a dialog or a lifecycle event changed the current route meanwhile.
      if (_disposed) return;
      _updateBoardUi(() => _storageFailed = false);
      // Preserve the archived opponent rating; only the new game uses current bounds.
      samplingGameId = SamplingCapture.newId();
      samplingStartedAt = gameStartedAt.toUtc();
      elo = normalizeMaiaRating(elo);
      cancelDrawClaim();
      presentation?.cancelFeedback();
      _stopChessnutLedRefresh();
      if (!resetChessnutBoard) {
        final randomWhite = Random().nextBool();
        _playerColor = switch (sideChoice) {
          PlayerSide.white => dc.Side.white,
          PlayerSide.black => dc.Side.black,
          PlayerSide.random => randomWhite ? dc.Side.white : dc.Side.black,
        };
      }
      _updateBoardUi(() {
        final initial = resetChessnutBoard || startingFen == null
            ? dc.Chess.initial
            : dc.Chess.fromSetup(dc.Setup.parseFen(startingFen!));
        if (!resetChessnutBoard) {
          sampling = MaiaPlaySettings(
            temperature: temperature,
            topP: topP,
            maxOpeningVariety: maxOpeningVariety,
          );
          useMoveHistory = startingUseMoveHistory ?? useMoveHistoryPreference;
        }
        final startingHistory = startingPositionHistory;
        historyPrefix =
            !resetChessnutBoard &&
                startingHistory != null &&
                startingHistory.isNotEmpty &&
                sameChessPosition(startingHistory.last, initial.fen)
            ? restoreMaiaHistoryPrefix(
                startingHistory.sublist(
                  max(0, startingHistory.length - 8),
                  startingHistory.length - 1,
                ),
                initial.fen,
              )
            : const [];
        if (!resetChessnutBoard) _boardFlipped = false;
        presentation?.resetGameView(newGame: true);
        drawOfferEvaluating = false;
        lastDrawOfferFen = null;
        savedAsIncomplete = false;
        importedPgn = false;
        _savedDrillId = null;
        _chessnutGameActive = _useChessnutGo;
        _pendingPhysicalMaiaMove = null;
        _chessnutTakebackRestoreActive = false;
        _chessnutResetPending = resetChessnutBoard || waitForBoardSetup;
        _lastChessnutIllegalPosition = null;
        final date = gameStartedAt;
        final dateTag =
            '${date.year.toString().padLeft(4, '0')}.'
            '${date.month.toString().padLeft(2, '0')}.'
            '${date.day.toString().padLeft(2, '0')}';
        startNewGame(
          initialPosition: initial,
          playerSide: _playerColor,
          whiteMillis: baseMinutes * 60000,
          blackMillis: baseMinutes * 60000,
          incrementMillis: incrementSeconds * 1000,
          timed: clockEnabled,
          headers: {
            'Event': 'Mobile Maia Game',
            'Site': 'Mobile Maia',
            'Date': dateTag,
            'Round': '-',
            'White': playerIsWhite ? 'Player' : 'Maia-3 79M ($elo)',
            'Black': playerIsWhite ? 'Maia-3 79M ($elo)' : 'Player',
            'Result': '*',
            if (!resetChessnutBoard &&
                startingFen != null &&
                startingFen != dc.kInitialFEN) ...{
              'SetUp': '1',
              'FEN': startingFen!,
            },
          },
        );
        _status = finished
            ? _resultText
            : _chessnutResetPending
            ? _PlayMessage.restoreLitSquares
            : _chessnutGameActive && isPlayerTurn
            ? _PlayMessage.yourMoveChessnut
            : isPlayerTurn
            ? _PlayMessage.yourMove
            : _PlayMessage.gameInProgress;
      });
      presentation?.syncBoard(animate: false, resetPremove: true);
      await saveGame(allowDuringStart: true, throwOnFailure: true);
      if (!await _startSquareOffGame()) return;
    } catch (error, stackTrace) {
      handleStorageFailure(error, stackTrace);
      if (!_disposed && generation == _generation) {
        _updateBoardUi(() => _startingGame = false);
        resume();
      }
      return;
    } finally {
      if (!_disposed) _updateBoardUi(() => _startingGame = false);
    }
    if (!_disposed) {
      if (finished) {
        presentation?.conclusion(playFeedback: false);
        return;
      }
      if (_chessnutResetPending) {
        _startChessnutLedRefresh(immediate: true);
        final observed = _chessnutPosition;
        if (observed != null) _queueChessnutPosition(observed);
      }
      resume();
    }
  }

  bool get canDiscardEmptyGame =>
      drill == null &&
      _started &&
      !finished &&
      !importedPgn &&
      startingFen == null &&
      !returnToPrevious &&
      ply == 0 &&
      _tree.root.children.isEmpty &&
      _tree.comments.isEmpty &&
      !_tree.headers.containsKey('FEN');

  Future<bool> goHome() async {
    if (drill != null) return exitDrill(home: true);
    if (_startingGame || _clearingGameSession) return false;
    // Stop late autosaves before returning control to Home.
    _clearingGameSession = true;
    try {
      _cancelBoardInteractions();
      _boardSetupConfirmed = false;
      pause();
      savedAsIncomplete = !finished;
      updateSamplingGame();
      try {
        final store = await ActiveSessionStore.repository;
        // Enqueue before a child restores its source or Home starts another game.
        // Recent already includes saved incomplete/completed active records;
        // startNew/prepareHome archive them without a delayed clear here.
        final saving = canDiscardEmptyGame
            ? store.discardActive(keepArchive: true)
            : store.save({'schema': 1, ...snapshot()});
        unawaited(
          saving.catchError((Object error, StackTrace stack) {
            reportSaveFailure(error, stack, userAction: true);
          }),
        );
      } catch (error, stack) {
        reportSaveFailure(error, stack, userAction: true);
      }
      if (_disposed) return false;
      _generation++;
      inferenceScope.invalidate();
      clock.stop();
      _stopChessnutLedRefresh();
      if (_chessnutGameActive) {
        await _setChessnutLeds(const []);
      }
      _updateBoardUi(() {
        if (!_storageBlocked) _storageFailed = false;
        _settingsOpen = false;
        _showSetup();
      });
      presentation?.resetGameView(home: true);
      presentation?.syncBoard(animate: false, resetPremove: true);
      return true;
    } finally {
      _clearingGameSession = false;
    }
  }

  Future<void> takeBack() async {
    if (_startingGame) return;
    if (_genericBoards &&
        _chessnutGameActive &&
        _boardKind == BoardKind.squareOff) {
      _boardFailure(
        StateError('Square Off motor history cannot safely take back'),
        StackTrace.current,
      );
      return;
    }
    _cancelBoardInteractions();
    if (!_started || !canTakeBack) return;
    final chessnutTakeback = _chessnutGameActive;
    final observed = _chessnutPosition;
    cancelDrawClaim();
    if (chessnutTakeback) _stopChessnutLedRefresh();
    final plies = chessnutTakeback
        ? (_thinking ? 1 : min(2, ply))
        : !isPlayerTurn
        ? 1
        : min(2, ply);
    final failedBeforeTakeback = _maiaFailed;
    final previousPly = ply;
    takeback(plies);
    if (finished || ply == previousPly) return;
    final generation = _generation;
    _updateBoardUi(() {
      _pendingPhysicalMaiaMove = null;
      _chessnutTakebackRestoreActive = chessnutTakeback;
      _lastChessnutIllegalPosition = null;
      _status = chessnutTakeback
          ? _PlayMessage.restoreLitSquares
          : _PlayMessage.moveTakenBack;
    });
    presentation?.syncBoard(animate: false, resetPremove: true);
    if (chessnutTakeback) {
      final target = ChessnutProtocol.pieceMapFromFen(position.fen);
      final mismatch = observed == null
          ? target.keys.toList(growable: false)
          : ChessnutProtocol.mismatchSquares(observed, target);
      await _setChessnutLeds(mismatch);
      if (_disposed || generation != _generation || !_chessnutGameActive) {
        return;
      }
      if (mismatch.isEmpty) {
        _updateBoardUi(() {
          _chessnutTakebackRestoreActive = false;
          _status = isPlayerTurn
              ? _PlayMessage.takebackCompleteYourMove
              : _PlayMessage.takebackCompleteThinking;
        });
        if (!isPlayerTurn && !_thinking) {
          unawaited(playMaiaMove());
        }
      } else {
        _startChessnutLedRefresh();
      }
    }
    if (failedBeforeTakeback && !_maiaFailed) resume();
    unawaited(saveGame());
  }

  Future<void> offerDraw() async {
    if (_startingGame || !canOfferDraw) return;
    final fen = position.fen;
    final generation = _generation;
    final request = drawOfferRequest = Object();
    _updateBoardUi(() {
      drawOfferEvaluating = true;
      lastDrawOfferFen = fen;
      _status = _PlayMessage.consideringDraw;
    });
    unawaited(saveGame());

    try {
      final review = drawEvaluator != null
          ? await drawEvaluator!(fen)
          : await _evaluateDrawOffer(fen);
      if (_disposed || !identical(request, drawOfferRequest)) return;
      if (generation != _generation || fen != position.fen || finished) {
        _updateBoardUi(() {
          drawOfferEvaluating = false;
          if (fen == position.fen && !finished) {
            lastDrawOfferFen = null;
          }
        });
        unawaited(saveGame());
        return;
      }
      final accepted = shouldMaiaAcceptDraw(
        fen: fen,
        maiaIsWhite: !playerIsWhite,
        whiteEvaluation: review.evaluation,
        whiteMate: review.mate,
      );
      if (!accepted) {
        _updateBoardUi(() {
          drawOfferEvaluating = false;
          _status = _PlayMessage.maiaDeclinedDraw;
        });
        unawaited(saveGame());
        presentation?.showMessage(_PlayMessage.maiaDeclinedDraw);
        return;
      }

      agreeDraw();
    } catch (error, stackTrace) {
      if (_disposed || !identical(request, drawOfferRequest)) return;
      if (generation != _generation || fen != position.fen || finished) {
        _updateBoardUi(() {
          drawOfferEvaluating = false;
          if (fen == position.fen && !finished) {
            lastDrawOfferFen = null;
          }
        });
        unawaited(saveGame());
        return;
      }
      unawaited(
        AppDiagnostics.record('draw-offer-evaluation', error, stackTrace),
      );
      _updateBoardUi(() {
        drawOfferEvaluating = false;
        lastDrawOfferFen = null;
        _status = _PlayMessage.couldNotEvaluateDraw;
      });
      unawaited(saveGame());
      presentation?.showMessage(_PlayMessage.couldNotEvaluateDraw);
    }
  }

  Future<bool?> promptDrawClaim({bool force = false}) async {
    if (!drawClaimAvailable ||
        (_claimRequest != null) ||
        _physicalMoveInProgress ||
        _pendingPhysicalMaiaMove != null ||
        (!force && _claimPromptSuppressed) ||
        !_focused ||
        _reviewOpen) {
      return null;
    }
    // The auto-claim setting ends the game at once, without the popup
    // (D86). A 50-move claim still asks.
    if (_autoClaimThreefold && repetitionCount(position, positions) >= 3) {
      await claimDraw(repetition: true);
      return true;
    }
    _claimPromptSuppressed = true;
    final request = _claimRequest = Object();
    // The game waits for the answer (D86): the clock stops and Maia does not
    // move, so a reply can't take the repetition away while the player
    // decides. FIDE 9.2 claims go with the repeating move, and 6.12b lets the
    // claimant stop the clocks. Physical-board games run no clock (D59).
    if (!_chessnutGameActive && !clock.paused) {
      clock.pause();
      // Stopping charges the time since the last tick; a flag it settles
      // ends the game and cancels this claim, so no popup opens.
      if (!identical(_claimRequest, request)) return true;
      if (_thinking && !isPlayerTurn) _invalidate();
    }
    _changed();
    presentation?.updateBoard();
    unawaited(saveGame());
    final claim = await presentation?.chooseDrawClaim(
      fiftyMove: position.halfmoves >= 100,
    );
    if (!identical(_claimRequest, request)) return true;
    _claimRequest = null;
    _changed();
    presentation?.updateBoard();
    if (_disposed || !drawClaimAvailable) {
      if (!_disposed && !finished) resume();
      return true;
    }
    if (claim == true) {
      await claimDraw();
      return true;
    }
    // Declined or dismissed: the clock runs again and Maia moves if it is
    // her turn.
    resume();
    if (_chessnutGameActive && _chessnutPosition != null) {
      _queueChessnutPosition(_chessnutPosition!);
    }
    // A popup menu can remain below this choice. It must not bypass the
    // claim or strand a queued premove after a valid decline.
    return !_focused || _reviewOpen;
  }

  void cancelDrawClaim() {
    _claimRequest = null;
    _claimPromptSuppressed = false;
    presentation?.cancelClaim();
  }

  void addPremove(dc.NormalMove move) {
    if (!_premovesEnabled ||
        (presentation != null && !_focused) ||
        _chessnutGameActive ||
        finished ||
        isPlayerTurn ||
        !(presentation?.viewingLive() ?? true)) {
      return;
    }
    if (_premoves.length == PremoveSequence.maximumLength) {
      presentation?.showMessage(_PlayMessage.premoveLimit);
    }
    _premoves.add(position.fen, _playerColor, move);
    _changed();
  }

  NativeTree? beginReview() {
    if (_startingGame || _storageBlocked) return null;
    _reviewOpen = true;
    updateSamplingGame();
    return annotatedTree().copy();
  }

  void endReview() {
    _reviewOpen = false;
    unawaited(saveGame());
  }

  void retryMaia() {
    _maiaFailed = false;
    resume();
  }
}
