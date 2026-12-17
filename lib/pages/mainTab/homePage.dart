import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:transientmobile/components/common/bannerCom.dart';
import 'package:transientmobile/components/common/comWidget.dart';
import 'package:transientmobile/router/RouterParams.dart';
import 'package:transientmobile/store/index.dart';
import '../../components/common/user_avatar.dart';
import '../../router/routes.dart';
import '../../components/common/scroll_fade_app_bar.dart';
import '../../extensions/customColors.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage(
      {super.key,
      this.toolbarHeight = 48,
      this.bannerTopGap = 0,
      this.switchPage})
      : assert(bannerTopGap >= 0);
  final ValueChanged<int>? switchPage;
  final double toolbarHeight;
  final double bannerTopGap;

  @override
  ConsumerState<HomePage> createState() => _HomePage();
}

class _HomePage extends ConsumerState<HomePage> {
  final _scrollController = ScrollController();
  static const _fadeStart = 24.0;
  static const _fadeDistance = 56.0;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    final info = user.info;
    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.transparent,
      appBar: ScrollFadeAppBar(
        controller: _scrollController,
        toolbarHeight: widget.toolbarHeight,
        startOffset: _fadeStart,
        fadeDistance: _fadeDistance,
        title: const Text('Transient'),
        afterTitle: Text.rich(TextSpan(children: [
          TextSpan(
              text: "晚上好",
              children: [
                if (info.nickname != null) const TextSpan(text: ","),
                TextSpan(text: info.nickname)
              ],
              style: const TextStyle(fontSize: 15))
        ])),
        backgroundColor: context.bg,
        automaticallyImplyLeading: false,
        leadingWidth: 120,
        afterLeading: const Padding(
          padding: EdgeInsets.only(left: 20),
          child: Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(fit: BoxFit.scaleDown, child: Text('Transient')),
          ),
        ),
        actions: [
          UserAvatar(
            url: info.avatar,
            size: 25,
            onTap: () {
              if (user.isLogin) {
                widget.switchPage?.call(3);
              } else {
                context.push(Routes.login);
              }
            },
          ),
          Blank(
            w: 10,
          )
        ],
      ),
      body: LayoutBuilder(builder: (context, constraints) {
        final padding = MediaQuery.paddingOf(context);
        return SingleChildScrollView(
            controller: _scrollController,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                  minHeight:
                      constraints.maxHeight + _fadeStart + _fadeDistance),
              child: Padding(
                padding: EdgeInsets.fromLTRB(24,
                    padding.top + widget.bannerTopGap, 24, 28 + padding.bottom),
                child: Container(
                  // constraints: const BoxConstraints(maxWidth: 900),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        /*Text('你的音乐空间',
                        style: TextStyle(
                            color: colors.primary,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 12),
                    Text('让喜欢的旋律，\n陪你片刻。',
                        style: Theme.of(context)
                            .textTheme
                            .headlineLarge
                            ?.copyWith(
                                fontWeight: FontWeight.w700, height: 1.3)),*/
                        /*const SizedBox(height: 28),
                    Card(
                        child: InkWell(
                      borderRadius: BorderRadius.circular(24),
                      onTap: () => context.push(Routes.lastUpload),
                      child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                      color: colors.primary
                                          .withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(18)),
                                  child: Icon(Icons.library_music_outlined,
                                      color: colors.primary, size: 30)),
                              const SizedBox(height: 28),
                              Text('最近上传',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleLarge
                                      ?.copyWith(fontWeight: FontWeight.w600)),
                              const SizedBox(height: 8),
                              Text('浏览新加入的歌曲，找到下一首喜欢。',
                                  style: TextStyle(
                                      color: colors.onSurfaceVariant,
                                      height: 1.6)),
                              const SizedBox(height: 20),
                              Row(children: [
                                Text('探索音乐',
                                    style: TextStyle(
                                        color: colors.primary,
                                        fontWeight: FontWeight.w600)),
                                const Spacer(),
                                Icon(Icons.arrow_forward_rounded,
                                    color: colors.primary)
                              ]),
                            ],
                          )),
                    )),
                    const SizedBox(height: 24),
                    Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.headphones_outlined,
                              color: colors.onSurfaceVariant, size: 20),
                          const SizedBox(width: 12),
                          Expanded(
                              child: Text('选择歌曲后，可随时通过底部播放器继续收听。',
                                  style: TextStyle(
                                      color: colors.onSurfaceVariant,
                                      height: 1.6))),
                        ]),*/
                        BannerWidget(),
                        Text(
                          'hello'.tr(),
                        ),
                        const Text(
                          '事必专任，乃可责成，力无他分，乃可就绪',
                        ),
                        TextButton(
                            onPressed: () {
                              context.push(Routes.login);
                            },
                            child: const Text("Login")),
                        TextButton(
                            onPressed: () {
                              context.pushWithQuery(Routes.linkWebview, {
                                "link": "https://transient.cloud",
                                "title": "Transient"
                              });
                            },
                            child: const Text("Webview Test")),
                        Container(
                          height: 1000,
                        )
                      ]),
                ),
              ),
            ));
      }),
    );
  }
}
