import 'dart:ui';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../components/search/search_result_tile.dart';
import '../../components/music/play_all.dart';
import '../../models/music/playlist_detail_entity.dart';
import '../../models/search_result.dart';
import '../../music/musBotScreen.dart';
import '../../service/playlist_detail_repository.dart';
import '../../store/index.dart';
import '../../extensions/customColors.dart';
import '../../utils/NetImage.dart';
import '../../utils/reqUrl.dart';

class PlaylistDetailView extends ConsumerStatefulWidget {
  const PlaylistDetailView(
      {super.key,
      required this.kind,
      this.entry,
      this.onShare,
      this.onComment,
      this.onCollect,
      this.onDownload,
      this.onPlayAll});
  final PlaylistDetailKind kind;
  final SearchEntry? entry;
  final VoidCallback? onShare;
  final VoidCallback? onComment;
  final VoidCallback? onCollect;
  final VoidCallback? onDownload;
  final VoidCallback? onPlayAll;

  @override
  ConsumerState<PlaylistDetailView> createState() => _PlaylistDetailViewState();
}

class _PlaylistDetailViewState extends ConsumerState<PlaylistDetailView> {
  final _token = CancelToken();
  final _scrollController = ScrollController();
  final _titleOpacity = ValueNotifier<double>(0);
  final _headerInfoKey = GlobalKey();
  final _toolbarKey = GlobalKey();
  bool _titleUpdateScheduled = false;
  bool _loadCheckScheduled = false;
  final List<SearchEntry> _songs = [];
  PlaylistDetailEntity? _detail;
  int _page = 0;
  int _total = 0;
  bool _loading = false;
  bool _hasMore = true;
  String? _error;
  bool get _liked => widget.kind == PlaylistDetailKind.liked;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _load();
  }

  void _onScroll() {
    _scheduleTitleUpdate();
    _maybeLoadMore();
  }

  void _maybeLoadMore() {
    if (!mounted ||
        !_scrollController.hasClients ||
        _page == 0 ||
        _loading ||
        !_hasMore ||
        _error != null) {
      return;
    }
    final position = _scrollController.position;
    if (position.hasContentDimensions && position.extentAfter <= 120) {
      _load();
    }
  }

  // Recheck after layout so a short page can fill the viewport without a drag.
  void _scheduleLoadCheck() {
    if (_loadCheckScheduled) return;
    _loadCheckScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadCheckScheduled = false;
      _maybeLoadMore();
    });
  }

  void _scheduleTitleUpdate() {
    if (_titleUpdateScheduled) return;
    _titleUpdateScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _titleUpdateScheduled = false;
      if (!mounted) return;
      final infoBox = _headerInfoKey.currentContext?.findRenderObject();
      final toolbarBox = _toolbarKey.currentContext?.findRenderObject();
      if (infoBox is! RenderBox ||
          toolbarBox is! RenderBox ||
          !infoBox.hasSize ||
          !toolbarBox.hasSize) {
        return;
      }
      final infoBottom =
          infoBox.localToGlobal(Offset(0, infoBox.size.height)).dy;
      final toolbarBottom =
          toolbarBox.localToGlobal(Offset(0, toolbarBox.size.height)).dy;
      // Reveal the toolbar title only after the cover and metadata have left it.
      final opacity =
          ((toolbarBottom - infoBottom) / kToolbarHeight).clamp(0.0, 1.0);
      if (_titleOpacity.value != opacity) _titleOpacity.value = opacity;
    });
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await ref.read(playlistDetailRepositoryProvider).page(
          PlaylistDetailRequest(
              kind: widget.kind, id: widget.entry?.id, pageNo: _page + 1),
          _token);
      if (!mounted) return;
      setState(() {
        _detail = result.detail ?? _detail;
        final ids = _songs.map((song) => song.id).toSet();
        _songs.addAll(result.songs.where((song) => ids.add(song.id)));
        _total = result.total;
        _page++;
        _hasMore = result.songs.isNotEmpty && _page * 20 < _total;
      });
    } catch (_) {
      if (mounted) setState(() => _error = '歌曲加载失败，点击重试');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _titleOpacity.dispose();
    _token.cancel('Playlist page closed');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _scheduleTitleUpdate();
    _scheduleLoadCheck();
    final colors = Theme.of(context).colorScheme;
    final user = ref.watch(userProvider).info;
    final title =
        _liked ? '我喜欢的音乐' : _detail?.name ?? widget.entry?.name ?? '歌单';
    final image = _detail?.imgUrl ??
        _detail?.imgUrls.firstOrNull ??
        widget.entry?.image ??
        (_liked ? _songs.firstOrNull?.image : null);
    final cover =
        SearchEntry(id: widget.entry?.id ?? 'liked', name: title, image: image);
    final owner = _liked || widget.kind == PlaylistDetailKind.created
        ? user.username ?? ''
        : _detail?.account?.username ?? '';
    final avatar = _liked || widget.kind == PlaylistDetailKind.created
        ? user.avatar
        : _detail?.account?.avatar;
    final isPrivate = _detail?.isPrivate == true ||
        widget.entry?.raw['isPrivate'] == true ||
        widget.entry?.raw['isPrivate'] == 1;

    return Scaffold(
      extendBody: true,
      body: Stack(children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 440 + MediaQuery.paddingOf(context).top,
          child: IgnorePointer(
            child: Stack(fit: StackFit.expand, children: [
              ClipRect(
                child: ImageFiltered(
                  imageFilter: ImageFilter.blur(
                      sigmaX: 60, sigmaY: 60, tileMode: TileMode.clamp),
                  child: image?.trim().isNotEmpty == true
                      ? NetImage(
                          url: replaceSizeUrl(image, size: 480)!,
                          fit: BoxFit.cover,
                          cache: true,
                          loadingWidget: (_, __) =>
                              ColoredBox(color: colors.surfaceContainerHighest),
                          errorWidget: (_, __, ___) =>
                              ColoredBox(color: colors.surfaceContainerHighest),
                        )
                      : ColoredBox(color: colors.surfaceContainerHighest),
                ),
              ),
              DecoratedBox(
                  decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    context.bg.withValues(alpha: .35),
                    context.bg.withValues(alpha: .7),
                    context.bg,
                  ],
                ),
              )),
            ]),
          ),
        ),
        CustomScrollView(controller: _scrollController, slivers: [
          SliverAppBar(
            pinned: true,
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            shadowColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            centerTitle: true,
            actions: const [SizedBox(width: kToolbarHeight)],
            flexibleSpace: ValueListenableBuilder<double>(
              valueListenable: _titleOpacity,
              builder: (context, opacity, _) => SizedBox.expand(
                child: ColoredBox(
                  color: context.bg.withValues(alpha: opacity),
                ),
              ),
            ),
            title: SizedBox(
              key: _toolbarKey,
              height: kToolbarHeight,
              child: Center(
                  widthFactor: 1,
                  child: ValueListenableBuilder<double>(
                    valueListenable: _titleOpacity,
                    builder: (context, opacity, _) => Opacity(
                      key: const ValueKey('playlist-title-opacity'),
                      opacity: opacity,
                      child: opacity == 0
                          ? const SizedBox.shrink()
                          : Text(title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w600)),
                    ),
                  )),
            ),
          ),
          SliverToBoxAdapter(
              child: Center(
                  child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(key: _headerInfoKey, children: [
                      Stack(alignment: Alignment.center, children: [
                        SearchArtwork(
                            entry: cover,
                            kind: SearchKind.albums,
                            size: MediaQuery.sizeOf(context).width < 360
                                ? 96
                                : 112),
                        if (_liked)
                          const Icon(Icons.favorite_rounded,
                              color: Colors.white, size: 44),
                      ]),
                      const SizedBox(width: 18),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text(title,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleLarge
                                    ?.copyWith(fontWeight: FontWeight.w700)),
                            const SizedBox(height: 12),
                            if (owner.isNotEmpty)
                              Row(children: [
                                SearchArtwork(
                                    entry: SearchEntry(
                                        id: 'owner',
                                        name: owner,
                                        image: avatar),
                                    kind: SearchKind.artists,
                                    size: 24),
                                const SizedBox(width: 8),
                                Expanded(
                                    child: Text(owner,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                            color: colors.onSurfaceVariant))),
                              ]),
                            if (isPrivate)
                              const Padding(
                                  padding: EdgeInsets.only(top: 8),
                                  child: Text('私密歌单')),
                            if (!_liked && _detail?.desc.isNotEmpty == true)
                              Padding(
                                  padding: const EdgeInsets.only(top: 10),
                                  child: Text(_detail!.desc,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          color: colors.onSurfaceVariant))),
                          ])),
                    ]),
                    const SizedBox(height: 24),
                    Row(children: [
                      if (!isPrivate)
                        Expanded(
                            child: _action(
                                Icons.ios_share_rounded, '分享', widget.onShare)),
                      if (!isPrivate) const SizedBox(width: 8),
                      Expanded(
                          child: _action(Icons.chat_bubble_outline_rounded,
                              '评论', widget.onComment)),
                      const SizedBox(width: 8),
                      Expanded(
                          child: _action(Icons.library_add_outlined, '收藏',
                              widget.onCollect)),
                    ]),
                  ]),
            ),
          ))),
          SliverToBoxAdapter(
              child: Container(
            decoration: BoxDecoration(
                color: colors.surface.withValues(alpha: .65),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24))),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Row(children: [
              IconButton.filled(
                  tooltip: '播放全部',
                  onPressed: widget.onPlayAll ??
                      (_page == 0
                          ? null
                          : () => playPlaylist(context, ref, widget.kind,
                              id: widget.entry?.id, total: _total)),
                  icon: const Icon(Icons.play_arrow_rounded, size: 30)),
              const SizedBox(width: 12),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text('播放全部',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700)),
                    Text(_page == 0 ? '正在加载歌曲…' : '$_total 首歌曲',
                        style: TextStyle(
                            color: colors.onSurfaceVariant, fontSize: 12)),
                  ])),
              IconButton(
                  tooltip: '下载',
                  onPressed: widget.onDownload,
                  icon: const Icon(Icons.downloading_rounded)),
            ]),
          )),
          SliverList.builder(
              itemCount: _songs.length,
              itemBuilder: (context, index) =>
                  SearchSongTile(entry: _songs[index])),
          SliverToBoxAdapter(
              child: Center(
                  child: Padding(
            padding: const EdgeInsets.all(20),
            child: _loading
                ? const CircularProgressIndicator(strokeWidth: 2)
                : _error != null
                    ? TextButton.icon(
                        onPressed: _load,
                        icon: const Icon(Icons.refresh),
                        label: Text(_error!))
                    : _songs.isEmpty
                        ? const Text('暂无歌曲')
                        : _hasMore
                            ? const SizedBox.shrink()
                            : const Text('已加载全部歌曲'),
          ))),
          const SliverToBoxAdapter(child: SizedBox(height: 110)),
        ]),
      ]),
      bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Material(
                color: colors.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(24),
                clipBehavior: Clip.antiAlias,
                child: const MusBotScreen()),
          )),
    );
  }

  Widget _action(IconData icon, String label, VoidCallback? callback) =>
      FilledButton.tonalIcon(
          onPressed: callback,
          icon: Icon(icon, size: 18),
          label: Text(label),
          style: FilledButton.styleFrom(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 12)));
}
