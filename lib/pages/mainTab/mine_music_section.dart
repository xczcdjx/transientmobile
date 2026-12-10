import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../api/index.dart';
import '../../extensions/customColors.dart';
import '../../service/mine_repository.dart';
import 'mine_library.dart';

enum _MusicFilter {
  all('全部'),
  liked('我喜欢'),
  created('创建'),
  saved('收藏');

  const _MusicFilter(this.label);
  final String label;
}

class MineMusicSection extends ConsumerStatefulWidget {
  const MineMusicSection({super.key, required this.loggedIn});
  final bool loggedIn;

  @override
  ConsumerState<MineMusicSection> createState() => _MineMusicSectionState();
}

class _MineMusicSectionState extends ConsumerState<MineMusicSection> {
  _MusicFilter _filter = _MusicFilter.all;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final counts = <_MusicFilter, int?>{
      if (widget.loggedIn)
        for (final filter in _MusicFilter.values) filter: _countFor(filter),
    };
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: colors.surface.withValues(alpha: .38),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // Keep the primary tab row ready for additional content categories.
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
              child: Semantics(
                  selected: true,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text('音乐',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colors.onSurface)),
                    const SizedBox(height: 12),
                    Container(
                        width: 28,
                        height: 3,
                        decoration: BoxDecoration(
                            color: context.pc,
                            borderRadius: BorderRadius.circular(3))),
                  ])),
            ),
            Divider(
                height: 1, color: colors.outlineVariant.withValues(alpha: .22)),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final filter in _MusicFilter.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Semantics(
                        selected: _filter == filter,
                        button: true,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => setState(() => _filter = filter),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 9),
                            decoration: BoxDecoration(
                              color: _filter == filter
                                  ? context.pc.withValues(alpha: .12)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(filter.label,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: _filter == filter
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: _filter == filter
                                          ? context.pc
                                          : colors.onSurfaceVariant,
                                    )),
                                if (counts[filter] != null) ...[
                                  const SizedBox(width: 6),
                                  Badge(
                                    backgroundColor: (_filter == filter
                                            ? context.pc
                                            : colors.onSurfaceVariant)
                                        .withValues(alpha: .1),
                                    textColor: (_filter == filter
                                            ? context.pc
                                            : colors.onSurfaceVariant)
                                        .withValues(alpha: .8),
                                    textStyle: const TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w500),
                                    label: Text('${counts[filter]}'),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: !widget.loggedIn
                  ? SizedBox(
                      width: double.infinity,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            vertical: 36, horizontal: 16),
                        child: Column(children: [
                          Icon(Icons.library_music_outlined,
                              size: 42,
                              color: colors.onSurfaceVariant
                                  .withValues(alpha: .5)),
                          const SizedBox(height: 16),
                          Text('登录后，开启你的音乐收藏',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 8),
                          Text('喜欢的歌曲、创建和收藏的歌单都会在这里',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  fontSize: 13,
                                  color: colors.onSurfaceVariant)),
                        ]),
                      ))
                  : Column(children: [
                      if (_filter == _MusicFilter.all ||
                          _filter == _MusicFilter.liked)
                        _liked(context),
                      Offstage(
                          offstage: _filter != _MusicFilter.all &&
                              _filter != _MusicFilter.created,
                          child: const MineLibrary(path: MusicU.musList)),
                      Offstage(
                          offstage: _filter != _MusicFilter.all &&
                              _filter != _MusicFilter.saved,
                          child: const MineLibrary(
                              path: MineU.favorite, type: '3', saved: true)),
                    ]),
            ),
          ]),
        ),
      ),
    );
  }

  int? _countFor(_MusicFilter filter) {
    final query = switch (filter) {
      _MusicFilter.all => null,
      _MusicFilter.liked => (path: MineU.favorite, type: '1', page: 1),
      _MusicFilter.created => (path: MusicU.musList, type: '', page: 1),
      _MusicFilter.saved => (path: MineU.favorite, type: '3', page: 1),
    };
    // Reuse each list's first-page total, including zero; unknown counts stay hidden.
    return query == null
        ? null
        : ref.watch(minePageProvider(query)).asData?.value.total;
  }

  Widget _liked(BuildContext context) {
    const query = (path: MineU.favorite, type: '1', page: 1);
    final liked = ref.watch(minePageProvider(query));
    return liked.when(
      data: (data) => MinePlaylistRow(
          title: '我喜欢的音乐',
          subtitle: '歌单 · ${data.total} 首',
          liked: true,
          entry: data.records.firstOrNull),
      loading: () => const MinePlaylistRow(
          title: '我喜欢的音乐', subtitle: '正在加载歌曲…', liked: true),
      error: (_, __) => MinePlaylistRow(
          title: '我喜欢的音乐',
          subtitle: '加载失败',
          liked: true,
          trailing: IconButton(
              tooltip: '重试',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: () => ref.invalidate(minePageProvider(query)))),
    );
  }
}
