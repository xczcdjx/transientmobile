import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart';
import 'package:transientmobile/utils/http_log_interceptor.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.status);
  final int status;
  @override
  Future<ResponseBody> fetch(RequestOptions options,
          Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async =>
      ResponseBody.fromString('{"token":"response-secret"}', status, headers: {
        Headers.contentTypeHeader: ['application/json']
      });
  @override
  void close({bool force = false}) {}
}

void main() {
  late Talker talker;
  late Dio dio;
  setUp(() {
    talker = Talker(settings: TalkerSettings(useConsoleLogs: false));
    dio = Dio(BaseOptions(baseUrl: 'https://example.com'))
      ..interceptors.add(HttpLogInterceptor(talker));
  });
  tearDown(() => dio.close(force: true));

  test('success preserves response and logs metadata without secrets',
      () async {
    dio.httpClientAdapter = _Adapter(200);
    final response = await dio.post('/login?token=query-secret',
        data: {'password': 'body-secret'},
        options: Options(headers: {'Authorization': 'header-secret'}));
    expect(response.data['token'], 'response-secret');
    final logs = talker.history.map((e) => e.generateTextMessage()).join('\n');
    expect(logs, contains('POST /login'));
    expect(logs, contains('200'));
    expect(logs, contains('ms'));
    expect(logs, isNot(contains('secret')));
    expect(talker.history, hasLength(2));
  });

  test('failure still reaches caller and omits URL queries and bodies',
      () async {
    dio.httpClientAdapter = _Adapter(401);
    await expectLater(
        dio.get('/account?token=query-secret',
            options: Options(extra: {'sensitiveResponse': true})),
        throwsA(isA<DioException>()
            .having((e) => e.response?.statusCode, 'status', 401)));
    final logs = talker.history.map((e) => e.generateTextMessage()).join('\n');
    expect(logs, contains('401 badResponse'));
    expect(logs, isNot(contains('secret')));
    expect(talker.history, hasLength(2));
  });
}
