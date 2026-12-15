import 'package:flutter/material.dart';

class BackToTopButton extends StatelessWidget {
  const BackToTopButton({super.key, required this.controller});

  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: '回到顶部',
      icon: const Icon(Icons.vertical_align_top_rounded, size: 21),
      onPressed: () {
        if (!controller.hasClients) return;
        final position = controller.position;
        if (!position.hasContentDimensions) return;
        if (MediaQuery.disableAnimationsOf(context)) {
          controller.jumpTo(position.minScrollExtent);
        } else {
          controller.animateTo(position.minScrollExtent,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic);
        }
      },
    );
  }
}
