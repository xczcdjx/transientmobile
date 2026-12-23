import '../search_result.dart';
import 'playlist_detail_entity.dart';

typedef HomePlaylistAccountEntity = PlaylistAccountEntity;

/// Metadata returned as musListDetail by both playlist detail endpoints.
class HomePlaylistDetailEntity extends PlaylistDetailEntity {
  const HomePlaylistDetailEntity({
    required super.id,
    required super.name,
    super.desc,
    super.imgUrl,
    super.account,
    super.createDate,
    super.updateDate,
    super.isPrivate,
    super.isFirstCover,
    this.sort,
    super.imgUrls,
  });

  final int? sort;

  HomePlaylistDetailEntity.fromJson(super.json)
    : sort = int.tryParse('${json['sort']}'),
      super.fromJson();
}

class HomePlaylistDetailPageEntity implements PlaylistDetailPageEntity {
  const HomePlaylistDetailPageEntity({
    this.detail,
    required this.songs,
    required this.total,
  });
  @override
  final HomePlaylistDetailEntity? detail;
  @override
  final List<SearchEntry> songs;
  @override
  final int total;

  factory HomePlaylistDetailPageEntity.fromJson(Map<String, dynamic> json) =>
      HomePlaylistDetailPageEntity(
        detail: json['musListDetail'] == null
            ? null
            : HomePlaylistDetailEntity.fromJson(
                searchMap(json['musListDetail']),
              ),
        songs: ((json['musics'] as List?) ?? [])
            .map((row) => SearchEntry.fromJson(searchMap(row)))
            .where((song) => song.id.isNotEmpty)
            .toList(),
        total: int.tryParse('${json['total']}') ?? 0,
      );
}
