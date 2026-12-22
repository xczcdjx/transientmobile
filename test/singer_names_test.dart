import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/models/music/mus_payload_entity.dart';
import 'package:transientmobile/models/search_result.dart';
import 'package:transientmobile/utils/singer_names.dart';

void main() {
  test('歌手名按顺序拼接并忽略空名字', () {
    const payload = MusPayloadEntity(
      singers: [
        CommonShowSingerEntity(name: ' 曹雨航 '),
        CommonShowSingerEntity(),
        CommonShowSingerEntity(name: '  '),
        CommonShowSingerEntity(name: '朝歌夜弦'),
      ],
    );
    expect(payload.singerNames, '曹雨航、朝歌夜弦');
    expect(
      searchNames([
        {'name': ' 曹雨航 '},
        {},
        '{"name":"朝歌夜弦"}',
      ]),
      payload.singerNames,
    );
  });

  test('没有有效歌手时保留页面的回退逻辑', () {
    const MusPayloadEntity? missing = null;
    expect(missing.singerNames, isNull);
    expect(const MusPayloadEntity().singerNames, isNull);
    expect(const MusPayloadEntity(singers: []).singerNames, isNull);
    expect(
      const MusPayloadEntity(
        singers: [CommonShowSingerEntity(name: ' ')],
      ).singerNames,
      isNull,
    );
    expect(searchNames(' 歌手 '), '歌手');
    expect(searchNames(null), isEmpty);
  });
}
