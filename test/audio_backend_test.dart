import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/service/audio_backend.dart';

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('Linux initializes its playback backend before a player is created', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    var initialized = false;
    initializeAudioBackend(initializeLinux: () => initialized = true);
    expect(initialized, isTrue);
  });

  for (final platform in TargetPlatform.values
      .where((value) => value != TargetPlatform.linux)) {
    test('$platform retains its native audio backend', () {
      debugDefaultTargetPlatformOverride = platform;
      initializeAudioBackend(initializeLinux: () {
        fail('Linux backend must not replace the native backend on $platform');
      });
    });
  }
}
