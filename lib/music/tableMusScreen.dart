import 'dart:math' as math;

import 'package:transientmobile/components/music/playing_bars.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lyric/lyric_ui/lyric_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:transientmobile/components/music/tableControl.dart';

import '../components/images/rotatingAlbumCover.dart';
import '../components/music/comPlaySeek.dart';
import '../components/music/quality_selector.dart';
import '../utils/AudioHandler.dart';
import '../utils/formatDate.dart';
import '../service/audioHandlerService.dart';
import '../service/play_list_controller.dart';
import '../store/index.dart';
import 'newlyricScreen.dart';

// music 桌面端音乐主控
// 宽屏播放页：唱片与歌词并排，底部使用紧凑控制栏。
class TableMusScreen extends ConsumerWidget {
  TableMusScreen({super.key});

  final _audioHandler = AudioHandlerService.instance.handler;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playback = ref.watch(musPlayProvider);
    final song = playback.curSong;
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: LayoutBuilder(builder: (context, constraints) {
                    final size = math.max(
                        0.0,
                        math.min(
                            320.0,
                            math.min(constraints.maxWidth * 0.66,
                                constraints.maxHeight - 100)));
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        RotatingAlbumCover(
                          imageUrl: song?.artUri?.toString() ?? '',
                          playing: playback.isPlaying,
                          size: size,
                          vinyl: true,
                          pad: EdgeInsets.zero,
                        ),
                        const SizedBox(height: 26),
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          playback.isPlaying
                              ? const PlayingBars()
                              : Icon(Icons.pause_rounded,
                                  size: 20, color: colors.onSurfaceVariant),
                          const SizedBox(width: 6),
                          Text(playback.isPlaying ? '正在播放' : '暂停播放',
                              style: TextStyle(
                                  fontSize: 12,
                                  letterSpacing: 2,
                                  color:
                                      colors.onSurface.withValues(alpha: 0.7))),
                        ]),
                        const SizedBox(height: 8),
                        Text('让旋律慢下来，让心情自由流动',
                            style: TextStyle(
                                fontSize: 12,
                                color:
                                    colors.onSurface.withValues(alpha: 0.45))),
                      ],
                    );
                  }),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 32, 8),
                    child: Column(
                      children: [
                        Text('音乐与此刻',
                            style: TextStyle(
                                fontSize: 10,
                                letterSpacing: 4,
                                color: colors.primary)),
                        /*const SizedBox(height: 8),
                        Row(
                          children: [
                            const SizedBox(width: 40),
                            Expanded(
                              child: Text(song?.title ?? '',
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(fontWeight: FontWeight.w600)),
                            ),
                            IconButton(
                              onPressed: () {},
                              icon: const Icon(Icons.favorite_border, size: 22),
                              constraints: const BoxConstraints.tightFor(
                                  width: 40, height: 40),
                            ),
                          ],
                        ),*/
                        const SizedBox(height: 12),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            if (song?.album?.trim().isNotEmpty == true)
                              _metadata(context, '专辑：${song!.album}'),
                            if (song?.artist?.trim().isNotEmpty == true)
                              _metadata(context, '歌手：${song!.artist}'),
                            StreamBuilder<bool>(
                              initialData: _audioHandler.isAudioCached,
                              stream: _audioHandler.playbackState
                                  .map((_) => _audioHandler.isAudioCached)
                                  .distinct(),
                              builder: (context, snapshot) => _metadata(context,
                                  '来源：${snapshot.data == true ? '缓存' : '线上'}'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text('歌词  LYRICS',
                            style: TextStyle(
                                fontSize: 10,
                                letterSpacing: 2,
                                color:
                                    colors.onSurface.withValues(alpha: 0.45))),
                        const SizedBox(height: 8),
                        Expanded(
                            child: NewLyricScreen(
                                lycTextAlign: LyricAlign.CENTER)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          ComMusSeek(audioHandler: _audioHandler, showDuration: false),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: () {},
                            icon: const Icon(Icons.add_box_outlined, size: 20),
                            constraints: const BoxConstraints.tightFor(
                                width: 40, height: 40),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            onPressed: () {},
                            icon: const Icon(Icons.mode_comment_outlined,
                                size: 20),
                            constraints: const BoxConstraints.tightFor(
                                width: 40, height: 40),
                          ),
                          const SizedBox(width: 16),
                          _PlaybackTime(audioHandler: _audioHandler),
                        ],
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 328,
                  child: TableControl(
                    _audioHandler,
                    compact: true,
                    mainAxisAlignment: MainAxisAlignment.center,
                    likeClick: () {},
                  ),
                ),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: () {},
                            icon: const Icon(Icons.settings_outlined, size: 20),
                            constraints: const BoxConstraints.tightFor(
                                width: 40, height: 40),
                          ),
                          const SizedBox(width: 12),
                          const QualitySelector(),
                          const SizedBox(width: 12),
                          IconButton(
                            tooltip: '播放列表',
                            onPressed: () =>
                                GlobalBottomSheet.show(context: context),
                            icon:
                                const Icon(Icons.queue_music_rounded, size: 20),
                            constraints: const BoxConstraints.tightFor(
                                width: 40, height: 40),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _metadata(BuildContext context, String label) {
    final ink = Theme.of(context).colorScheme.onSurface;
    return Container(
      constraints: const BoxConstraints(maxWidth: 260),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: ink.withValues(alpha: 0.08)),
        color: ink.withValues(alpha: 0.03),
      ),
      child: Text(label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11, color: ink.withValues(alpha: 0.65))),
    );
  }
}

class _PlaybackTime extends ConsumerWidget {
  const _PlaybackTime({required this.audioHandler});
  final AudioPlayerHandlerImpl audioHandler;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final duration =
        ref.watch(musPlayProvider.select((s) => s.curSong?.duration)) ??
            Duration.zero;
    return StreamBuilder<Duration>(
      initialData: audioHandler.currentPosition,
      stream: audioHandler.positionStream,
      builder: (context, snapshot) => Text(
        '${tranTime(snapshot.data ?? Duration.zero)} / ${tranTime(duration)}',
        style: TextStyle(
            fontSize: 12,
            color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    );
  }
}
