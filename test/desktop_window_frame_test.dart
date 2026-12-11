import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/service/desktop_window.dart';
import 'package:transientmobile/widgets/desktop_window_frame.dart';
import 'package:window_manager/window_manager.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('window_manager');
  final calls = <MethodCall>[];
  var maximized = false;

  setUp(() {
    calls.clear();
    maximized = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'isMaximized') return maximized;
      if (call.method.startsWith('is')) return false;
      return null;
    });
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  for (final platform in [
    TargetPlatform.macOS,
    TargetPlatform.windows,
    TargetPlatform.linux
  ]) {
    testWidgets(
        'desktop chrome protects content and supports controls on $platform',
        (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      var tapped = false;
      await initializeDesktopWindow();
      final options = calls
          .singleWhere((call) => call.method == 'setTitleBarStyle')
          .arguments as Map;
      expect(options['titleBarStyle'], 'hidden');
      expect(
          calls
              .singleWhere((call) => call.method == 'setMinimumSize')
              .arguments,
          containsPair('width', 414.0));
      await tester.pumpWidget(MaterialApp(
        builder: (context, child) => DesktopWindowFrame(child: child!),
        home: Scaffold(
            body: SafeArea(
                child: Align(
          alignment: Alignment.topLeft,
          child: TextButton(
              onPressed: () => tapped = true, child: const Text('页面按钮')),
        ))),
      ));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('页面按钮')).dy, greaterThanOrEqualTo(32));
      await tester.tap(find.text('页面按钮'));
      expect(tapped, isTrue);
      expect(find.byType(WindowCaptionButton),
          platform == TargetPlatform.macOS ? findsNothing : findsNWidgets(3));
      await tester.dragFrom(const Offset(180, 16), const Offset(60, 0));
      await tester.pumpAndSettle();
      expect(calls.any((call) => call.method == 'startDragging'), isTrue);
      await tester.tapAt(const Offset(180, 16));
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tapAt(const Offset(180, 16));
      await tester.pumpAndSettle();
      expect(calls.any((call) => call.method == 'maximize'), isTrue);
      if (platform != TargetPlatform.macOS) {
        for (final action in ['minimize', 'close']) {
          await tester.tap(find.byWidgetPredicate((w) =>
              w is WindowCaptionButton && w.iconName == 'icon_chrome_$action'));
          await tester.pumpAndSettle();
          expect(calls.any((call) => call.method == action), isTrue);
        }
      }
      for (final listener in windowManager.listeners) {
        listener.onWindowEnterFullScreen();
      }
      await tester.pumpAndSettle();
      expect(find.byType(DragToMoveArea), findsNothing);
      for (final listener in windowManager.listeners) {
        listener.onWindowLeaveFullScreen();
      }
      await tester.pumpAndSettle();
      expect(find.byType(DragToMoveArea), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      debugDefaultTargetPlatformOverride = null;
    });
  }

  testWidgets('mobile keeps original insets and does not call desktop plugins',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await initializeDesktopWindow();
    await tester.pumpWidget(const MaterialApp(
        home: DesktopWindowFrame(child: Scaffold(body: Text('mobile')))));
    expect(find.byType(DragToMoveArea), findsNothing);
    expect(calls, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    debugDefaultTargetPlatformOverride = null;
  });
}
