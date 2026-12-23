import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:transientmobile/store/index.dart';
import 'package:hive_ce/hive.dart';
import 'package:transientmobile/api/index.dart';
import 'package:transientmobile/constants/index.dart';
import 'package:transientmobile/service/recent_play.dart';
import 'package:transientmobile/utils/HiveUtil.dart';

MediaItem song(int i) => MediaItem(id: '$i', title: '歌曲$i');

MusPlaySlice _noPlayback() => fail('同步记录不应启动播放器');

void main() {
  testWidgets('满一秒才记录，切换账号不重复记录正在播放的歌', (tester) async {
    final guest = RecentPlay(Dio(), player: _noPlayback);
    final account = RecentPlay(
      Dio(),
      player: _noPlayback,
      token: 'a',
      account: 1,
    );
    var owner = guest;
    var current = song(1);
    final stream = StreamController<PlaybackState>(sync: true);
    final tracker = RecentPlayTracker(() => owner)
      ..listenTo(stream.stream, () => current);
    final ready = PlaybackState(
      playing: true,
      processingState: AudioProcessingState.ready,
    );
    stream.add(ready);
    await tester.pump(const Duration(milliseconds: 900));
    current = song(2);
    stream.add(ready);
    await tester.pump(const Duration(seconds: 1));
    expect(guest.items.single.id, '2');
    owner = account;
    stream.add(ready);
    await tester.pump(const Duration(seconds: 1));
    expect(account.items, isEmpty);
    tracker.dispose();
    unawaited(stream.close());
    guest.dispose();
    account.dispose();
  });

  group('最近播放同步', () {
    late Directory dir;
    late Dio dio;
    late List<RequestOptions> requests;
    late FutureOr<void> Function(RequestOptions options) beforeReply;
    setUp(() async {
      dir = await Directory.systemTemp.createTemp('recent-play-');
      Hive.init(dir.path);
      await HiveUtil.openBox(HiveKeys.music);
      requests = [];
      beforeReply = (_) {};
      dio = Dio()..options.headers['Authorization'] = 'a';
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (r, h) async {
            requests.add(r);
            await beforeReply(r);
            if (r.path == UserU.info) {
              h.resolve(
                Response(
                  requestOptions: r,
                  statusCode: 200,
                  data: {
                    'code': 200,
                    'data': {'id': 1},
                  },
                ),
              );
              return;
            }
            final page = r.queryParameters['pageNo'] ?? 1;
            h.resolve(
              Response(
                requestOptions: r,
                statusCode: 200,
                data: {
                  'code': 200,
                  'data': r.method == 'POST'
                      ? {
                          'syncedIds': [
                            for (final row in r.data['musics']) row['musicId'],
                          ],
                          'skippedIds': [],
                        }
                      : {
                          'total': 11,
                          'records': [
                            for (
                              int i = page == 1 ? 1 : 11;
                              i <= (page == 1 ? 10 : 11);
                              i++
                            )
                              {
                                'id': i,
                                'name': '歌曲$i',
                                'playDate': DateTime.utc(
                                  2026,
                                  1,
                                  12 - i,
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
    });
    tearDown(() async {
      await Hive.close();
      await dir.delete(recursive: true);
    });

    test('清空时等待在途上传，保留清空期间的新播放和游客记录', () async {
      final guest = RecentPlay(dio, player: _noPlayback)..record(song(99));
      final history = RecentPlay(
        dio,
        player: _noPlayback,
        token: 'a',
        account: 1,
      );
      final started = Completer<void>();
      final release = Completer<void>();
      final uploaded = Completer<void>();
      beforeReply = (r) async {
        if (requests.length == 1) {
          started.complete();
          await release.future;
        } else if (requests.length == 3) {
          uploaded.complete();
        }
      };
      history.record(song(1));
      await started.future;
      final clearing = history.clearAll();
      history.record(song(2));
      release.complete();
      await clearing;
      await uploaded.future.timeout(const Duration(seconds: 2));
      expect(history.items.single.id, '2');
      final restored = RecentPlay(
        dio,
        player: _noPlayback,
        token: 'a',
        account: 1,
      );
      expect(restored.items.single.id, '2');
      expect(requests.map((r) => r.method), ['POST', 'DELETE', 'POST']);
      expect(guest.items.single.id, '99');
      guest.dispose();
      restored.dispose();
      history.dispose();
    });

    test('获取登录资料后自动同步，退出后恢复游客记录', () async {
      await HiveUtil.openBox(HiveKeys.user);
      final old = Http().dio;
      Http().dio = dio;
      final container = ProviderContainer();
      addTearDown(() {
        container.dispose();
        Http().dio = old;
      });
      final sent = Completer<void>();
      beforeReply = (r) {
        if (r.path == MineU.recentPlay) sent.complete();
      };
      container.listen(
        recentPlayProvider.notifier,
        (_, __) {},
        fireImmediately: true,
      );
      container.read(recentPlayProvider).record(song(32));
      final user = container.read(userProvider.notifier);
      await user.setToken('a');
      await container.pump();
      expect(requests, isEmpty);
      await user.info();
      await container.pump();
      await sent.future.timeout(const Duration(seconds: 2));
      expect(requests.map((r) => r.path), [UserU.info, MineU.recentPlay]);
      expect(
        container.read(recentPlayProvider).items.any((s) => s.id == '32'),
        isFalse,
      );
      await user.clear();
      await container.pump();
      expect(container.read(recentPlayProvider).items.single.id, '32');
    });

    test('游客与账号隔离，登录后仅补传本账号待同步的歌曲，再分页读取', () async {
      final guest = RecentPlay(dio, player: _noPlayback)
        ..record(song(21))
        ..record(song(22))
        ..record(song(21));
      guest.dispose();
      final offline = RecentPlay(
        dio,
        player: _noPlayback,
        token: 'old',
        account: 1,
      )..record(song(3));
      offline.dispose();
      final account = RecentPlay(
        dio,
        player: _noPlayback,
        token: 'a',
        account: 1,
      );
      await account.refresh();
      expect(requests.map((r) => r.path), [
        MineU.recentPlayMul,
        MineU.recentPlay,
      ]);
      expect(requests.first.data['musics'].single['musicId'], 3);
      expect(requests.last.queryParameters['pageSize'], 10);
      expect(account.items.length, 10);
      expect(account.hasMore, isTrue);
      await account.next();
      expect(account.items.length, 11);
      expect(account.hasMore, isFalse);
      expect(requests.where((r) => r.method == 'POST'), hasLength(1));
      account.dispose();
      final restored = RecentPlay(dio, player: _noPlayback);
      expect(restored.items.map((e) => e.id), ['21', '22']);
      restored.dispose();
    });

    test('同步途中重播同一首歌会补传新时间', () async {
      final history = RecentPlay(
        dio,
        player: _noPlayback,
        token: 'a',
        account: 1,
      );
      beforeReply = (r) {
        if (requests.length == 1) history.record(song(1));
      };
      history.record(song(1));
      await history.refresh();
      expect(requests.map((r) => r.method), ['POST', 'POST', 'GET']);
      expect(history.items.where((e) => e.id == '1'), hasLength(1));
      history.dispose();
    });

    test('切换账号后忽略原账号的迟到响应', () async {
      final history = RecentPlay(
        dio,
        player: _noPlayback,
        token: 'a',
        account: 1,
      );
      beforeReply = (r) {
        dio.options.headers['Authorization'] = 'b';
      };
      await history.refresh();
      expect(history.items, isEmpty);
      history.dispose();
    });
  });
}
