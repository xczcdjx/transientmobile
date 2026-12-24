import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:oktoast/oktoast.dart';
import 'package:transientmobile/api/index.dart';
import 'package:transientmobile/constants/index.dart';
import 'package:transientmobile/store/index.dart';
import 'package:transientmobile/utils/HiveUtil.dart';
import 'package:transientmobile/widgets/request_error_host.dart';

class _Adapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  int status = 200;
  String body = '{"code":200,"data":{"id":1,"username":"cached-user"}}';
  DioExceptionType? failure;
  Completer<void>? pending;
  Completer<void>? started;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? stream,
      Future<void>? cancelFuture) async {
    requests.add(options);
    started?.complete();
    await pending?.future;
    if (failure != null) {
      throw DioException(requestOptions: options, type: failure!);
    }
    return ResponseBody.fromString(body, status, headers: {
      Headers.contentTypeHeader: ['application/json']
    });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late Directory directory;
  late UserSlice user;
  late _Adapter adapter;
  final http = Http();

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('session-network-test');
    Hive.init(directory.path);
    await HiveUtil.openBox(HiveKeys.user);
    adapter = _Adapter();
    http.dio.httpClientAdapter = adapter;
    user = UserSlice();
    await user.setToken('Bearer saved-token');
    await user.info();
  });

  tearDown(() async {
    user.dispose();
    http.dio.options.headers.remove('Authorization');
    await Hive.close();
    await directory.delete(recursive: true);
  });

  test('favorites require login and send the correct target type', () async {
    adapter.requests.clear();
    for (final kind in FavoriteKind.values) {
      adapter.body = '{"code":200,"data":{"likeRecords":{"musicIds":[5],"singerIds":[6],"musicListIds":[7]}}}';
      final id = 5 + kind.index;
      expect(await user.toggleFavorite(kind, '$id'), isTrue);
      final request = adapter.requests[adapter.requests.length - 2];
      expect(request.method, 'POST');
      expect(request.path, MineU.favorite);
      expect(request.data, {'id': id, 'type': '${kind.index + 1}'});
      expect(adapter.requests.last.path, MineU.favoriteIds);
      expect(user.state.containsFavorite(kind, '$id'), isTrue);
    }
    adapter.body = '{"code":403,"msg":"失败"}';
    await expectLater(user.toggleFavorite(FavoriteKind.song, '5'),
        throwsA(isA<ApiRequestException>()));
    expect(user.state.containsFavorite(FavoriteKind.song, '5'), isTrue);
    adapter.body = '{"code":200,"data":{"likeRecords":{"musicIds":[]}}}';
    expect(await user.toggleFavorite(FavoriteKind.song, '5'), isFalse);
    await user.clear();
    adapter.requests.clear();
    expect(await user.toggleFavorite(FavoriteKind.song, '5'), isNull);
    await user.getFavoriteIds();
    expect(adapter.requests, isEmpty);
    expect(user.state.containsFavorite(FavoriteKind.playlist, '7'), isFalse);
  });

  test('duplicate taps and stale account writes are ignored', () async {
    adapter.requests.clear();
    adapter.started = Completer<void>();
    adapter.pending = Completer<void>();
    final pending = user.toggleFavorite(FavoriteKind.song, '42');
    await adapter.started!.future;
    expect(await user.toggleFavorite(FavoriteKind.song, '42'), isNull);
    await user.setToken('Bearer another');
    adapter.pending!.complete();
    expect(await pending, isNull);
    expect(adapter.requests, hasLength(1));
    expect(user.state.containsFavorite(FavoriteKind.song, '42'), isFalse);
  });

  Future<void> mount(WidgetTester tester) async {
    await tester.pumpWidget(const RequestErrorHost(
        child: MaterialApp(home: Scaffold(body: Text('App')))));
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    dismissAllToast(showAnim: false);
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
  }

  testWidgets(
      'network, timeout, server, business and malformed responses keep session',
      (tester) async {
    await mount(tester);
    for (final failure in [
      DioExceptionType.connectionError,
      DioExceptionType.receiveTimeout,
      null,
    ]) {
      adapter.failure = failure;
      adapter.status = 503;
      await tester.runAsync(() async {
        await expectLater(user.info(true), throwsA(isA<ApiRequestException>()));
      });
      expect(user.isLogin, isTrue);
      expect(http.dio.options.headers['Authorization'], 'Bearer saved-token');
      expect(user.state.info.username, 'cached-user');
      expect(
          HiveUtil.get<Map>(StorageKeys.userSession,
              boxName: HiveKeys.user)?['token'],
          'Bearer saved-token');
    }
    adapter.status = 200;
    for (final body in [
      '{"code":403,"message":"无权限"}',
      '{"code":200,"data":42}'
    ]) {
      adapter.body = body;
      await tester.runAsync(() async {
        await expectLater(user.info(true), throwsA(isA<ApiRequestException>()));
      });
      expect(user.isLogin, isTrue);
      expect(user.state.info.username, 'cached-user');
    }
    await tester.pump();
    expect(find.text('响应处理失败，请稍后重试'), findsOneWidget);
    await finish(tester);
  });

  testWidgets(
      'HTTP 401 from any authenticated endpoint clears persisted session',
      (tester) async {
    await mount(tester);
    adapter.status = 401;
    await tester.runAsync(() async {
      final result = await http.safeGet<dynamic>('/another-protected-endpoint');
      expect(result.statusCode, 401);
    });
    expect(user.isLogin, isFalse);
    expect(http.dio.options.headers.containsKey('Authorization'), isFalse);
    expect(HiveUtil.get<Map>(StorageKeys.userSession, boxName: HiveKeys.user),
        isNull);
    await finish(tester);
  });

  testWidgets('startup network errors wait until the toast host is mounted',
      (tester) async {
    adapter.failure = DioExceptionType.connectionError;
    await tester.runAsync(() async {
      final result = await http.safeGet<dynamic>('/systemConfig');
      expect(result.f, ResErrorType.network);
      expect(result.error, '网络连接失败，请检查网络后重试');
    });
    expect(user.isLogin, isTrue);
    expect(tester.takeException(), isNull);
    await mount(tester);
    await tester.pump();
    expect(find.text('网络连接失败，请检查网络后重试'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('late 401 from an old account leaves the new account logged in',
      (tester) async {
    await mount(tester);
    adapter.status = 401;
    await tester.runAsync(() async {
      adapter.pending = Completer<void>();
      adapter.started = Completer<void>();
      final request = http.safeGet<dynamic>('/protected-endpoint');
      await adapter.started!.future;
      await user.setToken('Bearer new-token');
      adapter.pending!.complete();
      await request;
    });
    expect(user.isLogin, isTrue);
    expect(user.state.token, 'Bearer new-token');
    expect(
        HiveUtil.get<Map>(StorageKeys.userSession,
            boxName: HiveKeys.user)?['token'],
        'Bearer new-token');
    await finish(tester);
  });
}
