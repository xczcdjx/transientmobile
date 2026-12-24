import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/api/index.dart';
import 'package:transientmobile/components/music/favorite_actions.dart';
import 'package:transientmobile/service/mine_repository.dart';
import 'package:transientmobile/store/index.dart';

class _User extends UserSlice {
  _User() {
    state = UserStore(token: 'test');
  }
}

void main() {
  testWidgets('narrow playlist picker shows privacy and disables duplicates', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final dio = Dio();
    final writes = <dynamic>[];
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (options.method == 'POST') writes.add(options.data);
          final data = switch (options.path) {
            MusicU.musListMusIds => {
              'musLists': [
                {
                  'id': 1,
                  'musics': [42],
                },
              ],
            },
            MusicU.musList => {
              'total': 2,
              'records': [
                {'id': 1, 'name': '这是一个非常非常长的私密歌单名称', 'isPrivate': '1'},
                {'id': 2, 'name': '旅行', 'musicCount': '0', 'isPrivate': 0},
              ],
            },
            _ => {},
          };
          handler.resolve(
            Response(
              requestOptions: options,
              data: {'code': 200, 'data': data},
            ),
          );
        },
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          userProvider.overrideWith((ref) => _User()),
          mineRepositoryProvider.overrideWithValue(MineRepository(dio: dio)),
        ],
        child: MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => TextButton(
                onPressed: () => choosePlaylist(context, ref, '42'),
                child: const Text('选择'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('选择'));
    await tester.pumpAndSettle();
    for (final text in ['1 首歌曲', '0 首歌曲', '私密', '公开', '已添加']) {
      expect(find.text(text), findsOneWidget);
    }
    await tester.tap(find.text('已添加'));
    await tester.pumpAndSettle();
    expect(writes, isEmpty);
    await tester.tap(find.text('旅行'));
    await tester.pumpAndSettle();
    expect(writes.single, {
      'id': 2,
      'musicIds': [42],
      'behavior': 'add',
    });
    expect(tester.takeException(), isNull);
  });
}
