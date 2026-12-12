part of '../main.dart';

/// Concrete route/dialog/render callbacks. Game state stays in GameController.
typedef GamePresentation = ({
  bool Function() viewingLive,
  dc.NormalMove? Function() takePremove,
  VoidCallback clearPremove,
  VoidCallback acceptedMoveFeedback,
  VoidCallback invalidMoveFeedback,
  VoidCallback cancelFeedback,
  VoidCallback updateBoard,
  bool Function() boardDialogOpen,
  Future<String?> Function(List<BoardCandidate>) chooseBoard,
  Future<String?> Function(List<String>) chooseMove,
  Future<String?> Function(String, String?) confirmMotor,
  VoidCallback cancelBoardDialog,
  Future<bool> Function() confirmDrillExit,
  void Function(bool) leaveDrill,
  void Function(_PlayMessage) showMessage,
  VoidCallback cancelClaim,
  void Function({bool home, bool newGame}) resetGameView,
  VoidCallback promptRestoredClaim,
  void Function({bool animate, bool resetPremove}) syncBoard,
  Future<bool?> Function({required bool fiftyMove}) chooseDrawClaim,
  void Function({bool playFeedback}) conclusion,
  Future<bool> Function() confirmReset,
  bool Function() acceptResetDialog,
});
