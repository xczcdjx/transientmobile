import 'package:flutter/material.dart';

import '../../api/index.dart';
import '../../components/common/PagedListView.dart';
import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/req/recent_up_entity.dart';
import '../../models/comModels.dart';
import '../../store/index.dart';
import '../../utils/NetImage.dart';
import '../../utils/reqUrl.dart';

class MusicPage extends StatelessWidget {
  const MusicPage({super.key, this.fetchPage = _fetchRecent});

  final FetchPage<RecentUpEntity> fetchPage;

  static Future<PageResult<RecentUpEntity>> _fetchRecent(
      int pageNo, int pageSize) async {
    final response = await Http().safeGet<Map<String, dynamic>>(HomeU.recentUp,
        queryParameters: {'pageSize': pageSize, 'pageNo': pageNo});
    if (!response.ok) throw StateError('音乐库加载失败');
    final page = PageRes<List<RecentUpEntity>>.fromJson(
        response.success!.data!['data'],
        (records) => (records as List)
            .map((row) => RecentUpEntity.fromJson(row))
            .toList());
    return PageResult(items: page.records, total: page.total);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final background = theme.scaffoldBackgroundColor;
    // IndexPage includes the floating player and navigation in this inset.
    final bottom = MediaQuery.paddingOf(context).bottom;
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
      child: Wrap(
          spacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('音乐库',
                style: theme.textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700)),
            DecoratedBox(
              decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                child: Text('最近上新',
                    style: theme.textTheme.labelMedium
                        ?.copyWith(color: colors.primary)),
              ),
            ),
          ]),
    );
    final list = PagedListView<RecentUpEntity>(
      fetchPage: fetchPage,
      pageSize: 15,
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 32),
      itemBuilder: (_, item, index) => _LibrarySong(item: item),
    );
    final content = Stack(fit: StackFit.expand, children: [
      list,
      if (bottom > 0)
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 24,
          child: IgnorePointer(
            child: DecoratedBox(
                decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [background.withValues(alpha: 0), background],
              ),
            )),
          ),
        ),
    ]);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header,
                Expanded(
                    child: Padding(
                  padding:
                      EdgeInsets.only(bottom: bottom > 20 ? bottom - 20 : 0),
                  child: content,
                )),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LibrarySong extends ConsumerWidget {
  const _LibrarySong({required this.item});
  final RecentUpEntity item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final playing = ref.watch(musPlayProvider.select(
        (state) => state.curSong?.id == item.id.toString() && state.isPlaying));
    final artist = item.payload?.singers
        ?.map((s) => s.name)
        .whereType<String>()
        .where((name) => name.isNotEmpty)
        .join('、');
    final cover = scaleSizeUrlEmpty(item.imgUrl ?? item.payload?.imgUrl) ?? '';
    final fallback =
        Icon(Icons.music_note_rounded, color: colors.onSurfaceVariant);
    // Keep the two decorative icons outside the playback hit area.
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: playing ? colors.primary.withValues(alpha: .09) : null,
      ),
      child: Row(children: [
        Expanded(
            child: ListTile(
          contentPadding: const EdgeInsets.only(left: 12, right: 8),
          horizontalTitleGap: 12,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          minTileHeight: 72,
          onTap: () => ref.read(musPlayProvider.notifier).addMusOne(MediaItem(
                id: item.id.toString(),
                title: item.name,
                album: item.payload?.album,
                artist: artist,
                duration: Duration(seconds: item.duration),
                artUri: Uri.parse(cover),
                extras: <String, dynamic>{'albumId': '', 'singers': []},
              )),
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox.square(
                dimension: 50,
                child: ColoredBox(
                  color: colors.surfaceContainerHighest,
                  child: cover.isEmpty
                      ? fallback
                      : NetImage(
                          url: cover,
                          cache: true,
                          fit: BoxFit.cover,
                          loadingWidget: (_, __) => fallback,
                          errorWidget: (_, __, ___) => fallback),
                )),
          ),
          title: Text(item.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: playing ? colors.primary : colors.onSurface)),
          subtitle: Text(
              artist?.isNotEmpty == true
                  ? artist!
                  : item.payload?.album ?? '未知歌手',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall
                  ?.copyWith(fontSize: 13, color: colors.onSurfaceVariant)),
        )),
        IconTheme(
          data: IconThemeData(
              size: 20, color: colors.onSurfaceVariant.withValues(alpha: .8)),
          child: const Row(children: [
            SizedBox(width: 36, child: Icon(Icons.favorite_border_rounded)),
            SizedBox(width: 36, child: Icon(Icons.more_horiz_rounded)),
          ]),
        ),
      ]),
    );
  }
}
