import 'package:transientmobile/components/music/song_cover.dart';
import 'package:flutter/material.dart';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api/index.dart';
import '../../components/common/PagedListView.dart';
import '../../components/music/play_all.dart';
import '../../components/music/favorite_actions.dart';
import '../../components/music/song_actions.dart';
import '../../widgets/app_menu.dart';
import '../../models/req/recent_up_entity.dart';
import '../../models/comModels.dart';
import '../../store/index.dart';
import '../../utils/singer_names.dart';
import '../../utils/reqUrl.dart';

class MusicPage extends ConsumerStatefulWidget {
  const MusicPage({super.key, this.fetchPage = _fetchRecent});

  final FetchPage<RecentUpEntity> fetchPage;

  static Future<PageResult<RecentUpEntity>> _fetchRecent(
    int pageNo,
    int pageSize,
  ) async {
    final response = await Http().safeGet<Map<String, dynamic>>(
      HomeU.recentUp,
      queryParameters: {'pageSize': pageSize, 'pageNo': pageNo},
    );
    if (!response.ok) throw StateError('音乐库加载失败');
    final page = PageRes<List<RecentUpEntity>>.fromJson(
      response.success!.data!['data'],
      (records) =>
          (records as List).map((row) => RecentUpEntity.fromJson(row)).toList(),
    );
    return PageResult(items: page.records, total: page.total);
  }

  @override
  ConsumerState<MusicPage> createState() => _MusicPageState();
}

class _MusicPageState extends ConsumerState<MusicPage> {
  int _total = 0;
  bool _loadingQueue = false;

  Future<PageResult<RecentUpEntity>> _fetchPage(int page, int size) async {
    final result = await widget.fetchPage(page, size);
    if (mounted && result.total != _total) {
      setState(() => _total = result.total);
    }
    return result;
  }

  Future<void> _playAll() async {
    setState(() => _loadingQueue = true);
    try {
      await playAllSongs(context, ref, url: HomeU.recentUp, total: _total);
    } finally {
      if (mounted) setState(() => _loadingQueue = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final background = theme.scaffoldBackgroundColor;
    // IndexPage includes the floating player and navigation in this inset.
    final bottom = MediaQuery.paddingOf(context).bottom;
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        children: [
          Text(
            '音乐库',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          FilledButton.tonalIcon(
            onPressed: _total > 0 && !_loadingQueue ? _playAll : null,
            icon: _loadingQueue
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.play_arrow_rounded),
            label: const Text('播放全部'),
          ),
        ],
      ),
    );
    final list = PagedListView<RecentUpEntity>(
      fetchPage: _fetchPage,
      pageSize: 15,
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 32),
      itemBuilder: (_, item, index) => _LibrarySong(item: item),
    );
    final content = Stack(
      fit: StackFit.expand,
      children: [
        list,
        if (bottom > 0)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 24,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [background.withValues(alpha: 0), background],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
    return Scaffold(
      backgroundColor: Colors.transparent,
      // 外层 GlassScaffold 叠放播放器，向当前 Scaffold 声明它占用的高度。
      extendBody: true,
      bottomNavigationBar: SizedBox(height: bottom),
      body: SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header,
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      bottom: bottom > 20 ? bottom - 20 : 0,
                    ),
                    child: content,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LibrarySong extends ConsumerWidget {
  const _LibrarySong({required this.item});
  final RecentUpEntity item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final playing = ref.watch(
      musPlayProvider.select(
        (state) => state.curSong?.id == item.id.toString() && state.isPlaying,
      ),
    );
    final artist = item.payload.singerNames;
    final cover = scaleSizeUrlEmpty(item.imgUrl ?? item.payload?.imgUrl) ?? '';
    final liked = ref.watch(
      userProvider.select(
        (s) => s.containsFavorite(FavoriteKind.song, item.id.toString()),
      ),
    );
    MediaItem song() => MediaItem(
      id: item.id.toString(),
      title: item.name,
      album: item.payload?.album,
      artist: artist,
      duration: Duration(seconds: item.duration),
      artUri: cover.isEmpty ? null : Uri.tryParse(cover),
      extras: <String, dynamic>{'albumId': '', 'singers': []},
    );
    Future<void> openMenu() => SongMenu.of(context).open(song());
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: menuPointerHandler(context, openMenu),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: playing ? colors.primary.withValues(alpha: .09) : null,
        ),
        child: Row(
          children: [
            Expanded(
              child: ListTile(
                contentPadding: const EdgeInsets.only(left: 12, right: 8),
                horizontalTitleGap: 12,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                minTileHeight: 64,
                minVerticalPadding: 10,
                onTap: () => playSong(context, ref, song()),
                leading: SongCover(url: cover, playing: playing),
                title: Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: playing ? colors.primary : colors.onSurface,
                  ),
                ),
                subtitle: Text(
                  artist ?? item.payload?.album ?? '未知歌手',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 13,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            IconTheme(
              data: IconThemeData(
                size: 20,
                color: colors.onSurfaceVariant.withValues(alpha: .8),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 36,
                    child: IconButton(
                      tooltip: liked ? '取消喜欢' : '添加至喜欢',
                      padding: EdgeInsets.zero,
                      onPressed: () => toggleUserFavorite(
                        context,
                        ref,
                        FavoriteKind.song,
                        item.id.toString(),
                      ),
                      icon: Icon(
                        liked
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        color: liked ? Colors.redAccent : null,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 36,
                    child: IconButton(
                      tooltip: '歌曲操作',
                      padding: EdgeInsets.zero,
                      onPressed: openMenu,
                      icon: const Icon(Icons.more_horiz_rounded),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
