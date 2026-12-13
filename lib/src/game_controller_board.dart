part of '../main.dart';

extension _GameControllerBoard on GameController {
  bool get _chessnutReady =>
      _chessnutState == ElectronicBoardConnectionState.ready;
  bool get _chessnutStartPositionReady {
    final observed = _chessnutPosition;
    if (!_chessnutReady || observed == null) return false;
    if (_genericBoards &&
        _boardKind != BoardKind.chessnut &&
        !_boardSetupConfirmed) {
      return false;
    }
    return ChessnutProtocol.positionsMatch(
      observed,
      ChessnutProtocol.pieceMapFromFen(dc.kInitialFEN),
    );
  }

  void _suspendBoardOwnership() {
    _cancelBoardInteractions();
    _stopChessnutLedRefresh();
    _chessnutLeds.invalidate();
    _queuedChessnutPosition = null;
    _generation++;
    inferenceScope.invalidate();
    pause();
    if (_disposed) return;
    _updateBoardUi(() {
      _chessnutState = ElectronicBoardConnectionState.disconnected;
      _chessnutPosition = null;
      _chessnutMessage = _PlayMessage.chessnutIsDisconnected;
      if (_chessnutGameActive) {
        _status = _PlayMessage.reconnectChessnut;
      }
    });
  }

  void _ensureChessnutListening() {
    _boardLease.activate();
    _chessnutSubscription ??= _chessnut.events.listen(
      _handleChessnutEvent,
      onError: (Object error, StackTrace stackTrace) {
        unawaited(AppDiagnostics.record('chessnut-events', error, stackTrace));
        _chessnutLeds.invalidate();
        if (_disposed || !_useChessnutGo) return;
        _updateBoardUi(() {
          _chessnutState = ElectronicBoardConnectionState.error;
          if (_chessnutResetPending) {
            _chessnutPosition = null;
            _queuedChessnutPosition = null;
          }
          _chessnutMessage = _PlayMessage.chessnutConnectionError;
          if (_chessnutGameActive) _status = _chessnutMessage;
        });
      },
    );
  }

  Future<void> _connectChessnut() async {
    if (_disposed || !_useChessnutGo) return;
    _resetBoardProtocol();
    if (_genericBoards &&
        _chessnutGameActive &&
        _boardKind == BoardKind.squareOff) {
      _boardFailure(
        StateError(
          "Square Off cannot safely restore an in-progress motor session",
        ),
        StackTrace.current,
      );
      return;
    }
    final generation = ++_chessnutConnectionGeneration;
    _ensureChessnutListening();
    unawaited(
      AppDiagnostics.recordEvent(
        _chessnutGameActive
            ? 'chessnut-reconnect-requested'
            : 'chessnut-connect-requested',
      ),
    );
    if (!_disposed) {
      _updateBoardUi(() {
        _chessnutPosition = null;
        _chessnutDeviceName = null;
        _boardNameKind = null;
        _chessnutState = ElectronicBoardConnectionState.scanning;
        _chessnutMessage = _PlayMessage.searchingChessnut;
      });
    }
    try {
      if (_discovery != null && _chessnutGameActive) {
        await _discovery!.reconnectBoard(_selectedBoardId);
      } else {
        await _chessnut.connect();
      }
    } on PlatformException catch (error, stackTrace) {
      unawaited(AppDiagnostics.record('chessnut-connect', error, stackTrace));
      if (_disposed ||
          generation != _chessnutConnectionGeneration ||
          !_useChessnutGo) {
        return;
      }
      _updateBoardUi(() {
        _chessnutState = ElectronicBoardConnectionState.error;
        _chessnutMessage = _PlayMessage.fromPlatformError(error.code);
        if (_chessnutGameActive) _status = _chessnutMessage;
      });
    } on MissingPluginException catch (error, stackTrace) {
      unawaited(
        AppDiagnostics.record('chessnut-unavailable', error, stackTrace),
      );
      if (_disposed ||
          generation != _chessnutConnectionGeneration ||
          !_useChessnutGo) {
        return;
      }
      _updateBoardUi(() {
        _chessnutState = ElectronicBoardConnectionState.error;
        _chessnutMessage = _PlayMessage.chessnutAndroidOnly;
      });
    } on TimeoutException catch (error, stackTrace) {
      if (_disposed ||
          generation != _chessnutConnectionGeneration ||
          !_useChessnutGo) {
        return;
      }
      _boardFailure(error, stackTrace);
    }
  }

  Future<void> _disconnectChessnut() async {
    _resetBoardProtocol();
    if (_boardConnectionSession != null) {
      _retiredBoardSessions.add(_boardConnectionSession!);
    }
    _boardConnectionSession = null;
    final generation = ++_chessnutConnectionGeneration;
    _stopChessnutLedRefresh();
    _chessnutLeds.invalidate();
    try {
      try {
        if (_chessnutReady) {
          await _chessnut.setLeds(const []).timeout(const Duration(seconds: 1));
        }
      } finally {
        // Disconnect remains available even when clearing a stalled board fails.
        if (generation == _chessnutConnectionGeneration) {
          await _chessnut.disconnect().timeout(const Duration(seconds: 2));
        }
      }
    } on PlatformException catch (error, stackTrace) {
      unawaited(
        AppDiagnostics.record('chessnut-disconnect', error, stackTrace),
      );
    } on TimeoutException catch (error, stackTrace) {
      unawaited(
        AppDiagnostics.record('chessnut-disconnect', error, stackTrace),
      );
    } on MissingPluginException {
      // Unit tests and non-Android builds have no Chessnut platform bridge.
    }
    if (_disposed || generation != _chessnutConnectionGeneration) return;
    _updateBoardUi(() {
      _chessnutState = ElectronicBoardConnectionState.disconnected;
      _chessnutMessage = _PlayMessage.chessnutIsDisconnected;
      _chessnutPosition = null;
      if (_chessnutGameActive) {
        _status = _PlayMessage.reconnectChessnut;
      }
    });
  }

  void _handleChessnutEvent(ElectronicBoardEvent event) {
    if (_disposed || !_useChessnutGo) return;
    if (!BoardChannelPolicy.supports(
      maiaBuildChannel,
      event.boardKind ?? BoardKind.chessnut,
    )) {
      return;
    }
    if (event.connectionSession != null &&
        _retiredBoardSessions.contains(event.connectionSession)) {
      return;
    }
    if (_chessnutGameActive &&
        _selectedBoardId != null &&
        event.boardId != null &&
        event.boardId != _selectedBoardId) {
      return;
    }
    if (event.type != 'status' &&
        event.type != 'candidates' &&
        event.connectionSession != null &&
        event.connectionSession != _boardConnectionSession) {
      return;
    }
    if (event.type == 'candidates') {
      if (_genericBoards) {
        unawaited(_showBoardCandidates(event.candidates ?? const []));
      }
      return;
    }
    if (event.type == 'boardData') {
      _receiveBoardData(event);
      return;
    }
    if (event.type == 'newGame') {
      if (event.connectionSession != null &&
          event.connectionSession == _boardConnectionSession &&
          _chessnutReady &&
          _focused) {
        onBoardNewGame(connectionSession: event.connectionSession!);
      }
      return;
    }
    if (event.type == 'battery') {
      _updateBoardUi(() {
        _chessnutBatteryPercent = event.batteryPercent;
        _chessnutCharging = event.charging ?? false;
      });
      return;
    }
    if (event.type == 'position') {
      if (event.diagnostic != null) {
        unawaited(
          AppDiagnostics.recordEvent('chessnut-position ${event.diagnostic}'),
        );
      }
      if (event.connectionState == ElectronicBoardConnectionState.ready &&
          _chessnutState == ElectronicBoardConnectionState.error) {
        // Discard the pre-error board snapshot before restoring readiness.
        // The fresh position below is the only one that may drive game input.
        _chessnutPosition = null;
        _handleChessnutEvent(
          const ElectronicBoardEvent(
            type: 'status',
            connectionState: ElectronicBoardConnectionState.ready,
          ),
        );
      }
      // A late notification from a lost connection cannot satisfy reset setup.
      if (_chessnutResetPending && !_chessnutReady) return;
      final position = event.position;
      if (position == null) return;
      _updateBoardUi(() => _chessnutPosition = position);
      _queueChessnutPosition(position);
      return;
    }
    final nextState = event.connectionState;
    if (nextState == null) return;
    // Names belong to one connection, not the previously selected board.
    if ((event.connectionSession != null &&
            event.connectionSession != _boardConnectionSession) ||
        (event.boardId != null && event.boardId != _selectedBoardId) ||
        (event.boardKind != null && event.boardKind != _boardKind)) {
      _chessnutDeviceName = null;
      _boardNameKind = null;
    }
    _boardNameKind = event.boardKind ?? _boardNameKind;
    if (event.connectionSession != null &&
        event.connectionSession != _boardConnectionSession) {
      if (_boardConnectionSession != null) {
        _retiredBoardSessions.add(_boardConnectionSession!);
        if (_retiredBoardSessions.length > 16) {
          _retiredBoardSessions.remove(_retiredBoardSessions.first);
        }
      }
      _resetBoardProtocol();
      _boardConnectionSession = event.connectionSession;
      _chessnutPosition = null;
      _queuedChessnutPosition = null;
      _chessnutBatteryPercent = null;
    }
    if (event.boardKind != null) _boardKind = event.boardKind!;
    if (event.boardId != null) _selectedBoardId = event.boardId;
    if (nextState == ElectronicBoardConnectionState.disconnected ||
        nextState == ElectronicBoardConnectionState.error) {
      _cancelBoardInteractions();
      if (_chessnutResetPending) {
        _chessnutPosition = null;
        _queuedChessnutPosition = null;
      }
    }
    if (nextState != _chessnutState) {
      _chessnutLeds.invalidate();
    }
    if (nextState != _chessnutState || event.diagnostic != null) {
      final detail = event.diagnostic;
      unawaited(
        AppDiagnostics.recordEvent(
          'chessnut-state=${nextState.name}'
          '${detail == null ? '' : ' $detail'}',
        ),
      );
    }
    _updateBoardUi(() {
      final previousState = _chessnutState;
      _chessnutState = nextState;
      if (nextState != ElectronicBoardConnectionState.error) {
        _chessnutMessage = _PlayMessage.fromConnection(nextState);
      } else if (event.errorCode case final code?) {
        _chessnutMessage = _PlayMessage.fromPlatformError(code);
      } else if (previousState != ElectronicBoardConnectionState.error) {
        _chessnutMessage = _PlayMessage.chessnutConnectionError;
      }
      _chessnutDeviceName = event.deviceName ?? _chessnutDeviceName;
      if (_chessnutGameActive &&
          (nextState == ElectronicBoardConnectionState.disconnected ||
              nextState == ElectronicBoardConnectionState.error)) {
        _status = nextState == ElectronicBoardConnectionState.disconnected
            ? _PlayMessage.reconnectChessnut
            : _chessnutMessage;
      }
    });
    if (nextState == ElectronicBoardConnectionState.ready) {
      if (_pendingPhysicalMaiaMove != null) {
        _startChessnutLedRefresh(immediate: true);
      } else if (_chessnutTakebackRestoreActive || _chessnutResetPending) {
        _startChessnutLedRefresh(immediate: true);
      }
      final position = _chessnutPosition;
      if (position != null) _queueChessnutPosition(position);
    } else if (nextState == ElectronicBoardConnectionState.disconnected ||
        nextState == ElectronicBoardConnectionState.error) {
      _stopChessnutLedRefresh();
    }
  }

  void _queueChessnutPosition(Map<String, String> position) {
    _queuedChessnutPosition = position;
    if (_processingChessnutPosition) return;
    _processingChessnutPosition = true;
    unawaited(_drainChessnutPositions());
  }

  Future<void> _drainChessnutPositions() async {
    try {
      while (!_disposed && _queuedChessnutPosition != null) {
        final position = _queuedChessnutPosition!;
        _queuedChessnutPosition = null;
        await _handleChessnutPosition(position);
      }
    } catch (error, stackTrace) {
      await AppDiagnostics.record('chessnut-position', error, stackTrace);
    } finally {
      _processingChessnutPosition = false;
      if (!_disposed && _queuedChessnutPosition != null) {
        _queueChessnutPosition(_queuedChessnutPosition!);
      }
    }
  }

  Future<void> _handleChessnutPosition(Map<String, String> observed) async {
    if ((_claimRequest != null)) return;
    if (!_useChessnutGo || !_chessnutReady) return;
    // Grand Kingdom cannot sense the promoted piece's identity. A synthetic or
    // late position event cannot substitute for the explicit replacement flow.
    if (_pendingMotorPromotion != null) return;
    final generation = _generation;
    final epoch = _boardInteractionEpoch;
    final sourceFen = position.fen;
    bool isCurrent() =>
        !_disposed &&
        _useChessnutGo &&
        _chessnutReady &&
        generation == _generation &&
        epoch == _boardInteractionEpoch &&
        sourceFen == position.fen;
    if (!_started) {
      if (_hasStartingBoardLease) return;
      final expected = ChessnutProtocol.pieceMapFromFen(dc.kInitialFEN);
      final matches = ChessnutProtocol.positionsMatch(observed, expected);
      await _setChessnutLeds(
        matches
            ? const []
            : ChessnutProtocol.mismatchSquares(observed, expected),
      );
      if (!isCurrent()) return;
      _updateBoardUi(() {
        _chessnutMessage = matches
            ? _PlayMessage.chessnutReady
            : _PlayMessage.chessnutStartingPosition;
      });
      return;
    }
    if (!_chessnutGameActive) return;

    final expected = ChessnutProtocol.pieceMapFromFen(position.fen);
    if (_chessnutResetPending) {
      // Physical rearrangement is setup, never a sequence of chess moves.
      // Keep the new session paused through disconnects and route/lifecycle changes.
      if (_startingGame || finished || _storageFailed || _storageBlocked) {
        return;
      }
      final matches = ChessnutProtocol.positionsMatch(observed, expected);
      await _setChessnutLeds(
        matches
            ? const []
            : ChessnutProtocol.mismatchSquares(observed, expected),
      );
      if (!isCurrent()) return;
      _updateBoardUi(() => _status = _PlayMessage.restoreLitSquares);
      if (!matches ||
          !_focused ||
          !ChessnutProtocol.positionsMatch(
            _chessnutPosition ?? const {},
            expected,
          )) {
        return;
      }
      _stopChessnutLedRefresh();
      _updateBoardUi(() {
        _chessnutResetPending = false;
        _status = isPlayerTurn
            ? _PlayMessage.yourMoveChessnut
            : _PlayMessage.maiaIsThinking;
      });
      resume();
      unawaited(saveGame());
      return;
    }
    if (_chessnutTakebackRestoreActive && !finished) {
      final matches = ChessnutProtocol.positionsMatch(observed, expected);
      final mismatch = matches
          ? const <String>[]
          : ChessnutProtocol.mismatchSquares(observed, expected);
      await _setChessnutLeds(mismatch);
      if (!isCurrent()) return;
      _lastChessnutIllegalPosition = null;
      if (matches) {
        _stopChessnutLedRefresh();
        _updateBoardUi(() {
          _chessnutTakebackRestoreActive = false;
          _status = isPlayerTurn
              ? _PlayMessage.takebackCompleteYourMove
              : _PlayMessage.takebackCompleteThinking;
        });
        unawaited(saveGame());
        if (!isPlayerTurn && !_thinking) {
          unawaited(playMaiaMove());
        }
      } else {
        _updateBoardUi(() => _status = _PlayMessage.restoreLitSquares);
      }
      return;
    }
    if (ChessnutProtocol.positionsMatch(observed, expected)) {
      final generation = _generation;
      final matchedFen = position.fen;
      final matchedPendingMove = _pendingPhysicalMaiaMove;
      _stopChessnutLedRefresh();
      await _setChessnutLeds(const []);
      // A Bluetooth completion can arrive after Maia advances the game.
      // Only acknowledge the position and pending move that we matched.
      if (!isCurrent() ||
          generation != _generation ||
          matchedFen != position.fen ||
          matchedPendingMove != _pendingPhysicalMaiaMove) {
        return;
      }
      _lastChessnutIllegalPosition = null;
      final confirmedMaiaMove = _pendingPhysicalMaiaMove != null;
      _updateBoardUi(() {
        _pendingPhysicalMaiaMove = null;
        if (finished) {
          _status = position.isGameOver
              ? _finishNaturalGame() ?? _resultText
              : _resultText;
        } else if (isPlayerTurn) {
          _status = _PlayMessage.yourMoveChessnut;
        } else if (!_thinking) {
          _status = _PlayMessage.maiaIsThinking;
        }
      });
      if (confirmedMaiaMove) {
        unawaited(saveGame());
        if (finished) presentation?.conclusion();
      }
      if (await _finishConfirmedBoardRepetition()) return;
      if (!finished && await promptDrawClaim() == true) return;
      if (!finished && !isPlayerTurn && !_thinking) {
        unawaited(playMaiaMove());
      }
      return;
    }

    if (_pendingPhysicalMaiaMove != null) {
      _lastChessnutIllegalPosition = null;
      await _setChessnutLeds(
        ChessnutProtocol.mismatchSquares(observed, expected),
      );
      if (isCurrent()) {
        _updateBoardUi(() => _status = _PlayMessage.completeMaiaLitMove);
      }
      return;
    }
    if (!isPlayerTurn ||
        _thinking ||
        drawOfferEvaluating ||
        _physicalMoveInProgress) {
      return;
    }

    final uci = ChessnutProtocol.inferLegalMove(position, observed);
    if (uci != null) {
      _lastChessnutIllegalPosition = null;
      _physicalMoveInProgress = true;
      try {
        await _setChessnutLeds(const []);
        if (!isCurrent()) return;
        await commitHumanMove(uci, fromChessnut: true);
      } finally {
        if (generation == _generation) {
          _physicalMoveInProgress = false;
        }
      }
      return;
    }

    final completeAttempt = ChessnutProtocol.looksLikeCompleteMoveAttempt(
      position,
      observed,
    );
    if (completeAttempt) {
      final signature = _chessnutPositionSignature(observed);
      if (_lastChessnutIllegalPosition != signature) {
        _lastChessnutIllegalPosition = signature;
        await _beepChessnut();
        if (!isCurrent()) return;
      }
    } else {
      _lastChessnutIllegalPosition = null;
    }
    await _setChessnutLeds(
      completeAttempt
          ? ChessnutProtocol.mismatchSquares(observed, expected)
          : const [],
    );
    if (!isCurrent()) return;
    _updateBoardUi(() {
      _status = completeAttempt
          ? _PlayMessage.illegalChessnutPosition
          : _PlayMessage.completeYourChessnutMove;
    });
  }

  Future<void> _setChessnutLeds(
    Iterable<String> squares, {
    bool refresh = false,
  }) async {
    if (!_chessnutReady ||
        (_genericBoards && _boardKind == BoardKind.squareOff)) {
      return;
    }
    try {
      await _chessnutLeds.setLeds(squares, refresh: refresh);
    } on PlatformException catch (error, stackTrace) {
      unawaited(AppDiagnostics.record('chessnut-leds', error, stackTrace));
    }
  }

  Future<void> _beepChessnut({int count = 1}) async {
    if ((_genericBoards && _boardKind != BoardKind.chessnut) ||
        !_chessnutGameActive ||
        !_chessnutReady ||
        !_chessnutSoundsEnabled) {
      return;
    }
    final generation = _generation;
    try {
      for (var index = 0; index < count; index++) {
        if (_disposed || !_chessnutGameActive || generation != _generation) {
          return;
        }
        await _chessnut.beep();
        if (index + 1 < count) {
          // Leave a short silence after the 200 ms tone so checkmate is heard
          // as two distinct alerts rather than one extended buzz.
          await Future<void>.delayed(const Duration(milliseconds: 300));
        }
      }
      // Match the CLI's alert pacing before another board command is sent.
      await Future<void>.delayed(const Duration(milliseconds: 200));
    } catch (error, stackTrace) {
      unawaited(AppDiagnostics.record('chessnut-beep', error, stackTrace));
    }
  }

  Future<void> _soundChessnutCheckAlert() async {
    if (!position.isCheck) return;
    await _beepChessnut(count: position.isCheckmate ? 2 : 1);
  }

  String _chessnutPositionSignature(Map<String, String> position) {
    final entries = position.entries.toList(growable: false)
      ..sort((left, right) => left.key.compareTo(right.key));
    return entries.map((entry) => '${entry.key}${entry.value}').join();
  }

  void _startChessnutLedRefresh({bool immediate = false}) {
    _chessnutLedRefreshTimer?.cancel();
    if (_pendingPhysicalMaiaMove == null &&
        !_chessnutTakebackRestoreActive &&
        !_chessnutResetPending) {
      _chessnutLedRefreshGeneration++;
      return;
    }
    final generation = ++_chessnutLedRefreshGeneration;
    if (immediate) unawaited(_refreshPendingChessnutLeds(generation));
    _chessnutLedRefreshTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => unawaited(_refreshPendingChessnutLeds(generation)),
    );
  }

  void _stopChessnutLedRefresh() {
    _chessnutLedRefreshTimer?.cancel();
    _chessnutLedRefreshTimer = null;
    _chessnutLedRefreshGeneration++;
  }

  Future<void> _refreshPendingChessnutLeds(int generation) async {
    if (generation != _chessnutLedRefreshGeneration) return;
    if (_chessnutLedRefreshInFlightGeneration == generation) return;
    _chessnutLedRefreshInFlightGeneration = generation;
    try {
      final pending = _pendingPhysicalMaiaMove;
      if (_disposed ||
          !_chessnutGameActive ||
          (pending == null &&
              !_chessnutTakebackRestoreActive &&
              !_chessnutResetPending)) {
        if (generation == _chessnutLedRefreshGeneration) {
          _stopChessnutLedRefresh();
        }
        return;
      }
      if (!_chessnutReady) return;
      final observed = _chessnutPosition;
      final squares = observed == null
          ? pending == null
                ? const <String>[]
                : [pending.substring(0, 2), pending.substring(2, 4)]
          : ChessnutProtocol.mismatchSquares(
              observed,
              ChessnutProtocol.pieceMapFromFen(position.fen),
            );
      if (squares.isNotEmpty && generation == _chessnutLedRefreshGeneration) {
        await _setChessnutLeds(squares, refresh: true);
      }
      // Popup routes do not notify the PageRoute observer on dismissal. Retry a
      // matched pending setup using the existing LED timer, without requiring
      // another physical move/notification after closing a menu or dialog.
      if (_chessnutResetPending &&
          observed != null &&
          squares.isEmpty &&
          _focused &&
          generation == _chessnutLedRefreshGeneration) {
        _queueChessnutPosition(observed);
      }
    } finally {
      if (_chessnutLedRefreshInFlightGeneration == generation) {
        _chessnutLedRefreshInFlightGeneration = null;
      }
    }
  }

  Future<void> _showBoardCandidates(List<BoardCandidate> candidates) async {
    candidates = candidates
        .where(
          (candidate) =>
              BoardChannelPolicy.supports(maiaBuildChannel, candidate.kind) &&
              (!_legacyChessnutSelection ||
                  candidate.kind == BoardKind.chessnut),
        )
        .toList();
    if (!_focused ||
        (_started && !_legacyChessnutSelection) ||
        !_useChessnutGo ||
        candidates.isEmpty ||
        _discovery == null) {
      return;
    }
    _cancelBoardInteractions();
    final epoch = _boardInteractionEpoch;
    final selected = await presentation?.chooseBoard(candidates);
    if (epoch != _boardInteractionEpoch ||
        _disposed ||
        !_useChessnutGo ||
        (_started && !_legacyChessnutSelection)) {
      return;
    }
    if (selected == null) {
      await _disconnectChessnut();
      return;
    }
    try {
      await _discovery!.selectBoard(selected);
    } catch (error, stack) {
      _boardFailure(error, stack, epoch: epoch);
    }
  }

  Future<String?> _confirmBoardMove(List<String> candidates) async {
    if (!_focused || _boardDialogOpen || candidates.isEmpty) {
      return null;
    }
    final fen = position.fen;
    final epoch = _boardInteractionEpoch;
    final selected = await presentation?.chooseMove(candidates);
    if (_disposed ||
        epoch != _boardInteractionEpoch ||
        fen != position.fen ||
        !_chessnutReady) {
      return null;
    }
    return selected;
  }

  Future<void> _confirmMotorPosition() async {
    if (!_focused ||
        !_chessnutReady ||
        _boardKind != BoardKind.squareOff ||
        _pendingPhysicalMaiaMove == null ||
        _motorMoveDelivered != _pendingPhysicalMaiaMove ||
        _motorConfirmationAttempt != null ||
        _boardDialogOpen) {
      return;
    }
    final epoch = _boardInteractionEpoch;
    final fen = position.fen;
    final pending = _pendingPhysicalMaiaMove!;
    final promotion = _pendingMotorPromotion;
    final session = _boardConnectionSession;
    final confirmed = await presentation?.confirmMotor(fen, promotion);
    if (_disposed || epoch != _boardInteractionEpoch || fen != position.fen) {
      return;
    }
    if (confirmed == 'app') {
      await playInApp();
      return;
    }
    if (confirmed != 'confirm' ||
        !_chessnutReady ||
        !_focused ||
        _pendingPhysicalMaiaMove != pending ||
        _motorMoveDelivered != pending ||
        session != _boardConnectionSession) {
      return;
    }
    if (session == null || _discovery == null) return;
    final attempt = Object();
    _updateBoardUi(() => _motorConfirmationAttempt = attempt);
    try {
      _traceGrandKingdom('position-confirmed');
      await _discovery!.confirmPosition(session);
    } catch (e, s) {
      _boardFailure(e, s, epoch: epoch, session: session);
      return;
    } finally {
      if (!_disposed && identical(_motorConfirmationAttempt, attempt)) {
        _updateBoardUi(() => _motorConfirmationAttempt = null);
      }
    }
    if (_disposed ||
        epoch != _boardInteractionEpoch ||
        session != _boardConnectionSession ||
        _pendingPhysicalMaiaMove != pending ||
        !_chessnutReady ||
        !_focused ||
        fen != position.fen) {
      return;
    }
    final confirmedPosition = ChessnutProtocol.pieceMapFromFen(fen);
    if (promotion != null) {
      _updateBoardUi(() {
        _pendingPhysicalMaiaMove = null;
        _motorMoveDelivered = null;
        _chessnutPosition = confirmedPosition;
        _status = finished ? _resultText : _PlayMessage.yourMoveChessnut;
      });
      presentation?.syncBoard(animate: false, resetPremove: true);
      await saveGame();
      if (!_disposed && finished) presentation?.conclusion();
      return;
    }
    _updateBoardUi(() => _chessnutPosition = confirmedPosition);
    _queueChessnutPosition(confirmedPosition);
  }

  void _traceGrandKingdom(String event, {String? uci}) {
    if (maiaBuildChannel != 'dev' || _boardKind != BoardKind.squareOff) return;
    DevDiagnostics.record('grand-kingdom.$event', {
      'fen': position.fen,
      'uci': ?uci,
      'pending': ?_pendingPhysicalMaiaMove,
      if (ply > 0) 'beforeFen': positionAt(ply - 1).fen,
      'pgn': exportPgn(),
      'state': _chessnutState.name,
    });
  }

  // The tested connection flow and supported-board policy are shared by all channels.
  bool get _genericBoards => _chessnut is DiscoverableBoardTransport;
  bool get _legacyChessnutSelection =>
      _chessnutGameActive &&
      _boardKind == BoardKind.chessnut &&
      _selectedBoardId == null;

  DiscoverableBoardTransport? get _discovery =>
      _genericBoards && _chessnut is DiscoverableBoardTransport
      ? _chessnut
      : null;

  String? get _pendingMotorPromotion =>
      _genericBoards &&
          _chessnutGameActive &&
          _boardKind == BoardKind.squareOff &&
          _pendingPhysicalMaiaMove?.length == 5
      ? _pendingPhysicalMaiaMove
      : null;

  void _cancelBoardInteractions() {
    _boardInteractionEpoch++;
    disarmBoardReset();
    presentation?.cancelBoardDialog();
  }

  void _resetBoardProtocol() {
    _cancelBoardInteractions();
    _squareOffDecoder.reset();
    _deferredSquareOffMove = null;
    _boardSetupConfirmed = false;
    _boardProblem = null;
    _motorMoveDelivered = null;
    _motorConfirmationAttempt = null;
  }

  Future<void> _chooseOtherBoard() async {
    final transport = _discovery;
    if (transport == null || _started) return;
    _resetBoardProtocol();
    if (_boardConnectionSession != null) {
      _retiredBoardSessions.add(_boardConnectionSession!);
    }
    _boardConnectionSession = null;
    _chessnutPosition = null;
    _chessnutDeviceName = null;
    _boardNameKind = null;
    _chessnutLeds.invalidate();
    _updateBoardUi(() {
      _chessnutBatteryPercent = null;
      _chessnutState = ElectronicBoardConnectionState.scanning;
      _chessnutMessage = _PlayMessage.searchingChessnut;
    });
    final epoch = _boardInteractionEpoch;
    try {
      await transport.discoverBoards();
    } catch (error, stack) {
      _boardFailure(error, stack, epoch: epoch);
    }
  }

  void _boardFailure(
    Object error,
    StackTrace stack, {
    int? epoch,
    String? session,
  }) {
    if (_disposed ||
        (epoch != null && epoch != _boardInteractionEpoch) ||
        (session != null && session != _boardConnectionSession)) {
      return;
    }
    _traceGrandKingdom('failure');
    _cancelBoardInteractions();
    _chessnutLeds.invalidate();
    _motorMoveDelivered = null;
    _chessnutPosition = null;
    _queuedChessnutPosition = null;
    _squareOffDecoder.reset();
    _boardProblem = _boardKind == BoardKind.squareOff
        ? BoardProblem.motor
        : BoardProblem.generic;
    final message = error is PlatformException
        ? _PlayMessage.fromPlatformError(error.code)
        : _PlayMessage.chessnutConnectionError;
    _updateBoardUi(() {
      _chessnutState = ElectronicBoardConnectionState.error;
      _chessnutMessage = message;
    });
    unawaited(AppDiagnostics.record('electronic-board', error, stack));
  }

  void _receiveBoardData(ElectronicBoardEvent event) {
    if (!_genericBoards ||
        event.connectionSession == null ||
        event.connectionSession != _boardConnectionSession ||
        event.boardKind != _boardKind) {
      return;
    }
    try {
      final bytes = event.data;
      if (bytes == null) throw const FormatException('Invalid board event');
      if (_boardKind == BoardKind.squareOff) {
        final uci = _squareOffDecoder.add(bytes);
        if (uci != null) unawaited(_receiveSquareOffMove(uci));
      }
    } catch (error, stack) {
      _boardFailure(error, stack);
    }
  }

  Future<void> _receiveSquareOffMove(
    String prefix, {
    bool requireConfirmation = false,
  }) async {
    _traceGrandKingdom('human-input', uci: prefix);
    // Neither a subsequent legal move nor an uncorrelated OK proves that the
    // pawn was replaced with Maia's chosen promotion piece.
    if (_pendingMotorPromotion != null) return;
    if (!_focused) {
      if (_deferredSquareOffMove == null || _deferredSquareOffMove == prefix) {
        _deferredSquareOffMove = prefix;
      } else {
        _boardFailure(
          StateError('Ambiguous deferred board input'),
          StackTrace.current,
        );
      }
      return;
    }
    final transport = _discovery;
    final session = _boardConnectionSession;
    if (transport == null ||
        session == null ||
        !_started ||
        !_chessnutGameActive ||
        !_chessnutReady ||
        !isPlayerTurn ||
        _thinking ||
        _startingGame ||
        _physicalMoveInProgress ||
        clock.paused) {
      return;
    }
    final choices = standardLegalMoves(position)
        .where(
          (move) =>
              standardUci(position, move).startsWith(prefix) &&
              _tree.canAddMoveAt(_tree.playedPath, move),
        )
        .map((move) => standardUci(position, move))
        .toList();
    final epoch = _boardInteractionEpoch;
    if (choices.isEmpty) {
      _traceGrandKingdom('human-rejected', uci: prefix);
      try {
        await transport.acknowledgeMove(false, session);
      } catch (e, s) {
        _boardFailure(e, s, epoch: epoch, session: session);
      }
      return;
    }
    final fen = position.fen;
    final selected = choices.length == 1 && !requireConfirmation
        ? choices.single
        : await _confirmBoardMove(choices);
    if (selected == null ||
        _disposed ||
        fen != position.fen ||
        epoch != _boardInteractionEpoch ||
        session != _boardConnectionSession) {
      return;
    }
    final sourceGame = position;
    _physicalMoveInProgress = true;
    try {
      await transport.acknowledgeMove(true, session);
      if (_disposed ||
          !identical(sourceGame, position) ||
          fen != position.fen ||
          session != _boardConnectionSession ||
          !_chessnutGameActive) {
        return;
      }
      if (epoch != _boardInteractionEpoch || !_focused) {
        _boardFailure(
          StateError('Motor input acknowledgment interrupted'),
          StackTrace.current,
          session: session,
        );
        return;
      }
      _pendingPhysicalMaiaMove = null;
      await commitHumanMove(selected, fromChessnut: true);
      _traceGrandKingdom('human-committed', uci: selected);
      _chessnutPosition = ChessnutProtocol.pieceMapFromFen(position.fen);
    } catch (e, s) {
      if (!_disposed &&
          identical(sourceGame, position) &&
          fen == position.fen &&
          _chessnutGameActive) {
        _boardFailure(e, s, session: session);
      }
    } finally {
      if (identical(sourceGame, position) &&
          session == _boardConnectionSession) {
        _physicalMoveInProgress = false;
      }
    }
  }

  Future<bool> _startSquareOffGame() async {
    if (!_chessnutGameActive || _boardKind != BoardKind.squareOff) return true;
    final session = _boardConnectionSession;
    if (session == null || _discovery == null || !_boardSetupConfirmed) {
      return false;
    }
    final generation = _generation;
    final epoch = _boardInteractionEpoch;
    try {
      _traceGrandKingdom('game-start');
      await _discovery!.startBoardGame(
        playerIsWhite ? 'white' : 'black',
        session,
      );
      if (_disposed ||
          session != _boardConnectionSession ||
          generation != _generation ||
          !_chessnutGameActive) {
        return false;
      }
      if (epoch != _boardInteractionEpoch || !_focused) {
        _boardFailure(
          StateError('Motor game initialization interrupted'),
          StackTrace.current,
          session: session,
        );
        return false;
      }
      return _started && _chessnutReady;
    } catch (e, s) {
      if (!_disposed && generation == _generation && _chessnutGameActive) {
        _boardFailure(e, s, session: session);
      }
      return false;
    }
  }

  Future<void> _sendMotorMove(String uci) async {
    _traceGrandKingdom('maia-intended', uci: uci);
    final sourceGame = position;
    final session = _boardConnectionSession;
    final epoch = _boardInteractionEpoch;
    if (session == null || _discovery == null) return;
    _motorMoveDelivered = null;
    // Checkpoints precede physical side effects. An uncertain command is never
    // resent automatically after reconnect/restart.
    if (!await saveGame()) return;
    if (_disposed ||
        !_chessnutGameActive ||
        !_chessnutReady ||
        session != _boardConnectionSession ||
        !identical(sourceGame, position) ||
        _pendingPhysicalMaiaMove != uci) {
      return;
    }
    if (epoch != _boardInteractionEpoch || !_focused) {
      _boardFailure(
        StateError('Motor command interrupted before dispatch'),
        StackTrace.current,
        session: session,
      );
      return;
    }
    try {
      final command = SquareOffMotorMove(uci);
      _traceGrandKingdom('maia-dispatch', uci: uci);
      await _discovery!.movePiece(command.coordinates, session);
      _traceGrandKingdom('maia-write-complete', uci: uci);
      if (_disposed ||
          !identical(sourceGame, position) ||
          session != _boardConnectionSession ||
          _pendingPhysicalMaiaMove != uci ||
          !_chessnutGameActive) {
        return;
      }
      if (epoch != _boardInteractionEpoch || !_focused || !_chessnutReady) {
        _boardFailure(
          StateError('Motor delivery interrupted; confirm on the phone'),
          StackTrace.current,
          session: session,
        );
        return;
      }
      _updateBoardUi(() => _motorMoveDelivered = uci);
    } catch (e, s) {
      if (!_disposed &&
          identical(sourceGame, position) &&
          _chessnutGameActive) {
        _boardFailure(e, s, session: session);
      }
    }
  }

  void _resumeBoardInput() {
    if (!_genericBoards || !_focused || !_useChessnutGo || !_chessnutReady) {
      return;
    }
    final deferred = _deferredSquareOffMove;
    _deferredSquareOffMove = null;
    if (_boardKind == BoardKind.squareOff && deferred != null) {
      unawaited(_receiveSquareOffMove(deferred, requireConfirmation: true));
    }
  }

  Future<void> setUseElectronicBoard(bool enabled) async {
    if (_started) return;
    _updateBoardUi(() {
      _useChessnutGo = enabled;
      timePreset = enabled ? TimePreset.unlimited : preferredTimePreset;
      if (!enabled) {
        customMinutes = preferredCustomMinutes;
        customIncrement = preferredCustomIncrement;
      }
    });
    if (enabled) {
      await _connectChessnut();
    } else {
      await _disconnectChessnut();
    }
  }

  void confirmBoardSetup(bool confirmed) {
    _boardSetupConfirmed = confirmed;
    if (_boardKind == BoardKind.squareOff && confirmed) {
      _chessnutPosition = ChessnutProtocol.pieceMapFromFen(dc.kInitialFEN);
    }
    _changed();
  }
}
