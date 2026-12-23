import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:transientmobile/components/common/comWidget.dart';

import '../../api/index.dart';
import '../../components/common/PagedListView.dart';
import '../../components/common/user_avatar.dart';
import '../../utils/NetImage.dart';
import '../../utils/reqUrl.dart';
import '../../models/comModels.dart';
import '../../models/music/home_mus_list_entity.dart';
import '../../music/musBotScreen.dart';
import '../../router/RouterParams.dart';
import '../../router/routes.dart';

enum MusiclistType {
  official('官方歌单', HomeU.adMusListUp),
  recommended('推荐歌单', HomeU.exqMusListUp);

  const MusiclistType(this.title, this.url);
  final String title;
  final String url;
}

class MusiclistPage extends StatelessWidget {
  const MusiclistPage({super.key, required this.type});

  final MusiclistType type;

  Future<PageResult<HomeMusListEntity>> _fetchPage(
    int pageNo,
    int pageSize,
  ) async {
    final page = await Http()
        .safeGetJson(
          type.url,
          queryParameters: {
            'pageNo': pageNo,
            'pageSize': pageSize,
            'showCount': true,
          },
          fromJson: BaseRes.decoder(
            PageRes.decoder(
              (json) => HomeMusListEntity.fromJson({
                ...json,
                'musicCount': json['musicCount']?.toString(),
              }),
            ),
          ),
        )
        .unwrap();
    return PageResult(items: page.records, total: page.total);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(type.title)),
    body: PagedListView<HomeMusListEntity>(
      key: ValueKey(type),
      fetchPage: _fetchPage,
      pageSize: 20,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      sliverBuilder: (builder, count) => SliverLayoutBuilder(
        builder: (_, constraints) => SliverMasonryGrid.count(
          crossAxisCount: (constraints.crossAxisExtent / 180).floor().clamp(
            2,
            8,
          ),
          mainAxisSpacing: 20,
          crossAxisSpacing: 14,
          childCount: count,
          itemBuilder: builder,
        ),
      ),
      emptyBuilder: (_) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 120),
          const Icon(Icons.queue_music_rounded, size: 44),
          const SizedBox(height: 12),
          Center(child: Text('暂无${type.title}')),
        ],
      ),
      itemBuilder: (_, item, index) => _PlaylistCard(item: item, index: index),
    ),
    bottomNavigationBar: const SafeMusBotScreen(),
  );
}

class _PlaylistCard extends StatelessWidget {
  const _PlaylistCard({required this.item, required this.index});
  final HomeMusListEntity item;
  final int index;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final title = item.name ?? '未命名歌单';
    final author = item.account?.username ?? item.accName;
    final created = DateTime.tryParse(item.createDate ?? '')?.toLocal();
    final description = item.desc?.trim();
    final count = int.tryParse(item.musicCount ?? '');
    final cover = item.imgUrl.coverUrl();
    final placeholder = ColoredBox(
      color: colors.surfaceContainerHighest,
      child: Icon(
        Icons.queue_music_rounded,
        size: 42,
        color: colors.onSurfaceVariant,
      ),
    );
    const ratios = [1.0, .82, .88, 1.06];
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: item.id == null
          ? null
          : () => context.pushWithQuery(
              '${Routes.musiclistDetail}/${item.id}',
              {RouterParams.title: title},
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: AspectRatio(
              aspectRatio: ratios[index % ratios.length],
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (cover.isEmpty)
                    placeholder
                  else
                    NetImage(
                      url: cover,
                      cache: true,
                      fit: BoxFit.cover,
                      loadingWidget: (_, __) => placeholder,
                      errorWidget: (_, __, ___) => placeholder,
                    ),
                  if (count != null)
                    Positioned(
                      right: 8,
                      bottom: 8,
                      left: 8,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.music_note_rounded,
                                  color: Colors.white,
                                  size: 14,
                                ),
                                const SizedBox(width: 3),
                                Flexible(
                                  child: Text(
                                    '$count 首',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                    ),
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
          const SizedBox(height: 8),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          if (description != null && description.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
          if (author != null && author.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                UserAvatar(
                  url: item.account?.avatar,
                  size: 20,
                  fallback: Icon(
                    Icons.person_outline_rounded,
                    size: 14,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
                if (created != null) ...[
                  const SizedBox(width: 6),
                  Text(
                    created.toIso8601String().split('T').first,
                    maxLines: 1,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  Blank(w: 2,)
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}
