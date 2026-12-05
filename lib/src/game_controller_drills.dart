part of '../main.dart';

extension GameControllerDrills on GameController {
  Future<void> restoreDrillGame() async {
    final drill = this.drill!;
    drillAttemptId = drill.attemptId;
    final saved = drill.gameRecord;
    saved.putIfAbsent('maiaUseMoveHistory', () => useMoveHistoryPreference);
    saved.putIfAbsent(
      'maiaSampling',
      () => MaiaPlaySettings(
        temperature: temperature,
        topP: topP,
        maxOpeningVariety: maxOpeningVariety,
      ).toJson(),
    );
    try {
      await restoreGameRecord(saved, paused: true);
    } catch (error, stackTrace) {
      await drill._failedRestore(error, stackTrace);
      handleStorageFailure(error, stackTrace);
      if (!_disposed) {
        clock.stop();
        inferenceScope.invalidate();
        _started = false;
        _changed();
        presentation?.leaveDrill(false);
      }
      return;
    }
    if (_disposed) return;
    // Opening variety applies to game openings, not move-one endgame FENs.
    sampling = MaiaPlaySettings(
      temperature: sampling.temperature,
      topP: sampling.topP,
      maxOpeningVariety: false,
    );
    _updateBoardUi(() {
      initialized = true;
      _storageFailed = false;
    });
    if (_focused) resume();
  }

  Future<void> retryDrillSave() async {
    if (!_started) {
      await drill!.restore();
      if (!_disposed && drill!.problem == null) await restoreDrillGame();
      return;
    }
    if (drill!._archiveRequested) {
      await saveDrillToRecent();
    } else {
      await persistDrillGame();
    }
    if (_disposed || drill!.problem != null) return;
    _updateBoardUi(() => _storageFailed = false);
    resume();
  }

  Future<bool> exitDrill({required bool home}) async {
    if (_startingGame || _leavingGame) return false;
    _leavingGame = true;
    var exited = false;
    try {
      if (home && _started && drill!.hasUnsavedChanges) {
        await persistDrillGame();
        if (_disposed) return false;
      }
      if (home && !(await presentation?.confirmDrillExit() ?? false)) {
        return false;
      }
      if (_started) {
        pause();
        await persistDrillGame();
        if (_disposed) return false;
      }
      // Back keeps the controller and its latest unsaved game in setup.
      if (_disposed) return false;
      exited = true;
      presentation?.leaveDrill(home);
      return true;
    } finally {
      _leavingGame = false;
      if (!exited) resume();
    }
  }

  Future<void> newDrillPosition({bool retry = false}) async {
    if (_startingGame || _storageBlocked) return;
    _updateBoardUi(() => _startingGame = true);
    try {
      pause();
      await persistDrillGame();
      if (_disposed || _storageFailed || _drillExitAfterPreparation != null) {
        return;
      }
      final prepared = await drill!.newPosition(drill!.config!, retry: retry);
      if (_disposed) return;
      if (prepared) {
        await restoreDrillGame();
      } else if (drill!.problem == DrillProblem.storage) {
        handleStorageFailure(
          const FileSystemException('Drill preparation could not be saved'),
          StackTrace.current,
        );
      } else if (drill!.problem != null) {
        presentation?.showMessage(
          drill!.problem == DrillProblem.engine
              ? _PlayMessage.maiaErrorPleaseRetry
              : _PlayMessage.drillPositionUnavailable,
        );
      }
    } finally {
      if (!_disposed) {
        _updateBoardUi(() => _startingGame = false);
        final exitHome = _drillExitAfterPreparation;
        _drillExitAfterPreparation = null;
        if (exitHome != null) {
          await exitDrill(home: exitHome);
        } else {
          resume();
        }
      }
    }
  }

  Future<void> saveDrillToRecent() async {
    if (await drill!.saveGame(game: drillGameRecord()) && !_disposed) {
      _updateBoardUi(() => _storageFailed = false);
      presentation?.showMessage(_PlayMessage.drillSaved);
    } else if (!_disposed) {
      handleStorageFailure(
        const FileSystemException('Drill archive unavailable'),
        StackTrace.current,
      );
    }
  }

  Future<void> requestDrillExit({required bool home}) async {
    if (_startingGame || drill!.busy) {
      _drillExitAfterPreparation = home;
      drill!.cancelPreparation();
      return;
    }
    await exitDrill(home: home);
  }
}
