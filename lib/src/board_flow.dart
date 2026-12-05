part of '../main.dart';

enum BoardProblem { motor, generic }

bool _offersBoardSettings(_PlayMessage? message) =>
    message == _PlayMessage.boardPermissionSettings ||
    message == _PlayMessage.chessnutPermissionPending;

Widget _boardSettingsButton(BuildContext context) => TextButton.icon(
  key: const ValueKey('board-open-settings'),
  onPressed: () async {
    try {
      await ChessnutPlatformTransport.openAppSettings();
    } catch (error, stack) {
      unawaited(AppDiagnostics.record('board-open-settings', error, stack));
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialog) => AlertDialog(
          content: Text(l10n(dialog).openSettingsFailed),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: Text(l10n(dialog).close),
            ),
          ],
        ),
      );
    }
  },
  icon: const Icon(Icons.settings_outlined),
  label: Text(l10n(context).openSettings),
);

extension _ElectronicBoardFlow on _GamePageState {
  String _motorPromotionText(BuildContext context, String uci) {
    final t = l10n(context);
    final piece = switch (uci[4]) {
      'q' => t.pieceQueen,
      'r' => t.pieceRook,
      'b' => t.pieceBishop,
      _ => t.pieceKnight,
    };
    return t.boardPromotionMove(uci.substring(2, 4), piece);
  }

  String get _boardDisplayName => electronicBoardDisplayName(
    l10n(context),
    _controller._boardNameKind ??
        (_controller._chessnutGameActive || !_controller._genericBoards
            ? _controller._boardKind
            : null),
    _controller._chessnutDeviceName,
  );

  String _boardText(_PlayMessage message) {
    final t = l10n(context);
    if (message == _PlayMessage.chessnutReady && _controller._chessnutReady) {
      return t.namedBoardConnected(_boardDisplayName);
    }
    if (message == _PlayMessage.chessnutIsDisconnected) {
      return t.namedBoardDisconnected(_boardDisplayName);
    }
    if (!_controller._genericBoards) return message.text(context);
    final promotion = _controller._pendingMotorPromotion;
    if (promotion != null && _controller._chessnutReady) {
      return _motorPromotionText(context, promotion);
    }
    if (_controller._chessnutState == ElectronicBoardConnectionState.error &&
        _controller._boardProblem != null &&
        (_controller._boardProblem == BoardProblem.motor ||
            message == _PlayMessage.chessnutConnectionError ||
            message == _PlayMessage.couldNotConnectChessnut)) {
      return switch (_controller._boardProblem!) {
        BoardProblem.motor => t.boardMotorRecovery,
        BoardProblem.generic => t.boardConnectionError,
      };
    }
    if (_controller._chessnutState == ElectronicBoardConnectionState.choosing) {
      return t.boardWaitingForSelection;
    }
    return switch (message) {
      _PlayMessage.searchingChessnut => t.boardSearching,
      _PlayMessage.connectingChessnut => t.boardConnecting,
      _PlayMessage.chessnutConnectionError ||
      _PlayMessage.couldNotConnectChessnut => t.boardConnectionError,
      _PlayMessage.chessnutStartingPosition => t.boardStartingPosition,
      _PlayMessage.reconnectChessnut ||
      _PlayMessage.connectChessnutFirst => t.boardReconnect,
      _PlayMessage.yourMoveChessnut ||
      _PlayMessage.takebackCompleteYourMove => t.yourMove,
      _PlayMessage.completeMaiaLitMove ||
      _PlayMessage.makeMaiaLitMove ||
      _PlayMessage.completeYourChessnutMove => t.boardPhysicalMove,
      _PlayMessage.restoreLitSquares => t.boardResetPhysical,
      _ => message.text(context),
    };
  }

  Future<String?> _presentBoardDialog(WidgetBuilder builder) async {
    Object? opened;
    try {
      return await showDialog<String>(
        context: context,
        builder: (dialog) {
          _boardDialogContext = dialog;
          opened = dialog;
          return builder(dialog);
        },
      );
    } finally {
      if (mounted && identical(_boardDialogContext, opened)) {
        _boardDialogContext = null;
      }
    }
  }

  Future<String?> _presentChooseBoard(List<BoardCandidate> candidates) =>
      _presentBoardDialog(
        (dialog) => AlertDialog(
          scrollable: true,
          title: Text(l10n(dialog).chooseBoard),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final candidate in candidates)
                  ListTile(
                    key: ValueKey('board-candidate-${candidate.id}'),
                    leading: const Icon(Icons.bluetooth),
                    title: Text(candidate.name),
                    subtitle: Text(switch (candidate.kind) {
                      BoardKind.chessnut => 'Chessnut',
                      BoardKind.squareOff => 'Square Off Grand Kingdom',
                    }),
                    onTap: () => Navigator.pop(dialog, candidate.id),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: Text(l10n(dialog).cancel),
            ),
          ],
        ),
      );

  Future<String?> _presentChooseMove(List<String> candidates) =>
      _presentBoardDialog(
        (dialog) => AlertDialog(
          scrollable: true,
          title: Text(l10n(dialog).boardChooseMove),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(l10n(dialog).boardAmbiguousMove),
                  for (final uci in candidates)
                    ListTile(
                      title: Text(uci),
                      onTap: () => Navigator.pop(dialog, uci),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: Text(l10n(dialog).cancel),
            ),
          ],
        ),
      );

  Future<String?> _presentConfirmMotor(String fen, String? promotion) {
    bool replaced = false;
    return _presentBoardDialog(
      (dialog) => StatefulBuilder(
        builder: (context, updateDialog) => AlertDialog(
          scrollable: true,
          title: Text(
            promotion == null
                ? l10n(dialog).boardConfirmPosition
                : l10n(dialog).boardPromotionTitle,
          ),
          content: promotion == null
              ? Text(l10n(dialog).boardConfirmPositionHelp)
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_motorPromotionText(dialog, promotion)),
                    const SizedBox(height: 12),
                    Text(l10n(dialog).boardPromotionHelp),
                    const SizedBox(height: 12),
                    Center(
                      child: Semantics(
                        image: true,
                        label: l10n(dialog).boardConfirmPositionHelp,
                        child: cg.StaticChessboard(
                          key: const ValueKey('board-promotion-position'),
                          size: min(
                            260.0,
                            max(80.0, MediaQuery.sizeOf(dialog).width - 128),
                          ),
                          orientation: _boardOrientation,
                          fen: fen,
                          lastMove: dc.NormalMove.fromUci(promotion),
                          settings: boardPreferencesOf(dialog).editorSettings
                              .copyWith(enableCoordinates: true),
                        ),
                      ),
                    ),
                    CheckboxListTile(
                      key: const ValueKey('board-promotion-replaced'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n(dialog).boardPromotionReplaced),
                      value: replaced,
                      onChanged: (value) =>
                          updateDialog(() => replaced = value == true),
                    ),
                  ],
                ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: Text(l10n(dialog).cancel),
            ),
            FilledButton(
              key: const ValueKey('board-motor-confirm'),
              onPressed: promotion == null || replaced
                  ? () => Navigator.pop(dialog, 'confirm')
                  : null,
              child: Text(l10n(dialog).continueAction),
            ),
            if (promotion != null)
              TextButton(
                key: const ValueKey('board-promotion-phone'),
                onPressed: () => Navigator.pop(dialog, 'app'),
                child: Text(l10n(dialog).playInApp),
              ),
          ],
        ),
      ),
    );
  }

  void _cancelBoardDialog() {
    final dialog = _boardDialogContext;
    _boardDialogContext = null;
    if (dialog != null && dialog.mounted) {
      final route = ModalRoute.of(dialog);
      if (route != null && route.isCurrent) {
        Navigator.of(dialog).pop();
      } else if (route != null) {
        Navigator.of(dialog).removeRoute(route);
      }
    }
  }
}
