import 'dart:math' as math;

import 'package:flutter/material.dart';

class PlayingBars extends StatefulWidget {
  const PlayingBars({
    super.key,
    this.color,
    this.size = 20,
  }) : assert(size >= 0);

  final Color? color;
  final double size;

  @override
  State<PlayingBars> createState() => _PlayingBarsState();
}

class _PlayingBarsState extends State<PlayingBars>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.square(widget.size),
      painter: _BarsPainter(
        _controller,
        widget.color ?? Theme.of(context).colorScheme.primary,
      ),
    ),
  );
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.phase, this.color) : super(repaint: phase);

  final Animation<double> phase;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final t = phase.value * 2 * math.pi;

    // 以原始 20x20 尺寸为基准等比例缩放
    final scale = size.shortestSide / 20;

    canvas.save();
    canvas.translate(
      (size.width - 20 * scale) / 2,
      (size.height - 20 * scale) / 2,
    );
    canvas.scale(scale);

    for (var i = 0; i < 4; i++) {
      final height = 10 +
          4 * math.sin(t * 2 + i * 1.8) +
          2 * math.sin(t * 3 + i);

      final rect = Rect.fromLTWH(
        1 + i * 5.0,
        18 - height,
        3,
        height,
      );

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          rect,
          const Radius.circular(1.5),
        ),
        paint,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(_BarsPainter oldDelegate) =>
      color != oldDelegate.color || phase != oldDelegate.phase;
}