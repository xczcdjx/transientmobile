import 'dart:async';

import 'package:transientmobile/extensions/customColors.dart';
import 'package:transientmobile/models/comModels.dart';

import 'package:flutter/material.dart';
import '../../utils/NetImage.dart';
import '../../api/index.dart';
import '../../models/req/banner_entity.dart';

class BannerWidget extends StatefulWidget {
  const BannerWidget({super.key, this.onClick});

  final Function(BannerItem b)? onClick;

  @override
  State<BannerWidget> createState() => _BannerWidget();
}

class _BannerWidget extends State<BannerWidget> {
  final _http = Http();
  PageController p = PageController(viewportFraction: 0.98);
  List<BannerItem> bannerList = [];
  int _curIndex = 0;
  Timer? _timer;
  bool _loading = true;
  bool _isAnimating = false;

  Future<void> _fetchList() async {
    final response = await _http.safeGetJson<BaseRes<BannerEntity>>(
      HomeU.banner,
      fromJson: BaseRes.decoder(BannerEntity.fromJson),
    );
    if (!mounted) return;
    setState(() {
      _loading = false;
      bannerList = response.isSuc ? response.sucRes?.banners ?? [] : [];
    });
    _startTimer();
  }

  Future<void> _switchPage(int index) async {
    if (_isAnimating || !p.hasClients) return;
    // 处理相隔图较多时
    if ((index - _curIndex).abs() > 3) {
      p.jumpToPage(index);
      return;
    }
    setState(() {
      _isAnimating = true;
      _curIndex = index;
    });
    try {
      await p.animateToPage(
        index,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isAnimating = false;
          _curIndex = p.hasClients ? (p.page?.round() ?? index) : index;
        });
      }
    }
  }

  void _startTimer() {
    _timer?.cancel();
    if (bannerList.length < 2) return;
    _timer = Timer.periodic(const Duration(seconds: 3), (_) {
      _switchPage((_curIndex + 1) % bannerList.length);
    });
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void initState() {
    super.initState();
    _fetchList();
  }

  @override
  void dispose() {
    super.dispose();
    p.dispose();
    _stopTimer();
  }

  @override
  Widget build(BuildContext context) {
    final len = bannerList.length;
    if (_loading) {
      return const SizedBox(
        height: 200,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return bannerList.isEmpty
        ? const SizedBox.shrink()
        : Stack(
            children: [
              Container(
                  height: 200, // 固定高度
                  child: Listener(
                    onPointerDown: (_) => _stopTimer(),
                    onPointerUp: (_) => _startTimer(),
                    onPointerCancel: (_) => _startTimer(),
                    child: PageView.builder(
                      itemCount: len,
                      controller: p,
                      onPageChanged: (i) {
                        if (_isAnimating) return;
                        setState(() {
                          _curIndex = i;
                        });
                      },
                      itemBuilder: (context, index) {
                        final item = bannerList[index];
                        return GestureDetector(
                          onTap: () {
                            widget.onClick?.call(item);
                          },
                          child: Padding(
                            padding: const EdgeInsets.only(right: 15),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  // 图片
                                  if (item.imgUrl != null)
                                    NetImage(
                                      url: item.imgUrl!,
                                      cache: true,
                                      fit: BoxFit.cover,
                                    ),
                                  // 底部文字遮罩
                                  Positioned(
                                    bottom: 0,
                                    left: 0,
                                    right: 0,
                                    child: Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [
                                            Colors.black.withOpacity(0.7),
                                            Colors.transparent,
                                          ],
                                          begin: Alignment.bottomCenter,
                                          end: Alignment.topCenter,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                      bottom: 20,
                                      left: 0,
                                      right: 0,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10.0),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.center,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              item.title ?? "",
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                fontSize: 20,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.white,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              item.subTitle ?? "",
                                              style: const TextStyle(
                                                fontSize: 14,
                                                color: Colors.white70,
                                              ),
                                              maxLines: 3,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ),
                                      ))
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  )),
              Positioned(
                left: 0,
                right: 0,
                bottom: 10,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(len, (i) {
                    return GestureDetector(
                      onTap: () => _switchPage(i),
                      child: Container(
                        width: 10,
                        height: 10,
                        margin: EdgeInsets.symmetric(horizontal: 2.5),
                        decoration: BoxDecoration(
                          color: _curIndex == i ? context.pc : context.bg,
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ],
          );
  }
}
