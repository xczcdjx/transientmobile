import 'package:dio/dio.dart';
import 'package:talker_flutter/talker_flutter.dart';

/// Log request metadata only. Credentials, bodies, query values and exception
/// messages (which can contain full URLs or response bodies) stay out of logs.
class HttpLogInterceptor extends Interceptor {
  HttpLogInterceptor(this.talker);

  final Talker talker;
  final _timers = Expando<Stopwatch>();

  String _label(RequestOptions options) =>
      '${options.method} ${options.uri.path}';

  String _elapsed(RequestOptions options) {
    final timer = _timers[options];
    timer?.stop();
    _timers[options] = null;
    return '${timer?.elapsedMilliseconds ?? 0} ms';
  }

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    _timers[options] = Stopwatch()..start();
    talker.info('HTTP → ${_label(options)}');
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    talker.info('HTTP ← ${_label(response.requestOptions)} '
        '${response.statusCode} (${_elapsed(response.requestOptions)})');
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    talker.error('HTTP ✕ ${_label(err.requestOptions)} '
        '${err.response?.statusCode ?? '-'} ${err.type.name} '
        '(${_elapsed(err.requestOptions)})');
    handler.next(err);
  }
}
