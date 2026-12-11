import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:window_manager/window_manager.dart';

/// Kept separate from responsive layout: a narrow desktop is still a desktop.
bool get hasDesktopWindow =>
    !kIsWeb &&
    const {
      TargetPlatform.macOS,
      TargetPlatform.windows,
      TargetPlatform.linux,
    }.contains(defaultTargetPlatform);

Future<void> initializeDesktopWindow() async {
  if (!hasDesktopWindow) return;
  await windowManager.ensureInitialized();
  await windowManager.waitUntilReadyToShow(const WindowOptions(
    size: Size(1080, 736),
    minimumSize: Size(414, 736),
    title: 'Transient Music',
    titleBarStyle: TitleBarStyle.hidden,
    windowButtonVisibility: true,
  ));
}
