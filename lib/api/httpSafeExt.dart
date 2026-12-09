// http_safe_ext.dart
part of 'index.dart';
typedef ResponseDecoder<T> = T Function(Object? json);
extension HttpSafe on Http {
  Future<ApiResponse<Response<T>>> safeGet<T>(
      String path, {
        Map<String, dynamic>? queryParameters,
        Options? options,
      }) {
    return safeService<Response<T>>(
          () => get<T>(path, queryParameters: queryParameters, options: options),
    );
  }

  Future<ApiResponse<Response<T>>> safePost<T>(
      String path, {
        dynamic data,
        Options? options,
      }) {
    return safeService<Response<T>>(
          () => post<T>(path, data: data, options: options),
    );
  }

  Future<ApiResponse<Response<T>>> safePut<T>(
      String path, {
        dynamic data,
        Options? options,
      }) {
    return safeService<Response<T>>(
          () => put<T>(path, data: data, options: options),
    );
  }

  Future<ApiResponse<Response<T>>> safeDelete<T>(
      String path, {
        Map<String, dynamic>? queryParameters,
        Options? options,
      }) {
    return safeService<Response<T>>(
          () => delete<T>(path, queryParameters: queryParameters, options: options),
    );
  }

  Future<ApiResponse<Response<T>>> safeGetJson<T>(
      String path, {
        Map<String, dynamic>? queryParameters,
        Options? options,
        required ResponseDecoder<T> fromJson,
      }) {
    return safeService<Response<T>>(() async {
      final response = await get<dynamic>(
        path,
        queryParameters: queryParameters,
        options: options,
      );

      return Response<T>(
        data: fromJson(response.data),
        requestOptions: response.requestOptions,
        statusCode: response.statusCode,
        statusMessage: response.statusMessage,
        headers: response.headers,
        extra: response.extra,
        redirects: response.redirects,
        isRedirect: response.isRedirect,
      );
    });
  }

  Future<ApiResponse<Response<T>>> safePostJson<T>(
      String path, {
        dynamic data,
        Options? options,
        required ResponseDecoder<T> fromJson,
      }) {
    return safeService<Response<T>>(() async {
      final response = await post<dynamic>(path, data: data, options: options);

      return Response<T>(
        data: fromJson(response.data),
        requestOptions: response.requestOptions,
        statusCode: response.statusCode,
        statusMessage: response.statusMessage,
        headers: response.headers,
        extra: response.extra,
        redirects: response.redirects,
        isRedirect: response.isRedirect,
      );
    });
  }

  Future<ApiResponse<Response<T>>> safePutJson<T>(
      String path, {
        dynamic data,
        Options? options,
        required ResponseDecoder<T> fromJson,
      }) {
    return safeService<Response<T>>(() async {
      final response = await put<dynamic>(path, data: data, options: options);

      return Response<T>(
        data: fromJson(response.data),
        requestOptions: response.requestOptions,
        statusCode: response.statusCode,
        statusMessage: response.statusMessage,
        headers: response.headers,
        extra: response.extra,
        redirects: response.redirects,
        isRedirect: response.isRedirect,
      );
    });
  }

  Future<ApiResponse<Response<T>>> safeDeleteJson<T>(
      String path, {
        required ResponseDecoder<T> fromJson,
      }) {
    return safeService<Response<T>>(() async {
      final response = await delete<dynamic>(path);
      return Response<T>(
        data: fromJson(response.data),
        requestOptions: response.requestOptions,
        statusCode: response.statusCode,
        statusMessage: response.statusMessage,
        headers: response.headers,
      );
    });
  }
}
