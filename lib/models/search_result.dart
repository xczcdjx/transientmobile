import 'dart:convert';
import 'package:audio_service/audio_service.dart';
import '../utils/reqUrl.dart';

enum SearchKind {
  songs('songs', '单曲'),
  artists('artists', '歌手'),
  albums('albums', '专辑');

  const SearchKind(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

Map<String, dynamic> searchMap(Object? value) {
  if (value is String) {
    try {
      value = jsonDecode(value);
    } catch (_) {
      return {};
    }
  }
  return value is Map ? Map<String, dynamic>.from(value) : {};
}

class SearchEntry {
  const SearchEntry(
      {required this.id,
      required this.name,
      this.image,
      this.subtitle = '',
      this.musicCount,
      this.albumCount,
      this.raw = const {}});
  final String id;
  final String name;
  final String? image;
  final String subtitle;
  final int? musicCount;
  final int? albumCount;
  final Map<String, dynamic> raw;

  factory SearchEntry.fromJson(Map<String, dynamic> json) {
    final raw = searchMap(json['raw'] ?? json);
    final payload = searchMap(raw['payload'] ?? json['payload']);
    String names(Object? value) => value is List
        ? value
            .map((s) => searchMap(s)['name'])
            .whereType<String>()
            .where((s) => s.isNotEmpty)
            .join('、')
        : value is String
            ? value
            : '';
    final artist = names(json['artist'] ?? json['singers']);
    final payloadArtist = names(payload['singers']);
    final tracks = raw['musics'];
    final cover = tracks is List
        ? tracks
            .map(searchMap)
            .expand((s) => [s['imgUrl'], searchMap(s['payload'])['imgUrl']])
            .whereType<String>()
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .firstOrNull
        : null;
    return SearchEntry(
      id: (json['id'] ?? raw['id'] ?? '').toString(),
      name: (json['name'] ??
              json['musName'] ??
              json['matchName'] ??
              raw['name'] ??
              '')
          .toString(),
      image: [json['imgUrl'], raw['imgUrl'], payload['imgUrl'], cover]
          .whereType<String>()
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .firstOrNull,
      subtitle: artist.isNotEmpty
          ? artist
          : payloadArtist.isNotEmpty
              ? payloadArtist
              : payload['album']?.toString() ?? '',
      musicCount: (json['musicCount'] as num?)?.toInt() ??
          (tracks is List ? tracks.length : null),
      albumCount: (json['albumCount'] as num?)?.toInt(),
      raw: raw,
    );
  }

  MediaItem toMediaItem() {
    final payload = searchMap(raw['payload']);
    final seconds = num.tryParse(raw['duration']?.toString() ?? '') ?? 0;
    return MediaItem(
      id: id, title: name, artist: subtitle,
      album: payload['album']?.toString(),
      duration:
          seconds > 0 ? Duration(milliseconds: (seconds * 1000).round()) : null,
      artUri: image?.isNotEmpty == true
          ? Uri.tryParse(replaceSizeUrl(image, size: 480)!)
          : null,
      // Playback URLs come from /music/playback/:id, never the search index.
      extras: const {},
    );
  }
}

class SearchResultsPage {
  const SearchResultsPage({required this.records, required this.total});
  final List<SearchEntry> records;
  final int total;
  factory SearchResultsPage.fromJson(Map<String, dynamic> json,
          {String key = 'records'}) =>
      SearchResultsPage(
        records: (json[key] as List? ?? [])
            .map((row) => SearchEntry.fromJson(searchMap(row)))
            .where((entry) => entry.id.isNotEmpty)
            .toList(),
        total: (json['total'] as num?)?.toInt() ?? 0,
      );
}

class CatalogDetail {
  const CatalogDetail({required this.entry, required this.songs});
  final SearchEntry entry;
  final SearchResultsPage songs;
}
