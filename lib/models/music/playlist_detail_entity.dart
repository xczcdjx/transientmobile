import '../search_result.dart';

/// Request parameters shared by the PC client's liked and playlist endpoints.
enum PlaylistDetailKind { liked, created, saved }

class PlaylistDetailRequest {
  const PlaylistDetailRequest(
      {required this.kind, this.id, this.pageNo = 1, this.pageSize = 20});
  final PlaylistDetailKind kind;
  final String? id;
  final int pageNo;
  final int pageSize;

  Map<String, dynamic> toJson() => {
        'pageNo': pageNo,
        'pageSize': pageSize,
        if (kind == PlaylistDetailKind.liked) 'type': 1,
      };
}

int _integer(Object? value) => int.tryParse('$value') ?? 0;
bool _flag(Object? value) => value == true || value == 1 || value == '1';

class PlaylistAccountEntity {
  const PlaylistAccountEntity(
      {required this.id, required this.username, this.avatar});
  final String id;
  final String username;
  final String? avatar;

  factory PlaylistAccountEntity.fromJson(Map<String, dynamic> json) =>
      PlaylistAccountEntity(
          id: '${json['id'] ?? ''}',
          username: '${json['username'] ?? ''}',
          avatar: json['avatar'] as String?);
}

/// Metadata returned as musListDetail by both playlist detail endpoints.
class PlaylistDetailEntity {
  const PlaylistDetailEntity(
      {required this.id,
      required this.name,
      this.desc = '',
      this.imgUrl,
      this.account,
      this.createDate,
      this.updateDate,
      this.isPrivate = false,
      this.isFirstCover = false,
      this.imgUrls = const []});
  final String id;
  final String name;
  final String desc;
  final String? imgUrl;
  final PlaylistAccountEntity? account;
  final String? createDate;
  final String? updateDate;
  final bool isPrivate;
  final bool isFirstCover;
  final List<String> imgUrls;

  factory PlaylistDetailEntity.fromJson(Map<String, dynamic> json) =>
      PlaylistDetailEntity(
        id: '${json['id'] ?? ''}',
        name: '${json['name'] ?? ''}',
        desc: '${json['desc'] ?? ''}',
        imgUrl: json['imgUrl'] as String?,
        account: json['account'] == null
            ? null
            : PlaylistAccountEntity.fromJson(searchMap(json['account'])),
        createDate: json['createDate']?.toString(),
        updateDate: json['updateDate']?.toString(),
        isPrivate: _flag(json['isPrivate']),
        isFirstCover: _flag(json['isFirstCover']),
        imgUrls: (json['imgUrls'] is List)
            ? (json['imgUrls'] as List).whereType<String>().toList()
            : const [],
      );
}

class PlaylistDetailPageEntity {
  const PlaylistDetailPageEntity(
      {this.detail, required this.songs, required this.total});
  final PlaylistDetailEntity? detail;
  final List<SearchEntry> songs;
  final int total;

  factory PlaylistDetailPageEntity.fromJson(Map<String, dynamic> json,
          {required PlaylistDetailKind kind}) =>
      PlaylistDetailPageEntity(
        detail: json['musListDetail'] == null
            ? null
            : PlaylistDetailEntity.fromJson(searchMap(json['musListDetail'])),
        songs: ((json[kind == PlaylistDetailKind.liked ? 'records' : 'musics']
                    as List?) ??
                [])
            .map((row) => SearchEntry.fromJson(searchMap(row)))
            .where((song) => song.id.isNotEmpty)
            .toList(),
        total: _integer(json['total']),
      );
}
