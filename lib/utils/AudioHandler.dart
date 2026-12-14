import 'dart:async';
import 'package:audio_service/audio_service.dart';
import 'package:audioplayers/audioplayers.dart';
import 'app_log.dart';
import 'package:rxdart/rxdart.dart';
import 'media_artwork.dart';
import '../service/just_audio_playback.dart';

/// Owns the player and system media state; queue decisions belong to MusPlaySlice.
class AudioPlayerHandlerImpl extends BaseAudioHandler with SeekHandler {
  final Uri? notificationLogo;

  AudioPlayerHandlerImpl({
    AudioPlayer? player,
    Stream<dynamic>? bufferEvents,
    this.notificationLogo,
  })
      : _audioPlayer = player ?? JustAudioPlayback() {
    _subscriptions.add(_audioPlayer.onPlayerStateChanged
        .listen(_onPlayerState, onError: _onError));
    _subscriptions.add(_audioPlayer.onPositionChanged.listen((position) {
      if (!_switching && !_disposed) _setPosition(position);
    }, onError: _onError));
    _subscriptions.add(_audioPlayer.onDurationChanged.listen((duration) {
      if (_disposed || duration <= Duration.zero) return;
      if (_switching) {
        _pendingDuration = duration;
      } else {
        _updateDuration(duration);
      }
    }, onError: _onError));
    final events = bufferEvents ??
        (_audioPlayer is JustAudioPlayback ? _audioPlayer.bufferEvents : null);
    if (events != null) {
      _subscriptions.add(events.listen(_onBufferEvent,
          onError: (Object error, StackTrace stack) {
        AppLog.warning('音频缓冲信息获取失败', error, stack);
      }));
    }
    _ready = _audioPlayer.setReleaseMode(ReleaseMode.stop);
    _publishState(AudioProcessingState.idle, playing: false);
  }

  final AudioPlayer _audioPlayer;
  late final Future<void> _ready;
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  final _position = BehaviorSubject<Duration>.seeded(Duration.zero);
  final _currentItem = BehaviorSubject<MediaItem?>.seeded(null);
  Future<void> _commands = Future.value();
  bool _disposed = false;
  bool _switching = false;
  String? _loadedId;
  Duration? _pendingDuration;
  String? _notificationLine;
  Duration? _lastSystemPosition;
  Duration _bufferedPosition = Duration.zero;
  bool _buffering = false;
  double _downloadFraction = 0;
  PlayerState state = PlayerState.stopped;

  MediaItem? Function()? resolveCurrentItem;
  Future<MediaItem?> Function(MediaItem item)? resolvePlaybackItem;
  String? Function()? resolveStaticDomain;
  Future<void> Function(PlayerState state)? onCompleted;
  Future<void> Function(bool isNext)? onSkipTo;
  void Function()? onCycleMode;
  Future<void> Function(String id)? onToggleFavorite;
  bool Function(String id)? isFavorite;
  Future<void> Function(AudioServiceRepeatMode mode)? onRepeatMode;
  Future<void> Function(AudioServiceShuffleMode mode)? onShuffleMode;

  final BehaviorSubject<double> volume = BehaviorSubject.seeded(1.0);
  final BehaviorSubject<double> speed = BehaviorSubject.seeded(1.0);

  Stream<MediaItem?> get currentItemStream => _currentItem.stream;
  Stream<Duration> get positionStream => _position;
  // Kept for existing consumers; every subscriber shares the same native stream.
  Stream<Duration> get durationStream => positionStream;
  Duration get currentPosition => _position.value;

  /// 完整下载的音频才算缓存，不能用解码器的缓冲范围判断。
  bool get isAudioCached => _downloadFraction >= 1;

  Future<void> _enqueue(Future<void> Function() operation) {
    final command = _commands.then((_) async {
      if (_disposed) return;
      await _ready;
      await operation();
    });
    _commands = command.catchError((Object error, StackTrace stack) {
      _onError(error, stack);
    });
    return command;
  }

  void _onError(Object error, [StackTrace? stack]) {
    if (_disposed) return;
    AppLog.error('音频播放失败', error, stack);
    playbackState.add(playbackState.value.copyWith(
      processingState: AudioProcessingState.error,
      playing: false,
      errorCode: 1,
      errorMessage: '音频播放失败，请重试',
    ));
  }

  void _onBufferEvent(dynamic event) {
    if (_disposed ||
        event is! Map ||
        event['playerId'] != _audioPlayer.playerId) return;
    final item = _currentItem.value;
    if (item == null || (_loadedId == null && !_switching)) return;
    final url = event['url'];
    if (url is String &&
        url != Uri.tryParse(item.extras?['musUrl'] ?? '')?.toString()) return;
    final type = event['type'];
    if (type == 1) _buffering = true;
    if (type == 2) _buffering = false;
    final fraction = event['downloadFraction'];
    if (fraction is num && fraction.isFinite) {
      _downloadFraction = fraction.clamp(0.0, 1.0).toDouble();
      final duration = item.duration ?? Duration.zero;
      _bufferedPosition = Duration(
          microseconds: (duration.inMicroseconds * _downloadFraction).round());
    }
    final end = event['bufferedPosition'];
    if (type == 4 && end is num && end.isFinite && end >= 0) {
      var milliseconds = end.round();
      final duration = item.duration?.inMilliseconds;
      if (duration != null && duration > 0) {
        milliseconds = milliseconds.clamp(0, duration);
      }
      _bufferedPosition = Duration(milliseconds: milliseconds);
    }
    final processing = playbackState.value.processingState;
    if (processing == AudioProcessingState.error ||
        processing == AudioProcessingState.idle) return;
    _publishState(
        _loadedId == null
            ? AudioProcessingState.loading
            : AudioProcessingState.ready,
        playing: playbackState.value.playing);
  }

  void _setPosition(Duration position) {
    final value = position < Duration.zero ? Duration.zero : position;
    if (value != _position.value) _position.add(value);
    // Keep native Now Playing anchored to the actual player position. Its
    // metadata refresh otherwise reuses the last play/seek snapshot.
    final previous = _lastSystemPosition;
    if (playbackState.value.playing &&
        !_switching &&
        (previous == null ||
            (value - previous).abs() >= const Duration(seconds: 1))) {
      _publishState(playbackState.value.processingState, playing: true);
    }
  }

  void _updateDuration(Duration duration) {
    final item = _currentItem.value;
    if (item == null || item.duration == duration) return;
    if (_audioPlayer is JustAudioPlayback) {
      _bufferedPosition = Duration(
          microseconds: (duration.inMicroseconds * _downloadFraction).round());
    }
    _currentItem.add(item.copyWith(duration: duration));
    _publishMediaItem();
  }

  void _publishState(AudioProcessingState processing, {required bool playing}) {
    if (_disposed) return;
    _lastSystemPosition = currentPosition;
    playbackState.add(playbackState.value.copyWith(
      // Seeking within a fully downloaded track can briefly report buffering
      // while the decoder repositions. Keep playback controls available.
      processingState: _buffering &&
              _downloadFraction < 1 &&
              processing == AudioProcessingState.ready
          ? AudioProcessingState.buffering
          : processing,
      errorCode: null,
      errorMessage: null,
      playing: playing,
      controls: [
        MediaControl.skipToPrevious,
        playing ? MediaControl.pause : MediaControl.play,
        MediaControl.skipToNext,
        MediaControl.stop
      ],
      systemActions: const {MediaAction.seek, MediaAction.playPause},
      androidCompactActionIndices: const [0, 1, 2],
      updatePosition: currentPosition,
      speed: speed.value,
      bufferedPosition: _bufferedPosition,
    ));
  }

  void _onPlayerState(PlayerState value) {
    if (_disposed) return;
    if (value == PlayerState.completed && state == value) return;
    state = value;
    if (_switching) return;
    switch (value) {
      case PlayerState.playing:
        _publishState(AudioProcessingState.ready, playing: true);
        break;
      case PlayerState.paused:
        _publishState(AudioProcessingState.ready, playing: false);
        break;
      case PlayerState.completed:
        _publishState(AudioProcessingState.completed, playing: false);
        final callback = onCompleted;
        if (callback != null) {
          unawaited(callback(value).catchError((Object error) {
            _onError(error);
          }));
        }
        break;
      case PlayerState.stopped:
      case PlayerState.disposed:
        _publishState(AudioProcessingState.idle, playing: false);
        break;
    }
  }

  void _selectItem(MediaItem? item, {Duration position = Duration.zero}) {
    _downloadFraction = 0;
    _bufferedPosition = Duration.zero;
    _buffering = false;
    if (_currentItem.value?.id != item?.id) _notificationLine = null;
    _setPosition(position);
    _currentItem.add(item);
    _publishMediaItem();
  }

  Future<void> setMediaItemOnly(MediaItem? item,
          {Duration position = Duration.zero}) =>
      _enqueue(() async {
        await _audioPlayer.stop();
        _loadedId = null;
        _selectItem(item);
        _setPosition(item == null ? Duration.zero : position);
        _publishState(AudioProcessingState.idle, playing: false);
      });

  @override
  Future<void> playMediaItem(MediaItem mediaItem) =>
      _enqueue(() => _loadAndPlay(mediaItem));

  Future<void> switchMediaItem() {
    final item = resolveCurrentItem?.call();
    return item == null ? stop() : playMediaItem(item);
  }

  Future<void> changePlaybackSource(MediaItem item,
          {required Duration position, required bool playing}) =>
      _enqueue(() => _loadAndPlay(item,
          initialPosition: position, playWhenReady: playing,
          resolveSource: false));

  bool _isCurrent(MediaItem item) =>
      resolveCurrentItem == null || resolveCurrentItem!()?.id == item.id;

  Future<void> _loadAndPlay(MediaItem item,
      {Duration initialPosition = Duration.zero,
      bool playWhenReady = true,
      bool resolveSource = true}) async {
    if (!_isCurrent(item)) return;
    if (resolveSource && resolvePlaybackItem != null) {
      _switching = true;
      try {
        // Stop the old track before requesting the new one. A failed lookup
        // must not leave old audio playing behind the new track's error state.
        await _audioPlayer.stop();
        _loadedId = null;
        _selectItem(item, position: initialPosition);
        _publishState(AudioProcessingState.loading, playing: playWhenReady);
        final resolved = await resolvePlaybackItem!(item);
        if (resolved == null || !_isCurrent(resolved)) return;
        item = resolved;
      } finally {
        _switching = false;
      }
    }
    final rawUrl = item.extras?['musUrl'];
    if (rawUrl is! String || rawUrl.trim().isEmpty) {
      throw StateError('Track ${item.id} has no audio URL');
    }
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || !uri.hasAuthority ||
        (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw StateError('Track ${item.id} has an invalid audio URL');
    }
    final duration = item.duration;
    if (duration != null && duration > Duration.zero && initialPosition > duration) {
      initialPosition = duration;
    }
    _switching = true;
    _pendingDuration = null;
    try {
      _selectItem(item, position: initialPosition);
      _publishState(AudioProcessingState.loading, playing: playWhenReady);
      await _audioPlayer.stop();
      _loadedId = null;
      if (_audioPlayer is JustAudioPlayback) {
        // Prepare without autoplay so a paused quality change stays silent.
        await _audioPlayer.load(UrlSource(uri.toString()),
            position: initialPosition, playWhenReady: false);
        if (!_isCurrent(item)) return;
        if (playWhenReady) await _audioPlayer.resume();
      } else {
        await _audioPlayer.play(UrlSource(uri.toString()), position: initialPosition);
        if (!playWhenReady) await _audioPlayer.pause();
      }
      _setPosition(initialPosition);
      _loadedId = item.id;
      final pending = _pendingDuration;
      if (pending != null) _updateDuration(pending);
    } finally {
      _switching = false;
    }
    _publishState(AudioProcessingState.ready, playing: playWhenReady);
  }

  @override
  Future<void> play() {
    final item = resolveCurrentItem?.call() ?? _currentItem.value;
    return _enqueue(() async {
      if (item == null) return;
      if (_loadedId == item.id && state == PlayerState.playing) return;
      if (_loadedId == item.id && state == PlayerState.paused) {
        await _audioPlayer.resume();
        _publishState(AudioProcessingState.ready, playing: true);
      } else {
        final position =
            _currentItem.value?.id == item.id ? currentPosition : Duration.zero;
        await _loadAndPlay(item, initialPosition: position);
      }
    });
  }

  @override
  Future<void> pause() => _enqueue(() async {
        await _audioPlayer.pause();
        _publishState(AudioProcessingState.ready, playing: false);
      });

  @override
  Future<void> stop() => _enqueue(() async {
        await _audioPlayer.stop();
        _loadedId = null;
        _bufferedPosition = Duration.zero;
        _buffering = false;
        _setPosition(Duration.zero);
        updateNotificationLyric(_currentItem.value?.id ?? '', null);
        _publishState(AudioProcessingState.idle, playing: false);
      });

  @override
  Future<void> seek(Duration position) => _enqueue(() async {
        final duration = _currentItem.value?.duration;
        var target = position < Duration.zero ? Duration.zero : position;
        if (duration != null && duration > Duration.zero && target > duration) {
          target = duration;
        }
        if (_loadedId != null) await _audioPlayer.seek(target);
        _setPosition(target);
        _publishState(playbackState.value.processingState,
            playing: playbackState.value.playing);
      });

  /// 每次都从当前曲目生成通知，避免把上一帧的歌词当作歌手。
  void _publishMediaItem() {
    final item = _currentItem.value;
    // Native metadata updates reset elapsed time to their last state snapshot.
    // Send the current anchor before changing lyrics, artwork or duration.
    _publishState(playbackState.value.processingState,
        playing: playbackState.value.playing);
    if (item == null) {
      mediaItem.add(null);
      return;
    }

    final artist = item.artist?.trim() ?? '';
    final album = item.album?.trim() ?? '';
    final subtitle = {artist, album}.where((part) => part.isNotEmpty).join(' · ');
    final line = _notificationLine;
    final display = item.copyWith(
      title: line != null && artist.isNotEmpty
          ? '${item.title} · $artist'
          : item.title,
      artist: line ?? subtitle,
      extras: {
        ...?item.extras,
        'isFavorite': isFavorite?.call(item.id) ?? false,
        // iOS reads this path until audio_service replaces it with downloaded art.
        if (notificationLogo != null) 'artCacheFile': notificationLogo!.toFilePath(),
      },
    );
    final notification = withArtworkHeaders(display, domain: resolveStaticDomain?.call());
    final logo = notificationLogo;
    if (logo == null) {
      mediaItem.add(notification);
      return;
    }
    final art = notification.artUri;
    if (art == null || !art.hasScheme) {
      mediaItem.add(notification.copyWith(artUri: logo));
    } else {
      mediaItem.add(notification);
    }
  }

  void updateNotificationLyric(String id, String? line) {
    final item = _currentItem.value;
    if (_disposed || item == null || item.id != id) return;
    final text = line?.trim();
    final normalized = text == null || text.isEmpty ? null : text;
    if (_notificationLine == normalized) return;
    _notificationLine = normalized;
    _publishMediaItem();
  }

  @override
  Future<void> setSpeed(double speed) => _enqueue(() async {
        if (!speed.isFinite || speed <= 0) return;
        await _audioPlayer.setPlaybackRate(speed);
        this.speed.add(speed);
        _publishState(playbackState.value.processingState,
            playing: playbackState.value.playing);
      });

  Future<void> setVolume(double value) => _enqueue(() async {
        if (!value.isFinite) return;
        final clamped = value.clamp(0.0, 1.0).toDouble();
        await _audioPlayer.setVolume(clamped);
        volume.add(clamped);
      });

  @override
  Future<void> skipToPrevious() async {
    await onSkipTo?.call(false);
  }

  @override
  Future<void> skipToNext() async {
    await onSkipTo?.call(true);
  }

  void refreshFavorite() {
    if (!_disposed && _currentItem.value != null) _publishMediaItem();
  }

  @override
  Future<dynamic> customAction(String name, [Map<String, dynamic>? extras]) async {
    if (_disposed) return null;
    switch (name) {
      case 'cycleMode':
        onCycleMode?.call();
        return null;
      case 'toggleFavorite':
        final id = extras?['assetId'];
        if (id is String && id == _currentItem.value?.id) {
          await onToggleFavorite?.call(id);
        }
        return null;
      default:
        return super.customAction(name, extras);
    }
  }

  void publishMode(AudioServiceRepeatMode repeat, bool shuffle) {
    playbackState.add(playbackState.value.copyWith(
      repeatMode: repeat,
      shuffleMode: shuffle ? AudioServiceShuffleMode.all : AudioServiceShuffleMode.none,
    ));
  }

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) async {
    if (onRepeatMode != null) return onRepeatMode!(repeatMode);
    playbackState.add(playbackState.value.copyWith(repeatMode: repeatMode));
  }

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) async {
    if (onShuffleMode != null) return onShuffleMode!(shuffleMode);
    playbackState.add(playbackState.value.copyWith(shuffleMode: shuffleMode));
  }

  Future<void> dispose() async {
    if (_disposed) return;
    await _commands;
    await _audioPlayer.stop();
    _publishState(AudioProcessingState.idle, playing: false);
    _disposed = true;
    onCompleted = null;
    onSkipTo = null;
    onCycleMode = null;
    onToggleFavorite = null;
    isFavorite = null;
    onRepeatMode = null;
    onShuffleMode = null;
    resolveCurrentItem = null;
    resolvePlaybackItem = null;
    resolveStaticDomain = null;
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _audioPlayer.dispose();
    await _position.close();
    await _currentItem.close();
    await volume.close();
    await speed.close();
  }
}
