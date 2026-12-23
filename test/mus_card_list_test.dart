import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:transientmobile/components/music/song_cover.dart';
import 'package:transientmobile/utils/NetImage.dart';
import 'package:transientmobile/components/common/music/musCardCom.dart';
import 'package:transientmobile/models/req/recent_up_entity.dart';

class _MissingCovers extends Fake implements BaseCacheManager {
  @override
  Stream<FileResponse> getFileStream(
    String url, {
    String? key,
    Map<String, String>? headers,
    bool withProgress = false,
  }) => Stream.error(StateError('cover unavailable'));
}

void main() {
  testWidgets('空状态和失败文案可配置，失败时支持重试', (tester) async {
    var retries = 0;
    Widget list({bool isError = false, bool loading = false}) => MaterialApp(
      home: Scaffold(
        body: MusCardList<String>(
          items: const [],
          loading: loading,
          isError: isError,
          emptyText: '暂无推荐歌单',
          errorText: '推荐歌单加载失败，点击重试',
          onRetry: () => retries++,
          cardBuilder: (item) => MusCardListCls(id: item, tit: item),
        ),
      ),
    );

    await tester.pumpWidget(list());
    expect(find.text('暂无推荐歌单'), findsOneWidget);
    await tester.pumpWidget(list(isError: true));
    expect(find.text('暂无推荐歌单'), findsNothing);
    await tester.tap(find.text('推荐歌单加载失败，点击重试'));
    expect(retries, 1);
    await tester.pumpWidget(list(isError: true, loading: true));
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.text('推荐歌单加载失败，点击重试'), findsNothing);
  });

  testWidgets('空列表加载时显示进度，结束后显示暂无记录，刷新时保留已有卡片', (tester) async {
    Widget list(List<String> items, {bool loading = false, bool? isEmpty}) {
      return MaterialApp(
        home: Scaffold(
          body: MusCardList<String>(
            items: items,
            loading: loading,
            isEmpty: isEmpty,
            cardBuilder: (item) => MusCardListCls(id: item, tit: item),
          ),
        ),
      );
    }

    await tester.pumpWidget(list([], loading: true, isEmpty: true));
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.text('暂无记录'), findsNothing);
    await tester.pumpWidget(list([]));
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.text('暂无记录'), findsOneWidget);
    await tester.pumpWidget(list(['歌曲'], loading: true));
    expect(find.text('歌曲'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('封面尺寸模板和历史记录中转义的地址均可解析，失败时保留方形占位', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          netImageCacheManagerProvider.overrideWithValue(_MissingCovers()),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                MusCardList<String>(
                  items: const ['https://example.org/{size}/a.jpg', '  '],
                  cardBuilder: (url) =>
                      MusCardListCls(id: url, tit: '歌曲', img: url),
                ),
                const SongCover(
                  url: 'https://example.org/%7Bsize%7D/b.jpg',
                  playing: false,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final images = tester.widgetList<NetImage>(find.byType(NetImage));
    expect(images.map((image) => image.url), [
      'https://example.org/480/a.jpg',
      'https://example.org/150/b.jpg',
    ]);
    expect(images.first.fit, BoxFit.cover);
    expect(find.byIcon(Icons.broken_image), findsNothing);
    expect(find.byIcon(Icons.music_note), findsNWidgets(2));
    expect(tester.getSize(find.byType(NetImage).first), const Size.square(150));
  });

  testWidgets('点击封面时传回原始歌曲和对应索引', (tester) async {
    final items = List.generate(
      2,
      (i) => RecentUpEntity(
        id: i + 10,
        name: '歌曲$i',
        duration: 180,
        createDate: DateTime(2026),
      ),
    );
    RecentUpEntity? selected;
    int? selectedIndex;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MusCardList<RecentUpEntity>(
            items: items,
            cardBuilder: (item) =>
                MusCardListCls(id: item.id.toString(), tit: item.name),
            onClick: (item, index) {
              selected = item;
              selectedIndex = index;
            },
          ),
        ),
      ),
    );
    expect(find.text('歌曲1'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.music_note).at(1));
    expect(selected, same(items[1]));
    expect(selectedIndex, 1);
  });
}
