import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';
import '../utils/app_log.dart';
import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../api/index.dart';
import '../models/req/lyric_entity.dart';
import '../store/index.dart';
import '../utils/AudioHandler.dart';
import '../utils/media_artwork.dart';
import 'audio_lyrics_controller.dart';
import 'recent_play.dart';

class AudioHandlerService {
  static final AudioHandlerService instance = AudioHandlerService._internal();
  AudioHandlerService._internal();

  AudioPlayerHandlerImpl? _handler;
  AudioLyricsController? _lyrics;
  RecentPlayTracker? _history;
  Future<void>? _initialization;
  ProviderSubscription<List<MediaItem>>? _queueSubscription;
  ProviderSubscription<String?>? _trackSubscription;

  AudioPlayerHandlerImpl get handler =>
      _handler ??
      (throw StateError('AudioHandlerService.init must complete first'));
  AudioLyricsController get lyrics =>
      _lyrics ??
      (throw StateError('AudioHandlerService.init must complete first'));

  /// Concurrent callers share initialization and never create a second player.
  Future<void> init(ProviderContainer container) =>
      _initialization ??= _initialize(container);

  // iOS audio_service uses UIImage(contentsOfFile:), so it needs a real file.
  Future<Uri?> _iosNotificationLogo() async {
    if (kIsWeb || !Platform.isIOS) return null;
    try {
      final data = await rootBundle.load('assets/images/logo.png');
      final directory = await getApplicationSupportDirectory();
      final file = File('${directory.path}/notification-logo.png');
      await file.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
      return file.uri;
    } catch (error, stack) {
      AppLog.warning('无法加载 iOS 播控默认封面', error, stack);
      return null;
    }
  }

  Future<void> _initialize(ProviderContainer container) async {
    final logo = await _iosNotificationLogo();
    _handler = await AudioService.init(
      builder: () => AudioPlayerHandlerImpl(notificationLogo: logo),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.ryanheise.myapp.channel.audio',
        androidNotificationChannelName: 'Audio playback',
        androidNotificationOngoing: true,
        androidResumeOnClick: true,
        androidShowNotificationBadge: true,
      ),
    );
    _lyrics = AudioLyricsController(
      mediaItems: handler.currentItemStream,
      positions: handler.positionStream,
      playbackStates: handler.playbackState,
      loadLyrics: (id) async {
        final response = await Http().get<Map<String, dynamic>>(
            ExploreU.lycdetail,
            queryParameters: {'musId': id});
        final data = response.data?['data'];
        if (data is! Map<String, dynamic>) return '';
        return LyricEntity.fromJson(data).lyric?.lyric ?? '';
      },
      publishLine: handler.updateNotificationLyric,
    );
    final slice = container.read(musPlayProvider.notifier);
    handler.resolveCurrentItem = () => slice.curMedia;
    final sources = container.read(playbackSourcesProvider.notifier);
    handler.resolvePlaybackItem = sources.resolve;
    handler.resolveStaticDomain =
        () => container.read(sysConfigProvider).staticUrl;
    _trackSubscription = container.listen<String?>(
      musPlayProvider.select((value) => value.curSong?.id),
      (_, id) => sources.setTrack(id),
      fireImmediately: true,
    );
    await slice.restorePlayback();
    _queueSubscription = container.listen<List<MediaItem>>(
      musPlayProvider.select((value) => value.playList),
      (_, items) => handler.queue.add(List.unmodifiable(items.map((item) =>
          withArtworkHeaders(item,
              domain: container.read(sysConfigProvider).staticUrl)))),
      fireImmediately: true,
    );
    // Keep the UI projection alive; lyric ownership remains in this service.
    container.read(musProvider);
    _history = RecentPlayTracker(() => container.read(recentPlayProvider))
      ..listenTo(handler.playbackState, () => slice.curMedia);
  }

  Future<void> dispose() async {
    await _initialization;
    _trackSubscription?.close();
    _trackSubscription = null;
    _queueSubscription?.close();
    _queueSubscription = null;
    _history?.dispose();
    _history = null;
    await _lyrics?.dispose();
    await _handler?.dispose();
    _lyrics = null;
    _handler = null;
    _initialization = null;
  }
}
