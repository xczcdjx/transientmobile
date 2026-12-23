import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:transientmobile/components/common/bannerCom.dart';
import 'package:transientmobile/components/common/comWidget.dart';
import 'package:transientmobile/components/common/music/musCardCom.dart';
import 'package:transientmobile/hooks/useStore.dart';
import 'package:transientmobile/models/comModels.dart';
import 'package:transientmobile/models/music/home_mus_list_entity.dart';
import 'package:transientmobile/models/req/recent_up_entity.dart';
import 'package:transientmobile/models/req/user_entity.dart';
import 'package:transientmobile/store/index.dart';
import 'package:transientmobile/utils/reqUrl.dart';
import 'package:transientmobile/utils/singer_names.dart';
import '../../api/index.dart';
import '../../models/search_result.dart';
import '../../service/recent_play.dart';
import '../../components/common/user_avatar.dart';
import '../../components/music/play_all.dart';
import '../../router/routes.dart';
import '../../components/common/scroll_fade_app_bar.dart';
import '../../extensions/customColors.dart';
import '../../extensions/greeting.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({
    super.key,
    this.toolbarHeight = 48,
    this.bannerTopGap = 0,
    this.switchPage,
  }) : assert(bannerTopGap >= 0);
  final ValueChanged<int>? switchPage;
  final double toolbarHeight;
  final double bannerTopGap;

  @override
  ConsumerState<HomePage> createState() => _HomePage();
}

class _HomePage extends ConsumerState<HomePage> {
  final _scrollController = ScrollController();
  Timer? _greetingTimer;
  late final AppLifecycleListener _lifecycle;
  late String _greeting;
  static const _fadeStart = 24.0;
  static const _fadeDistance = 56.0;
  final http = Http();
  AsyncValue<PageRes<List<RecentUpEntity>>> _uploads = const AsyncLoading();
  AsyncValue<PageRes<List<HomeMusListEntity>>> _official = const AsyncLoading();
  AsyncValue<PageRes<List<HomeMusListEntity>>> _recommended =
      const AsyncLoading();
  int get _total => _uploads.valueOrNull?.total ?? 0;

  @override
  void dispose() {
    _lifecycle.dispose();
    _greetingTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _updateGreeting();
    _lifecycle = AppLifecycleListener(onResume: _refreshGreeting);
    _fetchUploadList();
    _fetchRecList();
    _fetchAdList();
  }

  void _refreshGreeting() => setState(_updateGreeting);

  void _updateGreeting() {
    final now = DateTime.now();
    final greeting = now.greeting;
    _greeting = greeting.text;
    _greetingTimer?.cancel();
    _greetingTimer = Timer(
      greeting.nextChange.difference(now),
      _refreshGreeting,
    );
  }

  Widget _merryTxt(UserEntity info) {
    final nickname = info.nickname?.trim() ?? '';
    return Text(
      nickname.isEmpty ? _greeting : '$_greeting，$nickname',
      style: const TextStyle(fontSize: 15),
    );
  }

  Future<void> _fetchCards<T>(
    String url,
    T Function(Map<String, dynamic>) decode,
    void Function(AsyncValue<PageRes<List<T>>>) update,
  ) async {
    final result = await AsyncValue.guard(
      () => http
          .safeGetJson(url, fromJson: BaseRes.decoder(PageRes.decoder(decode)))
          .unwrap(),
    );
    if (mounted) setState(() => update(result));
  }

  Future<void> _fetchUploadList() {
    if (_uploads.hasError) setState(() => _uploads = const AsyncLoading());
    return _fetchCards(
      HomeU.recentUp,
      RecentUpEntity.fromJson,
      (result) => _uploads = result,
    );
  }

  Future<void> _fetchRecList() {
    if (_recommended.hasError) {
      setState(() => _recommended = const AsyncLoading());
    }
    return _fetchCards(
      HomeU.exqMusListUp,
      HomeMusListEntity.fromJson,
      (result) => _recommended = result,
    );
  }

  Future<void> _fetchAdList() {
    if (_official.hasError) setState(() => _official = const AsyncLoading());
    return _fetchCards(
      HomeU.adMusListUp,
      HomeMusListEntity.fromJson,
      (result) => _official = result,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final user = ref.watch(userProvider);
    final musS = useSelector(ref, musPlayProvider, (s) => s);
    final info = user.info;
    final history = ref.watch(recentPlayProvider);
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
          Blank(w: 10),
        ],
      ),
      body: Builder(
        builder: (context) {
          final padding = MediaQuery.paddingOf(context);
          return SingleChildScrollView(
            controller: _scrollController,
            padding: EdgeInsets.fromLTRB(
              12,
              padding.top + widget.bannerTopGap,
              12,
              28 + padding.bottom,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.headphones_outlined,
                      color: colors.onSurfaceVariant,
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Row(children: [Text('让好音乐，陪你每一天。'), _merryTxt(info)]),
                  ],
                ),
                Blank(h: 10),
                const BannerWidget(),
                Blank(h: 10),
                MusCardCom(
                  header: MusCardTit(tit: "官方歌单", titClick: () {

                  }),
                  content: MusCardList<HomeMusListEntity>(
                    items: _official.valueOrNull?.records ?? const [],
                    loading: _official.isLoading,
                    isError: _official.hasError,
                    emptyText: '暂无官方歌单',
                    errorText: '官方歌单加载失败，点击重试',
                    onRetry: _fetchAdList,
                    onClick: (v,i){
                      context.push("${Routes.playlistDetail}/${v.id}");
                    },
                    cardBuilder: (item) => MusCardListCls(
                      id: item.id.toString(),
                      tit: item.name!,
                      img: item.imgUrl,
                      subTit: item.desc,
                    ),
                  ),
                ),
                MusCardCom(
                  header: MusCardTit(tit: "推荐歌单", titClick: () {}),
                  content: MusCardList<HomeMusListEntity>(
                    items: _recommended.valueOrNull?.records ?? const [],
                    loading: _recommended.isLoading,
                    isError: _recommended.hasError,
                    emptyText: '暂无推荐歌单',
                    errorText: '推荐歌单加载失败，点击重试',
                    onRetry: _fetchRecList,
                    onClick: (v,i){
                      context.push("${Routes.playlistDetail}/${v.id}");
                    },
                    cardBuilder: (item) => MusCardListCls(
                      id: item.id.toString(),
                      tit: item.name!,
                      img: item.imgUrl,
                      subTit: item.desc,
                    ),
                  ),
                ),
                MusCardCom(
                  header: MusCardTit(
                    tit: "最近上传",
                    subTit: " ($_total)首",
                    trailTxt: "Play All",
                    titClick: () {
                      widget.switchPage?.call(2);
                    },
                    trailClick: () {
                      playAllSongs(
                        context,
                        ref,
                        url: HomeU.recentUp,
                        total: _total,
                      );
                    },
                  ),
                  content: MusCardList<RecentUpEntity>(
                    items: _uploads.valueOrNull?.records ?? const [],
                    loading: _uploads.isLoading,
                    isError: _uploads.hasError,
                    emptyText: '暂无上传记录',
                    errorText: '最近上传加载失败，点击重试',
                    onRetry: _fetchUploadList,
                    playId: musS.curSong?.id,
                    isPlaying: musS.isPlaying,
                    cardBuilder: (item) => MusCardListCls(
                      id: item.id.toString(),
                      tit: item.name,
                      img: item.imgUrl ?? item.payload?.imgUrl,
                      subTit: item.payload.singerNames,
                    ),
                    onClick: (item, index) {
                      final cover = scaleSizeUrlEmpty(
                        item.imgUrl ?? item.payload?.imgUrl,
                      );
                      useDispatch(ref, musPlayProvider).addMusOne(
                        MediaItem(
                          id: item.id.toString(),
                          title: item.name,
                          album: item.payload?.album,
                          artist: item.payload.singerNames,
                          duration: Duration(seconds: item.duration),
                          artUri: cover == null ? null : Uri.tryParse(cover),
                          extras: <String, dynamic>{
                            'albumId': '',
                            'singers': [],
                          },
                        ),
                      );
                    },
                  ),
                ),
                MusCardCom(
                  header: MusCardTit(
                    tit: "最近播放",
                    subTit: " (${history.total})首",
                    disableTrailBtn: history.total == 0,
                    trailTxt: history.loadingQueue ? "加载中…" : "Play All",
                    trailClick: history.canPlayAll
                        ? () => history.playAll(history.total)
                        : null,
                    titClick: () => context.push(Routes.recentPlay),
                  ),
                  content: MusCardList<SearchEntry>(
                    loading: history.loading,
                    isError: history.failed,
                    emptyText: '暂无播放记录',
                    errorText: '同步失败，点击重试',
                    onRetry: history.refresh,
                    items: history.items.take(10).toList(),
                    playId: musS.curSong?.id,
                    isPlaying: musS.isPlaying,
                    cardBuilder: (song) => MusCardListCls(
                      id: song.id,
                      tit: song.name,
                      img: song.image,
                      subTit: song.subtitle,
                    ),
                    onClick: (song, _) => ref
                        .read(musPlayProvider.notifier)
                        .addMusOne(song.toMediaItem()),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
