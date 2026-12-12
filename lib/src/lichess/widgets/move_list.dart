// Adapted from Lichess Mobile 941aa2c142d2232156a86ef9b10008c15af02944.
// GPL-3.0; source and adaptations: ../UPSTREAM.md.
//
// widgets/move_list.dart, inline type only, with letter piece notation (no
// Riverpod preference), a scroll key, and move numbers that continue from a
// set-up position (a first Black move is numbered "N..."). Scrolling moves only
// the strip (Lichess's Scrollable.ensureVisible also moves outer scroll views,
// such as the game screen's small-screen fallback), and the start position
// (no current move) scrolls the strip back to its beginning.
import 'dart:async';

import 'package:flutter/material.dart';

const _scrollAnimationDuration = Duration(milliseconds: 200);
const _moveListOpacity = 0.8;

const _kMoveListHeight = 40.0;

/// Lichess's `textShade` (styles/styles.dart).
Color? _textShade(BuildContext context, double opacity) =>
    DefaultTextStyle.of(context).style.color?.withValues(alpha: opacity);

/// Lichess's `Debouncer` (utils/rate_limit.dart).
class _Debouncer {
  _Debouncer(this.delay);

  final Duration delay;
  Timer? _timer;

  void call(void Function() action) {
    _timer?.cancel();
    _timer = Timer(delay, action);
  }

  void cancel() => _timer?.cancel();
}

class MoveList extends StatefulWidget {
  const MoveList({
    super.key,
    required this.slicedMoves,
    required this.currentMoveIndex,
    this.firstMoveNumber = 1,
    this.firstMoveIsBlack = false,
    this.inlineColor,
    this.inlineDecoration,
    this.onSelectMove,
    this.scrollKey,
  });

  final Iterable<List<MapEntry<int, String>>> slicedMoves;
  final int currentMoveIndex;

  /// The number shown before the first slice.
  final int firstMoveNumber;

  /// Whether the first slice holds a single Black move, shown as "N...".
  final bool firstMoveIsBlack;
  final Color? inlineColor;
  final BoxDecoration? inlineDecoration;
  final void Function(int moveIndex)? onSelectMove;
  final Key? scrollKey;

  @override
  State<MoveList> createState() => _MoveListState();
}

class _MoveListState extends State<MoveList> {
  final currentMoveKey = GlobalKey();
  final _debounce = _Debouncer(const Duration(milliseconds: 100));

  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToCurrentMove());
  }

  @override
  void dispose() {
    _debounce.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant MoveList oldWidget) {
    super.didUpdateWidget(oldWidget);
    _debounce(() => _scrollToCurrentMove(animate: true));
  }

  void _scrollToCurrentMove({bool animate = false}) {
    if (!mounted || !_scrollController.hasClients) return;
    final position = _scrollController.position;
    final duration = animate ? _scrollAnimationDuration : Duration.zero;
    if (widget.currentMoveIndex == 0) {
      if (animate) {
        position.animateTo(position.minScrollExtent, duration: duration, curve: Curves.easeIn);
      } else {
        position.jumpTo(position.minScrollExtent);
      }
      return;
    }
    final move = currentMoveKey.currentContext?.findRenderObject();
    if (move == null) return;
    position.ensureVisible(move, alignment: 0.5, duration: duration, curve: Curves.easeIn);
  }

  @override
  Widget build(BuildContext context) {
    var index = 0;
    return Container(
      decoration: widget.inlineDecoration,
      height: _kMoveListHeight,
      width: double.infinity,
      child: SingleChildScrollView(
        key: widget.scrollKey,
        controller: _scrollController,
        padding: const EdgeInsets.only(left: 5),
        scrollDirection: Axis.horizontal,
        child: Row(
          spacing: 10,
          children: widget.slicedMoves
              .map((moves) {
                final number = widget.firstMoveNumber + index;
                final label = index == 0 && widget.firstMoveIsBlack ? '$number...' : '$number.';
                index++;
                return Row(
                  children: [
                    InlineMoveCount(label: label, color: widget.inlineColor),
                    ...moves.map((move) {
                      // cursor index starts at 0, move index starts at 1
                      final isCurrentMove = widget.currentMoveIndex == move.key + 1;
                      return InlineMoveItem(
                        key: isCurrentMove ? currentMoveKey : null,
                        move: move,
                        color: widget.inlineColor,
                        current: isCurrentMove,
                        onSelectMove: widget.onSelectMove,
                      );
                    }),
                  ],
                );
              })
              .toList(growable: false),
        ),
      ),
    );
  }
}

class InlineMoveCount extends StatelessWidget {
  const InlineMoveCount({super.key, required this.label, this.color});

  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(right: 3),
      child: Text(
        label,
        style: TextStyle(
          fontWeight: FontWeight.w500,
          color:
              color?.withValues(alpha: _moveListOpacity) ?? _textShade(context, _moveListOpacity),
        ),
      ),
    );
  }
}

class InlineMoveItem extends StatelessWidget {
  const InlineMoveItem({
    super.key,
    required this.move,
    this.color,
    this.current,
    this.onSelectMove,
  });

  final MapEntry<int, String> move;
  final Color? color;
  final bool? current;
  final void Function(int moveIndex)? onSelectMove;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onSelectMove != null ? () => onSelectMove!(move.key + 1) : null,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 4),
        child: Text(
          move.value,
          style: TextStyle(
            fontWeight: current == true ? FontWeight.bold : FontWeight.w500,
            color: current != true
                ? color != null
                      ? color!.withValues(alpha: _moveListOpacity)
                      : _textShade(context, _moveListOpacity)
                : ColorScheme.of(context).primary,
          ),
        ),
      ),
    );
  }
}
