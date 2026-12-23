import 'package:transientmobile/styles/theme.dart';
import 'package:audio_service/audio_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:oktoast/oktoast.dart';
import 'package:transientmobile/api/index.dart';
import 'package:transientmobile/components/common/music/musCardCom.dart';
import 'package:transientmobile/models/search_result.dart';
import 'package:transientmobile/pages/mainTab/homePage.dart';
import 'package:transientmobile/pages/other/recent_play_page.dart';
import 'package:transientmobile/pages/settings/setting_list_page.dart';
import 'package:transientmobile/router/routes.dart';
import 'package:transientmobile/service/recent_play.dart';
import 'package:transientmobile/store/index.dart';
import 'package:transientmobile/utils/AudioHandler.dart';
import 'audio_handler_test.dart' show TestPlayer;

void main() {
  for (final cloud in [false, true]) {
    testWidgets('清空最近播放仅登录后需要确认 cloud=$cloud', (tester) async {
      var deletes = 0;
      final dio = Dio();
      if (cloud) dio.options.headers['Authorization'] = 'test';
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (r, h) {
            expect(cloud, isTrue);
            expect(r.path, MineU.recentPlay);
            if (r.method == 'DELETE') deletes++;
            h.resolve(
              Response(
                requestOptions: r,
                statusCode: 200,
                data: {
                  'code': 200,
                  'data': {
                    'total': 21,
                    'records': [
                      {'id': 1, 'name': '歌曲1'},
                    ],
                  },
                },
              ),
            );
          },
        ),
      );
      final handler = AudioPlayerHandlerImpl(player: TestPlayer());
      final slice = MusPlaySlice(handler);
      final history = cloud
          ? RecentPlay(dio, player: () => slice, token: 'test', account: 1)
          : RecentPlay(dio, player: () => slice);
      if (!cloud) history.record(const MediaItem(id: '1', title: '歌曲1'));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            musPlayProvider.overrideWith((ref) => slice),
            recentPlayProvider.overrideWith((ref) => history),
          ],
          child: OKToast(child: const MaterialApp(home: RecentPlayPage())),
        ),
      );
      await tester.pumpAndSettle();
      final clear = find.byTooltip('清空最近播放');
      await tester.tap(clear);
      await tester.pumpAndSettle();
      if (cloud) {
        expect(deletes, 0);
        await tester.tap(find.text('取消'));
        await tester.pumpAndSettle();
        expect(history.total, 21);
        expect(deletes, 0);
        await tester.tap(clear);
        await tester.pumpAndSettle();
        await tester.tap(find.text('清空全部'));
        await tester.pumpAndSettle();
      }
      expect(find.byType(AlertDialog), findsNothing);
      expect(deletes, cloud ? 1 : 0);
      expect(history.hasMore, isFalse);
      expect(find.text('共 0 首'), findsOneWidget);
      expect(find.text('暂无播放记录'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(handler.dispose);
    });

    testWidgets('最近播放顶部显示总数并播放完整队列 cloud=$cloud', (tester) async {
      final old = Http().dio;
      addTearDown(() => Http().dio = old);
      final dio = Http().dio = Dio();
      if (cloud) dio.options.headers['Authorization'] = 'test';
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (request, reply) {
            expect(cloud, isTrue);
            expect(request.path, MineU.recentPlay);
            final size = request.queryParameters['pageSize'] as int;
            reply.resolve(
              Response(
                requestOptions: request,
                statusCode: 200,
                data: {
                  'code': 200,
                  'data': {
                    'total': 12,
                    'records': [
                      for (var i = 12; i > 12 - size; i--)
                        {
                          'id': i,
                          'name': '歌曲$i',
                          'playDate': DateTime.utc(
                            2026,
                            1,
                            i,
                          ).toIso8601String(),
                        },
                    ],
                  },
                },
              ),
            );
          },
        ),
      );
      late final MusPlaySlice slice;
      final history = cloud
          ? RecentPlay(dio, player: () => slice, token: 'test', account: 1)
          : RecentPlay(dio, player: () => slice);
      if (!cloud) {
        for (var i = 1; i <= 12; i++) {
          history.record(MediaItem(id: '$i', title: '歌曲$i'));
        }
      }
      final handler = AudioPlayerHandlerImpl(player: TestPlayer());
      handler.resolvePlaybackItem = (item) async => item.copyWith(
        extras: {'musUrl': 'https://example.com/${item.id}.mp3'},
      );
      slice = MusPlaySlice(handler);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            musPlayProvider.overrideWith((ref) => slice),
            recentPlayProvider.overrideWith((ref) => history),
          ],
          child: const MaterialApp(home: RecentPlayPage()),
        ),
      );
      await tester.pumpAndSettle();
      expect(history.items, hasLength(cloud ? 10 : 12));
      expect(find.text('共 12 首'), findsOneWidget);
      await tester.tap(find.text('播放全部'));
      await tester.idle();
      expect(
        slice.state.playList.map((e) => e.id),
        List.generate(12, (i) => '${12 - i}'),
      );
      expect(slice.curMedia?.id, '12');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(handler.dispose);
    });
  }

  for (final brightness in Brightness.values) {
    testWidgets('最近播放在窄屏分组并为长歌名和时间留出空间 $brightness', (tester) async {
      tester.view.physicalSize = const Size(320, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final handler = AudioPlayerHandlerImpl(player: TestPlayer());
      final slice = MusPlaySlice(handler);
      final history = RecentPlay(Dio(), player: () => slice);
      final now = DateTime.now();
      const title = 'Move Your Body (Alan Walker Extended Remix)';
      for (final days in [130, 4, 1, 0]) {
        history.record(
          MediaItem(
            id: '${days + 1}',
            title: days == 130 ? title : '歌曲$days',
            artist: 'Sia、Alan Walker、其他歌手',
          ),
        );
        history.items.first.raw['playDate'] = DateTime(
          now.year,
          now.month,
          now.day - days,
          8,
          30,
        ).toIso8601String();
      }
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            musPlayProvider.overrideWith((ref) => slice),
            recentPlayProvider.overrideWith((ref) => history),
          ],
          child: MaterialApp(
            theme: buildAppTheme(brightness, Colors.green),
            home: MediaQuery(
              data: MediaQueryData(
                size: const Size(320, 760),
                textScaler: TextScaler.linear(
                  brightness == Brightness.dark ? 1 : 1.5,
                ),
              ),
              child: const RecentPlayPage(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final label in ['今天', '昨天', '近七天', '更早']) {
        expect(find.text(label), findsOneWidget);
      }
      final nameRect = tester.getRect(find.text(title));
      final dateRect = tester.getRect(find.textContaining('08:30'));
      expect(nameRect.overlaps(dateRect), isFalse);
      expect(dateRect.right, lessThanOrEqualTo(320));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(handler.dispose);
    });
  }

  testWidgets('首页最多十首，首页标题和设置行均打开完整记录', (tester) async {
    final old = Http().dio;
    addTearDown(() => Http().dio = old);
    Http().dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (r, h) {
            h.resolve(
              Response(
                requestOptions: r,
                statusCode: 200,
                data: {
                  'code': 200,
                  'data': {'records': [], 'banners': []},
                },
              ),
            );
          },
        ),
      );
    final handler = AudioPlayerHandlerImpl(player: TestPlayer());
    final slice = MusPlaySlice(handler);
    handler.resolvePlaybackItem = (item) async =>
        item.copyWith(extras: {'musUrl': 'https://example.com/${item.id}.mp3'});
    final history = RecentPlay(Http().dio, player: () => slice);
    for (var i = 1; i <= 12; i++) {
      history.record(MediaItem(id: '$i', title: '歌曲$i'));
    }
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, __) => const HomePage()),
        GoRoute(
          path: Routes.settingList,
          builder: (_, __) => const SettingListPage(),
        ),
        GoRoute(
          path: Routes.recentPlay,
          builder: (_, __) => const RecentPlayPage(),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          musPlayProvider.overrideWith((ref) => slice),
          recentPlayProvider.overrideWith((ref) => history),
        ],
        child: MaterialApp.router(
          theme: buildAppTheme(Brightness.light, Colors.green),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final preview = tester.widget<MusCardList<SearchEntry>>(
      find.byType(MusCardList<SearchEntry>),
    );
    expect(
      preview.items.map((e) => e.id),
      List.generate(10, (i) => '${12 - i}'),
    );
    for (final path in ['/', Routes.settingList]) {
      router.go(path);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('最近播放'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('最近播放'));
      await tester.pumpAndSettle();
      expect(find.byType(RecentPlayPage), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('歌曲1'),
        250,
        scrollable: find
            .descendant(
              of: find.byType(RecentPlayPage),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('歌曲1'), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
    }
    router.go('/');
    await tester.pumpAndSettle();
    final playAll = find.descendant(
      of: find.byWidgetPredicate((w) => w is MusCardTit && w.tit == '最近播放'),
      matching: find.text('Play All'),
    );
    await tester.ensureVisible(playAll);
    await tester.pumpAndSettle();
    await tester.tap(playAll);
    await tester.idle();
    expect(
      slice.state.playList.map((e) => e.id),
      List.generate(12, (i) => '${12 - i}'),
    );
    expect(slice.curMedia?.id, '12');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(handler.dispose);
  });
}
