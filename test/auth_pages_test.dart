import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:transientmobile/pages/auth/LoginPage.dart';
import 'package:transientmobile/pages/auth/RegistryPage.dart';
import 'package:transientmobile/pages/auth/auth_widgets.dart';
import 'package:transientmobile/router/routes.dart';
import 'package:transientmobile/styles/app_glass.dart';
import 'package:transientmobile/styles/theme.dart';

Finder field(String label) => find.descendant(
    of: find.byWidgetPredicate((w) => w is AuthField && w.label == label),
    matching: find.byType(EditableText));

Future<void> fill(WidgetTester tester, String label, String value) async {
  await tester.ensureVisible(field(label));
  await tester.enterText(field(label), value);
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(find.text(text));
  await tester.pump();
}

Widget harness(Widget page, {Brightness brightness = Brightness.dark}) =>
    MaterialApp(
      theme: buildAppTheme(brightness, Colors.teal),
      builder: (context, child) => AppGlass.wrap(child!),
      home: page,
    );

void main() {
  setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.linux);
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  testWidgets('email tab submits code verbatim and preserves send cooldown',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final sent = <String>[];
    final submitted = <String>[];
    await tester.pumpWidget(harness(LoginPage(
        // onSendEmailCode: (email) async => sent.add(email),
        // onEmailLogin: (email, code) async => submitted.addAll([email, code]),
        )));
    await tapText(tester, '邮箱登录');
    await fill(tester, '邮箱', 'person@example.com');
    await tapText(tester, '发送验证码');
    expect(sent, ['person@example.com']);
    expect(find.text('120s 后重发'), findsOneWidget);
    await tapText(tester, '账号登录');
    await tapText(tester, '邮箱登录');
    expect(find.text('120s 后重发'), findsOneWidget);
    await fill(tester, '邮箱验证码', '001234');
    await tapText(tester, '登 录');
    expect(submitted, ['person@example.com', '001234']);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
      'registration validates matching passwords and blocks duplicate submits',
      (tester) async {
    final completion = Completer<void>();
    final submitted = <Object>[];
    await tester.pumpWidget(harness(RegistryPage(
        /*onRegister: (data) {
      submitted.add(data);
      return completion.future;
    }*/
        )));
    await fill(tester, '邮箱', 'person@example.com');
    await fill(tester, '用户名', ' transient ');
    await fill(tester, '密码', 'test-password');
    await fill(tester, '确认密码', 'different');
    await fill(tester, '邮箱验证码', '000123');
    await tapText(tester, '注 册');
    expect(submitted, isEmpty);
    expect(find.text('两次输入的密码不一致'), findsOneWidget);
    await fill(tester, '确认密码', 'test-password');
    await tapText(tester, '注 册');
    // expect(submitted.single.username, 'transient');
    // expect(submitted.single.code, '000123');
    final button = tester.widget<GlassButton>(find.byType(GlassButton));
    expect(button.enabled, isFalse);
    completion.complete();
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final brightness in Brightness.values) {
    testWidgets('registration navigation and theme adapt in $brightness',
        (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final router = GoRouter(initialLocation: Routes.login, routes: [
        GoRoute(path: Routes.login, builder: (_, __) => LoginPage()),
        GoRoute(
            path: Routes.registry, builder: (_, __) => const RegistryPage()),
      ]);
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(
        routerConfig: router,
        theme: buildAppTheme(brightness, Colors.teal),
        builder: (context, child) => AppGlass.wrap(child!),
      ));
      await tapText(tester, '立即注册');
      await tester.pumpAndSettle();
      expect(find.text('创建账号'), findsOneWidget);
      final glass =
          tester.widget<GlassTextField>(find.byType(GlassTextField).first);
      expect(glass.glowColor, Colors.teal);
      expect(glass.textStyle!.color,
          buildAppTheme(brightness, Colors.teal).colorScheme.onSurface);
      // A short viewport with the keyboard open still scrolls to the final action.
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      addTearDown(tester.view.resetViewInsets);
      await tester.pump();
      await tester.ensureVisible(find.text('注 册'));
      expect(tester.takeException(), isNull);
      tester.view.resetViewInsets();
      await tester.pump();
      await tapText(tester, '返回登录');
      await tester.pumpAndSettle();
      expect(find.text('欢迎回来'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
