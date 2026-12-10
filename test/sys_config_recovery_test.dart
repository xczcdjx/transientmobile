import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/api/index.dart';
import 'package:transientmobile/store/index.dart';
import 'package:transientmobile/utils/media_url.dart';

class _Adapter implements HttpClientAdapter {
  int calls = 0;
  int status = 200;
  Completer<void>? pending;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? stream,
      Future<void>? cancelFuture) async {
    calls++;
    await pending?.future;
    return ResponseBody.fromString(
        '{"code":200,"data":{"staticUrl":"https://media.example.com"}}', status,
        headers: {
          Headers.contentTypeHeader: ['application/json']
        });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late ProviderContainer container;
  late _Adapter adapter;
  setUp(() {
    container = ProviderContainer();
    adapter = _Adapter();
    Http().dio.httpClientAdapter = adapter;
  });
  tearDown(() => container.dispose());

  test('failed startup retries configuration and updates image/audio base URL',
      () async {
    final store = container.read(sysConfigProvider.notifier);
    adapter.status = 503;
    await store.initConfig();
    expect(container.read(sysConfigProvider).staticUrl, isNull);
    adapter.status = 200;
    await store.initConfig(onlyIfMissing: true);
    final domain = container.read(sysConfigProvider).staticUrl;
    expect(adapter.calls, 2);
    expect(mergeStaticLink('/mediaLg/a.jpg', domain),
        'https://media.example.com/mediaLg/a.jpg');
    expect(mergeStaticLink('/mediaMus/a.mp3', domain),
        'https://media.example.com/mediaMus/a.mp3');
    // Initial online notification does not repeat a successful startup request.
    await store.initConfig(onlyIfMissing: true);
    expect(adapter.calls, 2);
    // Subsequent real recoveries may refresh configuration.
    await store.initConfig();
    expect(adapter.calls, 3);
    adapter.status = 503;
    await store.initConfig();
    expect(container.read(sysConfigProvider).staticUrl, domain,
        reason: '刷新失败时保留已加载的有效配置');
  });

  test('overlapping configuration refreshes share one request', () async {
    final store = container.read(sysConfigProvider.notifier);
    adapter.pending = Completer<void>();
    final first = store.initConfig();
    final second = store.initConfig();
    expect(identical(first, second), isTrue);
    adapter.pending!.complete();
    await Future.wait([first, second]);
    expect(adapter.calls, 1);
    expect(container.read(sysConfigProvider).staticUrl,
        'https://media.example.com');
  });
}
