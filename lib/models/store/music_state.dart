class MusicState {
  final Duration position;
  final Duration bufferedPosition;
  final String lyric;
  final String currentLyric;
  final bool isBuffering;

  MusicState(
      {this.position = Duration.zero,
      this.bufferedPosition = Duration.zero,
      this.lyric = "",
      this.currentLyric = "",
      this.isBuffering = false});

  MusicState copyWith(
      {Duration? position,
      Duration? bufferedPosition,
      String? lyric,
      String? currentLyric,
      bool? isBuffering}) {
    return MusicState(
      position: position ?? this.position,
      bufferedPosition: bufferedPosition ?? this.bufferedPosition,
      lyric: lyric ?? this.lyric,
      currentLyric: currentLyric ?? this.currentLyric,
      isBuffering: isBuffering ?? this.isBuffering,
    );
  }
}
