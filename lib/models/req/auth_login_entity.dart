import 'package:freezed_annotation/freezed_annotation.dart';

part 'auth_login_entity.freezed.dart';
part 'auth_login_entity.g.dart';

@freezed
abstract class AuthLoginEntity with _$AuthLoginEntity {
  const factory AuthLoginEntity({
    @JsonKey(name: 'token') String? token,
    @JsonKey(name: 'expireTime') int? expireTime,
    @JsonKey(name: 'type') String? type,
    @JsonKey(name: 'link') String? link,
  }) = _AuthLoginEntity;

  factory AuthLoginEntity.fromJson(Map<String, Object?> json) => _$AuthLoginEntityFromJson(json);
}

