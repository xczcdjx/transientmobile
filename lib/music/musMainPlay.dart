import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:transientmobile/extensions/assetsImage.dart';
import 'package:transientmobile/extensions/customColors.dart';
import 'package:transientmobile/music/musLyricScreen.dart';
import 'package:transientmobile/music/tableMusScreen.dart';

import '../hooks/useStore.dart';
import '../components/music/player_screen_transition.dart';
import '../store/index.dart';
import '../utils/NetImage.dart';
import '../utils/getDevice.dart';
import 'musScreen.dart';
import 'immersive_player_screen.dart';
// music 主控 Drawer
class MusMainPlay extends ConsumerStatefulWidget {
  /// ✅ 不再要 AnimationController；改成监听可见性
  final ValueListenable<bool> visibleListenable;
  final VoidCallback onClose;

  const MusMainPlay({
    super.key,
    required this.visibleListenable,
    required this.onClose,
  });

  @override
  ConsumerState<MusMainPlay> createState() => _MusMainPlayState();
}

class _MusMainPlayState extends ConsumerState<MusMainPlay> {
  final PageController _pageController = PageController(viewportFraction: 1);
  int _currentIndex = 0;
  late List<Widget> playViews;
  void onSkip([int index = 1,int milliseconds=200]) {
    if (!_pageController.hasClients) return;
    _pageController.animateToPage(
      index,
      duration: Duration(milliseconds:milliseconds),
      curve: Curves.easeInOut,
    );
  }
  @override
  void initState() {
    // TODO: implement initState
    super.initState();
    // print("1111");
    playViews = [
      MusScreen(
        onImageTap: () {
          onSkip(1,1);
        },
      ),
      MusLyricScreen(),
      // MusLyricScreen()
    ];
    // ✅ 监听 visibleListenable 的变化
    widget.visibleListenable.addListener(_onVisibleChanged);
  }
  void _onVisibleChanged() {
    if (widget.visibleListenable.value == false) {
      // 当关闭时，自动切回第 0 页
     onSkip(0,1);
    }
  }
/*  @override
  void didUpdateWidget(covariant MusMainPlay oldWidget) {
    // TODO: implement didUpdateWidget
    super.didUpdateWidget(oldWidget);
    // ✅ 如果父组件替换了新的 ValueListenable，需要重新监听
    if (oldWidget.visibleListenable != widget.visibleListenable) {
      oldWidget.visibleListenable.removeListener(_onVisibleChanged);
      widget.visibleListenable.addListener(_onVisibleChanged);
    }
  }*/
  @override
  void dispose() {
    widget.visibleListenable.removeListener(_onVisibleChanged);
    _pageController.dispose();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) {
    final isTab = isTabletAll(context);
    final musPStore = useSelector(ref, musPlayProvider, (s) => s);
    ref.watch(musProvider.select((s) => s.lyric));
    // final lines = ref.watch(musProvider.notifier).lines;
/*    List<Widget> playViews =  [
      MusScreen(),
      LyricScreen(lines: lines,),
    ];*/
    final coverUrl = musPStore.curSong?.artUri?.toString().trim() ?? '';
    final fallbackBackground = Image.asset(
      'logo'.imgStr(),
      width: double.infinity,
      height: double.infinity,
      fit: BoxFit.cover,
    );
    // ✅ 用 ValueListenableBuilder 拿到可见状态，驱动显隐动画
    return PlayerScreenTransition(
      destination: (_) => const ImmersivePlayerScreen(),
      builder: (context, openImmersive) => ValueListenableBuilder<bool>(
      valueListenable: widget.visibleListenable,
      builder: (context, visible, _) {
        // 统一动画参数
        const dur = Duration(milliseconds: 300);
        const curve = Curves.easeOutCubic;

        return AnimatedOpacity(
          duration: dur,
          curve: curve,
          opacity: visible ? 1 : 0,
          // 不可见时禁用点击/手势穿透
          child: IgnorePointer(
            ignoring: !visible,
            child: GestureDetector(
              onTap: widget.onClose, // 点击背景关闭
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ColoredBox(color: context.bg),
                  ),
                  // 背景模糊图
                  Positioned.fill(
                    child: ClipRect(
                      child: ImageFiltered(
                        imageFilter: ImageFilter.blur(
                          sigmaX: 100,
                          sigmaY: 100,
                          tileMode: TileMode.clamp,
                        ),
                        child: coverUrl.isEmpty
                            ? fallbackBackground
                            : NetImage(
                                url: coverUrl,
                                height: MediaQuery.of(context).size.height,
                                width: MediaQuery.of(context).size.width,
                                fit: BoxFit.cover,
                                cache: true,
                                loadingWidget: (_, __) => fallbackBackground,
                                errorWidget: (_, __, ___) => fallbackBackground,
                              ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            context.bg.withOpacity(0.15),
                            context.bg.withOpacity(0.35),
                            context.bg.withOpacity(0.95),
                          ],
                          stops: const [0.0, 0.45, 1.0],
                        ),
                      ),
                    ),
                  ),

                  // ✅ 底部抽屉位移动画（由 visible 控制）
                  AnimatedSlide(
                    duration: dur,
                    curve: curve,
                    offset: visible ? Offset.zero : const Offset(0, 1),
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: GestureDetector(
                        onTap: () {}, // 阻止事件穿透到背景
                        child: Scaffold(
                          backgroundColor: Colors.transparent,
                          appBar: AppBar(
                            automaticallyImplyLeading: false,
                            backgroundColor: Colors.transparent,
                            elevation: 0,
                            scrolledUnderElevation: 0,
                            // 关键：滚动下不抬起
                            surfaceTintColor: Colors.transparent,
                            // 关键：取消着色
                            shadowColor: Colors.transparent,
                            // 保险：不要阴影
                            title: isTab
                                ? Center(
                                    child: Text(musPStore.curSong?.title ?? ""))
                                : Padding(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 12),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: List.generate(
                                        playViews.length,
                                        (index) {
                                          final isActive =
                                              index == _currentIndex;
                                          return GestureDetector(
                                            onTap: () => onSkip(index),
                                            child: AnimatedContainer(
                                              duration: const Duration(
                                                  milliseconds: 300),
                                              margin:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 4),
                                              height: 8,
                                              width: isActive ? 20 : 8,
                                              decoration: BoxDecoration(
                                                color: isActive
                                                    ? Theme.of(context)
                                                        .colorScheme
                                                        .primary
                                                    : Colors.grey.shade400,
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                            leading: IconButton(
                              onPressed: widget.onClose,
                              icon: const Icon(Icons.keyboard_arrow_down),
                            ),
                            actions: [
                              IconButton(
                                tooltip: '沉浸播放',
                                onPressed: openImmersive,
                                icon: const Icon(Icons.stay_current_landscape_rounded),
                              ),
                              IconButton(
                                onPressed: () {
                                  // TODO: 分享逻辑
                                },
                                icon: const Icon(Icons.share),
                              ),
                            ],
                          ),
                          body: isTab
                              ? TableMusScreen()
                              : Column(
                                  children: [
                                    Expanded(
                                      child: PageView.builder(
                                        controller: _pageController,
                                        itemCount: playViews.length,
                                        onPageChanged: (index) {
                                          setState(() => _currentIndex = index);
                                        },
                                        itemBuilder: (context, index) =>
                                            playViews[index],
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
      ),
    );
  }
}
