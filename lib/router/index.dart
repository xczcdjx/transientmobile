import 'package:flutter/material.dart';
import 'package:transientmobile/models/router/LoginPageEntity.dart';
import 'package:transientmobile/pages/auth/LoginPage.dart';
import 'package:transientmobile/pages/auth/RegistryPage.dart';
import 'package:transientmobile/pages/settings/setting_list_page.dart';
import 'package:transientmobile/pages/webview/LinkWebviewPage.dart';
import 'package:transientmobile/router/RouterParams.dart';

import '../pages/settings/logs_page.dart';
import '../pages/test/liquid_glass_test_page.dart';
import '../pages/settings/theme_settings_page.dart';
import 'package:go_router/go_router.dart';
import 'package:transientmobile/pages/other/lastUploadPage.dart';

import '../pages/other/detailPage.dart';
import '../pages/indexPage.dart';
import '../pages/test/testPage.dart';
import '../pages/test/testPage2.dart';
import 'routes.dart';

final GoRouter router = GoRouter(
  // refreshListenable: ValueNotifier(context),
  initialLocation: '/',
  routes: [
    GoRoute(
      path: Routes.logs,
      builder: (context, state) => const LogsPage(),
    ),
    GoRoute(
      path: Routes.liquidGlassTest,
      builder: (context, state) => const LiquidGlassTestPage(),
    ),
    GoRoute(
        path: Routes.themeSettings,
        builder: (context, state) => const ThemeSettingsPage()),
    GoRoute(
      path: Routes.home,
      builder: (context, state) => IndexPage(),
    ),
    GoRoute(
      path: Routes.test,
      builder: (context, state) => TestPage(),
    ),
    GoRoute(
      path: Routes.test2,
      builder: (context, state) => TestPage2(),
    ),
    GoRoute(
      path: '${Routes.detail}/:id',
      builder: (context, state) {
        return DetailPage();
      },
    ),
    GoRoute(
      path: Routes.lastUpload,
      builder: (context, state) => LastUploadPage(),
    ),
    GoRoute(
      path: Routes.login,
      builder: (context, state) {
        final args = state.extra as LoginPageEntity?;
        return LoginPage(info: args);
      },
    ),
    GoRoute(
      path: Routes.registry,
      builder: (context, state) => RegistryPage(),
    ),
    GoRoute(
      path: Routes.linkWebview,
      builder: (context, state) {
        /*await Navigator.of(context).push<void>(MaterialPageRoute(
          builder: (_) => LinkWebviewPage(uri: uri),
        ));*/
        final link = state.uri.queryParameters[RouterParams.link] ?? '';
        final title = state.uri.queryParameters[RouterParams.title] ?? '';
        final uri = Uri.parse(link);
        return LinkWebviewPage(
          uri: uri,
          title: title,
        );
      },
    ),
    GoRoute(
      path: Routes.settingList,
      builder: (context, state) => SettingListPage(),
    ),
    /*GoRoute(
      path: Routes.settingList,
      pageBuilder: (context, state) => CustomTransitionPage<void>(
        key: state.pageKey,
        transitionDuration: const Duration(milliseconds: 280),
        reverseTransitionDuration: const Duration(milliseconds: 240),
        child: const SettingListPage(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          // Only move the incoming settings page; keep the music page still.
          return SlideTransition(
            position: Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero)
                .chain(CurveTween(curve: Curves.easeOutCubic))
                .animate(animation),
            child: child,
          );
        },
      ),
    ),*/
  ],
);


