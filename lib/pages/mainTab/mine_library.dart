import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../components/search/search_result_tile.dart';
import '../../models/search_result.dart';
import '../../service/mine_repository.dart';
import '../../extensions/customColors.dart';

/// A flat list: playlists are always visible, with pagination for large libraries.
class MineLibrary extends ConsumerStatefulWidget {
  const MineLibrary(
      {super.key,
      required this.path,
      this.type = '',
      this.saved = false,
      this.onOpen,
      this.onMoreClick});

  final String path;
  final String type;
  final bool saved;
  final ValueChanged<SearchEntry>? onOpen;
  final void Function(SearchEntry item, bool isPrivate)? onMoreClick;

  @override
  ConsumerState<MineLibrary> createState() => _MineLibraryState();
}

class _MineLibraryState extends ConsumerState<MineLibrary> {
  int _pages = 1;

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      for (var page = 1; page <= _pages; page++) _page(page),
    ]);
  }

  Widget _page(int page) {
    final query = (path: widget.path, type: widget.type, page: page);
    final result = ref.watch(minePageProvider(query));
    return result.when(
        loading: () => const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
        error: (_, __) => Center(
            child: TextButton.icon(
                onPressed: () => ref.invalidate(minePageProvider(query)),
                icon: const Icon(Icons.refresh),
                label: const Text('加载失败，点击重试'))),
        data: (data) => Column(children: [
              if (page == 1 && data.records.isEmpty)
                Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: Text(widget.saved ? '还没有收藏歌单' : '还没有创建歌单',
                        style: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant))),
              for (final item in data.records)
                MinePlaylistRow(
                  onTap: () => widget.onOpen?.call(item),
                  title: item.name,
                  entry: item,
                  subtitle: [
                    '歌单',
                    if (item.musicCount != null) '${item.musicCount} 首',
                    widget.saved ? '已收藏' : '我创建',
                    if (item.raw['isPrivate'] == true ||
                        item.raw['isPrivate'] == 1)
                      '私密',
                  ].join(' · '),
                  trailing: IconButton(
                    tooltip: '歌单操作',
                    onPressed: () {
                      final isPrivate = item.raw['isPrivate'] == true ||
                          item.raw['isPrivate'] == 1;
                      widget.onMoreClick?.call(item, isPrivate);
                    },
                    icon: const Icon(Icons.more_vert),
                  ),
                ),
              if (page == _pages &&
                  data.records.isNotEmpty &&
                  page * 20 < data.total)
                TextButton(
                    onPressed: () => setState(() => _pages++),
                    child: const Text('加载更多')),
            ]));
  }
}

/// Shared artwork and typography for every playlist, including liked music.
class MinePlaylistRow extends StatelessWidget {
  const MinePlaylistRow(
      {super.key,
      required this.title,
      required this.subtitle,
      this.entry,
      this.liked = false,
      this.onTap,
      this.trailing});

  final String title;
  final String subtitle;
  final SearchEntry? entry;
  final bool liked;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final artwork = entry?.image?.isNotEmpty == true;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(children: [
          Container(
            width: 64,
            height: 64,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    context.pc.withValues(alpha: .7),
                    context.pc.withValues(alpha: .18)
                  ]),
              border:
                  Border.all(color: colors.onSurface.withValues(alpha: .06)),
            ),
            child: Stack(fit: StackFit.expand, children: [
              if (artwork)
                SearchArtwork(entry: entry!, kind: SearchKind.albums, size: 64),
              if (liked && artwork)
                ColoredBox(color: Colors.black.withValues(alpha: .24)),
              if (liked)
                Icon(Icons.favorite_rounded,
                    color: artwork ? Colors.white : colors.onPrimary, size: 30)
              else if (!artwork)
                Icon(Icons.queue_music_rounded, color: context.pc, size: 28),
            ]),
          ),
          const SizedBox(width: 14),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                        letterSpacing: .1)),
                const SizedBox(height: 7),
                Text(subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 12,
                        height: 1.3,
                        color: colors.onSurfaceVariant.withValues(alpha: .8))),
              ])),
          if (trailing != null) trailing!,
        ]),
      ),
    );
  }
}
