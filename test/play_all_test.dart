import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:transientmobile/components/music/playing_bars.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/pages/mainTab/musicPage.dart';
import 'package:transientmobile/api/index.dart';
import 'package:transientmobile/store/index.dart';
import 'package:transientmobile/utils/AudioHandler.dart';
import 'audio_handler_test.dart' show TestPlayer, track;

void main() {
  late MusPlaySlice slice;
  late TestPlayer player;
  late FutureOr<Object> Function(RequestOptions) reply;
  void setupPlayer({bool widgetTest = false}) {
    final old = Http().dio;
    Http().dio = Dio()
      ..interceptors
          .add(InterceptorsWrapper(onRequest: (options, handler) async {
        handler.resolve(Response(
            requestOptions: options,
            statusCode: 200,
            data: await reply(options)));
      }));
    addTearDown(() => Http().dio = old);
    player = TestPlayer();
    final handler = AudioPlayerHandlerImpl(player: player);
    slice = MusPlaySlice(handler);
    handler.resolvePlaybackItem = (item) async =>
        item.copyWith(extras: {'musUrl': 'https://example.com/${item.id}.mp3'});
    if (!widgetTest) addTearDown(handler.dispose);
    addTearDown(() {
      if (slice.mounted) slice.dispose();
    });
  }

  Map<String, dynamic> song(int id) => {
        'id': id,
        'name': 'Song $id',
        'duration': '90',
        'payload': jsonEncode({
          'album': '专辑',
          'singers': [
            {'name': '歌手'}
          ]
        })
      };
  Map<String, dynamic> page(int id) => {
        'code': 200,
        'data': {
          'musics': [song(id)],
          'total': 1
        }
      };

  testWidgets('乐库顶部播放全部重新请求完整歌单并播放第一首', (tester) async {
    setupPlayer(widgetTest: true);
    final requests = <RequestOptions>[];
    reply = (request) {
      requests.add(request);
      return {
        'code': 200,
        'data': {
          'records': [
            for (final id in [7, 6])
              {
                'id': id,
                'name': '曲目 $id',
                'duration': 90,
                'createDate': '2026-01-01'
              }
          ],
          'total': 2
        }
      };
    };
    await tester.pumpWidget(ProviderScope(
      overrides: [musPlayProvider.overrideWith((ref) => slice)],
      child: const MaterialApp(home: MusicPage()),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('播放全部'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(PlayingBars), findsOneWidget);
    await tester.tap(find.text('曲目 7'));
    await tester.pumpAndSettle();
    expect(find.byType(PlayingBars), findsNothing);
    expect(requests.map((r) => r.path), [HomeU.recentUp, HomeU.recentUp]);
    expect(requests.last.queryParameters, {'pageNo': 1, 'pageSize': 2});
    expect(player.urls.single, 'https://example.com/7.mp3');
    expect(slice.state.playList.map((item) => item.id), ['7', '6']);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() async {
      await slice.handler.dispose();
    });
  });

  test('喜欢列表按服务端数量翻页，解析字符串，重置索引和随机顺序', () async {
    setupPlayer();
    await slice.setQueue([track('old'), track('last')],
        startIndex: 1, autoPlay: false);
    slice.cycleMode();
    final queries = <Map<String, dynamic>>[];
    reply = (request) {
      queries.add(request.queryParameters);
      final first = queries.length == 1;
      return jsonEncode({
        'code': 200,
        'data': {
          'records': jsonEncode(first ? [song(3), song(2)] : [song(1)]),
          'total': '3'
        }
      });
    };
    await slice.playAll(url: MineU.favorite, total: 2);
    expect(queries, [
      for (var i = 1; i <= 2; i++) {'pageNo': i, 'pageSize': 2, 'type': 1}
    ]);
    expect(slice.state.playList.map((s) => s.id), ['3', '2', '1']);
    expect(slice.state.randomIdList, unorderedEquals(['3', '2', '1']));
    expect(slice.curMedia!.artist, '歌手');
    expect(slice.curMedia!.duration, const Duration(seconds: 90));
    expect(player.urls.single, 'https://example.com/3.mp3');
  });

  test('空列表和分页失败保留原队列', () async {
    setupPlayer();
    await slice.setQueue([track('old')], autoPlay: false);
    reply = (_) => {
          'code': 200,
          'data': {'records': [], 'total': 0}
        };
    await expectLater(slice.playAll(url: HomeU.recentUp, total: 0),
        throwsA(isA<ApiRequestException>()));
    reply = (r) => r.queryParameters['pageNo'] == 1
        ? {
            'code': 200,
            'data': {
              'records': [song(5)],
              'total': 2
            }
          }
        : {'code': 403};
    await expectLater(slice.playAll(url: HomeU.recentUp, total: 1),
        throwsA(isA<ApiRequestException>()));
    expect(slice.curMedia!.id, 'old');
    expect(player.urls, isEmpty);
  });

  test('先点的歌单后返回时不覆盖新歌单', () async {
    setupPlayer();
    final slow = Completer<Object>();
    reply = (r) => r.path.startsWith(MusicU.musList) ? slow.future : page(2);
    final first = slice.playAll(url: '${MusicU.musList}/1', total: 1);
    await slice.playAll(url: '${ExploreU.musListdetail}/2', total: 1);
    slow.complete(page(1));
    await first;
    expect(player.urls.single, 'https://example.com/2.mp3');
  });
}
