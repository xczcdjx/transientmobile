import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/api/index.dart';
import 'package:transientmobile/service/music_playback_repository.dart';

class _Adapter implements HttpClientAdapter {
  String body;
  _Adapter(this.body);
  RequestOptions? request;
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? stream,
      Future<void>? cancelFuture) async {
    request = options;
    return ResponseBody.fromString(body, 200, headers: {
      Headers.contentTypeHeader: ['application/json']
    });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('POST playback endpoint parses variants and filters empty URLs',
      () async {
    final adapter = _Adapter('''{"code":200,"message":"ok","data":[
      {"id":2,"quality":"lossless","format":"flac","size":"9007199254740993","duration":200,"musUrl":"/mediaMus/a.flac","bitrate":"1000000","sampleRate":96000},
      {"id":3,"musUrl":""}
    ]}''');
    final dio = Dio(BaseOptions(baseUrl: 'https://example.com/client'))
      ..httpClientAdapter = adapter;
    final result =
        await MusicPlaybackRepository(dio: dio).load('42', CancelToken());
    expect(adapter.request?.method, 'POST');
    expect(adapter.request?.path, '/music/playback/42');
    expect(result, hasLength(1));
    expect(result.single.size, '9007199254740993');
    expect(result.single.description, contains('1000 kbps'));
    expect(result.single.description, contains('96 kHz'));
    adapter.body = '{"code":403,"message":"Unavailable"}';
    await expectLater(
        MusicPlaybackRepository(dio: dio).load('42', CancelToken()),
        throwsA(isA<ApiRequestException>()));
    dio.close();
  });
}
