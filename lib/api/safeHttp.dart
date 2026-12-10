part of 'index.dart';

class ApiResponse<T> {
  final T? success;
  final String? error;
  final ResErrorType f;
  final int? statusCode;
  final int? businessCode;

  /// Remaining cooldown in seconds, supplied by a rate-limited response.
  final int? retryAfter;

  const ApiResponse({
    this.success,
    this.error,
    this.f = ResErrorType.request,
    this.statusCode,
    this.businessCode,
    this.retryAfter,
  });

  bool get ok => error == null;
}

/// 错误分类（可按需精简/扩展）
enum ResErrorType {
  request, // 业务/参数类问题、4xx等
  network, // 网络不可达、断网
  timeout, // 连接/发送/接收超时 or 408
  server, // 5xx
  cancel, // 请求被取消
  io, // IO 层错误（很少单独区分到）
  exception, // 其它未知异常
}

/// 安全调用（高阶函数）
Future<ApiResponse<T>> safeService<T>(Future<T> Function() apiCall) async {
  try {
    final data = await apiCall();
    return ApiResponse<T>(success: data);
  } on DioException catch (e, _) {
    final type = _mapDioError(e);
    final msg = _dioErrorMessage(e);
    final body = e.response?.data;
    return ApiResponse<T>(
      error: msg,
      f: type,
      statusCode: e.response?.statusCode,
      retryAfter: _retryAfterSeconds(body is Map ? body['retryAfter'] : null) ??
          _retryAfterSeconds(e.response?.headers.value('Retry-After')),
      businessCode:
          body is Map && body['code'] is int ? body['code'] as int : null,
    );
  } catch (e, _) {
    // 这里可以对接你自己的日志系统
    // LoggerUtil.error(e.toString(), Optional.of("Imperative Error"));
    return ApiResponse<T>(
      success: null,
      error: '响应处理失败，请稍后重试',
      f: ResErrorType.exception,
    );
  }
}

/// 将 DioException 映射成你的 ResErrorType
ResErrorType _mapDioError(DioException e) {
  // 先按 Dio 层面的错误类型兜底
  switch (e.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
      // case DioExceptionType.transformTimeout:
      return ResErrorType.timeout;
    case DioExceptionType.badCertificate:
    case DioExceptionType.connectionError:
      return ResErrorType.network;
    case DioExceptionType.cancel:
      return ResErrorType.cancel;
    case DioExceptionType.unknown:
    case DioExceptionType.badResponse:
      // 继续看 HTTP 状态码
      break;
  }

  final status = e.response?.statusCode;
  if (status != null) {
    if (status == 408) return ResErrorType.timeout;
    if (status >= 500) return ResErrorType.server;
    if (status >= 400) return ResErrorType.request;
  }
  // 没有状态码，按网络错误或未知处理
  return e.type == DioExceptionType.connectionError
      ? ResErrorType.network
      : ResErrorType.exception;
}

/// Judge connectivity from the actual request; a connected Wi-Fi alone does
/// not guarantee that the backend is reachable.
String _dioErrorMessage(DioException e) {
  switch (_mapDioError(e)) {
    case ResErrorType.network:
      return '网络连接失败，请检查网络后重试';
    case ResErrorType.timeout:
      return '请求超时，请稍后重试';
    case ResErrorType.cancel:
      return '请求已取消';
    case ResErrorType.server:
      return _extractDioMessage(e) ?? '服务器暂时不可用，请稍后重试';
    default:
      return _extractDioMessage(e) ?? '请求失败，请稍后重试';
  }
}

/// 抽取后端返回的可读错误信息
String? _extractDioMessage(DioException e) {
  final data = e.response?.data;
  if (data == null) return null;
  // 常见后端格式适配：{ msg: "...", message: "...", error: "...", detail: "..." }
  if (data is Map) {
    for (final k in const ['msg', 'message', 'error', 'detail']) {
      final v = data[k];
      if (v is String && v.trim().isNotEmpty) return v;
    }
  }
  if (data is String && data.trim().isNotEmpty) return data;
  return null;
}

/// Accept numeric seconds from JSON or a Retry-After header.
int? _retryAfterSeconds(Object? value) {
  final seconds = value is num
      ? value
      : value is String
          ? num.tryParse(value.trim())
          : null;
  if (seconds == null || !seconds.isFinite || seconds < 0) return null;
  return seconds.ceil();
}
