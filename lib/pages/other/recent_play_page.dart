import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:oktoast/oktoast.dart';

import '../../components/music/song_cover.dart';
import '../../models/search_result.dart';
import '../../music/musBotScreen.dart';
import '../../service/recent_play.dart';
import '../../store/index.dart';
import '../../utils/formatDate.dart';

class RecentPlayPage extends ConsumerStatefulWidget {
  const RecentPlayPage({super.key});

  @override
  ConsumerState<RecentPlayPage> createState() => _RecentPlayPageState();
}

class _RecentPlayPageState extends ConsumerState<RecentPlayPage> {
  late final Timer _clock;

  @override
  void dispose() {
    _clock.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(minutes: 1), (_) => setState(() {}));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(recentPlayProvider).refresh();
    });
  }

  Future<void> _clearHistory(RecentPlay history) async {
    if (history.requiresClearConfirmation) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('清空最近播放？'),
          content: const Text('当前账号在本机和云端的全部播放记录都将删除，清空后无法恢复。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
              child: const Text('清空全部'),
            ),
          ],
        ),
      );
      if (confirmed != true ||
          !mounted ||
          !identical(history, ref.read(recentPlayProvider))) {
        return;
      }
    }
    await history.clearAll();
    showToast("最近播放记录已清除");
  }

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(recentPlayProvider);
    final player = ref.watch(musPlayProvider);
    final colors = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);
    final yesterday = DateUtils.addDaysToDate(today, -1);
    final week = DateUtils.addDaysToDate(today, -6);

    DateTime? playedAt(int index) => DateTime.tryParse(
      history.items[index].raw['playDate'].toString(),
    )?.toLocal();

    String section(DateTime? date) {
      if (date == null) return '更早';
      if (!date.isBefore(today)) return '今天';
      if (!date.isBefore(yesterday)) return '昨天';
      if (!date.isBefore(week)) return '近七天';
      return '更早';
    }

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: '清空最近播放',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: history.canClear ? () => _clearHistory(history) : null,
          ),
          const SizedBox(width: 6),
        ],
        title: const Text(
          '最近播放',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
      ),
      bottomNavigationBar: const SafeMusBotScreen(),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: Row(
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: history.canPlayAll
                          ? () => history.playAll(history.total)
                          : null,
                      icon: history.loadingQueue
                          ? const SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.play_arrow_rounded),
                      label: const Text('播放全部'),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '共 ${history.total} 首',
                        textAlign: TextAlign.end,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: history.refresh,
                  child: NotificationListener<ScrollUpdateNotification>(
                    onNotification: (event) {
                      if (event.metrics.extentAfter < 180 &&
                          history.hasMore &&
                          !history.failed) {
                        history.next();
                      }
                      return false;
                    },
                    child: ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
                      itemCount: history.items.length + 1,
                      itemBuilder: (context, index) {
                        if (index == history.items.length) {
                          if (index > 0 &&
                              !history.loading &&
                              !history.failed &&
                              !history.hasMore) {
                            return const SizedBox.shrink();
                          }
                          return Center(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: history.loading
                                  ? const CircularProgressIndicator.adaptive()
                                  : history.failed
                                  ? TextButton(
                                      onPressed: history.refresh,
                                      child: const Text('同步失败，点击重试'),
                                    )
                                  : history.hasMore
                                  ? TextButton(
                                      onPressed: history.next,
                                      child: const Text('加载更多'),
                                    )
                                  : Text(
                                      '暂无播放记录',
                                      style: TextStyle(
                                        color: colors.onSurfaceVariant,
                                      ),
                                    ),
                            ),
                          );
                        }
                        final song = history.items[index];
                        final selected = song.id == player.curSong?.id;
                        final date = playedAt(index);
                        final label = section(date);
                        final startsGroup =
                            index == 0 || section(playedAt(index - 1)) != label;
                        return Column(
                          key: ValueKey(song.id),
                          children: [
                            if (startsGroup)
                              Padding(
                                padding: EdgeInsets.fromLTRB(
                                  10,
                                  index == 0 ? 8 : 20,
                                  10,
                                  8,
                                ),
                                child: Row(
                                  children: [
                                    Semantics(
                                      header: true,
                                      child: Text(
                                        label,
                                        style: TextStyle(
                                          color: colors.onSurfaceVariant,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Divider(
                                        height: 1,
                                        color: colors.outlineVariant.withValues(
                                          alpha: .4,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            _RecentSong(
                              song: song,
                              time: date?.timeAgo(now: now),
                              selected: selected,
                              playing: selected && player.isPlaying,
                              onTap: () => ref
                                  .read(musPlayProvider.notifier)
                                  .addMusOne(song.toMediaItem()),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecentSong extends StatelessWidget {
  const _RecentSong({
    required this.song,
    required this.time,
    required this.selected,
    required this.playing,
    required this.onTap,
  });

  final SearchEntry song;
  final String? time;
  final bool selected;
  final bool playing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final timeStyle = TextStyle(
      fontSize: 12,
      height: 1.4,
      color: colors.onSurfaceVariant.withValues(alpha: .8),
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected
            ? colors.primary.withValues(alpha: .09)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final stacked =
                    constraints.maxWidth < 240 ||
                    MediaQuery.textScalerOf(context).scale(12) > 16;
                return Row(
                  children: [
                    SongCover(
                      url: song.image,
                      playing: playing,
                      paused: selected && !playing,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            song.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              height: 1.35,
                              fontWeight: FontWeight.w600,
                              color: selected
                                  ? colors.primary
                                  : colors.onSurface,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            song.subtitle.isEmpty ? '未知歌手' : song.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.3,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          if (stacked && time != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(time!, style: timeStyle),
                            ),
                        ],
                      ),
                    ),
                    if (!stacked && time != null) ...[
                      const SizedBox(width: 10),
                      Text(
                        time!.replaceFirst(' ', '\n'),
                        textAlign: TextAlign.end,
                        style: timeStyle,
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
