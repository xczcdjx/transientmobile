import 'package:audio_service/audio_service.dart';
import 'image_request_headers.dart';
import 'media_url.dart';

/// This audio_service version's copyWith drops artHeaders. Rebuild media items
/// at the publishing boundary so every lyric/duration update retains headers.
MediaItem withArtworkHeaders(MediaItem item, {String? domain}) {
  final url = mergeStaticLink(item.artUri?.toString() ?? '', domain);
  // An empty URI would otherwise trigger a cache lookup for a missing cover.
  final artwork = url.trim().isEmpty ? null : Uri.tryParse(url);
  final defaults = imageRequestHeaders(artwork?.toString() ?? '');
  if (defaults == null && item.artHeaders == null && artwork == item.artUri)
    return item;
  return MediaItem(
    id: item.id,
    title: item.title,
    album: item.album,
    artist: item.artist,
    genre: item.genre,
    duration: item.duration,
    artUri: artwork,
    artHeaders: {...?defaults, ...?item.artHeaders},
    playable: item.playable,
    displayTitle: item.displayTitle,
    displaySubtitle: item.displaySubtitle,
    displayDescription: item.displayDescription,
    rating: item.rating,
    extras: item.extras,
  );
}
