import 'package:flutter/material.dart';

class BackToTopButton extends StatelessWidget {
  const BackToTopButton({super.key, required this.controller});

  final ScrollController controller;

  static void _scrollToTop(BuildContext context, ScrollPosition position) {
    if (!position.hasContentDimensions) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      position.jumpTo(position.minScrollExtent);
    } else {
      position.animateTo(position.minScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: '回到顶部',
        icon: const Icon(Icons.vertical_align_top_rounded, size: 21),
        onPressed: () {
          if (controller.hasClients) _scrollToTop(context, controller.position);
        },
      );
}

/// Wrap each tab separately so inactive pages keep their own scroll target.
class BackToTopOverlay extends StatefulWidget {
  const BackToTopOverlay({super.key, required this.child});

  final Widget child;

  @override
  State<BackToTopOverlay> createState() => _BackToTopOverlayState();
}

class _BackToTopOverlayState extends State<BackToTopOverlay> {
  static const _showOffset = 150.0;
  ScrollableState? _target;

  bool _update(ScrollNotification event) {
    if (event.depth != 0 || event.metrics.axis != Axis.vertical) return false;
    final next = event.metrics.extentBefore >= _showOffset
        ? event.context?.findAncestorStateOfType<ScrollableState>()
        : null;
    if (next != _target) setState(() => _target = next);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final target = _target;
    final visible = target != null && target.mounted;
    return Stack(fit: StackFit.expand, children: [
      NotificationListener<ScrollMetricsNotification>(
        onNotification: (event) => _update(event.asScrollUpdate()),
        child: NotificationListener<ScrollUpdateNotification>(
          onNotification: _update,
          child: widget.child,
        ),
      ),
      Positioned(
        right: 18,
        // IndexPage and extended scaffolds include their player in this inset.
        bottom: MediaQuery.paddingOf(context).bottom + 12,
        child: IgnorePointer(
          ignoring: !visible,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: visible ? 1.0 : 0.0),
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            builder: (context, value, child) {
              if (value == 0) return const SizedBox.shrink();
              return Opacity(
                opacity: value,
                child: Transform.scale(scale: .85 + .15 * value, child: child),
              );
            },
            child: Material(
              shape: CircleBorder(
                  side: BorderSide(
                      color: colors.outlineVariant.withValues(alpha: .45))),
              color: colors.surface,
              elevation: 4,
              shadowColor: Colors.black45,
              child: IconButton(
                tooltip: '回到顶部',
                icon: Icon(Icons.vertical_align_top_rounded,
                    color: colors.primary),
                onPressed: () {
                  if (target != null && target.mounted) {
                    BackToTopButton._scrollToTop(context, target.position);
                  }
                },
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}
