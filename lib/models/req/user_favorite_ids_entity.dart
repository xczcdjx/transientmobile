import 'package:freezed_annotation/freezed_annotation.dart';

part 'user_favorite_ids_entity.freezed.dart';
part 'user_favorite_ids_entity.g.dart';

@freezed
abstract class UserFavoriteIdsEntity with _$UserFavoriteIdsEntity {
  const factory UserFavoriteIdsEntity({
    @JsonKey(name: 'likeRecords') LikeRecords? likeRecords,
  }) = _UserFavoriteIdsEntity;

  factory UserFavoriteIdsEntity.fromJson(Map<String, Object?> json) => _$UserFavoriteIdsEntityFromJson(json);
}

@freezed
abstract class LikeRecords with _$LikeRecords {
  const factory LikeRecords({
    @JsonKey(name: 'musicIds') List<int>? musicIds,
    @JsonKey(name: 'singerIds') List<int>? singerIds,
    @JsonKey(name: 'musicListIds') List<int>? musicListIds,
  }) = _LikeRecords;

  factory LikeRecords.fromJson(Map<String, Object?> json) => _$LikeRecordsFromJson(json);
}

