import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audioplayers/audioplayers.dart' as ap;
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/models/music_playback_source.dart';
import 'package:transientmobile/service/playback_sources_controller.dart';
import 'package:transientmobile/utils/AudioHandler.dart';
import 'audio_handler_test.dart' show TestPlayer;

const high = MusicPlaybackSource(
    id: '1',
    quality: 'high',
    format: 'mp3',
    musUrl: '/mediaMus/a#高.mp3',
    duration: 100);
const lossless = MusicPlaybackSource(
    id: '2',
    quality: 'lossless',
    format: 'flac',
    musUrl: '/mediaMus/a.flac',
    duration: 100);
MediaItem song(String id) => MediaItem(
    id: id, title: 'Song $id', artUri: Uri.parse('/mediaLg/cover.png'));

class _FailingPlayer extends TestPlayer {
  @override
  Future<void> play(ap.Source source,
      {double? volume,
      double? balance,
      ap.AudioContext? ctx,
      Duration? position,
      ap.PlayerMode? mode}) async {
    if ((source as ap.UrlSource).url.contains('%23')) {
      throw StateError('Unsupported source');
    }
    await super.play(source, position: position);
  }
}

void main() {
  late String? preference;
  late PlaybackSourcesController sources;
  late AudioPlayerHandlerImpl handler;
  late TestPlayer player;
  late MediaItem current;
  var requests = 0;

  setUp(() {
    preference = 'lossless';
    requests = 0;
    sources = PlaybackSourcesController(
      loadSources: (_, __) async {
        requests++;
        return [high, lossless];
      },
      staticDomain: () => 'https://cdn.example.com/static',
      readQuality: () => preference,
      saveQuality: (value) async {
        preference = value;
      },
    );
    current = song('1');
    sources.setTrack(current.id);
    player = TestPlayer();
    handler = AudioPlayerHandlerImpl(player: player);
    handler.resolveCurrentItem = () => current;
    handler.resolvePlaybackItem = (item) => sources.resolve(item);
  });
  tearDown(() async {
    sources.dispose();
    await handler.dispose();
  });

  test('details supply audio URL even when list has none; prefer saved quality',
      () async {
    await handler.playMediaItem(current);
    expect(requests, 1);
    expect(
        player.urls.single, 'https://cdn.example.com/static/mediaMus/a.flac');
    expect(sources.state.selectedId, '2');
    expect(handler.mediaItem.value?.artUri.toString(),
        'https://cdn.example.com/static/mediaLg/cover.png');
    await handler.pause();
    await handler.play();
    expect(requests, 1);
  });

  test('quality changes preserve progress and both playing and paused states',
      () async {
    await handler.playMediaItem(current);
    await handler.seek(const Duration(seconds: 24));
    await sources.select('1', handler);
    expect(handler.currentPosition, const Duration(seconds: 24));
    expect(handler.playbackState.value.playing, isTrue);
    expect(player.urls.last, contains('a%23%E9%AB%98.mp3'));
    expect(preference, 'high');
    await handler.pause();
    await sources.select('2', handler);
    expect(handler.currentPosition, const Duration(seconds: 24));
    expect(handler.playbackState.value.playing, isFalse);
    expect(preference, 'lossless');
    expect(requests, 1);
  });

  test('failed quality changes recover the previous source and progress',
      () async {
    await handler.dispose();
    player = _FailingPlayer();
    handler = AudioPlayerHandlerImpl(player: player);
    handler.resolveCurrentItem = () => current;
    handler.resolvePlaybackItem = (item) => sources.resolve(item);
    await handler.playMediaItem(current);
    await handler.seek(const Duration(seconds: 24));
    await expectLater(sources.select('1', handler), throwsStateError);
    expect(sources.state.selectedId, '2');
    expect(sources.state.loading, isFalse);
    expect(player.urls.last, endsWith('a.flac'));
    expect(handler.currentPosition, const Duration(seconds: 24));
    expect(handler.playbackState.value.playing, isTrue);
    expect(preference, 'lossless');
  });

  test('missing preferred quality falls back to first playable source',
      () async {
    preference = 'hires';
    await handler.playMediaItem(current);
    expect(sources.state.selectedId, '1');
  });

  test('track changes cancel old details and discard stale responses',
      () async {
    final pending = Completer<List<MusicPlaybackSource>>();
    CancelToken? oldToken;
    sources.dispose();
    sources = PlaybackSourcesController(
      loadSources: (id, token) {
        if (id == '1') {
          oldToken = token;
          return pending.future;
        }
        return Future.value([high]);
      },
      staticDomain: () => 'https://cdn.example.com',
      readQuality: () => null,
      saveQuality: (_) async {},
    );
    sources.setTrack('1');
    final old = handler.playMediaItem(current);
    await Future<void>.delayed(Duration.zero);
    current = song('2');
    sources.setTrack('2');
    expect(oldToken?.isCancelled, isTrue);
    final next = handler.playMediaItem(current);
    pending.complete([lossless]);
    await Future.wait([old, next]);
    expect(player.urls, hasLength(1));
    expect(sources.state.musicId, '2');
    expect(handler.mediaItem.value?.id, '2');
  });

  test('failed next-track lookup stops old audio and reports loading first',
      () async {
    await handler.playMediaItem(current);
    final pending = Completer<MediaItem?>();
    current = song('2');
    handler.resolvePlaybackItem = (_) => pending.future;
    final next = handler.playMediaItem(current);
    await Future<void>.delayed(Duration.zero);
    expect(handler.state, ap.PlayerState.stopped);
    expect(handler.playbackState.value.processingState,
        AudioProcessingState.loading);
    expect(handler.mediaItem.value?.id, '2');
    final failure = expectLater(next, throwsStateError);
    pending.completeError(StateError('Unavailable'));
    await failure;
    await Future<void>.delayed(Duration.zero);
    expect(handler.playbackState.value.playing, isFalse);
    expect(player.urls, hasLength(1));
  });

  test('empty sources report an error and remain retryable', () async {
    sources.dispose();
    var retry = false;
    sources = PlaybackSourcesController(
      loadSources: (_, __) async => retry ? [high] : [],
      staticDomain: () => 'https://cdn.example.com',
      readQuality: () => null,
      saveQuality: (_) async {},
    );
    sources.setTrack(current.id);
    await expectLater(handler.playMediaItem(current), throwsStateError);
    expect(sources.state.error, isNotNull);
    expect(player.urls, isEmpty);
    retry = true;
    await handler.playMediaItem(current);
    expect(sources.state.error, isNull);
    expect(player.urls, hasLength(1));
  });
}
