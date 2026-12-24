import 'dart:async';
import 'package:audio_service/audio_service.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/utils/AudioHandler.dart';
import 'package:transientmobile/store/index.dart';
import 'package:transientmobile/models/store/mus_play_state.dart';

class TestPlayer extends Fake implements AudioPlayer {
  @override
  String get playerId => "test-player";
  final states = StreamController<PlayerState>.broadcast(sync: true);
  final positions = StreamController<Duration>.broadcast(sync: true);
  final durations = StreamController<Duration>.broadcast(sync: true);
  final urls = <String>[];
  int resumes = 0;
  bool released = false;
  Completer<void>? pendingPlay;
  @override
  Stream<PlayerState> get onPlayerStateChanged => states.stream;
  @override
  Stream<Duration> get onPositionChanged => positions.stream;
  @override
  Stream<Duration> get onDurationChanged => durations.stream;
  @override
  Future<void> setReleaseMode(ReleaseMode mode) async {}
  @override
  Future<void> play(Source source,
      {double? volume,
      double? balance,
      AudioContext? ctx,
      Duration? position,
      PlayerMode? mode}) async {
    urls.add((source as UrlSource).url);
    await pendingPlay?.future;
    states.add(PlayerState.playing);
  }

  @override
  Future<void> resume() async {
    resumes++;
    states.add(PlayerState.playing);
  }

  @override
  Future<void> pause() async {
    states.add(PlayerState.paused);
  }

  @override
  Future<void> stop() async {
    states.add(PlayerState.stopped);
  }

  @override
  Future<void> seek(Duration position) async {
    positions.add(position);
  }

  @override
  Future<void> dispose() async {
    released = true;
    await states.close();
    await positions.close();
    await durations.close();
  }
}

MediaItem track(String id) => MediaItem(
    id: id,
    title: 'Title $id',
    artist: 'Artist $id',
    duration: const Duration(seconds: 10),
    extras: {'musUrl': 'https://example.com/$id.mp3'});

void main() {
  for (final mode in PlayMode.values) {
    test('${mode.label}按添加顺序优先播放，移动队列中的歌并保留当前进度', () async {
      final player = TestPlayer();
      final handler = AudioPlayerHandlerImpl(player: player);
      final slice = MusPlaySlice(handler);
      addTearDown(handler.dispose);
      addTearDown(slice.dispose);
      await slice.setQueue([track('b'), track('a'), track('x'), track('d')],
          startIndex: 1);
      slice.setMode(mode);
      await slice.playNext(track('b'));
      await slice.playNext(track('c'));
      await slice.playNext(track('b'));
      expect(slice.state.playList.map((s) => s.id), ['a', 'b', 'c', 'x', 'd']);
      expect(slice.curMedia!.id, 'a');
      expect(player.urls, hasLength(1));
      await handler.onCompleted!(PlayerState.completed);
      expect(slice.curMedia!.id, 'b');
      await slice.playNext(track('d'));
      await handler.skipToNext();
      expect(slice.curMedia!.id, 'c');
      await handler.onCompleted!(PlayerState.completed);
      expect(slice.curMedia!.id, 'd');
      expect(slice.state.playNextIds, isEmpty);
      expect(slice.state.mode, mode);
      await handler.onCompleted!(PlayerState.completed);
      expect(slice.curMedia!.id, mode == PlayMode.single ? 'd' : 'x');
    });
  }

  test('点播队列支持切换模式、移除、重播当前歌曲和替换歌单', () async {
    final handler = AudioPlayerHandlerImpl(player: TestPlayer());
    final slice = MusPlaySlice(handler);
    addTearDown(handler.dispose);
    addTearDown(slice.dispose);
    await slice.playNext(track('a'));
    expect(handler.mediaItem.value?.id, 'a');
    await slice.playNext(track('a'));
    await slice.playNext(track('b'));
    await slice.playNext(track('c'));
    slice.setMode(PlayMode.random);
    slice.append([track('x')]);
    await slice.removeAt(1);
    await slice.next();
    expect(slice.curMedia!.id, 'a');
    slice.setMode(PlayMode.single);
    await handler.onCompleted!(PlayerState.completed);
    expect(slice.curMedia!.id, 'c');
    await slice.playNext(track('x'));
    await slice.removeAt(slice.state.curIndex);
    expect(slice.curMedia!.id, 'x');
    expect(slice.state.playNextIds, isEmpty);
    await slice.playNext(track('z'));
    await slice.setQueue([track('y')]);
    expect(slice.state.playNextIds, isEmpty);
    await slice.next();
    expect(slice.curMedia!.id, 'y');
  });

  test('三种模式互斥，随机一轮不重复，上一首回退，单曲循环只影响自动续播', () async {
    final handler = AudioPlayerHandlerImpl(player: TestPlayer());
    final slice = MusPlaySlice(handler);
    addTearDown(handler.dispose);
    addTearDown(slice.dispose);
    await slice.setQueue([
      for (final id in ['a', 'b', 'c', 'd']) track(id)
    ], startIndex: 3);
    expect(slice.state.mode, PlayMode.sequence);
    await handler.onCompleted!(PlayerState.completed);
    expect(slice.curMedia!.id, 'a');
    slice.cycleMode();
    expect(slice.state.mode, PlayMode.random);
    expect(
        handler.playbackState.value.shuffleMode, AudioServiceShuffleMode.all);
    final seen = <String>['a'];
    for (var i = 0; i < 3; i++) {
      await handler.onCompleted!(PlayerState.completed);
      seen.add(slice.curMedia!.id);
    }
    expect(seen, unorderedEquals(['a', 'b', 'c', 'd']));
    await handler.skipToNext();
    expect(slice.curMedia!.id, 'a');
    await handler.skipToPrevious();
    expect(slice.curMedia!.id, seen.last);
    slice.insertAt(slice.state.curIndex + 1, track('insert'));
    await slice.next();
    expect(slice.curMedia!.id, 'insert');
    slice.cycleMode();
    expect(slice.state.mode, PlayMode.single);
    expect(
        handler.playbackState.value.shuffleMode, AudioServiceShuffleMode.none);
    expect(handler.playbackState.value.repeatMode, AudioServiceRepeatMode.one);
    expect(slice.state.randomIdList, isEmpty);
    await handler.onCompleted!(PlayerState.completed);
    expect(slice.curMedia!.id, 'insert');
    await slice.next();
    expect(slice.curMedia!.id, isNot('insert'));
    slice.cycleMode();
    expect(slice.state.mode, PlayMode.sequence);
  });

  test('空队列选择随机后，单首和替换队列仍可继续播放', () async {
    final handler = AudioPlayerHandlerImpl(player: TestPlayer());
    final slice = MusPlaySlice(handler);
    addTearDown(handler.dispose);
    addTearDown(slice.dispose);
    slice.cycleMode();
    await slice.setQueue([track('one')]);
    await handler.onCompleted!(PlayerState.completed);
    expect(slice.curMedia!.id, 'one');
    await slice.setQueue([]);
    await slice.setQueue([track('a'), track('b')]);
    await slice.next();
    expect(slice.curMedia!.id, 'b');
    expect(slice.state.mode, PlayMode.random);
  });

  test(
      'resume paused track but load selected new track; preserve title and artist',
      () async {
    final player = TestPlayer();
    final handler = AudioPlayerHandlerImpl(player: player);
    var selected = track('a');
    handler.resolveCurrentItem = () => selected;
    await handler.play();
    await handler.pause();
    await handler.play();
    expect(player.resumes, 1);
    await handler.pause();
    selected = track('b');
    await handler.play();
    expect(player.urls,
        ['https://example.com/a.mp3', 'https://example.com/b.mp3']);
    handler.updateNotificationLyric('a', 'stale');
    expect(handler.mediaItem.value!.artist, 'Artist b');
    handler.updateNotificationLyric('b', 'line');
    final original = await handler.currentItemStream.first;
    expect(original!.title, 'Title b');
    expect(original.artist, 'Artist b');
    expect(handler.mediaItem.value!.title, 'Title b · Artist b');
    expect(handler.mediaItem.value!.artist, 'line');
    handler.updateNotificationLyric('b', null);
    expect(handler.mediaItem.value!.artist, 'Artist b');
    await handler.dispose();
    expect(player.released, isTrue);
  });

  test(
      'serialize rapid track changes and seek; expose a shared position stream',
      () async {
    final player = TestPlayer()..pendingPlay = Completer<void>();
    final handler = AudioPlayerHandlerImpl(player: player);
    final first = handler.playMediaItem(track('a'));
    await Future<void>.delayed(Duration.zero);
    final second = handler.playMediaItem(track('b'));
    expect(player.urls.length, 1);
    player.pendingPlay!.complete();
    await Future.wait([first, second]);
    expect(handler.mediaItem.value!.id, 'b');
    await handler.seek(const Duration(seconds: 99));
    expect(handler.currentPosition, const Duration(seconds: 10));
    await handler.seek(const Duration(seconds: -1));
    expect(handler.currentPosition, Duration.zero);
    expect(identical(handler.positionStream, handler.durationStream), isTrue);
    await handler.dispose();
  });

  test(
      'queue selection, repeat/shuffle callbacks and empty queue stay consistent',
      () async {
    final player = TestPlayer();
    final handler = AudioPlayerHandlerImpl(player: player);
    final slice = MusPlaySlice(handler);
    handler.resolveCurrentItem = () => slice.curMedia;
    await slice.setQueue([track('a'), track('b')], autoPlay: false);
    await slice.play();
    // Selecting an existing different song must switch tracks, not pause A.
    await slice.addMusOne(track('b'));
    expect(handler.mediaItem.value!.id, 'b');
    expect(handler.playbackState.value.playing, isTrue);
    await handler.setRepeatMode(AudioServiceRepeatMode.one);
    expect(slice.state.repeatMode, AudioServiceRepeatMode.one);
    await handler.setShuffleMode(AudioServiceShuffleMode.all);
    expect(slice.state.isShuffling, isTrue);
    slice.insertAt(0, track('c'));
    expect(slice.curMedia!.id, 'b');
    await slice.removeAt(2);
    await slice.removeAt(1);
    await slice.removeAt(0);
    expect(slice.curMedia, isNull);
    expect(handler.mediaItem.value, isNull);
    expect(handler.playbackState.value.playing, isFalse);
    slice.dispose();
    await handler.dispose();
  });

  test('iOS 缺图时发布本地 Logo，切回网络图时保留下载地址和请求头', () async {
    final logo = Uri.file('/Application Support/notification-logo.png');
    final player = TestPlayer();
    final handler = AudioPlayerHandlerImpl(player: player, notificationLogo: logo);
    addTearDown(handler.dispose);
    final cover = Uri.parse('https://p1.music.126.net/example/cover.jpg');
    await handler.playMediaItem(track('a').copyWith(artUri: cover));
    for (final uri in [null, Uri.parse(''), Uri.parse('/missing.png')]) {
      await handler.playMediaItem(track('b').copyWith(artUri: uri));
      handler.updateNotificationLyric('b', '新歌词');
      player.durations.add(const Duration(seconds: 20));
      final display = handler.mediaItem.value!;
      expect(display.artUri, logo);
      expect(display.extras!['artCacheFile'], logo.toFilePath());
      expect((await handler.currentItemStream.first)!.artUri, uri);
    }
    await handler.playMediaItem(track('c').copyWith(artUri: cover));
    final display = handler.mediaItem.value!;
    expect(display.artUri, cover);
    expect(display.extras!['artCacheFile'], logo.toFilePath());
    expect(display.artHeaders?['User-Agent'], 'Mozilla/5.0');
    expect(display.extras!['musUrl'], 'https://example.com/c.mp3');
  });

  test('system artwork retains CDN headers across lyric and duration updates',
      () async {
    final player = TestPlayer();
    final handler = AudioPlayerHandlerImpl(player: player);
    final item = track('cover').copyWith(
        artUri: Uri.parse('http://p1.music.126.net/example/cover.jpg'));
    await handler.playMediaItem(item);
    expect(handler.mediaItem.value!.artHeaders?['User-Agent'], 'Mozilla/5.0');
    handler.updateNotificationLyric('cover', 'first line');
    expect(handler.mediaItem.value!.artHeaders?['User-Agent'], 'Mozilla/5.0');
    player.durations.add(const Duration(seconds: 20));
    expect(handler.mediaItem.value!.duration, const Duration(seconds: 20));
    expect(handler.mediaItem.value!.artist, 'first line');
    expect(handler.mediaItem.value!.artHeaders?['User-Agent'], 'Mozilla/5.0');
    handler.updateNotificationLyric('cover', null);
    expect(handler.mediaItem.value!.artist, 'Artist cover');
    expect(handler.mediaItem.value!.artHeaders?['User-Agent'], 'Mozilla/5.0');
    await handler.dispose();
  });

  test(
      'lyric metadata uses current progress and retains remote play/pause action',
      () async {
    final player = TestPlayer();
    final handler = AudioPlayerHandlerImpl(player: player);
    await handler.playMediaItem(track('progress'));
    player.positions.add(const Duration(milliseconds: 2345));
    expect(handler.playbackState.value.updatePosition,
        const Duration(milliseconds: 2345));
    // Less than one second later: metadata publication must still send the
    // exact latest anchor rather than resetting native elapsed time backwards.
    player.positions.add(const Duration(milliseconds: 2600));
    handler.updateNotificationLyric('progress', 'line');
    expect(handler.playbackState.value.updatePosition,
        const Duration(milliseconds: 2600));
    expect(handler.playbackState.value.systemActions,
        contains(MediaAction.playPause));
    expect(handler.playbackState.value.controls, contains(MediaControl.pause));
    await handler.pause();
    expect(handler.playbackState.value.playing, isFalse);
    expect(handler.playbackState.value.controls, contains(MediaControl.play));
    handler.updateNotificationLyric('progress', 'paused line');
    expect(handler.playbackState.value.playing, isFalse);
    await handler.dispose();
  });

  test(
      'default queue is empty; only selected songs are added and clearing stops playback',
      () async {
    final player = TestPlayer();
    final handler = AudioPlayerHandlerImpl(player: player);
    final slice = MusPlaySlice(handler);
    handler.resolveCurrentItem = () => slice.curMedia;
    expect(slice.state.playList, isEmpty);
    expect(slice.curMedia, isNull);
    expect(handler.mediaItem.value, isNull);
    await slice.play();
    await slice.next();
    await slice.previous();
    slice.cycleMode();
    expect(player.urls, isEmpty);
    await slice.addMusOne(track('selected'));
    expect(slice.state.playList.map((item) => item.id), ['selected']);
    expect(handler.mediaItem.value!.id, 'selected');
    await slice.setQueue([]);
    expect(slice.state.playList, isEmpty);
    expect(handler.mediaItem.value, isNull);
    expect(handler.playbackState.value.playing, isFalse);
    await slice.play();
    expect(player.urls.length, 1);
    slice.dispose();
    await handler.dispose();
  });

  test('native buffered range, buffering state and stale-track isolation',
      () async {
    final events = StreamController<dynamic>.broadcast(sync: true);
    final handler = AudioPlayerHandlerImpl(
        player: TestPlayer(), bufferEvents: events.stream);
    await handler.playMediaItem(track('a'));
    void emit(int type,
            {int? end, String id = 'a', String player = 'test-player'}) =>
        events.add({
          'playerId': player,
          'url': 'https://example.com/$id.mp3',
          'type': type,
          if (end != null) 'bufferedPosition': end,
        });
    emit(4, end: 6000);
    expect(handler.playbackState.value.bufferedPosition,
        const Duration(seconds: 6));
    emit(1);
    expect(handler.playbackState.value.processingState,
        AudioProcessingState.buffering);
    expect(handler.playbackState.value.playing, isTrue);
    emit(2);
    expect(handler.playbackState.value.processingState,
        AudioProcessingState.ready);
    emit(4, end: 99000);
    expect(handler.playbackState.value.bufferedPosition,
        const Duration(seconds: 10));
    await handler.playMediaItem(track('b'));
    expect(handler.playbackState.value.bufferedPosition, Duration.zero);
    emit(4, end: 9000); // Late information from A must not affect B.
    emit(4, end: 9000, id: 'b', player: 'another-player');
    expect(handler.playbackState.value.bufferedPosition, Duration.zero);
    emit(4, end: -1, id: 'b');
    expect(handler.playbackState.value.bufferedPosition, Duration.zero);
    emit(4, end: 5000, id: 'b');
    await handler.stop();
    expect(handler.playbackState.value.bufferedPosition, Duration.zero);
    await handler.dispose();
    await events.close();
  });

  test('fully cached seeks retain controls and a new track buffers normally',
      () async {
    final events = StreamController<dynamic>.broadcast(sync: true);
    final handler = AudioPlayerHandlerImpl(
        player: TestPlayer(), bufferEvents: events.stream);
    void emit(String id, int type, {double? fraction}) => events.add({
          'playerId': 'test-player',
          'url': 'https://example.com/$id.mp3',
          'type': type,
          if (fraction != null) 'downloadFraction': fraction,
        });
    await handler.playMediaItem(track('a'));
    emit('a', 4, fraction: 0.5);
    expect(handler.isAudioCached, isFalse);
    emit('a', 1);
    expect(handler.playbackState.value.processingState,
        AudioProcessingState.buffering);
    emit('a', 4, fraction: 1);
    expect(handler.isAudioCached, isTrue);
    expect(handler.playbackState.value.processingState,
        AudioProcessingState.ready);
    final states = <AudioProcessingState>[];
    final subscription = handler.playbackState
        .listen((state) => states.add(state.processingState));
    await handler.seek(const Duration(seconds: 7));
    emit('a', 1);
    expect(handler.playbackState.value.playing, isTrue);
    expect(handler.playbackState.value.controls, contains(MediaControl.pause));
    await handler.pause();
    await handler.seek(const Duration(seconds: 2));
    emit('a', 1);
    expect(handler.playbackState.value.playing, isFalse);
    expect(handler.playbackState.value.controls, contains(MediaControl.play));
    await Future<void>.delayed(Duration.zero);
    expect(states, everyElement(AudioProcessingState.ready));
    await subscription.cancel();
    await handler.playMediaItem(track('b'));
    expect(handler.isAudioCached, isFalse);
    emit('a', 4, fraction: 1); // Old cache events must not hide new buffering.
    expect(handler.isAudioCached, isFalse);
    emit('b', 1);
    expect(handler.playbackState.value.processingState,
        AudioProcessingState.buffering);
    await handler.dispose();
    await events.close();
  });

  test('a bad track reports error and does not poison the next command',
      () async {
    final handler = AudioPlayerHandlerImpl(player: TestPlayer());
    await expectLater(
        handler.playMediaItem(const MediaItem(id: 'bad', title: 'bad')),
        throwsStateError);
    await Future<void>.delayed(Duration.zero);
    expect(handler.playbackState.value.processingState,
        AudioProcessingState.error);
    await handler.playMediaItem(track('good'));
    expect(handler.playbackState.value.processingState,
        AudioProcessingState.ready);
    expect(handler.playbackState.value.errorCode, isNull);
    await handler.dispose();
  });
}
