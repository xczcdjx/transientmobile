import '../models/music/mus_payload_entity.dart';

/// 没有有效歌手名时返回 null，由界面决定是否显示占位文字。
extension SingerNames on MusPayloadEntity? {
  String? get singerNames => joinNames(this?.singers?.map((s) => s.name));
}

String? joinNames(Iterable<String?>? names) {
  final text = names
      ?.whereType<String>()
      .map((name) => name.trim())
      .where((name) => name.isNotEmpty)
      .join('、');
  return text == null || text.isEmpty ? null : text;
}
