part of '../index.dart';

class SysConfigSlice extends StateNotifier<SysConfigEntity> {
  SysConfigSlice() : super(const SysConfigEntity());
  final _http = Http();

  Future<void> initConfig() async {
    _http
        .safeGetJson<BaseRes<SysConfigEntity>>(ClientU.sysConfig,
            fromJson: BaseRes.decoder(SysConfigEntity.fromJson))
        .unwrap()
        .then((v) {
      state = v;
    }).catchError((e) {
      AppLog.error(e.message);
    });
  }
}
