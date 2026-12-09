import 'package:audioplayers/audioplayers.dart' as legacy;
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart' as ja;
import 'package:transientmobile/service/just_audio_playback.dart';

class _Player extends Fake implements ja.AudioPlayer {
  int plays = 0;
  Duration? initialPosition;
  @override
  Stream<ja.PlayerState> get playerStateStream => const Stream.empty();
  @override
  Stream<ja.PlayerException> get errorStream => const Stream.empty();
  @override
  Future<Duration?> setAudioSource(ja.AudioSource source,
      {bool preload = true,
      int? initialIndex,
      Duration? initialPosition}) async {
    this.initialPosition = initialPosition;
    return const Duration(seconds: 100);
  }

  @override
  Future<void> play() async {
    plays++;
  }

  @override
  Future<void> dispose() async {}
}

void main() {
  test('preparing a quality at a saved position does not start native playback',
      () async {
    final native = _Player();
    final player = JustAudioPlayback(player: native);
    await player.load(legacy.UrlSource('file:///tmp/quality.flac'),
        position: const Duration(seconds: 24), playWhenReady: false);
    expect(native.plays, 0);
    expect(native.initialPosition, const Duration(seconds: 24));
    await player.resume();
    expect(native.plays, 1);
    await player.dispose();
  });
}
