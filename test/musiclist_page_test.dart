import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:transientmobile/api/index.dart';
import 'package:transientmobile/components/common/user_avatar.dart';
import 'package:transientmobile/pages/mainTab/homePage.dart';
import 'package:transientmobile/pages/other/musiclist_detail_page.dart';
import 'package:transientmobile/router/index.dart';
import 'package:transientmobile/router/routes.dart';
import 'package:transientmobile/store/index.dart';
import 'package:transientmobile/styles/theme.dart';
import 'package:transientmobile/utils/AudioHandler.dart';
import 'audio_handler_test.dart' show TestPlayer;

void main() {
  for (final (index, title, url) in [
    (0, '官方歌单', HomeU.adMusListUp),
    (1, '推荐歌单', HomeU.exqMusListUp),
  ]) {
    testWidgets('$title 更多、分页重试与详情跳转', (tester) async {
      await tester.binding.setSurfaceSize(Size(index == 0 ? 390 : 800, 780));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final old = Http().dio;
      addTearDown(() => Http().dio = old);
      final pages = <int>[];
      final flags = <Object?>[];
      Http().dio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              final page = options.queryParameters['pageNo'];
              final list = options.path == url && page != null;
              if (list) {
                flags.add(options.queryParameters["showCount"]);
                pages.add(page as int);
              }
              final failed = list && page == 2 && pages.length == 2;
              handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 200,
                  data: {
                    'code': failed ? 500 : 200,
                    'data': {
                      'banners': [
                        {'title': '湖畔'},
                      ],
                      'records': list
                          ? List.generate(page == 1 ? 20 : 1, (i) {
                              final id = page == 1 ? i + 1 : 21;
                              return {
                                'id': id,
                                'name': '歌单 & $id',
                                'accName': '作者',
                                if (id == 1)
                                  'createDate': '2026-12-08T10:43:58.562',
                                if (id == 2) 'createDate': 'invalid',
                                if (id == 1)
                                  'account': {
                                    'username': '名字很长的歌单作者',
                                    'avatar': '/avatars/author.png',
                                  },
                                'musicCount': id == 1 ? 0 : '$id',
                              };
                            })
                          : [],
                      'total': list ? 21 : 0,
                    },
                  },
                ),
              );
            },
          ),
        );
      final player = AudioPlayerHandlerImpl(player: TestPlayer());
      final navigation = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, __) => const HomePage()),
          ...router.configuration.routes.whereType<GoRoute>().where(
            (r) =>
                r.path == Routes.musiclist ||
                r.path == '${Routes.musiclistDetail}/:id',
          ),
        ],
      );
      addTearDown(navigation.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            musPlayProvider.overrideWith((ref) => MusPlaySlice(player)),
          ],
          child: MaterialApp.router(
            routerConfig: navigation,
            theme: buildAppTheme(Brightness.light, Colors.green),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final more = find.text(index == 0 ? title : '更多');
      await tester.ensureVisible(more);
      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
      expect(pages, [1]);
      expect(find.text('名字很长的歌单作者'), findsOneWidget);
      final date = find.text('2026-12-08');
      expect(date, findsOneWidget);
      expect(
        tester.getTopLeft(date).dx,
        greaterThan(tester.getTopRight(find.text('名字很长的歌单作者')).dx),
      );
      expect(find.text('invalid'), findsNothing);
      final avatars = tester.widgetList<UserAvatar>(find.byType(UserAvatar));
      expect(avatars.first.url, '/avatars/author.png');
      expect(avatars.first.size, 20);
      expect(avatars.elementAt(1).url, isNull);
      expect(find.text('0 首'), findsOneWidget);
      expect(find.text('2 首'), findsOneWidget);
      final first = tester.getTopLeft(find.text('歌单 & 1'));
      final second = tester.getTopLeft(find.text('歌单 & 2'));
      expect(second.dx, greaterThan(first.dx));
      expect(second.dy, greaterThan(first.dy));
      final scroll = tester
          .widget<CustomScrollView>(find.byType(CustomScrollView).first)
          .controller!;
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(pages, [1, 2]);
      await tester.ensureVisible(find.text('加载失败，点击重试'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('加载失败，点击重试'));
      await tester.pumpAndSettle();
      expect(pages, [1, 2, 2]);
      expect(flags, [true, true, true]);
      await tester.ensureVisible(find.text('歌单 & 21'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('歌单 & 21'));
      await tester.pumpAndSettle();
      final detail = tester.widget<MusiclistDetailPage>(
        find.byType(MusiclistDetailPage),
      );
      expect(detail.id, '21');
      expect(detail.title, '歌单 & 21');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(player.dispose);
    });
  }
}
