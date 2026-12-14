import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:transientmobile/extensions/assetsImage.dart';
import '../../api/index.dart';
import '../../extensions/customColors.dart';
import '../../router/routes.dart';
import '../../models/search_result.dart';
import '../../service/mine_repository.dart';
import '../../store/index.dart';
import '../../utils/NetImage.dart';
import 'mine_music_section.dart';

class MinePage extends ConsumerStatefulWidget {
  const MinePage({super.key});

  @override
  ConsumerState<MinePage> createState() => _MinePageState();
}

class _MinePageState extends ConsumerState<MinePage> {
  final _scrollController = ScrollController();
  final _titleOpacity = ValueNotifier<double>(0);
  final _profileNameKey = GlobalKey();
  final _appBarKey = GlobalKey();
  bool _updateScheduled = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_scheduleTitleUpdate);
  }

  void _scheduleTitleUpdate() {
    if (_updateScheduled) return;
    _updateScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _updateScheduled = false;
      if (!mounted) return;
      final nameBox = _profileNameKey.currentContext?.findRenderObject();
      final barBox = _appBarKey.currentContext?.findRenderObject();
      if (nameBox is! RenderBox ||
          barBox is! RenderBox ||
          !nameBox.hasSize ||
          !barBox.hasSize ||
          nameBox.size.height == 0) {
        return;
      }
      // Fade as the actual name passes behind the toolbar. Measuring the text
      // keeps this aligned with multiline bios, safe areas and text scaling.
      final nameTop = nameBox.localToGlobal(Offset.zero).dy;
      final barBottom = barBox.localToGlobal(Offset(0, barBox.size.height)).dy;
      final opacity =
          ((barBottom - nameTop) / nameBox.size.height).clamp(0.0, 1.0);
      if (_titleOpacity.value != opacity) _titleOpacity.value = opacity;
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _titleOpacity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _scheduleTitleUpdate();
    final user = ref.watch(userProvider);
    final loggedIn = user.isLogin;
    final colors = Theme.of(context).colorScheme;
    final avatar = loggedIn ? user.info.avatar?.trim() ?? '' : '';
    final name = user.info.nickname?.trim();
    final displayName = loggedIn
        ? (name?.isNotEmpty == true ? name! : user.info.username ?? '音乐爱好者')
        : '登录，开启你的音乐旅程';
    final bottom = MediaQuery.paddingOf(context).bottom;
    const likedQuery = (path: MineU.favorite, type: '1', page: 1);
    Widget fallback() => Image.asset('logo'.imgStr(), fit: BoxFit.cover);
    Widget avatarImage() => !loggedIn
        ? ColoredBox(
            color: colors.surfaceContainerHighest,
            child: Icon(Icons.person_rounded,
                color: colors.onSurfaceVariant, size: 40))
        : avatar.isEmpty
            ? fallback()
            : NetImage(
                url: avatar,
                fit: BoxFit.cover,
                cache: true,
                loadingWidget: (_, __) => fallback(),
                errorWidget: (_, __, ___) => fallback());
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
      appBar: AppBar(
        key: _appBarKey,
        leadingWidth: 56,
        centerTitle: true,
        flexibleSpace: ValueListenableBuilder<double>(
          valueListenable: _titleOpacity,
          builder: (context, opacity, _) => SizedBox.expand(
              child: ColoredBox(
                  key: const ValueKey('mine-title-background'),
                  color: context.bg.withValues(alpha: opacity))),
        ),
        title: ValueListenableBuilder<double>(
          valueListenable: _titleOpacity,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
                width: 30, height: 30, child: ClipOval(child: avatarImage())),
            const SizedBox(width: 10),
            Flexible(
                child: Text(displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w600))),
          ]),
          builder: (context, opacity, child) => ExcludeSemantics(
              excluding: opacity == 0,
              child: Opacity(
                  key: const ValueKey('mine-title-opacity'),
                  opacity: opacity,
                  child: child)),
        ),
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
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
                                  ? avatarImage()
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
                            width: 96,
                            height: 96,
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color:
                                        colors.onSurface.withValues(alpha: .2),
                                    width: 2)),
                            child: ClipOval(child: avatarImage())),
                        const SizedBox(height: 14),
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
