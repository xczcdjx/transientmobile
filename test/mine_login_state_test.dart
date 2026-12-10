import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:transientmobile/models/req/user_entity.dart';
import 'package:transientmobile/models/search_result.dart';
import 'package:transientmobile/pages/mainTab/minePage.dart';
import 'package:transientmobile/service/mine_repository.dart';
import 'package:transientmobile/store/index.dart';
import 'package:transientmobile/styles/theme.dart';

class _Session extends UserSlice {
  void signIn() => state = UserStore(
      token: 'test', info: const UserEntity(id: 1, nickname: 'ADMIN'));
  void signOut() => state = UserStore();
}

void main() {
  test('login getter rejects empty and whitespace tokens', () {
    expect(UserStore().isLogin, false);
    expect(UserStore(token: '').isLogin, false);
    expect(UserStore(token: '  ').isLogin, false);
    expect(UserStore(token: 'session').isLogin, true);
  });

  testWidgets('guest can open login and session changes update the profile',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final session = _Session();
    var loads = 0;
    final container = ProviderContainer(overrides: [
      userProvider.overrideWith((ref) => session),
      minePageProvider.overrideWith((ref, query) async {
        loads++;
        return const SearchResultsPage(records: [], total: 0);
      }),
    ]);
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => const MinePage()),
      GoRoute(
          path: '/login',
          builder: (_, __) => const Scaffold(body: Text('登录表单'))),
    ]);
    addTearDown(container.dispose);
    addTearDown(router.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
            routerConfig: router,
            theme: buildAppTheme(Brightness.dark, Colors.green))));
    await tester.pumpAndSettle();
    expect(find.text('立即登录'), findsOneWidget);
    expect(find.text('登录后，开启你的音乐收藏'), findsOneWidget);
    expect(find.text('我喜欢的音乐'), findsNothing);
    expect(loads, 0);
    await tester.tap(find.text('立即登录'));
    await tester.pumpAndSettle();
    expect(find.text('登录表单'), findsOneWidget);
    session.signIn();
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('立即登录'), findsNothing);
    expect(find.text('我喜欢的音乐'), findsOneWidget);
    expect(loads, greaterThan(0));
    session.signOut();
    await tester.pumpAndSettle();
    expect(find.text('立即登录'), findsOneWidget);
    expect(find.text('我喜欢的音乐'), findsNothing);
    expect(find.text('ADMIN'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
