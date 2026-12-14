import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/models/store/mus_play_state.dart';
import 'package:transientmobile/store/index.dart';
import 'package:transientmobile/utils/AudioHandler.dart';

import 'audio_handler_test.dart' show TestPlayer, track;

void main() {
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
