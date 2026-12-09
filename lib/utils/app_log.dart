import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:talker_flutter/talker_flutter.dart';

/// Shared, bounded in-memory log. History is cleared when the process exits.
class AppLog {
  static final talker = TalkerFlutter.init(
    settings: TalkerSettings(
      useConsoleLogs: kDebugMode,
      useHistory: true,
      maxHistoryItems: 1000,
    ),
  );

  /// Initialize bindings and runApp in the same zone, including async startup.
  static void run(Future<void> Function() start) {
    runZonedGuarded(() async {
      final previousHandler = FlutterError.onError;
      FlutterError.onError = (details) {
        talker.handle(details.exception, details.stack, 'Flutter 框架异常');
        previousHandler?.call(details);
      };
      PlatformDispatcher.instance.onError = (error, stack) {
        talker.handle(error, stack, '未处理的平台回调异常');
        return true;
      };
      info('应用启动');
      await start();
      info('应用初始化完成');
    }, (error, stack) {
      talker.handle(error, stack, '未处理的 Dart 异常');
    });
  }

  static void debug(String message) => talker.debug(message);
  static void info(String message) => talker.info(message);
  static void warning(String message, [Object? error, StackTrace? stack]) =>
      talker.warning(message, error, stack);
  static void error(String message, [Object? error, StackTrace? stack]) =>
      talker.error(message, error, stack);
}
