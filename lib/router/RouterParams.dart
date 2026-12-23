import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
class RouterParams {
  static const type = 'type';
  static String link = "link";
  static String title = "title";
}


extension GoRouterExtension on BuildContext {
  Future<T?> pushWithQuery<T extends Object?>(
      String location,
      Map<String, Object?> params, {
        Object? extra,
      }) {
    final uri = Uri.parse(location);

    // 过滤 null，并统一转换为字符串
    final queryParams = <String, String>{
      ...uri.queryParameters,
      for (final entry in params.entries)
        if (entry.value != null)
          entry.key: entry.value.toString(),
    };

    final newUri = uri.replace(
      queryParameters: queryParams,
    );

    return GoRouter.of(this).push<T>(
      newUri.toString(),
      extra: extra,
    );
  }
}
