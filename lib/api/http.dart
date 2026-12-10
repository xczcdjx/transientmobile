part of 'index.dart';

class Http {
  static final Http _instance = Http._internal();
  factory Http() => _instance;

  late Dio dio;
  FutureOr<void> Function(String token)? onUnauthorized;
  void Function(String)? _errorPresenter;
  String? _pendingError;

  /// Startup requests can fail before the toast overlay exists.
  void setErrorPresenter(void Function(String)? presenter) {
    _errorPresenter = presenter;
    final pending = _pendingError;
    if (presenter != null && pending != null) {
      _pendingError = null;
      presenter(pending);
    }
  }

  String? _lastError;
  DateTime? _lastErrorAt;

  /// Coalesce concurrent request failures into one visible message.
  void showError(String message) {
    final now = DateTime.now();
    if (_lastError == message &&
        _lastErrorAt != null &&
        now.difference(_lastErrorAt!) < const Duration(seconds: 3)) return;
    _lastError = message;
    _lastErrorAt = now;
    final presenter = _errorPresenter;
    if (presenter == null) {
      _pendingError = message;
    } else {
      presenter(message);
    }
  }

  bool _handlingUnauthorized = false;

  Future<void> _handleUnauthorized(RequestOptions request) async {
    final token = request.headers['Authorization'];
    // Public requests and late responses from an old session cannot log out
    // the currently signed-in account.
    if (token is! String ||
        token.isEmpty ||
        token != dio.options.headers['Authorization'] ||
        _handlingUnauthorized ||
        onUnauthorized == null) return;
    _handlingUnauthorized = true;
    try {
      await onUnauthorized!.call(token);
    } finally {
      _handlingUnauthorized = false;
    }
  }

  Http._internal() {
    dio = Dio(
      BaseOptions(
        baseUrl: BaseU.baseUrl, // 统一配置baseUrl
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
        headers: {"Content-Type": "application/json"},
      ),
    );

    dio.interceptors.add(HttpLogInterceptor(AppLog.talker));

    // 请求拦截器
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          handler.next(options);
        },
        onResponse: (response, handler) async {
          if (response.statusCode == 401) {
            await _handleUnauthorized(response.requestOptions);
          }
          handler.next(response);
        },
        onError: (DioException e, handler) async {
          if (e.response?.statusCode == 401) {
            await _handleUnauthorized(e.requestOptions);
          }
          final type = _mapDioError(e);
          if (type == ResErrorType.network || type == ResErrorType.timeout) {
            final message = _dioErrorMessage(e);
            showError(message);
            handler.next(e.copyWith(message: message));
          } else {
            handler.next(e);
          }
        },
      ),
    );
  }

  /// GET 请求
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return await dio.get(
      path,
      queryParameters: queryParameters,
      options: options,
    );
  }

  /// POST 请求
  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Options? options,
  }) async {
    return await dio.post(path, data: data, options: options);
  }

  /// PUT 请求
  Future<Response<T>> put<T>(
    String path, {
    dynamic data,
    Options? options,
  }) async {
    return await dio.put(path, data: data, options: options);
  }

  /// DELETE 请求
  Future<Response<T>> delete<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return await dio.delete(
      path,
      queryParameters: queryParameters,
      options: options,
    );
  }
}
