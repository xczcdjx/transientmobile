import 'dart:async';
import 'dart:math' as math;

import 'package:animated_particles/animated_particles.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../store/index.dart';

// 粒子歌词组件
/// 只在当前句或下句变化时重建，重复歌词按时间定位。
class SteerLyricWidget extends ConsumerWidget {
  const SteerLyricWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lyrics = ref.watch(musProvider.notifier);
    final (current, next) = ref.watch(musProvider.select((state) {
      final parser = lyrics.lrc;
      if (parser == null || parser.lines.isEmpty) {
        return (state.currentLyric, '');
      }
      final index = parser.indexAt(state.position.inMilliseconds / 1000);
      final line = index < 0 ? '' : parser.lines[index]['lrc'] as String;
      final upcoming = index + 1 < parser.lines.length
          ? parser.lines[index + 1]['lrc'] as String
          : '';
      return (line.isEmpty ? '•••' : line, upcoming);
    }));
    return SizedBox(
        height: 68,
        child: Stack(children: [
          Positioned.fill(
              bottom: next.isEmpty ? 0 : 14,
              child: ParticleLyricText(text: current)),
          if (next.isNotEmpty)
            Positioned(
                left: 22,
                right: 22,
                bottom: 0,
                height: 26,
                child: Center(
                  child: Text(next,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 13,
                          color: Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withValues(alpha: .58))),
                )),
        ]));
  }
}

class ParticleLyricText extends StatefulWidget {
  const ParticleLyricText({super.key, required this.text});

  final String text;

  @override
  State<ParticleLyricText> createState() => _ParticleLyricTextState();
}

class _ParticleLyricTextState extends State<ParticleLyricText>
    with SingleTickerProviderStateMixin {
  static const _particleCount = 1800;
  static const _minDisplayDuration = Duration(seconds: 1);
  static const _textAreaHeight = 60.0;
  final _controller = ParticleFieldController(
    config: const ParticleFieldConfig(
      particleCount: _particleCount,
      particleSize: 1.1,
      shape: ParticleShape.circle,
      antiAlias: true,
      maxSpeed: 3.2,
      maxForce: 0.32,
      arrivalRadius: 24,
    ),
  );
  late final AnimationController _dissolve;
  late final Animation<double> _opacity;
  int _request = 0;
  late Duration _textShownAt;
  Size? _size;
  TextStyle? _style;
  String? _preparedText;
  List<Offset>? _preparedPoints;
  List<Offset>? _windOrigins;
  List<Offset> _windDrift = const [];
  List<double> _windPhases = const [];

  @override
  void initState() {
    super.initState();
    _textShownAt = WidgetsBinding.instance.currentFrameTimeStamp;
    _dissolve = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
      value: 1,
    )
      ..addListener(_updateWind)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) _windOrigins = null;
        if (mounted) setState(() {});
      });
    _opacity = TweenSequence<double>([
      TweenSequenceItem(tween: ConstantTween<double>(1), weight: 15),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1, end: 0)
            .chain(CurveTween(curve: Curves.easeInCubic)),
        weight: 85,
      ),
    ]).animate(_dissolve);
  }

  @override
  void didUpdateWidget(covariant ParticleLyricText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text == widget.text) return;
    final now = WidgetsBinding.instance.currentFrameTimeStamp;
    final displayDuration = now - _textShownAt;
    _textShownAt = now;
    if (displayDuration >= _minDisplayDuration) {
      _scatter(oldWidget.text.trim());
    } else {
      // 短句直接切换，同时隐藏上一轮尚未结束的消散，避免底部残影。
      _dissolve.value = 1;
    }
    _schedulePreparation();
  }

  void _scatter(String previousText) {
    final points = _preparedPoints;
    final size = _size;
    if (MediaQuery.disableAnimationsOf(context) ||
        previousText.isEmpty ||
        previousText != _preparedText ||
        points == null ||
        size == null) {
      _dissolve.value = 1;
      return;
    }

    // 直接把粒子放到旧歌词的字形上，仅播放离场，不调用 changeTarget 聚合入场。
    _controller.engine.spawn(_particleCount, size, math.Random());
    final positions = _controller.engine.points;
    for (var i = 0; i < points.length; i++) {
      positions[i * 2] = points[i].dx;
      positions[i * 2 + 1] = points[i].dy;
    }
    _controller.config = _controller.config.copyWith(color: _style!.color);
    // 每次换句选一个主风向，每个粒子有不同的飘落距离与摆动相位。
    final random = math.Random();
    final direction = random.nextBool() ? 1.0 : -1.0;
    _windOrigins = points;
    _windDrift = [
      for (var i = 0; i < points.length; i++)
        Offset(direction * (18 + random.nextDouble() * 28),
            48 + random.nextDouble() * 40),
    ];
    _windPhases = [
      for (var i = 0; i < points.length; i++) random.nextDouble() * math.pi * 2,
    ];
    _controller.start();
    _dissolve.forward(from: 0);
  }

  void _updateWind() {
    final origins = _windOrigins;
    final size = _size;
    if (origins == null || size == null) return;
    final progress = _dissolve.value;
    // 目标随风推进并横向摆动，steering 引擎把变化平滑成弧线。
    _controller.engine.assignTargets([
      for (var i = 0; i < origins.length; i++)
        Offset(
          (origins[i].dx +
                  _windDrift[i].dx * (0.4 + 0.6 * progress) +
                  math.sin(progress * math.pi * 2 + _windPhases[i]) *
                      (4 + 8 * progress))
              .clamp(2.0, math.max(2.0, size.width - 2))
              .toDouble(),
          (origins[i].dy + _windDrift[i].dy * (0.7 + 0.3 * progress))
              .clamp(2.0, math.max(2.0, size.height - 2))
              .toDouble(),
        ),
    ]);
  }

  void _schedulePreparation() {
    final request = ++_request;
    _preparedText = null;
    _preparedPoints = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || request != _request) return;
      unawaited(_prepare(request));
    });
  }

  Future<void> _prepare(int request) async {
    final text = widget.text.trim();
    final size = _size;
    final style = _style;
    if (text.isEmpty || size == null || style == null || size.isEmpty) return;
    final textHeight = math.min(_textAreaHeight, size.height);
    try {
      // 当前句正常显示期间提前采样，换句时无需等待光栅化。
      final sample = await ParticleTarget.text(
        text,
        style: style.copyWith(fontSize: 36),
        stride: 1,
        jitter: 0,
      ).resolve();
      if (!mounted || request != _request || sample.isEmpty) return;
      final scale = math.min(
        style.fontSize! / 36,
        math.min(
          math.max(1, size.width - 32) / sample.rasterSize.width,
          math.max(1, textHeight - 16) / sample.rasterSize.height,
        ),
      );
      final offset = Offset(
        (size.width - sample.rasterSize.width * scale) / 2,
        (textHeight - sample.rasterSize.height * scale) / 2,
      );
      _preparedPoints = List<Offset>.generate(_particleCount, (i) {
        return sample.points[i * sample.length ~/ _particleCount] * scale +
            offset;
      });
      _preparedText = text;
    } catch (error) {
      debugPrint('Lyric particle sampling failed: $error');
    }
  }

  @override
  void deactivate() {
    // 子级 ParticleField 先销毁，提前停止它持有的 ticker。
    ++_request;
    _controller.stop();
    _dissolve.stop();
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _dissolve.value = 1;
    _textShownAt = WidgetsBinding.instance.currentFrameTimeStamp;
    _schedulePreparation();
  }

  @override
  void dispose() {
    ++_request;
    _dissolve.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      color: Theme.of(context).colorScheme.onSurface,
      fontSize: MediaQuery.textScalerOf(context).scale(18),
      fontWeight: FontWeight.w600,
      fontFamily: DefaultTextStyle.of(context).style.fontFamily,
    );
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final displayText =
        widget.text.trim().isEmpty ? '暂无歌词' : widget.text.trim();
    return LayoutBuilder(builder: (context, constraints) {
      final size = constraints.biggest;
      if (_size != size || _style != style) {
        _size = size;
        _style = style;
        _schedulePreparation();
      }
      return Semantics(
        label: displayText,
        child: ExcludeSemantics(
          child: Stack(
            fit: StackFit.expand,
            children: [
              // 新句立即显示，不等待采样，也不播放入场动画。
              Align(
                alignment: Alignment.topCenter,
                child: SizedBox(
                  width: size.width,
                  height: math.min(_textAreaHeight, size.height),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(displayText,
                            style: style,
                            maxLines: 1,
                            textScaler: TextScaler.noScaling),
                      ),
                    ),
                  ),
                ),
              ),
              Offstage(
                offstage: reduceMotion,
                child: TickerMode(
                  enabled: TickerMode.of(context) &&
                      !reduceMotion &&
                      _dissolve.isAnimating,
                  child: FadeTransition(
                    opacity: _opacity,
                    child: ClipRect(
                      child: IgnorePointer(
                        child: ParticleField(
                          controller: _controller,
                          handleDrag: false,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    });
  }
}
