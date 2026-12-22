part of '../index.dart';

// 音乐主控
class MusPlaySlice extends StateNotifier<MusPlayState> {
  final AudioPlayerHandlerImpl handler;
  late final VoidCallback _removeStorageListener;
  StreamSubscription<PlaybackState>? _pbSub;
  StreamSubscription<Duration>? _positionSub;
  Duration _savedPosition = Duration.zero;
  bool _restoring = true;

  Future<void> restorePlayback() async {
    try {
      await handler.setMediaItemOnly(state.curSong, position: _savedPosition);
    } finally {
      _restoring = false;
    }
  }

  Future<void> savePlayback() => PlaybackStorage.save(state, _savedPosition);

  // 由收藏服务返回操作后的真实状态，前台与系统播控共用。
  final Future<bool> Function(MediaItem song)? onFavorite;
  final _pendingFavorites = <String>{};

  MusPlaySlice(this.handler, {this.onFavorite}) : super(MusPlayState()) {
    final (savedState, position) = PlaybackStorage.read();
    state = savedState;
    handler.publishMode(state.repeatMode, state.isShuffling);
    _savedPosition = position;
    var previousState = state;
    _removeStorageListener = addListener((next) {
      final changed = !identical(previousState.playList, next.playList) ||
          previousState.curIndex != next.curIndex ||
          previousState.mode != next.mode ||
          !identical(previousState.randomIdList, next.randomIdList) ||
          previousState.isPlaying != next.isPlaying;
      if (previousState.curSong?.id != next.curSong?.id) {
        _savedPosition = Duration.zero;
      }
      previousState = next;
      if (changed && !_restoring) unawaited(savePlayback());
    }, fireImmediately: false);
    _positionSub = handler.positionStream.listen((position) {
      if (_restoring || handler.mediaItem.value?.id != state.curSong?.id) {
        return;
      }
      final previousSecond = _savedPosition.inSeconds;
      _savedPosition = position;
      if (position.inSeconds != previousSecond) unawaited(savePlayback());
    });
    // 监听底层播放状态，只同步 playing 标记
    _pbSub = handler.playbackState.listen((s) {
      if (state.isPlaying != s.playing) {
        state = state.copyWith(isPlaying: s.playing);
      }
    });
    handler.onCompleted = (_) async {
      if (state.playList.isEmpty) return;
      if (state.mode == PlayMode.single) {
        await _playCurrent();
      } else {
        await next();
      }
    };
    handler.onCycleMode = cycleMode;
    handler.onToggleFavorite = toggleFavorite;
    handler.isFavorite = (id) => state.favoriteIds.contains(id);
    handler.onSkipTo = (forward) => forward ? next() : previous();
    handler.onRepeatMode = (mode) async => setMode(
        mode == AudioServiceRepeatMode.one
            ? PlayMode.single
            : PlayMode.sequence);
    handler.onShuffleMode = (mode) async {
      if (mode == AudioServiceShuffleMode.all) {
        setMode(PlayMode.random);
      } else if (state.isShuffling) {
        setMode(PlayMode.sequence);
      }
    };
  }

  MediaItem? get curMedia => state.curSong;

  // 增删改
  Future<void> addMusOne(MediaItem item) async {
    final list = [...state.playList];
    final index = list.indexWhere((entry) => entry.id == item.id);
    if (index == state.curIndex) {
      await playToggle();
    } else if (index >= 0) {
      await playAt(index);
    } else {
      final insertIndex = (state.curIndex + 1).clamp(0, list.length);
      list.insert(insertIndex, item);
      state = state.copyWith(playList: List.unmodifiable(list));
      _rebuildShuffleIfNeeded();
      await playAt(insertIndex);
    }
  }

  // ============== 列表管理 ==============

  /// 覆盖播放队列；可指定起始 index，并决定是否自动播放
  Future<void> setQueue(List<MediaItem> list,
      {int startIndex = 0, bool autoPlay = true}) async {
    if (list.isEmpty) {
      state = state.copyWith(
          playList: const [], curIndex: 0, randomIdList: const []);
      await handler.setMediaItemOnly(null);
      return;
    }
    final idx = startIndex.clamp(0, list.length - 1);
    state = state.copyWith(playList: List.unmodifiable(list), curIndex: idx);
    _rebuildShuffleIfNeeded();
    if (autoPlay) {
      await _playCurrent();
    } else {
      await handler.setMediaItemOnly(state.curSong);
    }
  }

  /// 追加到队尾
  void append(List<MediaItem> items) {
    final newList = [...state.playList, ...items];
    state = state.copyWith(playList: List.unmodifiable(newList));
    _rebuildShuffleIfNeeded();
  }

  /// 插入
  void insertAt(int index, MediaItem item) {
    final list = [...state.playList];
    final i = index.clamp(0, list.length);
    list.insert(i, item);
    final cur = state.curSong != null && i <= state.curIndex
        ? state.curIndex + 1
        : state.curIndex;
    state = state.copyWith(playList: List.unmodifiable(list), curIndex: cur);
    if (state.isShuffling) {
      // “下一首播放”也要插到随机顺序的当前歌曲后面。
      final order = [...state.randomIdList]..remove(item.id);
      order.insert(order.indexOf(state.curSong!.id) + 1, item.id);
      state = state.copyWith(randomIdList: List.unmodifiable(order));
    }
  }

  /// 移动
  void move(int from, int to) {
    final length = state.playList.length;
    if (from < 0 || from >= length || to < 0 || to >= length || from == to) {
      return;
    }
    final order = List.generate(length, (i) => i);
    order.insert(to, order.removeAt(from));
    applyQueueOrder(order);
  }

  /// 按原下标一次提交，重复歌曲也能保留当前播放位置。
  void applyQueueOrder(List<int> order) {
    final songs = state.playList;
    if (order.isEmpty ||
        order.length != songs.length ||
        order.any((i) => i < 0 || i >= songs.length) ||
        order.toSet().length != songs.length) {
      return;
    }

    state = state.copyWith(
      playList: List.unmodifiable(order.map((i) => songs[i])),
      curIndex: order.indexOf(state.curIndex),
    );
  }

  /// 删除
  Future<void> removeAt(int index) async {
    final list = [...state.playList];
    if (index < 0 || index >= list.length) return;

    final removingCurrent = index == state.curIndex;
    list.removeAt(index);

    if (list.isEmpty) {
      state = state.copyWith(
          playList: const [], curIndex: 0, randomIdList: const []);
      await handler.setMediaItemOnly(null);
      return;
    }

    var cur = state.curIndex;
    if (removingCurrent) {
      // 删除当前：保持播放不间断，选“原位”的下一首，否则往前一首
      cur = (cur < list.length) ? cur : list.length - 1;
      state = state.copyWith(playList: List.unmodifiable(list), curIndex: cur);
      await _playCurrent();
    } else {
      // 删除的是前面的项，当前索引需要前移 1
      if (index < cur) cur -= 1;
      state = state.copyWith(playList: List.unmodifiable(list), curIndex: cur);
    }

    _rebuildShuffleIfNeeded();
  }

  int _playAllRequest = 0;

  // 播放全部
  Future<void> playAll({
    required String url,
    required int total,
    bool Function()? isCurrent,
  }) async {
    final request = ++_playAllRequest;
    final queue = state.playList;
    final index = state.curIndex;
    final list = await ComReq.playAllMusic(url: url, total: total);
    // 等待期间用户可能已切换歌单或点播了其他歌曲。
    if (!mounted ||
        isCurrent?.call() == false ||
        request != _playAllRequest ||
        !identical(queue, state.playList) ||
        index != state.curIndex) {
      return;
    }
    if (list.isEmpty) throw const ApiRequestException(message: '暂无可播放的歌曲');
    await setQueue(list);
  }

  // ============== 播放控制（对外 API，UI 只调这些） ==============

  Future<void> playToggle() async {
    if (state.isPlaying) {
      await handler.pause();
    } else {
      await handler.play();
    }
  }

  Future<void> play() => handler.play();

  Future<void> pause() => handler.pause();

  Future<void> stop() => handler.stop();

  Future<void> seek(Duration p) => handler.seek(p);

  /// 播放指定索引
  Future<void> playAt(int index) async {
    if (state.playList.isEmpty) return;
    final i = index.clamp(0, state.playList.length - 1);
    state = state.copyWith(curIndex: i);
    await _playCurrent();
  }

  /// 下一首
  Future<void> next() async {
    if (state.playList.isEmpty) return;

    final nextIndex = _calcNextIndex(forward: true);

    state = state.copyWith(curIndex: nextIndex);
    await _playCurrent();
  }

  /// 上一首
  Future<void> previous() async {
    if (state.playList.isEmpty) return;

    final prevIndex = _calcNextIndex(forward: false);
    state = state.copyWith(curIndex: prevIndex);
    await _playCurrent();
  }

  void setFavoriteIds(Iterable<String> ids) {
    final id = state.curSong?.id;
    final wasFavorite = state.favoriteIds.contains(id);
    state = state.copyWith(favoriteIds: Set.unmodifiable(ids));
    if (wasFavorite != state.favoriteIds.contains(id)) {
      handler.refreshFavorite();
    }
  }

  Future<void> toggleFavorite(String id) async {
    final song = state.curSong;
    final toggle = onFavorite;
    if (song == null ||
        song.id != id ||
        toggle == null ||
        !_pendingFavorites.add(id)) {
      return;
    }
    try {
      final liked = await toggle(song);
      if (!mounted) return;
      final ids = {...state.favoriteIds};
      if (liked) {
        ids.add(id);
      } else {
        ids.remove(id);
      }
      setFavoriteIds(ids);
    } catch (error, stack) {
      AppLog.warning('切换歌曲收藏失败', error, stack);
    } finally {
      _pendingFavorites.remove(id);
    }
  }

  void cycleMode() => setMode(state.mode.next);

  void setMode(PlayMode mode) {
    if (mode == state.mode) return;
    state = state.copyWith(
      mode: mode,
      randomIdList: mode == PlayMode.random ? _shuffledIds() : const [],
    );
    handler.publishMode(state.repeatMode, state.isShuffling);
  }

  // 同一轮沿固定的随机顺序前进或后退，不改变原歌单。
  int _calcNextIndex({required bool forward}) {
    final step = forward ? 1 : -1;
    final order = state.randomIdList;
    if (state.isShuffling && order.isNotEmpty) {
      final position = order.indexOf(state.curSong!.id);
      if (position >= 0) {
        final id = order[(position + step) % order.length];
        final index = state.playList.indexWhere((song) => song.id == id);
        if (index >= 0) return index;
      }
    }
    return (state.curIndex + step) % state.playList.length;
  }

  Future<void> _playCurrent() async {
    final item = state.playList.elementAtOrNull(state.curIndex);
    if (item == null) return;

    // 将最终要播的 MediaItem 交给底层
    await handler.playMediaItem(item);
  }

  List<String> _shuffledIds() {
    final ids = state.playList.map((song) => song.id).toSet().toList()
      ..shuffle();
    return List.unmodifiable(ids);
  }

  void _rebuildShuffleIfNeeded() {
    if (state.isShuffling) state = state.copyWith(randomIdList: _shuffledIds());
  }

  @override
  void dispose() {
    _removeStorageListener();
    _positionSub?.cancel();
    _pbSub?.cancel();
    handler.onCompleted = null;
    handler.onSkipTo = null;
    handler.onCycleMode = null;
    handler.onToggleFavorite = null;
    handler.isFavorite = null;
    handler.onRepeatMode = null;
    handler.onShuffleMode = null;
    super.dispose();
  }
}
