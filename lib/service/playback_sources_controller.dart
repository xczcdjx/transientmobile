import 'package:audio_service/audio_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/music_playback_source.dart';
import '../utils/AudioHandler.dart';
import '../utils/app_log.dart';
import '../utils/media_url.dart';

class PlaybackSourcesState {
  const PlaybackSourcesState({
    this.musicId,
    this.sources = const [],
    this.selectedId,
    this.loading = false,
    this.error,
  });
  final String? musicId;
  final List<MusicPlaybackSource> sources;
  final String? selectedId;
  final bool loading;
  final String? error;

  MusicPlaybackSource? get selected =>
      sources.where((source) => source.id == selectedId).firstOrNull;
}

/// Owns source lookup and quality selection independently of the player page.
class PlaybackSourcesController extends StateNotifier<PlaybackSourcesState> {
  PlaybackSourcesController({
    required this.loadSources,
    required this.staticDomain,
    required this.readQuality,
    required this.saveQuality,
  }) : super(const PlaybackSourcesState());

  final Future<List<MusicPlaybackSource>> Function(String, CancelToken)
      loadSources;
  final String? Function() staticDomain;
  final String? Function() readQuality;
  final Future<void> Function(String) saveQuality;
  CancelToken? _token;
  int _revision = 0;

  void setTrack(String? id) {
    if (state.musicId == id) return;
    ++_revision;
    _token?.cancel('Track changed');
    state = PlaybackSourcesState(musicId: id);
  }

  Future<MediaItem?> resolve(MediaItem item) async {
    // The queue listener sets the active track before any playback command.
    if (state.musicId != item.id) return null;
    final revision = _revision;
    try {
      if (state.sources.isEmpty) {
        state = PlaybackSourcesState(musicId: item.id, loading: true);
        final token = _token = CancelToken();
        final sources = await loadSources(item.id, token);
        if (!mounted || revision != _revision) return null;
        final available =
            sources.where((s) => s.musUrl.trim().isNotEmpty).toList();
        if (available.isEmpty) throw StateError('当前歌曲没有可用音源');
        final preferred = readQuality();
        final selected =
            available.where((s) => s.quality == preferred).firstOrNull ??
                available.first;
        state = PlaybackSourcesState(
          musicId: item.id,
          sources: List.unmodifiable(available),
          selectedId: selected.id,
        );
      }
      return _withSource(item, state.selected!);
    } catch (error) {
      if (!mounted || revision != _revision) return null;
      state = PlaybackSourcesState(musicId: item.id, error: '无法获取播放地址，请重试');
      rethrow;
    }
  }

  MediaItem _withSource(MediaItem item, MusicPlaybackSource source) =>
      item.copyWith(
        artUri: item.artUri == null
            ? null
            : Uri.tryParse(
                mergeStaticLink(item.artUri.toString(), staticDomain())),
        duration: source.duration > 0
            ? Duration(milliseconds: (source.duration * 1000).round())
            : item.duration,
        extras: {
          ...?item.extras,
          'musUrl': mergeStaticLink(source.musUrl, staticDomain()),
          'sourceId': source.id,
          'quality': source.quality,
        },
      );

  Future<void> select(String sourceId, AudioPlayerHandlerImpl handler) async {
    if (state.loading || state.selectedId == sourceId) return;
    final source = state.sources.where((s) => s.id == sourceId).firstOrNull;
    final item = handler.resolveCurrentItem?.call();
    if (source == null || item == null || item.id != state.musicId) return;
    final before = state;
    final revision = _revision;
    final position = handler.currentPosition;
    final playing = handler.playbackState.value.playing;
    state = PlaybackSourcesState(
      musicId: item.id,
      sources: before.sources,
      selectedId: source.id,
      loading: true,
    );
    try {
      await handler.changePlaybackSource(_withSource(item, source),
          position: position, playing: playing);
      if (!mounted || revision != _revision) return;
      state = PlaybackSourcesState(
        musicId: item.id,
        sources: before.sources,
        selectedId: source.id,
      );
    } catch (error, stack) {
      if (!mounted || revision != _revision) return;
      state = PlaybackSourcesState(
        musicId: before.musicId,
        sources: before.sources,
        selectedId: before.selectedId,
        loading: true,
      );
      final previous = before.selected;
      if (previous != null) {
        try {
          await handler.changePlaybackSource(_withSource(item, previous),
              position: position, playing: playing);
        } catch (restoreError, restoreStack) {
          AppLog.error('恢复原音质失败', restoreError, restoreStack);
        }
      }
      if (!mounted || revision != _revision) return;
      state = before;
      AppLog.error('切换音质失败', error, stack);
      rethrow;
    }
    try {
      await saveQuality(source.quality);
    } catch (error, stack) {
      AppLog.warning('保存音质偏好失败', error, stack);
    }
  }

  @override
  void dispose() {
    ++_revision;
    _token?.cancel('Disposed');
    super.dispose();
  }
}
