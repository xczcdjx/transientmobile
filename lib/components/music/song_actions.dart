import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../store/index.dart';
import '../../widgets/app_menu.dart';
import 'favorite_actions.dart';
import 'song_cover.dart';

enum _PlaybackAction { play, next, append }

class SongActions {
  const SongActions(this.context, this.ref, this.song);

  final BuildContext context;
  final WidgetRef ref;
  final MediaItem song;

  Future<void> play() => _act(_PlaybackAction.play);

  Future<void> _act(_PlaybackAction action) async {
    final actions = ref.read(musPlayProvider.notifier);
    try {
      if (action == _PlaybackAction.play) {
        await actions.addMusOne(song);
        return;
      }
      final queue = ref.read(musPlayProvider);
      final String message;
      if (action == _PlaybackAction.next) {
        if (queue.playNextIds.contains(song.id)) {
          message = '已在待播列表中';
        } else {
          await actions.playNext(song);
          message = queue.playNextIds.isEmpty
              ? '已设为下一首播放'
              : '已排在待播第 ${queue.playNextIds.length + 1} 首';
        }
      } else if (queue.playList.any((s) => s.id == song.id)) {
        message = '歌曲已在播放队列中';
      } else {
        actions.append([song]);
        message = '已加入播放队列';
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('播放失败，请重试或选择其他音质')));
      }
    }
  }

  Future<void> openMenu() {
    final playing =
        ref.read(musPlayProvider).curSong?.id == song.id &&
        ref.read(musPlayProvider).isPlaying;
    final isFav = ref
        .read(userProvider)
        .containsFavorite(FavoriteKind.song, song.id);
    Future<void> share() async {
      final box = context.findRenderObject()! as RenderBox;
      try {
        await Share.share(
          [
            song.title,
            song.artist ?? '',
          ].where((s) => s.isNotEmpty).join(' - '),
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

    return showAppMenu(
      context,
      title: song.title,
      subtitle: song.artist ?? '',
      artwork: SongCover(url: song.artUri?.toString(), playing: false),
      items: [
        AppMenuItem(
          label: '下一首播放',
          icon: Icons.playlist_add_rounded,
          onTap: () => _act(_PlaybackAction.next),
        ),
        AppMenuItem(
          label: '播放 / 暂停',
          icon: playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
          onTap: play,
        ),
        AppMenuItem(
          label: isFav ? '取消喜欢' : '添加至喜欢',
          icon: isFav ? Icons.favorite : Icons.favorite_outline,
          iconColor: isFav ? Colors.redAccent : null,
          onTap: () =>
              toggleUserFavorite(context, ref, FavoriteKind.song, song.id),
        ),
        AppMenuItem(
          label: '收藏到歌单',
          icon: Icons.add_box_outlined,
          onTap: () => choosePlaylist(context, ref, song.id),
        ),
        AppMenuItem(
          label: '加入播放队列',
          icon: Icons.queue_music_rounded,
          onTap: () => _act(_PlaybackAction.append),
        ),
        const AppMenuItem(label: '下载', icon: Icons.download),
        const AppMenuItem(label: '评论', icon: Icons.comment),
        AppMenuItem(label: '分享', icon: Icons.share_outlined, onTap: share),
      ],
    );
  }
}
