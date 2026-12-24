import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../store/index.dart';
import '../../widgets/app_menu.dart';
import 'favorite_actions.dart';
import 'song_cover.dart';

enum _PlaybackAction { play, next, append }

/// 只在事件回调里查找根菜单，不让歌曲行订阅菜单状态。
class SongMenu extends InheritedWidget {
  const SongMenu._({required this.open, required super.child});

  final Future<void> Function(MediaItem song) open;

  static SongMenu of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<SongMenu>()!;

  @override
  bool updateShouldNotify(SongMenu oldWidget) => open != oldWidget.open;
}

class SongMenuHost extends ConsumerStatefulWidget {
  const SongMenuHost({
    super.key,
    required this.navigatorKey,
    required this.child,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  ConsumerState<SongMenuHost> createState() => _SongMenuHostState();
}

class _SongMenuHostState extends ConsumerState<SongMenuHost> {
  Future<void>? _activeMenu;

  @override
  Widget build(BuildContext context) =>
      SongMenu._(open: _open, child: widget.child);

  Future<void> _open(MediaItem song) {
    final overlay = widget.navigatorKey.currentState?.overlay;
    if (overlay == null) return Future.value();
    // 弹层始终绑定根导航器，列表行滚出屏幕后仍可执行操作。
    return _activeMenu ??= _show(
      overlay.context,
      song,
    ).whenComplete(() => _activeMenu = null);
  }

  Future<void> _show(BuildContext context, MediaItem song) {
    final player = ref.read(musPlayProvider);
    final playing = player.curSong?.id == song.id && player.isPlaying;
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
      duration: song.duration,
      artwork: SongCover(url: song.artUri?.toString(), playing: false),
      items: [
        AppMenuItem(
          label: '下一首播放',
          icon: Icons.playlist_add_rounded,
          onTap: () => _act(context, ref, song, _PlaybackAction.next),
        ),
        AppMenuItem(
          label: '播放 / 暂停',
          icon: playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
          onTap: () => playSong(context, ref, song),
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
          onTap: () => _act(context, ref, song, _PlaybackAction.append),
        ),
        const AppMenuItem(label: '下载', icon: Icons.download),
        const AppMenuItem(label: '评论', icon: Icons.comment),
        AppMenuItem(label: '分享', icon: Icons.share_outlined, onTap: share),
      ],
    );
  }
}

Future<void> playSong(BuildContext context, WidgetRef ref, MediaItem song) =>
    _act(context, ref, song, _PlaybackAction.play);

Future<void> _act(
  BuildContext context,
  WidgetRef ref,
  MediaItem song,
  _PlaybackAction action,
) async {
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
