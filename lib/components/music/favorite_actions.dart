import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../api/index.dart';
import '../../router/routes.dart';
import '../../service/mine_repository.dart';
import '../../store/index.dart';
import '../../widgets/app_menu.dart';
import 'song_cover.dart';

bool requireLogin(BuildContext context, WidgetRef ref) {
  if (ref.read(userProvider).isLogin) return true;
  final router = GoRouter.maybeOf(context);
  if (router != null) {
    router.push(Routes.login);
  } else {
    _notify(context, '请先登录');
  }
  return false;
}

void _notify(BuildContext context, String message, {IconData? icon}) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: Duration(seconds: icon == null ? 4 : 2),
        content: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 19,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 10),
            ],
            Flexible(child: Text(message, textAlign: TextAlign.center)),
          ],
        ),
      ),
    );
}

Future<void> toggleUserFavorite(
  BuildContext context,
  WidgetRef ref,
  FavoriteKind kind,
  String id,
) async {
  if (!requireLogin(context, ref)) return;
  try {
    final active = await ref
        .read(userProvider.notifier)
        .toggleFavorite(kind, id);
    if (!context.mounted || active == null) return;
    _notify(
      context,
      switch (kind) {
        FavoriteKind.song => active ? '已添加至喜欢' : '已取消喜欢',
        FavoriteKind.singer => active ? '已关注歌手' : '已取消关注',
        FavoriteKind.playlist => active ? '已收藏歌单' : '已取消收藏',
      },
      icon: kind == FavoriteKind.song && active
          ? Icons.favorite_rounded
          : Icons.check_circle_outline_rounded,
    );
  } on ApiRequestException catch (e) {
    if (context.mounted) _notify(context, e.message);
  }
}

Future<void> choosePlaylist(
  BuildContext context,
  WidgetRef ref,
  String songId,
) async {
  if (!requireLogin(context, ref)) return;
  final id = int.tryParse(songId);
  if (id == null || id <= 0) return _notify(context, '歌曲 ID 无效');
  final session = ref.read(userProvider).token;
  bool current() => ref.read(userProvider).token == session;
  final repository = ref.read(mineRepositoryProvider);
  try {
    final lists = await repository.playlistChoices(
      id,
      () => context.mounted && current(),
    );
    if (!context.mounted || !current()) return;
    if (lists.isEmpty) return _notify(context, '请先创建歌单');
    Future<void> add(int listId) async {
      if (!context.mounted || !current()) return;
      try {
        await repository.addSong(listId, id);
        if (!context.mounted || !current()) return;
        ref.invalidate(minePageProvider);
        _notify(context, '已收藏到歌单', icon: Icons.check_circle_outline_rounded);
      } catch (e) {
        if (context.mounted && current()) {
          _notify(context, e is ApiRequestException ? e.message : '收藏失败，请重试');
        }
      }
    }

    await showAppMenu(
      context,
      title: '收藏到歌单',
      maxHeight: MediaQuery.sizeOf(context).height * .82,
      items: [
        for (final list in lists)
          _playlistItem(context, list, () => add(list.id)),
      ],
    );
  } catch (e) {
    if (context.mounted && current()) {
      _notify(context, e is ApiRequestException ? e.message : '加载歌单失败，请重试');
    }
  }
}

AppMenuItem _playlistItem(
  BuildContext context,
  PlaylistChoice list,
  VoidCallback add,
) {
  final colors = Theme.of(context).colorScheme;
  final private = list.isPrivate;
  final muted = colors.onSurfaceVariant;
  return AppMenuItem(
    label: list.name,
    leading: list.image?.isNotEmpty == true
        ? SongCover(url: list.image, playing: false)
        : Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: colors.primary.withValues(alpha: .12),
            ),
            child: Icon(Icons.queue_music_rounded, color: colors.primary),
          ),
    subtitle: Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        children: [
          if (list.count != null)
            Text(
              '${list.count} 首歌曲',
              style: TextStyle(color: muted, fontSize: 12),
            ),
          if (private != null)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  private ? Icons.lock_outline_rounded : Icons.public_rounded,
                  size: 13,
                  color: muted,
                ),
                const SizedBox(width: 3),
                Text(
                  private ? '私密' : '公开',
                  style: TextStyle(color: muted, fontSize: 12),
                ),
              ],
            ),
        ],
      ),
    ),
    trailing: list.included
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.check_rounded, color: colors.primary, size: 17),
              const SizedBox(width: 3),
              Text(
                '已添加',
                style: TextStyle(color: colors.primary, fontSize: 12),
              ),
            ],
          )
        : Icon(Icons.add_rounded, color: colors.primary, size: 22),
    onTap: list.included ? null : add,
  );
}
