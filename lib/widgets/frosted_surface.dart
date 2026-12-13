import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Floating panels with a blur-free Linux path for desktop compositor stability.
class FrostedSurface extends StatelessWidget {
  const FrostedSurface({super.key, required this.child, this.radius = 24});
  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    // Flutter's Linux/Mesa backdrop path can flash the entire window while
    // controls animate. A tinted panel avoids that backdrop read altogether.
    // Merely lowering the blur sigma or glass quality still uses the same path.
    final blur = kIsWeb || defaultTargetPlatform != TargetPlatform.linux;
    final surface = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        color: (dark ? const Color(0xFF273245) : Colors.white)
            .withValues(alpha: blur ? (dark ? 0.38 : 0.5) : 0.94),
        border: Border.all(
          color: Colors.white.withValues(alpha: dark ? 0.12 : 0.65),
        ),
      ),
      // Playback progress/cover animations need not repaint the panel border
      // or propagate their paint invalidations into the surrounding page.
      child: RepaintBoundary(child: child),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: blur
          ? BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12), child: surface)
          : surface,
    );
  }
}
