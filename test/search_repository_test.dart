import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/models/search_result.dart';
import 'package:transientmobile/service/search_repository.dart';
import 'package:transientmobile/api/index.dart';

class _Adapter implements HttpClientAdapter {
  String body = '''{"code":200,"data":{"total":1,"records":[
    {"id":"42","name":"音乐","artist":"歌手","raw":{"id":42,"duration":210,
    "payload":{"album":"专辑","imgUrl":"/mediaLg/{size}.png","singers":[{"name":"歌手"}]}}}
  ]}}''';
  RequestOptions? request;
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? stream,
      Future<void>? cancelFuture) async {
    request = options;
    return ResponseBody.fromString(body, 200, headers: {
      Headers.contentTypeHeader: ['application/json']
    });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('按歌曲 ID 读取歌曲介绍', () async {
    final adapter = _Adapter()
      ..body = '{"code":200,"data":{"musicDetail":{"desc":"作品简介"}}}';
    final dio = Dio(BaseOptions(baseUrl: 'https://example.com/client'))
      ..httpClientAdapter = adapter;
    final detail =
        await SearchRepository(dio: dio).songDetails('42', CancelToken());
    expect(adapter.request?.path, '/explore/musDetail/42');
    expect(detail['desc'], '作品简介');
  });
  test(
      'search maps ES raw data into playable metadata and sends typed pagination',
      () async {
    final adapter = _Adapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://example.com/client'))
      ..httpClientAdapter = adapter;
    final repository = SearchRepository(dio: dio);
    final result =
        await repository.search('音乐', SearchKind.songs, 2, CancelToken());
    expect(adapter.request?.path, ExploreU.search);
    expect(adapter.request?.queryParameters,
        {'keyword': '音乐', 'type': 'songs', 'pageNo': 2, 'pageSize': 20});
    final item = result.records.single.toMediaItem();
    expect(item.id, '42');
    expect(item.artist, '歌手');
    expect(item.album, '专辑');
    expect(item.duration, const Duration(seconds: 210));
    expect(item.artUri.toString(), '/mediaLg/480.png');
    expect(item.extras?.containsKey('musUrl'), isFalse);
    await repository.search('周', SearchKind.artists, 1, CancelToken(),
        hints: true);
    expect(adapter.request?.path, ExploreU.searchHint);
    expect(adapter.request?.queryParameters['type'], 'artists');
    expect(adapter.request?.queryParameters['pageSize'], 3);
    adapter.body =
        '{"code":200,"data":{"album":{"id":1,"name":"专辑"},"musics":[{"id":42,"name":"歌曲"}],"total":1}}';
    final detail = await repository.detail(SearchKind.albums,
        const SearchEntry(id: '1', name: '专辑'), 1, CancelToken());
    expect(adapter.request?.path, ExploreU.albumDetail);
    expect(detail.songs.records.single.id, '42');
    final album = SearchEntry.fromJson({
      'id': 1,
      'name': '专辑',
      'imgUrl': '',
      'singers': [
        {'name': '歌手甲'},
        {'name': '歌手乙'}
      ],
      'raw': {
        'musics': [
          {'imgUrl': '/mediaLg/cover.png'}
        ]
      },
    });
    expect(album.subtitle, '歌手甲、歌手乙');
    expect(album.image, '/mediaLg/cover.png');
    final song = SearchEntry.fromJson({
      'id': '43',
      'imgUrl': '   ',
      'raw': {
        'payload': {'imgUrl': ' /mediaLg/{size}.png '},
      },
    });
    expect(song.image, '/mediaLg/{size}.png');
    expect(song.toMediaItem().artUri.toString(), '/mediaLg/480.png');
    expect(SearchEntry.fromJson({'id': '44', 'imgUrl': '  '}).image, isNull);
    adapter.body = '{"code":500,"message":"Unavailable"}';
    await expectLater(
        repository.search('test', SearchKind.songs, 1, CancelToken()),
        throwsA(isA<ApiRequestException>()));
    dio.close();
  });
}
