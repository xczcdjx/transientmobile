import 'package:freezed_annotation/freezed_annotation.dart';

part 'sys_config_entity.freezed.dart';
part 'sys_config_entity.g.dart';

@freezed
abstract class SysConfigEntity with _$SysConfigEntity {
  const factory SysConfigEntity({
    @JsonKey(name: 'dateTime') String? dateTime,
    @JsonKey(name: 'staticUrl') String? staticUrl,
    @JsonKey(name: 'deployUrl') String? deployUrl,
    @JsonKey(name: 'about') About? about,
  }) = _SysConfigEntity;

  factory SysConfigEntity.fromJson(Map<String, Object?> json) => _$SysConfigEntityFromJson(json);
}

@freezed
abstract class About with _$About {
  const factory About({
    @JsonKey(name: 'poem') String? poem,
    @JsonKey(name: 'downloadSubTit') String? downloadSubTit,
    @JsonKey(name: 'downloadTip') String? downloadTip,
  }) = _About;

  factory About.fromJson(Map<String, Object?> json) => _$AboutFromJson(json);
}

