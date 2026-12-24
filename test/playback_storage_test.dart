import 'dart:io';
import 'package:audio_service/audio_service.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:transientmobile/constants/index.dart';
import 'package:transientmobile/models/store/mus_play_state.dart';
import 'package:transientmobile/store/index.dart';
import 'package:transientmobile/utils/AudioHandler.dart';
import 'package:transientmobile/utils/HiveUtil.dart';
import 'package:transientmobile/utils/playback_storage.dart';
import 'audio_handler_test.dart' as fixtures;

class ResumePlayer extends fixtures.TestPlayer {
  Duration? startedAt;
  @override
  Future<void> play(Source source,
      {double? volume,
      double? balance,
      AudioContext? ctx,
      Duration? position,
      PlayerMode? mode}) async {
    startedAt = position;
    await super.play(source, position: position);
  }
}

void main() {
  late Directory directory;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('playback-storage-');
    Hive.init(directory.path);
    await HiveUtil.openBox(HiveKeys.music);
  });
  tearDown(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  test('单曲循环重启后仍按顺序播放待播歌曲', () async {
    await PlaybackStorage.save(
      MusPlayState(
        playList: ['a', 'b', 'c'].map(fixtures.track).toList(),
        mode: PlayMode.single,
        playNextIds: const ['b', 'c'],
      ),
      Duration.zero,
    );
    final handler = AudioPlayerHandlerImpl(player: ResumePlayer());
    final slice = MusPlaySlice(handler);
    addTearDown(handler.dispose);
    addTearDown(slice.dispose);
    await slice.restorePlayback();
    await handler.onCompleted!(PlayerState.completed);
    expect(slice.curMedia?.id, 'b');
    expect(PlaybackStorage.read().$1.playNextIds, ['c']);
    await handler.onCompleted!(PlayerState.completed);
    expect(slice.curMedia?.id, 'c');
    expect(PlaybackStorage.read().$1.playNextIds, isEmpty);
  });

  test('committed queue restores the same track and position at its new index',
      () async {
    await PlaybackStorage.save(
      MusPlayState(
        playList: [
          fixtures.track('a'),
          fixtures.track('b'),
          fixtures.track('c')
        ],
        curIndex: 1,
      ),
      const Duration(seconds: 4),
    );
    final player = ResumePlayer();
    final handler = AudioPlayerHandlerImpl(player: player);
    final slice = MusPlaySlice(handler);
    await slice.restorePlayback();
    slice.applyQueueOrder([1, 2, 0]);
    final (saved, position) = PlaybackStorage.read();
    expect(saved.playList.map((item) => item.id), ['b', 'c', 'a']);
    expect(saved.curIndex, 0);
    expect(saved.curSong?.id, 'b');
    expect(position, const Duration(seconds: 4));
    expect(player.urls, isEmpty);
    slice.dispose();
    await handler.dispose();
  });

  test('reopen restores queue, cursor, shuffle order, repeat and position',
      () async {
    await PlaybackStorage.save(
        MusPlayState(
          playList: [fixtures.track('a'), fixtures.track('b')],
          curIndex: 1,
          mode: PlayMode.random,
          randomIdList: ['b', 'a'],
        ),
        const Duration(seconds: 4));
    await Hive.close();
    await HiveUtil.openBox(HiveKeys.music);
    final player = ResumePlayer();
    final handler = AudioPlayerHandlerImpl(player: player);
    final slice = MusPlaySlice(handler);
    handler.resolveCurrentItem = () => slice.curMedia;
    await slice.restorePlayback();
    expect(slice.state.curIndex, 1);
    expect(slice.state.playList.map((item) => item.id), ['a', 'b']);
    expect(slice.state.isShuffling, true);
    expect(slice.state.randomIdList, ['b', 'a']);
    expect(slice.state.repeatMode, AudioServiceRepeatMode.all);
    expect(handler.currentPosition, const Duration(seconds: 4));
    expect(player.urls, isEmpty);
    await slice.play();
    expect(player.startedAt, const Duration(seconds: 4));
    await slice.next();
    expect(PlaybackStorage.read().$1.curIndex, 0);
    expect(PlaybackStorage.read().$2, Duration.zero);
    slice.dispose();
    await handler.dispose();
  });

  test('旧版随机和单曲开关迁移为互斥模式', () async {
    final snapshot = <String, dynamic>{
      'items': [
        {'id': 'a', 'title': 'A'},
        {'id': 'b', 'title': 'B'}
      ],
      'randomIdList': ['b', 'a'],
      'isShuffling': true,
      'repeatMode': AudioServiceRepeatMode.one.index,
    };
    await HiveUtil.set('playbackSnapshot', snapshot, boxName: HiveKeys.music);
    expect(PlaybackStorage.read().$1.mode, PlayMode.random);
    await HiveUtil.set('playbackSnapshot', {...snapshot, 'isShuffling': false},
        boxName: HiveKeys.music);
    final state = PlaybackStorage.read().$1;
    expect(state.mode, PlayMode.single);
    expect(state.randomIdList, isEmpty);
  });

  test('seek while restored and paused is used by the next play', () async {
    final player = ResumePlayer();
    final handler = AudioPlayerHandlerImpl(player: player);
    await handler.setMediaItemOnly(fixtures.track('a'),
        position: const Duration(seconds: 3));
    await handler.seek(const Duration(seconds: 5));
    await handler.play();
    expect(player.startedAt, const Duration(seconds: 5));
    await handler.playMediaItem(fixtures.track('b'));
    expect(player.startedAt, Duration.zero);
    await handler.dispose();
  });

  test('invalid cursor and shuffle are repaired; malformed cache is safe',
      () async {
    await PlaybackStorage.save(
        MusPlayState(
          playList: [fixtures.track('a')],
          curIndex: 99,
          mode: PlayMode.random,
          randomIdList: ['missing'],
        ),
        const Duration(seconds: 99));
    final (state, position) = PlaybackStorage.read();
    expect(state.curIndex, 0);
    expect(state.isShuffling, false);
    expect(position, const Duration(seconds: 10));
    await HiveUtil.set(
        'playbackSnapshot',
        {
          'items': [123]
        },
        boxName: HiveKeys.music);
    expect(PlaybackStorage.read().$1.playList, isEmpty);
  });
}
