import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../components/common/user_avatar.dart';
import '../../components/common/scroll_fade_app_bar.dart';
import '../../api/index.dart';
import '../../extensions/customColors.dart';
import '../../router/routes.dart';
import '../../models/search_result.dart';
import '../../service/mine_repository.dart';
import '../../store/index.dart';
import 'mine_music_section.dart';

class MinePage extends ConsumerStatefulWidget {
  const MinePage({super.key});

  @override
  ConsumerState<MinePage> createState() => _MinePageState();
}

class _MinePageState extends ConsumerState<MinePage> {
  final _scrollController = ScrollController();
  final _profileNameKey = GlobalKey();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    final loggedIn = user.isLogin;
    final colors = Theme.of(context).colorScheme;
    final avatar = loggedIn ? user.info.avatar : null;
    final name = user.info.nickname?.trim();
    final displayName = loggedIn
        ? (name?.isNotEmpty == true ? name! : user.info.username ?? '音乐爱好者')
        : '登录，开启你的音乐旅程';
    final bottom = MediaQuery.paddingOf(context).bottom;
    const likedQuery = (path: MineU.favorite, type: '1', page: 1);
    Widget profileAvatar(double size) => UserAvatar(
        url: avatar,
        size: size,
        fallback: loggedIn
            ? null
            : Icon(Icons.person_rounded,
                color: colors.onSurfaceVariant,
                size: size < 40 ? size * .65 : 40));

    Future<void> refresh() async {
      ref.invalidate(minePageProvider);
      if (loggedIn) {
        try {
          await ref.read(userProvider.notifier).info(true);
        } catch (_) {
          // Library requests show their own retry state.
        }
        await ref
            .read(minePageProvider(likedQuery).future)
            .catchError((_) => const SearchResultsPage(records: [], total: 0));
      }
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: ScrollFadeAppBar(
        controller: _scrollController,
        anchorKey: _profileNameKey,
        backgroundColor: context.bg,
        afterTitle: Row(mainAxisSize: MainAxisSize.min, children: [
          profileAvatar(30),
          const SizedBox(width: 10),
          Flexible(
              child: Text(displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w600))),
        ]),
        automaticallyImplyLeading: false,
        leading: Row(
          children: [
            IconButton(onPressed: () {}, icon: const Icon(Icons.menu))
          ],
        ),
        actions: [
          IconButton(
              tooltip: '设置',
              onPressed: () => context.push(Routes.settingList),
              icon: const Icon(Icons.settings_outlined)),
          const SizedBox(width: 8)
        ],
      ),
      body: RefreshIndicator(
        onRefresh: refresh,
        child: SingleChildScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.only(
              bottom: (bottom - 30).clamp(0.0, double.infinity)),
          child: Column(children: [
            SizedBox(
                height: 265 +
                    (!loggedIn ? 20 : 0) +
                    MediaQuery.paddingOf(context).top,
                child: Stack(children: [
                  Positioned.fill(
                      child: ClipRect(
                          child: ImageFiltered(
                              imageFilter: ImageFilter.blur(
                                  sigmaX: 60,
                                  sigmaY: 60,
                                  tileMode: TileMode.clamp),
                              child: loggedIn
                                  ? UserAvatar.background(url: avatar)
                                  : ColoredBox(
                                      color: colors.surfaceContainerHighest)))),
                  Positioned.fill(
                      child: DecoratedBox(
                          decoration: BoxDecoration(
                              gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                        context.bg.withValues(alpha: .35),
                        context.bg.withValues(alpha: .7),
                        context.bg
                      ])))),
                  Positioned(
                      left: 24,
                      right: 24,
                      bottom: 30,
                      child: Column(children: [
                        Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color:
                                        colors.onSurface.withValues(alpha: .2),
                                    width: 2)),
                            child: profileAvatar(86)),
                        const SizedBox(height: 5),
                        Text(displayName,
                            key: _profileNameKey,
                            textAlign: TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        Text(
                            loggedIn &&
                                    user.info.desc?.trim().isNotEmpty == true
                                ? user.info.desc!.trim()
                                : loggedIn
                                    ? '让喜欢的音乐，陪伴每一天'
                                    : '登录后同步喜欢的歌曲和专属歌单',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: colors.onSurfaceVariant)),
                        if (!loggedIn)
                          Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: FilledButton(
                                  onPressed: () => context.push(Routes.login),
                                  child: const Text('立即登录'))),
                      ])),
                ])),
            MineMusicSection(
                key: ValueKey('music-${user.info.id}-${user.token}'),
                loggedIn: loggedIn),
          ]),
        ),
      ),
    );
  }
}
