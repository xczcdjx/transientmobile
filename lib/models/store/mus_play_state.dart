import 'package:audio_service/audio_service.dart';
import 'package:audioplayers/audioplayers.dart';

import 'package:flutter/material.dart' show IconData, Icons;

enum PlayMode {
  sequence('顺序播放', Icons.repeat_rounded),
  random('随机播放', Icons.shuffle_rounded),
  single('单曲循环', Icons.repeat_one_rounded);

  const PlayMode(this.label, this.icon);
  final String label;
  final IconData icon;
  PlayMode get next => values[(index + 1) % values.length];
}

class MusPlayState {
  int curIndex;
  List<MediaItem> playList;
  List<String> randomIdList;
  final List<String> playNextIds;
  PlayerState playState;
  bool isPlaying;
  final Set<String> favoriteIds;
  final PlayMode mode;
  bool get isShuffling => mode == PlayMode.random;
  AudioServiceRepeatMode get repeatMode => mode == PlayMode.single
      ? AudioServiceRepeatMode.one
      : AudioServiceRepeatMode.all;

  MediaItem? get curSong {
    if (playList.isEmpty || curIndex < 0 || curIndex >= playList.length) {
      return null;
    }
    return playList[curIndex];
  }

  MusPlayState({
    this.curIndex = 0,
    this.playList = const [],
    this.randomIdList = const [],
    this.playNextIds = const [],
    this.playState = PlayerState.disposed,
    this.isPlaying = false,
    this.mode = PlayMode.sequence,
    this.favoriteIds = const {},
  });

  MusPlayState copyWith({
    int? curIndex,
    List<MediaItem>? playList,
    List<String>? randomIdList,
    List<String>? playNextIds,
    PlayerState? playState,
    bool? isPlaying,
    PlayMode? mode,
    Set<String>? favoriteIds,
  }) {
    return MusPlayState(
      curIndex: curIndex ?? this.curIndex,
      playList: playList ?? this.playList,
      randomIdList: randomIdList ?? this.randomIdList,
      playNextIds: playNextIds ?? this.playNextIds,
      playState: playState ?? this.playState,
      isPlaying: isPlaying ?? this.isPlaying,
      mode: mode ?? this.mode,
      favoriteIds: favoriteIds ?? this.favoriteIds,
    );
  }
}
