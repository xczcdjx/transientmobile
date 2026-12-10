part of '../index.dart';

class UserStore {
  final UserEntity info;
  final String? token;

  UserStore({this.token, this.info = const UserEntity()});

  bool get isLogin => token?.trim().isNotEmpty ?? false;
}

class UserSlice extends StateNotifier<UserStore> {
  UserSlice() : super(_restore()) {
    _syncToken();
    _http.onUnauthorized = _onUnauthorized;
  }

  final _http = Http();

  Future<void> _onUnauthorized(String token) async {
    if (!mounted || state.token != token) return;
    await clear();
    _http.showError('登录失效，请重新登录');
  }

  @override
  void dispose() {
    if (_http.onUnauthorized == _onUnauthorized) {
      _http.onUnauthorized = null;
    }
    super.dispose();
  }

  bool get isLogin => state.isLogin;

  static UserStore _restore() {
    final saved =
        HiveUtil.get<Map>(StorageKeys.userSession, boxName: HiveKeys.user);
    if (saved == null) return UserStore();
    final token = saved['token'];
    if (token is! String || token.trim().isEmpty) return UserStore();
    try {
      final info = saved['info'];
      return UserStore(
        token: token,
        info: info is Map
            ? UserEntity.fromJson(Map<String, dynamic>.from(info))
            : const UserEntity(),
      );
    } catch (_) {
      // Invalid cached profile data must not prevent application startup.
      AppLog.error('本地用户资料解析失败，将重新获取用户信息');
      return UserStore(token: token);
    }
  }

  Future<void> _persist() => HiveUtil.set(
        StorageKeys.userSession,
        {'token': state.token, 'info': state.info.toJson()},
        boxName: HiveKeys.user,
      );

  void _syncToken() {
    final token = state.token;
    if (token == null || token.isEmpty) {
      _http.dio.options.headers.remove('Authorization');
    } else {
      _http.dio.options.headers['Authorization'] = token;
    }
  }

  Future<void> info([bool f = false]) async {
    if (!isLogin) return;
    final token = state.token;
    try {
      final r = await _http.safeGetJson<BaseRes<UserEntity>>(UserU.info,
          fromJson: BaseRes.decoder(UserEntity.fromJson));
      final profile = r.unwrap();
      // Ignore an old request after logout or a change of account.
      if (!mounted || state.token != token) return;
      state = UserStore(token: token, info: profile);
      await _persist();
    } on ApiRequestException catch (e) {
      AppLog.error(e.message);
      // Only the global HTTP 401 handler may invalidate a session.
      // Keep cached profile and token on network, server or decoding failures.
      if (mounted && state.token == token && f) {
        _http.showError(e.message);
      }
      rethrow;
    }
  }

  Future<void> onLogout() async {
    try {
      await _http.safeGetJson<BaseRes<void>>(UserU.logout,
          fromJson: BaseRes.voidDecoder);
      showToast("当前${state.info.username}用户已下线");
    } on ApiRequestException catch (e) {
      AppLog.error(e.message);
    } finally {
      clear();
    }
  }

  Future<void> setToken(String token) async {
    if (token.trim().isEmpty) {
      await clear();
      return;
    }
    state = UserStore(
      token: token,
      info: token == state.token ? state.info : const UserEntity(),
    );
    _syncToken();
    await _persist();
  }

  /// Clear both the in-memory login state and its persisted session.
  Future<void> clear() async {
    state = UserStore();
    _syncToken();
    await HiveUtil.deleteKey(StorageKeys.userSession, boxName: HiveKeys.user);
  }
}
