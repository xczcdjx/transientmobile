part of '../index.dart';

class SysConfigSlice extends StateNotifier<SysConfigEntity> {
  SysConfigSlice() : super(const SysConfigEntity());
  final _http = Http();

  Future<void> initConfig() async {
    try {
      state = await _http
          .safeGetJson<BaseRes<SysConfigEntity>>(ClientU.sysConfig,
              fromJson: BaseRes.decoder(SysConfigEntity.fromJson))
          .unwrap();
    } catch (error, stack) {
      AppLog.error('系统配置加载失败', error, stack);
    }
  }
}
