import 'package:transientmobile/components/music/song_cover.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:transientmobile/extensions/assetsImage.dart';
import 'package:share_plus/share_plus.dart';
import '../music/favorite_actions.dart';
import '../../models/search_result.dart';
import '../../widgets/app_menu.dart';
import '../../store/index.dart';
import '../../utils/NetImage.dart';
import '../../utils/app_log.dart';
import '../../utils/reqUrl.dart';

class SearchArtwork extends StatelessWidget {
  const SearchArtwork({
    super.key,
    required this.entry,
    required this.kind,
    this.size = 48,
  });

  final SearchEntry entry;
  final SearchKind kind;
  final double size;

  @override
  Widget build(BuildContext context) {
    final image = entry.image?.trim();
    Widget fallback() => Image.asset(
      'logo'.imgStr(),
      width: size,
      height: size,
      fit: BoxFit.cover,
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(
        kind == SearchKind.artists ? size : 10,
      ),
      child: SizedBox(
        width: size,
        height: size,
        child: ColoredBox(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: image?.isNotEmpty == true
              ? NetImage(
                  url: replaceSizeUrl(image, size: 160)!,
                  fit: BoxFit.cover,
                  cache: true,
                  loadingWidget: (_, __) => fallback(),
                  errorWidget: (_, url, error) {
                    AppLog.warning(
                      '搜索封面加载失败：${entry.name}（${entry.id}），url=$url',
                      error,
                    );
                    return fallback();
                  },
                )
              : fallback(),
        ),
      ),
    );
  }
}

enum _PlaybackAction { play, next, append }

class SearchSongTile extends ConsumerWidget {
  const SearchSongTile({super.key, required this.entry});

  final SearchEntry entry;

  Future<void> _act(
    BuildContext context,
    WidgetRef ref,
    _PlaybackAction action,
  ) async {
    final actions = ref.read(musPlayProvider.notifier);
    try {
      if (action == _PlaybackAction.play) {
        await actions.addMusOne(entry.toMediaItem());
      } else {
        if (ref.read(musPlayProvider).playList.any((s) => s.id == entry.id)) {
          if (context.mounted) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(const SnackBar(content: Text('歌曲已在播放队列中')));
          }
          return;
        }
        if (action == _PlaybackAction.next) {
          actions.insertAt(
            ref.read(musPlayProvider).curIndex + 1,
            entry.toMediaItem(),
          );
        } else {
          actions.append([entry.toMediaItem()]);
        }
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                action == _PlaybackAction.next ? '已设为下一首播放' : '已加入播放队列',
              ),
            ),
          );
        }
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('播放失败，请重试或选择其他音质')));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playing = ref.watch(
      musPlayProvider.select((s) => s.curSong?.id == entry.id && s.isPlaying),
    );
    final isFav = ref.watch(
      userProvider.select(
        (s) => s.containsFavorite(FavoriteKind.song, entry.id),
      ),
    );
    final payload = searchMap(entry.raw['payload']);
    final album = payload['album']?.toString();
    final subtitle = [
      entry.subtitle,
      if (album != null && album != entry.subtitle) album,
    ].where((s) => s.isNotEmpty).join(' · ');

    Future<void> share() async {
      final box = context.findRenderObject()! as RenderBox;
      try {
        await Share.share(
          [entry.name, entry.subtitle].where((s) => s.isNotEmpty).join(' - '),
          sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
        );
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('分享失败，请重试')));
        }
      }
    }

    Future<void> openMenu() => showAppMenu(
      context,
      title: entry.name,
      subtitle: entry.subtitle,
      artwork: SearchArtwork(entry: entry, kind: SearchKind.songs, size: 54),
      items: [
        AppMenuItem(
          label: '下一首播放',
          icon: Icons.playlist_add_rounded,
          onTap: () => _act(context, ref, _PlaybackAction.next),
        ),
        AppMenuItem(
          label: '播放 / 暂停',
          icon: playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
          onTap: () => _act(context, ref, _PlaybackAction.play),
        ),
        AppMenuItem(
          label: isFav ? '取消喜欢' : '添加至喜欢',
          icon: isFav ? Icons.favorite : Icons.favorite_outline,
          iconColor: isFav ? Colors.redAccent : null,
          onTap: () =>
              toggleUserFavorite(context, ref, FavoriteKind.song, entry.id),
        ),
        AppMenuItem(
          label: '收藏到歌单',
          icon: Icons.add_box_outlined,
          onTap: () => choosePlaylist(context, ref, entry.id),
        ),
        AppMenuItem(
          label: '加入播放队列',
          icon: Icons.queue_music_rounded,
          onTap: () => _act(context, ref, _PlaybackAction.append),
        ),
        const AppMenuItem(label: '下载', icon: Icons.download),
        const AppMenuItem(label: '评论', icon: Icons.comment),
        AppMenuItem(label: '分享', icon: Icons.share_outlined, onTap: share),
      ],
    );

    return AppMenuRegion(
      onOpen: openMenu,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        minTileHeight: 64,
        minVerticalPadding: 10,
        leading: SongCover(
          url: replaceSizeUrl(entry.image, size: 160),
          playing: playing,
        ),
        title: Text(
          entry.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: playing
              ? TextStyle(color: Theme.of(context).colorScheme.primary)
              : null,
        ),
        subtitle: subtitle.isEmpty
            ? null
            : Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
        onTap: () => _act(context, ref, _PlaybackAction.play),
        trailing: IconButton(
          tooltip: '歌曲操作',
          onPressed: openMenu,
          icon: const Icon(Icons.more_horiz),
        ),
      ),
    );
  }
}

class SearchCatalogTile extends StatelessWidget {
  const SearchCatalogTile({
    super.key,
    required this.entry,
    required this.kind,
    required this.onTap,
  });

  final SearchEntry entry;
  final SearchKind kind;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final subtitle = kind == SearchKind.artists
        ? [
            if (entry.musicCount != null) '${entry.musicCount} 首歌',
            if (entry.albumCount != null) '${entry.albumCount} 张专辑',
          ].join(' · ')
        : [
            entry.subtitle,
            if (entry.musicCount != null) '${entry.musicCount} 首歌',
          ].where((s) => s.isNotEmpty).join(' · ');
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: SearchArtwork(entry: entry, kind: kind),
      title: Text(entry.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: subtitle.isEmpty
          ? null
          : Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
