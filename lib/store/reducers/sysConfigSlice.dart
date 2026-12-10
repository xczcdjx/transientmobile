part of '../index.dart';

class SysConfigSlice extends StateNotifier<SysConfigEntity> {
  SysConfigSlice() : super(const SysConfigEntity());
  final _http = Http();

  Future<void>? _loading;
  bool _hasLoaded = false;

  Future<void> initConfig({bool onlyIfMissing = false}) {
    if (onlyIfMissing && _hasLoaded) return Future<void>.value();
    // Startup and connectivity events share the same in-flight request.
    return _loading ??= _load().whenComplete(() => _loading = null);
  }

  Future<void> _load() async {
    try {
      final config = await _http
          .safeGetJson<BaseRes<SysConfigEntity>>(ClientU.sysConfig,
              fromJson: BaseRes.decoder(SysConfigEntity.fromJson))
          .unwrap();
      if (!mounted) return;
      state = config;
      _hasLoaded = config.staticUrl?.trim().isNotEmpty ?? false;
    } catch (error, stack) {
      AppLog.error('系统配置加载失败', error, stack);
    }
  }
}
