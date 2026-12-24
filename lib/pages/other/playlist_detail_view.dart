import 'dart:ui';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../components/common/scroll_fade_app_bar.dart';
import '../../components/common/back_to_top_button.dart';
import '../../components/common/user_avatar.dart';
import '../../components/search/search_result_tile.dart';
import '../../components/music/play_all.dart';
import '../../components/music/favorite_actions.dart';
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
  final _headerInfoKey = GlobalKey();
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
    _scrollController.addListener(_maybeLoadMore);
    _load();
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
    _token.cancel('Playlist page closed');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _scheduleLoadCheck();
    final colors = Theme.of(context).colorScheme;
    final session = ref.watch(userProvider);
    final user = session.info;
    final listId = widget.entry?.id;
    final canCollect = widget.kind == PlaylistDetailKind.saved && listId != null;
    final collected = canCollect &&
        session.containsFavorite(FavoriteKind.playlist, listId);
    if (_liked) {
      ref.listen(userProvider.select((s) => s.likeRecords.musicIds), (old, ids) {
        if (old == null || ids == null) return;
        final removed = old.toSet().difference(ids.toSet());
        if (removed.isEmpty) return;
        setState(() {
          _songs.removeWhere((song) => removed.contains(int.tryParse(song.id)));
          _total = (_total - removed.length).clamp(0, _total);
          // 删除使后续歌曲前移，下一次从未填满的页开始，_load 会按 ID 去重。
          if (_hasMore && !_loading) _page = _songs.length ~/ 20;
        });
        if (_page == 0 && _hasMore && !_loading) _load();
      });
    }
    final title =
        _liked ? '我喜欢的音乐' : _detail?.name ?? widget.entry?.name ?? '歌单';
    final image = [
      _detail?.imgUrl,
      ...?_detail?.imgUrls,
      widget.entry?.image,
      if (_liked) _songs.firstOrNull?.image,
    ].whereType<String>().where((url) => url.trim().isNotEmpty).firstOrNull;
    final tint = _liked ? const Color(0xffa490a5) : colors.primary;
    final text = Theme.of(context).textTheme;
    final playAll = widget.onPlayAll ??
        (_songs.isEmpty
            ? null
            : () => playPlaylist(context, ref, widget.kind,
                id: widget.entry?.id, total: _total));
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

    final unavailable = widget.kind == PlaylistDetailKind.saved &&
        _page > 0 &&
        _detail == null;
    final content = Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 360 + MediaQuery.paddingOf(context).top,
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
                    Color.alphaBlend(tint.withValues(alpha: _liked ? .06 : .13),
                        context.bg.withValues(alpha: .62)),
                    context.bg.withValues(alpha: .8),
                    context.bg,
                  ],
                ),
              )),
            ]),
          ),
        ),
        CustomScrollView(controller: _scrollController, slivers: [
          ScrollFadeAppBar(
            sliver: true,
            controller: _scrollController,
            anchorKey: _headerInfoKey,
            afterAnchor: true,
            backgroundColor: context.bg,
            actions: const [SizedBox(width: kToolbarHeight)],
            afterTitle: Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          ),
          SliverToBoxAdapter(
            child: Center(
                child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 18),
                child: Column(children: [
                  Row(key: _headerInfoKey, children: [
                    _PlaylistCover(entry: cover, liked: _liked),
                    const SizedBox(width: 16),
                    Expanded(
                        child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleLarge?.copyWith(
                                fontSize: 21,
                                height: 1.25,
                                fontWeight: FontWeight.w700)),
                        if (owner.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Row(children: [
                            UserAvatar(url: avatar, size: 22),
                            const SizedBox(width: 7),
                            Expanded(
                                child: Text(owner,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: text.bodyMedium?.copyWith(
                                        fontWeight: FontWeight.w500))),
                          ]),
                        ],
                        if (isPrivate) ...[
                          const SizedBox(height: 8),
                          Row(children: [
                            Icon(Icons.lock_outline_rounded,
                                size: 14, color: colors.onSurfaceVariant),
                            const SizedBox(width: 4),
                            Flexible(
                                child: Text('私密歌单',
                                    style: text.bodySmall?.copyWith(
                                        color: colors.onSurfaceVariant))),
                          ]),
                        ],
                        if (!_liked &&
                            _detail?.desc.trim().isNotEmpty == true) ...[
                          const SizedBox(height: 8),
                          Text(_detail!.desc.trim(),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodySmall?.copyWith(
                                  fontSize: 13,
                                  height: 1.5,
                                  color: colors.onSurfaceVariant)),
                        ],
                      ],
                    )),
                  ]),
                  const SizedBox(height: 18),
                  Material(
                    color: colors.onSurface.withValues(alpha: .06),
                    borderRadius: BorderRadius.circular(16),
                    clipBehavior: Clip.antiAlias,
                    child: Row(children: [
                      if (!isPrivate) ...[
                        _action(Icons.ios_share_rounded, '分享', widget.onShare),
                        _separator(colors),
                      ],
                      _action(Icons.chat_bubble_outline_rounded, '评论',
                          widget.onComment),
                      _separator(colors),
                      _action(
                          collected ? Icons.library_add_check : Icons.library_add_outlined,
                          collected ? '取消收藏' : '收藏',
                          widget.onCollect ?? (canCollect
                              ? () => toggleUserFavorite(context, ref,
                                  FavoriteKind.playlist, listId)
                              : null)),
                    ]),
                  ),
                ]),
              ),
            )),
          ),
          DecoratedSliver(
            decoration: BoxDecoration(
              color: context.bg,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(26)),
            ),
            sliver: SliverMainAxisGroup(slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                  child: Row(children: [
                    FilledButton.icon(
                      onPressed: playAll,
                      icon: const Icon(Icons.play_arrow_rounded, size: 24),
                      label: const Text('播放全部'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.only(left: 12, right: 18),
                        textStyle: text.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Text(
                            _page == 0
                                ? (_error == null ? '正在加载歌曲…' : '加载失败')
                                : '$_total 首歌曲',
                            style: text.bodySmall
                                ?.copyWith(color: colors.onSurfaceVariant))),
                    IconButton(
                        tooltip: '下载',
                        onPressed: widget.onDownload,
                        icon: const Icon(Icons.file_download_outlined)),
                  ]),
                ),
              ),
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
          ),
        ]),
      ],
    );
    return Scaffold(
      extendBody: true,
      appBar: unavailable ? AppBar(title: Text(title)) : null,
      body: unavailable
          ? const Center(child: Text('歌单未开放或不存在'))
          : BackToTopOverlay(child: content),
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

  Widget _separator(ColorScheme colors) => SizedBox(
      height: 16,
      child: VerticalDivider(
          width: 1, color: colors.onSurface.withValues(alpha: .13)));

  Widget _action(IconData icon, String label, VoidCallback? callback) =>
      Expanded(
          child: TextButton.icon(
        onPressed: callback,
        icon: Icon(icon, size: 18),
        label: Text(label),
        style: TextButton.styleFrom(
          foregroundColor: Theme.of(context).colorScheme.onSurface,
          disabledForegroundColor:
              Theme.of(context).colorScheme.onSurface.withValues(alpha: .55),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
          shape: const RoundedRectangleBorder(),
        ),
      ));
}

class _PlaylistCover extends StatelessWidget {
  const _PlaylistCover({required this.entry, required this.liked});
  final SearchEntry entry;
  final bool liked;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final size = (MediaQuery.sizeOf(context).width * .29).clamp(92.0, 124.0);
    final radius = BorderRadius.circular(18);
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: .18),
              blurRadius: 18,
              offset: const Offset(0, 6))
        ],
      ),
      foregroundDecoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(color: Colors.white.withValues(alpha: .18))),
      child: Stack(fit: StackFit.expand, children: [
        if (entry.image != null)
          SearchArtwork(entry: entry, kind: SearchKind.albums, size: size),
        if (liked || entry.image == null) ...[
          DecoratedBox(
              decoration: BoxDecoration(
                  gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: liked
                ? entry.image == null
                    ? const [
                        Color(0xffba9ba3),
                        Color(0xff806e85),
                        Color(0xff514c65)
                      ]
                    : const [
                        Color(0x45a88491),
                        Color(0x66473449),
                        Color(0x80292439)
                      ]
                : [colors.primaryContainer, colors.secondaryContainer],
          ))),
          Icon(liked ? Icons.favorite_rounded : Icons.queue_music_rounded,
              size: size * .47,
              color: liked ? Colors.white : colors.onPrimaryContainer),
        ],
      ]),
    );
  }
}
