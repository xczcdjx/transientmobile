import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:transientmobile/router/routes.dart';
import 'package:transientmobile/pages/mainTab/minePage.dart';
import 'package:transientmobile/pages/settings/logs_page.dart';
import 'package:transientmobile/utils/app_log.dart';

void main() {
  tearDown(() => AppLog.talker.cleanHistory());

  testWidgets('my page exposes the log entry', (tester) async {
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => const MinePage()),
      GoRoute(path: Routes.logs, builder: (_, __) => const LogsPage()),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.ensureVisible(find.text('运行日志'));
    await tester.tap(find.text('运行日志'));
    await tester.pumpAndSettle();
    expect(find.text('运行日志（本次启动）'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('我的'), findsOneWidget);
  });

  for (final brightness in Brightness.values) {
    testWidgets('log viewer shows recorded errors in $brightness',
        (tester) async {
      AppLog.error('播放测试错误');
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(brightness: brightness),
        home: const LogsPage(),
      ));
      await tester.pumpAndSettle();
      expect(find.text('运行日志（本次启动）'), findsOneWidget);
      expect(find.textContaining('播放测试错误'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }
}
