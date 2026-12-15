import 'package:flutter/material.dart';

/// Centers a song in a fixed-height list. Pass the index in the displayed list.
class LocateCurrentSongButton extends StatelessWidget {
  const LocateCurrentSongButton({
    super.key,
    required this.controller,
    required this.currentIndex,
    required this.itemExtent,
    this.leadingExtent = 0,
  }) : assert(itemExtent > 0);

  final ScrollController controller;
  final int currentIndex;
  final double itemExtent;
  final double leadingExtent;

  static void locate(
    ScrollController controller, {
    required int index,
    required double itemExtent,
    double leadingExtent = 0,
    bool animate = true,
  }) {
    if (index < 0 || !controller.hasClients) return;
    final position = controller.position;
    if (!position.hasContentDimensions || !position.hasViewportDimension) {
      return;
    }
    final center = leadingExtent + (index + .5) * itemExtent;
    final offset = (center - position.viewportDimension / 2)
        .clamp(position.minScrollExtent, position.maxScrollExtent);
    if (animate) {
      controller.animateTo(offset,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic);
    } else {
      controller.jumpTo(offset);
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: '定位当前歌曲',
        icon: const Icon(Icons.my_location_rounded, size: 20),
        onPressed: currentIndex < 0
            ? null
            : () => locate(controller,
                index: currentIndex,
                itemExtent: itemExtent,
                leadingExtent: leadingExtent,
                animate: !MediaQuery.disableAnimationsOf(context)),
      );
}
