import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/index.dart';
import '../constants/index.dart';
import '../models/search_result.dart';
import '../store/index.dart';
import '../utils/HiveUtil.dart';
import '../utils/app_log.dart';

final recentPlayProvider = ChangeNotifierProvider<RecentPlay>((ref) {
  final session = ref.watch(userProvider.select((s) => (s.token, s.info.id)));
  final history = RecentPlay(
    Http().dio,
    player: () => ref.read(musPlayProvider.notifier),
    token: session.$1,
    account: session.$2,
  );
  unawaited(history.refresh());
  return history;
});

class RecentPlay extends ChangeNotifier {
  RecentPlay(
    this._dio, {
    required MusPlaySlice Function() player,
    String? token,
    int? account,
  }) : _player = player,
       _token = token,
       _key = token == null
           ? 'recent.guest'
           : account == null
           ? null
           : 'recent.user.$account' {
    if (_key == null) return;
    final saved = HiveUtil.get<List>(_key, boxName: HiveKeys.music);
    for (final row in saved ?? const []) {
      final item = SearchEntry.fromJson(searchMap(row));
      if (item.id.isNotEmpty) _local[item.id] = item;
    }
    _items = _local.values.toList().reversed.toList();
  }

  static const pageSize = 10;
  final Dio _dio;
  final MusPlaySlice Function() _player;
  final String? _token;
  final String? _key;
  final _cancel = CancelToken();
  // Persist only songs played on this device. The server owns pagination.
  final _local = <String, SearchEntry>{};
  final _loaded = <String, SearchEntry>{};
  List<SearchEntry> _items = [];
  List<SearchEntry> get items => _items;
  bool loading = false;
  bool failed = false;
  bool hasMore = false;
  int _serverTotal = 0;
  int get total =>
      hasMore && _serverTotal > items.length ? _serverTotal : items.length;
  int _page = 0;
  Future<void>? _syncing;

  bool _clearing = false;
  bool get requiresClearConfirmation => _token != null;
  bool get canClear => _ready && (_token == null || _active);

  Future<void> clearAll() async {
    if (!canClear) return;
    _clearing = true;
    final snapshot = Map.of(_local);
    notifyListeners();
    try {
      if (_token != null) {
        // Finish any in-flight upload before deleting the account's history.
        await _syncing;
        if (!_active) return;
        final response = await _dio.delete<dynamic>(
          MineU.recentPlay,
          cancelToken: _cancel,
        );
        if (!_active) return;
        if (searchMap(response.data)['code'] != 200) {
          throw const ApiRequestException(message: '清空最近播放失败，请重试');
        }
      }
      // Preserve songs started after the user confirmed clearing.
      _local.removeWhere((id, entry) => identical(snapshot[id], entry));
      _loaded
        ..clear()
        ..addAll(_local);
      _items = _local.values.toList().reversed.toList();
      _page = _serverTotal = 0;
      hasMore = failed = false;
      _save();
    } catch (error) {
      if (_active) {
        AppLog.warning('清空最近播放失败', error);
        Http().showError('清空最近播放失败，请重试');
      }
    } finally {
      _clearing = false;
      if (!_cancel.isCancelled) {
        notifyListeners();
        if (_token != null && _local.isNotEmpty) unawaited(_sync());
      }
    }
  }

  bool _loadingQueue = false;
  bool get loadingQueue => _loadingQueue;
  bool get canPlayAll => _ready;
  bool get _ready =>
      items.isNotEmpty &&
      !loading &&
      !loadingQueue &&
      !_clearing &&
      !_cancel.isCancelled;

  Future<void> playAll(int total) async {
    if (!canPlayAll || total <= 0) return;
    _loadingQueue = true;
    notifyListeners();
    try {
      final player = _player();
      if (hasMore) {
        await player.playAll(
          url: MineU.recentPlay,
          total: total,
          isCurrent: () => _active,
        );
      } else {
        await player.setQueue(items.map((song) => song.toMediaItem()).toList());
      }
    } catch (error) {
      if (!_cancel.isCancelled) {
        Http().showError(
          error is ApiRequestException ? error.message : '播放全部失败，请重试',
        );
      }
    } finally {
      _loadingQueue = false;
      if (!_cancel.isCancelled) notifyListeners();
    }
  }

  void record(MediaItem song) {
    if (_key == null || !RegExp(r'^\d+(-\d+)?$').hasMatch(song.id)) return;
    final id = int.tryParse(song.id.split('-').first);
    if (id == null || id <= 0) return;
    final entry = SearchEntry.fromJson({
      'id': id,
      'name': song.title,
      'artist': song.artist,
      'imgUrl': song.artUri?.toString(),
      'duration': song.duration?.inSeconds,
      'payload': {'album': song.album},
      'playDate': DateTime.now().toUtc().toIso8601String(),
      'pending': _token != null,
    });
    _local.remove(entry.id);
    _local[entry.id] = entry;
    _loaded[entry.id] = entry;
    _items = [entry, ..._items.where((e) => e.id != entry.id)];
    _save();
    notifyListeners();
    if (_token != null && !_clearing) unawaited(_sync());
  }

  void _save() {
    if (_key == null || !HiveUtil.isBoxOpen(HiveKeys.music)) return;
    final rows = _local.values;
    unawaited(
      HiveUtil.set(
        _key,
        rows.map((e) => e.raw).toList(),
        boxName: HiveKeys.music,
      ).catchError((Object e) => AppLog.warning('保存最近播放失败', e)),
    );
  }

  static int _newest(SearchEntry a, SearchEntry b) {
    int time(SearchEntry e) =>
        DateTime.tryParse(
          e.raw['playDate'].toString(),
        )?.microsecondsSinceEpoch ??
        0;
    return time(b).compareTo(time(a));
  }

  bool get _active =>
      !_cancel.isCancelled && _dio.options.headers['Authorization'] == _token;

  Future<void> _sync() =>
      _syncing ??= _upload().whenComplete(() => _syncing = null);

  Future<void> _upload() async {
    try {
      while (_active && !_clearing) {
        final batch = _local.values
            .where((e) => e.raw['pending'] == true)
            .take(50)
            .toList();
        if (batch.isEmpty) return;
        final result = await _dio.post<dynamic>(
          MineU.recentPlayMul,
          cancelToken: _cancel,
          data: {
            'musics': [
              for (final e in batch)
                {'musicId': int.parse(e.id), 'playDate': e.raw['playDate']},
            ],
          },
        );
        if (!_active) return;
        final body = searchMap(result.data);
        final data = searchMap(body['data']);
        if (body['code'] != 200 || data['syncedIds'] is! List) {
          throw const FormatException();
        }
        final handled = {
          ...data['syncedIds'] as List,
          ...?data['skippedIds'] as List?,
        };
        for (final e in batch) {
          // A replay while uploading must keep its newer timestamp pending.
          if (handled.contains(int.parse(e.id))) e.raw['pending'] = false;
        }
        _save();
        if (batch.any((e) => e.raw['pending'] == true)) {
          throw const FormatException();
        }
      }
    } catch (e) {
      if (_active) {
        failed = true;
        notifyListeners();
        AppLog.warning('最近播放将在下次同步时重试', e);
      }
    }
  }

  Future<void> refresh() => _load(1);
  Future<void> next() => _load(_page + 1);

  Future<void> _load(int page) async {
    if (_clearing || loading || _token == null || _key == null || !_active) {
      return;
    }
    loading = true;
    failed = false;
    notifyListeners();
    try {
      await _sync();
      if (!_active) return;
      // Keep plays that arrive while the server is building this page.
      final snapshot = Map.of(_local);
      final response = await _dio.get<dynamic>(
        MineU.recentPlay,
        queryParameters: {'pageNo': page, 'pageSize': pageSize},
        cancelToken: _cancel,
      );
      if (!_active) return;
      final body = searchMap(response.data);
      final data = searchMap(body['data']);
      if (body['code'] != 200 || data['records'] is! List) {
        throw const FormatException();
      }
      final records = SearchResultsPage.fromJson(data);
      if (page == 1) _loaded.clear();
      for (final e in records.records) {
        _loaded[e.id] = e;
      }
      for (final e in _local.values) {
        if (e.raw['pending'] == true || !identical(snapshot[e.id], e)) {
          final other = _loaded[e.id];
          if (other == null || _newest(e, other) <= 0) _loaded[e.id] = e;
        }
      }
      _items = _loaded.values.toList()..sort(_newest);
      _serverTotal = records.total;
      _page = page;
      hasMore = records.records.isNotEmpty && page * pageSize < records.total;
    } catch (e) {
      if (_active) {
        failed = true;
        AppLog.warning('获取最近播放失败', e);
      }
    } finally {
      loading = false;
      if (!_cancel.isCancelled) notifyListeners();
    }
  }

  @override
  void dispose() {
    _cancel.cancel();
    super.dispose();
  }
}

// Keep playback tracking independent of login changes. Switching accounts
// must not count a song that is already playing as a new play.
class RecentPlayTracker {
  RecentPlayTracker(this.history);
  final RecentPlay Function() history;
  StreamSubscription<PlaybackState>? _subscription;
  Timer? _timer;
  String? _recorded;
  String? _waiting;

  // Do not record queue restoration, buffering, or tracks skipped immediately.
  void listenTo(Stream<PlaybackState> states, MediaItem? Function() current) {
    _subscription = states.listen((state) {
      final song = current();
      if (song?.id != _recorded) _recorded = null;
      final ready =
          state.playing && state.processingState == AudioProcessingState.ready;
      if (!ready || song == null || song.id != _waiting) {
        _timer?.cancel();
        _waiting = null;
      }
      if (!ready || song == null || _waiting != null || _recorded == song.id) {
        return;
      }
      _waiting = song.id;
      final owner = history();
      _timer = Timer(const Duration(seconds: 1), () {
        _waiting = null;
        if (current()?.id != song.id) return;
        _recorded = song.id;
        if (identical(owner, history())) owner.record(song);
      });
    });
  }

  void dispose() {
    _timer?.cancel();
    _subscription?.cancel();
  }
}
