part of 'index.dart';

class Http {
  static final Http _instance = Http._internal();
  factory Http() => _instance;

  late Dio dio;
  FutureOr<void> Function()? onUnauthorized;
  bool _handlingUnauthorized = false;

  Future<void> _handleUnauthorized() async {
    if (_handlingUnauthorized || onUnauthorized == null) return;
    _handlingUnauthorized = true;
    try {
      await onUnauthorized!.call();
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

    // 请求拦截器
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final hasRequestAuthorization = options.headers.keys.any(
                (key) => key.toLowerCase() == 'authorization',
          );
          /*if (!hasRequestAuthorization) {
            final token = Get.isRegistered<AuthService>()
                ? AuthService.to.token
                : '';
            if (token.isNotEmpty) {
              options.headers['Authorization'] = token;
            }
          }
          Log.i("➡️ 请求: ${options.method} ${options.uri}");*/
          handler.next(options);
        },
        onResponse: (response, handler) async {
          if (response.requestOptions.extra['sensitiveResponse'] != true) {
            // Log.i("✅ 响应: ${response.statusCode} ${response.data}");
          }
          if (response.statusCode == 401) {
            await _handleUnauthorized();
          }
          handler.next(response);
        },
        onError: (DioException e, handler) async {
          // Log.e("❌ 错误: ${e.message}");
          if (e.response?.statusCode == 401) {
            await _handleUnauthorized();
          }
          handler.next(e);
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
