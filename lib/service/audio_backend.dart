import 'package:flutter/foundation.dart';
import 'package:just_audio_media_kit/just_audio_media_kit.dart';

// Linux Background Play
/// Must run before constructing a just_audio player on Linux.
void initializeAudioBackend({VoidCallback? initializeLinux}) {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.linux) return;
  if (initializeLinux != null) {
    initializeLinux();
    return;
  }
  JustAudioMediaKit.title = 'Transient Music';
  JustAudioMediaKit.ensureInitialized(
    linux: true,
    windows: false,
    android: false,
    iOS: false,
    macOS: false,
  );
}
