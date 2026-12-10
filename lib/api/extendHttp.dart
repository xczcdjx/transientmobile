part of 'index.dart';

extension BaseApiResponseExt<T> on ApiResponse<Response<BaseRes<T>>> {
  T? get sucRes => success?.data?.data;

  bool get isSuc {
    return ok && success?.data?.code == 200;
  }

  String? get message {
    return success?.data?.message ?? error;
  }
}

/// Used by opt-in throwing helpers; safe requests still return ApiResponse.
class ApiRequestException implements Exception {
  const ApiRequestException({
    required this.message,
    this.statusCode,
    this.businessCode,
    this.retryAfter,
    this.type = ResErrorType.request,
  });

  final String message;
  final int? statusCode;
  final int? businessCode;
  final int? retryAfter;
  final ResErrorType type;

  @override
  String toString() => message;
}

extension BaseApiResponseUnwrap<T> on ApiResponse<Response<BaseRes<T>>> {
  /// Returns decoded data, or throws for transport/business/empty-data failures.
  /// Use a nullable T (or void) when a successful response may omit data.
  T unwrap({Exception Function(ApiRequestException error)? onError}) {
    ApiRequestException failure(String message, ResErrorType type) =>
        ApiRequestException(
          message: message,
          statusCode: statusCode ?? success?.statusCode,
          businessCode: businessCode ?? success?.data?.code,
          retryAfter: retryAfter,
          type: type,
        );

    if (!isSuc) {
      final text = message;
      final error = failure(
        text == null || text.trim().isEmpty ? 'Request failed' : text,
        f,
      );
      throw onError?.call(error) ?? error;
    }
    final data = sucRes;
    if (data is T) return data;
    final error = failure('Response data is missing', ResErrorType.exception);
    throw onError?.call(error) ?? error;
  }
}

extension BaseApiResponseFutureExt<T>
    on Future<ApiResponse<Response<BaseRes<T>>>> {
  /// Opt into Future error handling: request.unwrap().then(...).catchError(...).
  Future<T> unwrap({
    Exception Function(ApiRequestException error)? onError,
  }) async {
    return (await this).unwrap(onError: onError);
  }
}
