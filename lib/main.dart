import 'utils/app_log.dart';
import 'service/desktop_window.dart';
import 'service/audio_backend.dart';
import 'widgets/desktop_window_frame.dart';
import 'package:transientmobile/utils/HiveUtil.dart';

import 'constants/index.dart';
import 'styles/app_glass.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'widgets/request_error_host.dart';
import 'widgets/network_status_banner.dart';
import 'package:transientmobile/router/index.dart';
import 'package:transientmobile/service/audioHandlerService.dart';
import 'package:transientmobile/store/index.dart';
import 'package:transientmobile/styles/theme.dart';
import 'utils/settings_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// late AudioPlayerHandler _audioHandler;
void main() => AppLog.run(_startApp);

Future<void> _startApp() async {
  WidgetsFlutterBinding.ensureInitialized();
  initializeAudioBackend();
  await initializeDesktopWindow();
  await EasyLocalization.ensureInitialized();
  await AppGlass.initialize();
  // 初始化Hive
  await HiveUtil.init();
  // 初始化openBox Keys
  await Future.wait(
    HiveKeys.all.map((name) => HiveUtil.openBox(name)),
  );
  // await PreferencesMigration.migrate();
  final savedLanguage = SettingsStorage.languageCode;
  final container = ProviderContainer();
  // Restore the user session and Authorization header before API requests.
  container.read(userProvider);
  // 加载系统配置
  await container.read(sysConfigProvider.notifier).initConfig();
  await AudioHandlerService.instance.init(container); // 初始化音频服务

  runApp(UncontrolledProviderScope(
    container: container,
    child: EasyLocalization(
      supportedLocales: const [Locale('en'), Locale('zh')],
      path: 'assets/translations',
      fallbackLocale: const Locale('en'),
      startLocale: savedLanguage == null ? null : Locale(savedLanguage),
      saveLocale: false,
      child: const RequestErrorHost(
        child: MyApp(),
      ),
    ),
  ));
}

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // print("lang ${Localizations.localeOf(context)}");
    final settings = ref.watch(settingProvider);
    return MaterialApp.router(
      debugShowCheckedModeBanner: !hasDesktopWindow,
      theme: buildAppTheme(Brightness.light, settings.themeColor),
      darkTheme: buildAppTheme(Brightness.dark, settings.themeColor),
      themeMode: settings.themeMode,
      localizationsDelegates: context.localizationDelegates,
      supportedLocales: context.supportedLocales,
      locale: context.locale,
      routerConfig: router,
      title: 'Transient Music',
      builder: (context, child) => DesktopWindowFrame(
          child: AppGlass.wrap(NetworkStatusBanner(
              // 网络恢复时重新调用系统配置接口
              onNetworkAvailable: (restored) => ref
                  .read(sysConfigProvider.notifier)
                  .initConfig(onlyIfMissing: !restored),
              child: child ?? const SizedBox.shrink()))),
    );
  }
}
