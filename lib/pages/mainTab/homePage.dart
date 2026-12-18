import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:transientmobile/components/common/bannerCom.dart';
import 'package:transientmobile/components/common/comWidget.dart';
import 'package:transientmobile/models/req/user_entity.dart';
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

  Widget _merryTxt(UserEntity info) {
    return Text.rich(TextSpan(children: [
      TextSpan(
          text: "晚上好",
          children: [
            if (info.nickname != null) const TextSpan(text: ","),
            TextSpan(text: info.nickname)
          ],
          style: const TextStyle(fontSize: 15))
    ]));
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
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
        afterTitle: _merryTxt(info),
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
                padding: EdgeInsets.fromLTRB(12,
                    padding.top + widget.bannerTopGap, 12, 28 + padding.bottom),
                child: Container(
                  // constraints: const BoxConstraints(maxWidth: 900),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.headphones_outlined,
                                  color: colors.onSurfaceVariant, size: 20),
                              const SizedBox(width: 12),
                              Row(
                                children: [
                                  Text(
                                    '让好音乐，陪你每一天。',
                                  ),
                                  _merryTxt(info)
                                ],
                              ),
                            ]),
                        Blank(
                          h: 10,
                        ),
                        BannerWidget(),
                      ]),
                ),
              ),
            ));
      }),
    );
  }
}
