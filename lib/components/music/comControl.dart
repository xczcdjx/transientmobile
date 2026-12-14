import 'dart:math';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../styles/app_glass.dart';
import '../../store/index.dart';
import '../../utils/AudioHandler.dart';

/// Shared by cover, lyrics and wide layouts; transport behavior stays in the store.
class ComControlBtn extends ConsumerWidget {
  const ComControlBtn(
    this.audioHandler, {
    super.key,
    this.openPlayList,
    this.compact = false,
    this.openLyrics,
    this.immersive = false,
    this.mainAxisAlignment = MainAxisAlignment.spaceBetween,
  });

  final AudioPlayerHandlerImpl audioHandler;
  final VoidCallback? openPlayList;
  final VoidCallback? openLyrics;
  final bool compact;
  final bool immersive;
  final MainAxisAlignment mainAxisAlignment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final accent = colors.primary;
    final dark = colors.brightness == Brightness.dark;
    final ink = immersive
        ? accent
        : dark
            ? Colors.white
            : colors.onSurface;
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxWidth: immersive
                ? double.infinity
                : compact
                    ? 328
                    : 460),
        child: Padding(
          padding: immersive
              ? EdgeInsets.zero
              : compact
                  ? const EdgeInsets.fromLTRB(12, 4, 12, 8)
                  : const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: LayoutBuilder(builder: (context, constraints) {
            final split = openLyrics != null;
            final narrow = constraints.maxWidth < 340;
            final secondarySize = split
                ? 44.0
                : compact
                    ? 36.0
                    : narrow
                        ? 44.0
                        : 50.0;
            final skipSize = split
                ? 50.0
                : compact
                    ? 40.0
                    : narrow
                        ? 52.0
                        : 58.0;
            final playSize = split
                ? 66.0
                : compact
                    ? 54.0
                    : narrow
                        ? 72.0
                        : 82.0;
            Widget button(
                {required IconData icon,
                required String label,
                required VoidCallback? onTap,
                required double size,
                bool active = false,
                bool secondary = false}) {
              if (split && secondary) {
                return IconButton(
                    tooltip: label,
                    icon: Icon(icon, size: 23),
                    color: active ? accent : ink.withValues(alpha: .78),
                    onPressed: onTap);
              }
              if (immersive) {
                return IconButton(
                  tooltip: label,
                  icon: Icon(icon,
                      size: secondary
                          ? (compact ? 22 : 26)
                          : (compact ? 32 : 42)),
                  color: ink,
                  onPressed: onTap,
                  constraints:
                      const BoxConstraints(minWidth: 44, minHeight: 48),
                );
              }
              return Tooltip(
                message: label,
                child: GlassButton(
                  icon: Icon(icon),
                  label: label,
                  width: size,
                  height: size,
                  iconSize:
                      compact ? (secondary ? 19 : 23) : (secondary ? 23 : 28),
                  iconColor: active ? accent : ink,
                  quality: secondary ? GlassQuality.minimal : AppGlass.quality,
                  enabled: onTap != null,
                  onTap: onTap ?? () {},
                ),
              );
            }

            final repeat = StreamBuilder<AudioServiceRepeatMode>(
              initialData: audioHandler.playbackState.value.repeatMode,
              stream: audioHandler.playbackState
                  .map((s) => s.repeatMode)
                  .distinct(),
              builder: (context, snapshot) {
                final mode = snapshot.data ?? AudioServiceRepeatMode.none;
                const cycle = [
                  AudioServiceRepeatMode.none,
                  AudioServiceRepeatMode.all,
                  AudioServiceRepeatMode.one
                ];
                final label = switch (mode) {
                  AudioServiceRepeatMode.one => '单曲循环',
                  AudioServiceRepeatMode.all => '列表循环',
                  _ => '顺序播放',
                };
                return button(
                  icon: mode == AudioServiceRepeatMode.one
                      ? Icons.repeat_one_rounded
                      : Icons.repeat_rounded,
                  label: label,
                  size: secondarySize,
                  secondary: true,
                  active: mode != AudioServiceRepeatMode.none,
                  onTap: () => audioHandler.setRepeatMode(
                      cycle[(cycle.indexOf(mode) + 1) % cycle.length]),
                );
              },
            );
            final transport = <Widget>[
              button(
                  icon: Icons.skip_previous_rounded,
                  label: '上一首',
                  size: skipSize,
                  onTap: () => ref.read(musPlayProvider.notifier).previous()),
              StreamBuilder<PlaybackState>(
                initialData: audioHandler.playbackState.value,
                stream: audioHandler.playbackState,
                builder: (context, snapshot) {
                  final state = snapshot.data!;
                  final busy = state.processingState ==
                          AudioProcessingState.loading ||
                      state.processingState == AudioProcessingState.buffering;
                  final label = busy
                      ? '正在加载'
                      : state.playing
                          ? '暂停'
                          : '播放';
                  if (immersive) {
                    return IconButton(
                      tooltip: label,
                      constraints:
                          const BoxConstraints(minWidth: 56, minHeight: 56),
                      onPressed: busy
                          ? null
                          : () {
                              final actions =
                                  ref.read(musPlayProvider.notifier);
                              state.playing ? actions.pause() : actions.play();
                            },
                      icon: busy
                          ? SizedBox(
                              width: 30,
                              height: 30,
                              child: CircularProgressIndicator(
                                  color: ink, strokeWidth: 2.5))
                          : Icon(
                              state.playing
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: ink,
                              size: compact ? 40 : 56),
                    );
                  }
                  return Tooltip(
                    message: label,
                    child: GlassButton.custom(
                      width: playSize,
                      height: playSize,
                      label: label,
                      enabled: !busy,
                      quality: AppGlass.quality,
                      tintColor: dark
                          ? Colors.white.withValues(alpha: 0.12)
                          : accent.withValues(alpha: 0.08),
                      onTap: () {
                        final actions = ref.read(musPlayProvider.notifier);
                        state.playing ? actions.pause() : actions.play();
                      },
                      child: busy
                          ? SizedBox(
                              width: 28,
                              height: 28,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2.5, color: ink))
                          : Icon(
                              state.playing
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              size: compact ? 30 : 40,
                              color: ink),
                    ),
                  );
                },
              ),
              button(
                  icon: Icons.skip_next_rounded,
                  label: '下一首',
                  size: skipSize,
                  onTap: () => ref.read(musPlayProvider.notifier).next()),
            ];
            final queue = button(
                icon: Icons.queue_music_rounded,
                label: '播放列表',
                size: secondarySize,
                secondary: true,
                onTap: openPlayList);
            if (!split) {
              return Row(
                  mainAxisAlignment: mainAxisAlignment,
                  children: [repeat, ...transport, queue]);
            }
            final shuffle =
                ref.watch(musPlayProvider.select((s) => s.isShuffling));
            return Column(mainAxisSize: MainAxisSize.min, children: [
              ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 260),
                  child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: transport)),
              const SizedBox(height: 10),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                button(
                    icon: Icons.lyrics_outlined,
                    label: '查看歌词',
                    size: secondarySize,
                    secondary: true,
                    onTap: openLyrics),
                repeat,
                button(
                    icon: Icons.shuffle_rounded,
                    label: '随机播放',
                    size: secondarySize,
                    secondary: true,
                    active: shuffle,
                    onTap: () => audioHandler.setShuffleMode(shuffle
                        ? AudioServiceShuffleMode.none
                        : AudioServiceShuffleMode.all)),
                queue,
              ]),
            ]);
          }),
        ),
      ),
    );
  }
}

class ComPlayCircleBtn extends StatelessWidget {
  final Duration position;
  final Duration duration;
  final bool isPlaying;
  final VoidCallback onPlayPause;
  final double iconSize;
  final double outSize;

  const ComPlayCircleBtn(
      {Key? key,
      required this.position,
      required this.duration,
      required this.isPlaying,
      required this.onPlayPause,
      this.iconSize = 28,
      this.outSize = 35})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final double progress = (duration.inMilliseconds == 0)
        ? 0
        : position.inMilliseconds / duration.inMilliseconds;

    return GestureDetector(
      onTap: onPlayPause,
      child: SizedBox(
        width: outSize,
        height: outSize,
        child: CustomPaint(
          painter: _CircleProgressPainter(
            progress: progress.clamp(0.0, 1.0),
            color: Theme.of(context).colorScheme.primary,
          ),
          child: Center(
            child: Icon(
              isPlaying ? Icons.pause_circle_filled : Icons.play_circle_fill,
              size: iconSize,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
      ),
    );
  }
}

class _CircleProgressPainter extends CustomPainter {
  final double progress;
  final Color color;

  _CircleProgressPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final Paint bgPaint = Paint()
      ..color = color.withOpacity(0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;

    final Paint fgPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 3;
    final startAngle = -pi / 2;
    final sweepAngle = 2 * pi * progress;

    canvas.drawCircle(center, radius, bgPaint);
    canvas.drawArc(Rect.fromCircle(center: center, radius: radius), startAngle,
        sweepAngle, false, fgPaint);
  }

  @override
  bool shouldRepaint(covariant _CircleProgressPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}
