import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/components/common/user_avatar.dart';
import 'package:transientmobile/models/req/user_entity.dart';
import 'package:transientmobile/models/music/playlist_detail_entity.dart';
import 'package:transientmobile/models/search_result.dart';
import 'package:transientmobile/pages/other/liked_music_page.dart';
import 'package:transientmobile/pages/other/musiclist_detail_page.dart';
import 'package:transientmobile/pages/other/playlist_detail_page.dart';
import 'package:transientmobile/service/playlist_detail_repository.dart';
import 'package:transientmobile/store/index.dart';
import 'package:transientmobile/styles/theme.dart';
import 'package:transientmobile/utils/AudioHandler.dart';
import 'audio_handler_test.dart' show TestPlayer;

class _Owner extends UserSlice {
  _Owner() {
    state = UserStore(
        token: 'test', info: const UserEntity(id: 1, username: 'admin'));
  }
}

class _Repository extends PlaylistDetailRepository {
  PlaylistDetailRequest? request;
  @override
  Future<PlaylistDetailPageEntity> page(
      PlaylistDetailRequest request, CancelToken token) async {
    this.request = request;
    return PlaylistDetailPageEntity(
      detail: request.kind == PlaylistDetailKind.liked
          ? null
          : const PlaylistDetailEntity(
              id: '7', name: '私有歌单', isPrivate: true, desc: '这是歌单介绍'),
      songs: const [SearchEntry(id: '2', name: '测试歌曲', subtitle: '歌手')],
      total: 1,
    );
  }
}

class _PagingRepository extends PlaylistDetailRepository {
  final pages = <int>[];
  bool failNextPage = true;

  @override
  Future<PlaylistDetailPageEntity> page(
      PlaylistDetailRequest request, CancelToken token) async {
    pages.add(request.pageNo);
    if (request.pageNo == 2 && failNextPage) {
      failNextPage = false;
      throw Exception('network failure');
    }
    return PlaylistDetailPageEntity(
      songs: List.generate(request.pageNo == 1 ? 20 : 1, (index) {
        final id = (request.pageNo - 1) * 20 + index;
        return SearchEntry(id: '$id', name: '歌曲 $id');
      }),
      total: 21,
    );
  }
}

void main() {
  for (final available in [true, false]) {
    testWidgets('home playlist empty state (available=$available)', (
      tester,
    ) async {
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            handler.resolve(
              Response(
                requestOptions: options,
                data: {
                  'code': 200,
                  'data': {
                    'musListDetail': available
                        ? {
                            'id': 14,
                            'name': '旅行',
                            'account': {'username': '作者'},
                          }
                        : null,
                    'musics': [],
                    'total': 0,
                  },
                },
              ),
            );
          },
        ),
      );
      final handler = AudioPlayerHandlerImpl(player: TestPlayer());
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            playlistDetailRepositoryProvider.overrideWithValue(
              PlaylistDetailRepository(dio: dio),
            ),
            musPlayProvider.overrideWith((ref) => MusPlaySlice(handler)),
          ],
          child: MaterialApp(
            theme: buildAppTheme(Brightness.light, Colors.green),
            home: const MusiclistDetailPage(id: '14', title: '首页歌单'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(available ? '暂无歌曲' : '歌单未开放或不存在'), findsOneWidget);
      if (available) {
        expect(find.text('作者'), findsOneWidget);
        expect(
          tester
              .widget<FilledButton>(find.ancestor(
                of: find.text('播放全部'),
                matching: find.bySubtype<FilledButton>(),
              ))
              .onPressed,
          isNull,
        );
      } else {
        expect(find.text('播放全部'), findsNothing);
      }
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() => handler.dispose());
      dio.close();
    });
  }

  for (final liked in [true, false]) {
    testWidgets('detail loads at bottom and retries failed page (liked=$liked)',
        (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final handler = AudioPlayerHandlerImpl(player: TestPlayer());
      final slice = MusPlaySlice(handler);
      final repo = _PagingRepository();
      final container = ProviderContainer(overrides: [
        playlistDetailRepositoryProvider.overrideWithValue(repo),
        musPlayProvider.overrideWith((ref) => slice),
      ]);
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildAppTheme(Brightness.dark, Colors.green),
          home: liked
              ? const LikedMusicPage()
              : const PlaylistDetailPage(
                  entry: SearchEntry(id: '7', name: '歌单')),
        ),
      ));
      await tester.pumpAndSettle();
      double titleOpacity() => tester
          .widget<Opacity>(find.byKey(const ValueKey('scroll-title-opacity')))
          .opacity;
      expect(titleOpacity(), 0);
      expect(repo.pages, [1]);
      expect(find.text('加载更多歌曲'), findsNothing);
      final top = find.byTooltip('回到顶部');
      expect(top, findsNothing);
      final scroll = tester
          .widget<CustomScrollView>(find.byType(CustomScrollView))
          .controller!;
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(titleOpacity(), 1);
      expect(repo.pages, [1, 2]);
      // Scrolling after a failure should leave retry under the user's control.
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(repo.pages, [1, 2]);
      await tester.ensureVisible(find.text('歌曲加载失败，点击重试'));
      await tester.tap(find.text('歌曲加载失败，点击重试'));
      await tester.pumpAndSettle();
      expect(repo.pages, [1, 2, 2]);
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(find.text('已加载全部歌曲'), findsOneWidget);
      expect(top.hitTestable(), findsOneWidget);
      await tester.tap(top);
      await tester.pumpAndSettle();
      expect(scroll.offset, 0);
      expect(titleOpacity(), 0);
      expect(top, findsNothing);
      expect(repo.pages, [1, 2, 2]);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async {
        container.dispose();
        await handler.dispose();
      });
    });

    testWidgets('narrow detail displays songs and privacy (liked=$liked)',
        (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final handler = AudioPlayerHandlerImpl(player: TestPlayer());
      final slice = MusPlaySlice(handler);
      final repo = _Repository();
      final container = ProviderContainer(overrides: [
        userProvider.overrideWith((ref) => _Owner()),
        playlistDetailRepositoryProvider.overrideWithValue(repo),
        musPlayProvider.overrideWith((ref) => slice),
      ]);
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.4)),
            child: child!,
          ),
          theme: buildAppTheme(Brightness.light, Colors.green),
          home: liked
              ? const LikedMusicPage()
              : const PlaylistDetailPage(
                  entry: SearchEntry(id: '7', name: '私有歌单')),
        ),
      ));
      await tester.pumpAndSettle();
      expect(repo.request!.kind,
          liked ? PlaylistDetailKind.liked : PlaylistDetailKind.created);
      expect(find.text(liked ? '我喜欢的音乐' : '私有歌单'), findsOneWidget);
      expect(find.text('测试歌曲'), findsOneWidget);
      expect(find.text('admin'), findsOneWidget);
      expect(tester.getSize(find.byType(UserAvatar)), const Size.square(22));
      expect(
          find.descendant(
              of: find.byType(CustomScrollView),
              matching: find.byIcon(
                  liked ? Icons.favorite_rounded : Icons.queue_music_rounded)),
          findsOneWidget);
      expect(find.text('1 首歌曲'), findsOneWidget);
      expect(find.text('播放全部').hitTestable(), findsOneWidget);
      expect(find.text('分享'), liked ? findsOneWidget : findsNothing);
      expect(find.text('私密歌单'), liked ? findsNothing : findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async {
        container.dispose();
        await handler.dispose();
      });
    });
  }
}
