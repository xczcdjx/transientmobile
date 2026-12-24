part of '../index.dart';

enum FavoriteKind {
  song('1'),
  singer('2'),
  playlist('3');

  const FavoriteKind(this.type);
  final String type;
}

class UserStore {
  final UserEntity info;
  final String? token;
  final LikeRecords likeRecords;

  bool containsFavorite(FavoriteKind kind, String id) {
    final ids = switch (kind) {
      FavoriteKind.song => likeRecords.musicIds,
      FavoriteKind.singer => likeRecords.singerIds,
      FavoriteKind.playlist => likeRecords.musicListIds,
    };
    return isLogin && (ids?.contains(int.tryParse(id)) ?? false);
  }

  UserStore({
    this.token,
    this.info = const UserEntity(),
    this.likeRecords = const LikeRecords(),
  });

  UserStore copyWith({
    UserEntity? info,
    String? token,
    LikeRecords? likeRecords,
  }) => UserStore(
    info: info ?? this.info,
    token: token ?? this.token,
    likeRecords: likeRecords ?? this.likeRecords,
  );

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
    final saved = HiveUtil.get<Map>(
      StorageKeys.userSession,
      boxName: HiveKeys.user,
    );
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

  Future<void> _persist() => HiveUtil.set(StorageKeys.userSession, {
    'token': state.token,
    'info': state.info.toJson(),
  }, boxName: HiveKeys.user);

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
      final r = await _http.safeGetJson<BaseRes<UserEntity>>(
        UserU.info,
        fromJson: BaseRes.decoder(UserEntity.fromJson),
      );
      final profile = r.unwrap();
      // Ignore an old request after logout or a change of account.
      if (!mounted || state.token != token) return;
      state = state.copyWith(info: profile);
      await Future.wait([_persist(), getFavoriteIds()]);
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
      await _http.safeGetJson<BaseRes<void>>(
        UserU.logout,
        fromJson: BaseRes.voidDecoder,
      );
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

  int _readVersion = 0;
  final _pending = <(String?, FavoriteKind, int)>{};

  Future<void> getFavoriteIds() async {
    if (!isLogin) return;
    final token = state.token;
    final version = ++_readVersion;
    try {
      final result = await _http
          .safeGetJson<BaseRes<UserFavoriteIdsEntity>>(
            MineU.favoriteIds,
            fromJson: BaseRes.decoder(UserFavoriteIdsEntity.fromJson),
          )
          .unwrap();
      if (!mounted || state.token != token || version != _readVersion) return;
      state = state.copyWith(likeRecords: result.likeRecords);
    } on ApiRequestException catch (e) {
      AppLog.error(e.message);
    }
  }

  Future<bool?> toggleFavorite(FavoriteKind kind, String rawId) async {
    if (!isLogin) return null;
    final id = int.tryParse(rawId);
    if (id == null || id <= 0) {
      throw const ApiRequestException(message: '收藏目标无效');
    }
    final token = state.token;
    final key = (token, kind, id);
    if (!_pending.add(key)) return null;
    try {
      await _http
          .safePostJson<BaseRes<void>>(
            MineU.favorite,
            data: {'id': id, 'type': kind.type},
            fromJson: BaseRes.voidDecoder,
          )
          .unwrap();
      if (!mounted || state.token != token) return null;
      // 先更新成功提交的项目，随后以服务端的完整列表校准。
      final records = state.likeRecords;
      List<int> toggle(List<int>? ids) {
        final next = {...?ids};
        if (!next.remove(id)) next.add(id);
        return next.toList();
      }

      state = state.copyWith(
        likeRecords: switch (kind) {
          FavoriteKind.song => records.copyWith(
            musicIds: toggle(records.musicIds),
          ),
          FavoriteKind.singer => records.copyWith(
            singerIds: toggle(records.singerIds),
          ),
          FavoriteKind.playlist => records.copyWith(
            musicListIds: toggle(records.musicListIds),
          ),
        },
      );
      await getFavoriteIds();
      if (!mounted || state.token != token) return null;
      return state.containsFavorite(kind, rawId);
    } finally {
      _pending.remove(key);
    }
  }

  /// Clear both the in-memory login state and its persisted session.
  Future<void> clear() async {
    _readVersion++;
    state = UserStore();
    _syncToken();
    await HiveUtil.deleteKey(StorageKeys.userSession, boxName: HiveKeys.user);
  }
}
