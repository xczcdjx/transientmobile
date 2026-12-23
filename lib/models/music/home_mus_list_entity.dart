import 'package:freezed_annotation/freezed_annotation.dart';

part 'home_mus_list_entity.freezed.dart';
part 'home_mus_list_entity.g.dart';

@freezed
abstract class HomeMusListEntity with _$HomeMusListEntity {
  const factory HomeMusListEntity({
    @JsonKey(name: 'id') int? id,
    @JsonKey(name: 'name') String? name,
    @JsonKey(name: 'imgUrl') String? imgUrl,
    @JsonKey(name: 'sort') dynamic sort,
    @JsonKey(name: 'accId') int? accId,
    @JsonKey(name: 'accName') String? accName,
    @JsonKey(name: 'desc') String? desc,
    @JsonKey(name: 'createDate') String? createDate,
    @JsonKey(name: 'musicCount') String? musicCount,
    @JsonKey(name: 'account') ComAccount? account,
  }) = _HomeMusListEntity;

  factory HomeMusListEntity.fromJson(Map<String, Object?> json) => _$HomeMusListEntityFromJson(json);
}

@freezed
abstract class ComAccount with _$ComAccount {
  const factory ComAccount({
    @JsonKey(name: 'id') int? id,
    @JsonKey(name: 'username') String? username,
    @JsonKey(name: 'avatar') String? avatar,
  }) = _ComAccount;

  factory ComAccount.fromJson(Map<String, Object?> json) => _$ComAccountFromJson(json);
}

