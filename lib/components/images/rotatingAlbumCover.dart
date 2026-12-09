import 'package:flutter/material.dart';
import 'package:transientmobile/utils/NetImage.dart';

/// 播放时旋转的封面组件（不使用 flutter_hooks）
class RotatingAlbumCover extends StatefulWidget {
  final String imageUrl;
  final bool playing;
  final double size;
  final EdgeInsetsGeometry pad;
  final bool vinyl;

  const RotatingAlbumCover({
    super.key,
    required this.imageUrl,
    required this.playing,
    this.size = 200,
    this.vinyl = false,
    this.pad = const EdgeInsets.all(8),
  });

  @override
  State<RotatingAlbumCover> createState() => _RotatingAlbumCoverState();
}

class _RotatingAlbumCoverState extends State<RotatingAlbumCover>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 20), // 一圈20秒
    );

    if (widget.playing) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(RotatingAlbumCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 根据播放状态控制旋转开关
    if (widget.playing && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.playing && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fallback = Image.asset('assets/images/logo.png', fit: BoxFit.cover);
    final image = widget.imageUrl.trim().isEmpty
        ? fallback
        : NetImage(
            url: widget.imageUrl,
            cache: true,
            fit: BoxFit.cover,
            errorWidget: (_, __, ___) => fallback,
          );
    return SizedBox.square(
      dimension: widget.size,
      child: Center(
        child: AspectRatio(
          aspectRatio: 1,
          child: Padding(
            padding: widget.pad,
            child: RotationTransition(
              turns: _controller,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.vinyl ? const Color(0xff15191e) : null,
                  border: widget.vinyl
                      ? Border.all(color: Colors.white.withValues(alpha: 0.1))
                      : null,
                  boxShadow: widget.vinyl
                      ? [
                          BoxShadow(
                              color: Colors.black.withValues(alpha: 0.25),
                              blurRadius: 36,
                              spreadRadius: 4,
                              offset: const Offset(0, 12))
                        ]
                      : null,
                ),
                child: Padding(
                  padding:
                      EdgeInsets.all(widget.vinyl ? widget.size * 0.032 : 0),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipOval(child: image),
                      if (widget.vinyl)
                        Center(
                          child: Container(
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xff15191e),
                              border:
                                  Border.all(color: Colors.white54, width: 4),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
