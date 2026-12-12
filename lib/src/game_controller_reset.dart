part of '../main.dart';

extension GameControllerReset on GameController {
  void disarmBoardReset() {
    _boardReset.disarm();
    _resetExpiryTimer?.cancel();
    _changed();
  }

  void onBoardNewGame({required String connectionSession}) {
    if (_disposed ||
        !_started ||
        !_useChessnutGo ||
        !_chessnutReady ||
        _storageBlocked ||
        _startingGame ||
        _resetDialogAccepting ||
        _chessnutResetPending) {
      return;
    }
    final press = _boardReset.press(
      generation: _generation,
      connection: connectionSession,
    );
    if (press == BoardResetPress.ignored) return;
    if (press == BoardResetPress.confirmed) {
      if (_resetDialogOpen && (presentation?.acceptResetDialog() ?? false)) {
        _resetDialogAccepting = true;
      }
      return;
    }
    _resetDialogHardware = true;
    _resetExpiryTimer?.cancel();
    _resetExpiryTimer = Timer(
      BoardResetConfirmation.window + const Duration(milliseconds: 1),
      () {
        _changed();
      },
    );
    _changed();
    if (!_resetDialogOpen) unawaited(requestNewGame(fromBoard: true));
  }

  Future<void> requestNewGame({bool fromBoard = false}) async {
    if (drill != null) {
      await newDrillPosition();
      return;
    }
    if (_storageBlocked || _startingGame || _resetDialogOpen) {
      return;
    }
    final generation = _generation;
    _resetDialogOpen = true;
    _resetDialogAccepting = false;
    if (!fromBoard) _resetDialogHardware = false;
    bool confirmed;
    try {
      confirmed = (await presentation?.confirmReset() ?? false);
    } finally {
      _resetDialogOpen = false;
      _resetDialogAccepting = false;
      disarmBoardReset();
    }
    if (!confirmed || _disposed || generation != _generation) {
      if (!_disposed && finished) {
        presentation?.conclusion(playFeedback: false);
      }
      return;
    }
    pause();
    // Supersede old inference before storage yields; a completion must never
    // race the discard and mutate the snapshot being reset.
    _generation++;
    inferenceScope.invalidate();
    clearPremoves();
    drawOfferRequest = null;
    _stopChessnutLedRefresh();
    _updateBoardUi(() {
      _startingGame = true;
      _thinking = false;
      drawOfferEvaluating = false;
    });
    try {
      // A game can finish while the confirmation is open. Never erase a result.
      if (finished) {
        await saveGame(allowDuringStart: true, throwOnFailure: true);
        // The in-place Chessnut start below archives this completed checkpoint
        // while creating the new identity. Avoid archiving/clearing it twice.
        if (!_chessnutGameActive || _boardKind != BoardKind.chessnut) {
          await ActiveSessionStore.startNew();
        }
      } else {
        await ActiveSessionStore.discardActive();
      }
    } catch (error, stackTrace) {
      handleStorageFailure(error, stackTrace);
      if (!_disposed) {
        _updateBoardUi(() => _startingGame = false);
        resume();
      }
      return;
    } finally {
      if (!_disposed) _updateBoardUi(() => _startingGame = false);
    }
    if (_disposed) return;
    if (_chessnutGameActive && _boardKind == BoardKind.chessnut) {
      _cancelBoardInteractions();
      _physicalMoveInProgress = false;
      _queuedChessnutPosition = null;
      await startGame(archiveCurrent: false, resetChessnutBoard: true);
      return;
    }
    if (_chessnutGameActive) {
      _boardSetupConfirmed = false;
      _cancelBoardInteractions();
      _physicalMoveInProgress = false;
      _queuedChessnutPosition = null;
      _stopChessnutLedRefresh();
      _updateBoardUi(() {
        clearGame();
        savedAsIncomplete = false;
        importedPgn = false;
        _savedDrillId = null;
        presentation?.resetGameView(home: true);
        _showSetup();
      });
      presentation?.syncBoard(animate: false, resetPremove: true);
      await _setChessnutLeds(const []);
      if (_disposed) return;
      final position = _chessnutPosition;
      if (position != null) _queueChessnutPosition(position);
      return;
    }
    await startGame(archiveCurrent: false);
  }
}
