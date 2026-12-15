import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../components/common/back_to_top_button.dart';
import '../components/music/locate_current_song_button.dart';
import '../components/music/play_mode_button.dart';
import '../components/music/song_cover.dart';
import '../service/play_list_controller.dart';
import '../store/index.dart';
import 'queue_playback_indicators.dart';

// 播放列表
class PlayMainList extends ConsumerStatefulWidget {
  const PlayMainList({super.key});
  @override
  ConsumerState<PlayMainList> createState() => _PlayMainListState();
}

class _PlayMainListState extends ConsumerState<PlayMainList> {
  final _listController = ScrollController();
  bool _scrollable = false;

  double get _rowHeight {
    final scale = MediaQuery.textScalerOf(context);
    return (scale.scale(15) * 1.3 + scale.scale(12) * 1.3 + 16)
        .clamp(62.0, double.infinity);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_listController.hasClients) return;
      final queue = ref.read(musPlayProvider);
      LocateCurrentSongButton.locate(_listController,
          index: queue.curIndex, itemExtent: _rowHeight, animate: false);
    });
  }

  Future<void> _clearQueue() async {
    final confirmed = await GlobalBottomSheet.confirmClear(context);
    if (confirmed && mounted) {
      await ref.read(musPlayProvider.notifier).setQueue([]);
    }
  }

  @override
  void dispose() {
    _listController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final queue = ref.watch(musPlayProvider);
    final actions = ref.read(musPlayProvider.notifier);
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 8, 6),
        child: IconButtonTheme(
          data: IconButtonThemeData(
              style: IconButton.styleFrom(
            fixedSize: const Size(40, 44),
            minimumSize: const Size(40, 44),
            padding: EdgeInsets.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          )),
          child: Row(children: [
            const PlayModeButton(),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('播放列表',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleLarge?.copyWith(
                          fontSize: 18,
                          height: 1.25,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 3),
                  Text('${queue.playList.length} 首歌曲 · ${queue.mode.label}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(
                          height: 1.3, color: colors.onSurfaceVariant)),
                ],
              ),
            ),
            if (_scrollable && queue.playList.isNotEmpty) ...[
              BackToTopButton(controller: _listController),
              LocateCurrentSongButton(
                controller: _listController,
                currentIndex: queue.curIndex,
                itemExtent: _rowHeight,
              ),
              IconButton(
                tooltip: '全部清除',
                onPressed: _clearQueue,
                icon: const Icon(Icons.delete_outline_rounded, size: 21),
              ),
            ] else
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: colors.onSurfaceVariant,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  textStyle: text.labelMedium,
                ),
                onPressed: queue.playList.isEmpty ? null : _clearQueue,
                icon: const Icon(Icons.delete_outline_rounded, size: 17),
                label: const Text('全部清除'),
              ),
            IconButton(
                tooltip: '关闭播放列表',
                onPressed: GlobalBottomSheet.hide,
                icon: Icon(Icons.keyboard_arrow_down_rounded,
                    size: 26, color: colors.onSurface)),
          ]),
        ),
      ),
      Expanded(
          child: queue.playList.isEmpty
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.queue_music_rounded,
                      size: 48, color: colors.onSurfaceVariant),
                  const SizedBox(height: 12),
                  const Text('播放列表为空'),
                  const SizedBox(height: 6),
                  Text('选择喜欢的歌曲，开始收听',
                      style: TextStyle(color: colors.onSurfaceVariant)),
                ]))
              : NotificationListener<ScrollMetricsNotification>(
                  onNotification: (event) {
                    if (event.depth != 0) return false;
                    final scrollable = event.metrics.maxScrollExtent > 0;
                    if (_scrollable != scrollable) {
                      setState(() => _scrollable = scrollable);
                    }
                    return false;
                  },
                  child: ListView.builder(
                    controller: _listController,
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
                    itemExtent: _rowHeight,
                    itemCount: queue.playList.length,
                    itemBuilder: (context, index) {
                      final item = queue.playList[index];
                      final current = index == queue.curIndex;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Material(
                          color: current
                              ? colors.primary.withValues(alpha: 0.08)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(14),
                          clipBehavior: Clip.antiAlias,
                          child: Stack(fit: StackFit.expand, children: [
                            if (current)
                              QueueProgress(
                                  handler: actions.handler, item: item),
                            InkWell(
                              onTap: current
                                  ? actions.playToggle
                                  : () => actions.playAt(index),
                              child: Padding(
                                padding:
                                    const EdgeInsets.only(left: 8, right: 2),
                                child: Row(children: [
                                  SongCover(
                                    url: item.artUri?.toString(),
                                    playing: current && queue.isPlaying,
                                    paused: current && !queue.isPlaying,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                      child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                        Text(item.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                                fontSize: 15,
                                                height: 1.3,
                                                color: current
                                                    ? colors.primary
                                                    : colors.onSurface,
                                                fontWeight: current
                                                    ? FontWeight.w600
                                                    : FontWeight.w500)),
                                        if (item.artist?.isNotEmpty ==
                                            true) ...[
                                          const SizedBox(height: 3),
                                          Text(item.artist!,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                  color:
                                                      colors.onSurfaceVariant,
                                                  fontSize: 12,
                                                  height: 1.3)),
                                        ],
                                      ])),
                                  IconButton(
                                      tooltip: '移除 ${item.title}',
                                      onPressed: () => actions.removeAt(index),
                                      icon: Icon(Icons.close_rounded,
                                          color: colors.onSurfaceVariant
                                              .withValues(alpha: .65),
                                          size: 18)),
                                  IconButton(
                                      tooltip: '更多',
                                      onPressed: () {},
                                      icon: Icon(Icons.more_vert,
                                          color: colors.onSurfaceVariant
                                              .withValues(alpha: .65),
                                          size: 18)),
                                ]),
                              ),
                            ),
                          ]),
                        ),
                      );
                    },
                  ))),
    ]);
  }
}
