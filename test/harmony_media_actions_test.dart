import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/models/store/mus_play_state.dart';
import 'package:transientmobile/store/index.dart';
import 'package:transientmobile/utils/AudioHandler.dart';

import 'audio_handler_test.dart' show TestPlayer, track;

void main() {
  test('切换到无图无词歌曲时重置通知，忽略旧歌词并保留当前歌手和专辑', () async {
    final player = TestPlayer();
    final handler = AudioPlayerHandlerImpl(player: player);
    addTearDown(handler.dispose);
    await handler.playMediaItem(
        track('a').copyWith(artUri: Uri.parse('https://example.com/a.jpg')));
    handler.updateNotificationLyric('a', '上一首歌词');
    await handler.playMediaItem(
        track('b').copyWith(artUri: Uri.parse(''), album: '专辑 B'));
    handler.updateNotificationLyric('a', '迟到的歌词');
    player.durations.add(const Duration(seconds: 200));
    handler.refreshFavorite();
    final display = handler.mediaItem.value!;
    expect(display.title, 'Title b');
    expect(display.artist, 'Artist b · 专辑 B');
    expect(display.artUri, isNull);
    expect(display.duration, const Duration(seconds: 200));
    handler.updateNotificationLyric('b', '当前歌词');
    expect(handler.mediaItem.value!.title, 'Title b · Artist b');
    expect(handler.mediaItem.value!.artist, '当前歌词');
    handler.updateNotificationLyric('b', '  ');
    expect(handler.mediaItem.value!.title, 'Title b');
    expect(handler.mediaItem.value!.artist, 'Artist b · 专辑 B');
    await handler.playMediaItem(track('c').copyWith(artist: '', album: '仅专辑'));
    expect(handler.mediaItem.value!.artist, '仅专辑');
    await handler.playMediaItem(track('d').copyWith(album: 'Artist d'));
    expect(handler.mediaItem.value!.artist, 'Artist d');
  });

  test('鸿蒙播控和页面共用播放模式，歌词更新不改变模式', () async {
    final handler = AudioPlayerHandlerImpl(player: TestPlayer());
    final slice = MusPlaySlice(handler);
    addTearDown(handler.dispose);
    addTearDown(slice.dispose);
    await slice.setQueue([track('a'), track('b')]);
    await handler.customAction('cycleMode');
    expect(slice.state.mode, PlayMode.random);
    handler.updateNotificationLyric('a', 'line');
    expect(
        handler.playbackState.value.shuffleMode, AudioServiceShuffleMode.all);
    slice.cycleMode();
    expect(handler.playbackState.value.repeatMode, AudioServiceRepeatMode.one);
    expect(
        handler.playbackState.value.shuffleMode, AudioServiceShuffleMode.none);
    await handler.customAction('cycleMode');
    expect(slice.state.mode, PlayMode.sequence);
    expect(handler.playbackState.value.repeatMode, AudioServiceRepeatMode.all);
  });
  test('收藏只响应当前歌曲，切歌和歌词刷新保持真实状态', () async {
    final handler = AudioPlayerHandlerImpl(player: TestPlayer());
    final pending = Completer<bool>();
    final calls = <String>[];
    final slice = MusPlaySlice(handler, onFavorite: (song) async {
      calls.add(song.id);
      return song.id == 'a' ? pending.future : false;
    });
    addTearDown(handler.dispose);
    addTearDown(slice.dispose);
    await slice.setQueue([track('a'), track('b')]);
    slice.setFavoriteIds(['b']);
    Future<dynamic> toggle(String id) =>
        handler.customAction('toggleFavorite', {'assetId': id});
    await toggle('b');
    final request = toggle('a');
    await toggle('a');
    expect(calls, ['a']);
    expect(handler.mediaItem.value!.extras!['isFavorite'], false);
    await slice.next();
    expect(handler.mediaItem.value!.extras!['isFavorite'], true);
    await slice.toggleFavorite('b');
    pending.complete(true);
    await request;
    expect(calls, ['a', 'b']);
    expect(handler.mediaItem.value!.extras!['isFavorite'], false);
    await slice.previous();
    handler.updateNotificationLyric('a', 'line');
    expect(handler.mediaItem.value!.extras!['isFavorite'], true);
    expect(handler.mediaItem.value!.artist, 'line');
    expect(slice.state.favoriteIds, {'a'});
  });
}
