import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/api/index.dart';
import 'package:transientmobile/service/mine_repository.dart';

class _Adapter implements HttpClientAdapter {
  String body = '''{"code":200,"data":{"total":21,"records":[
    {"id":7,"name":"旅行","musicCount":"12","imgUrl":"","imgUrls":["","/cover.png"],"isPrivate":true}
  ]}}''';
  RequestOptions? request;
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? stream,
      Future<void>? cancelFuture) async {
    request = options;
    final data = options.path == MusicU.musListMusIds
        ? '{"code":200,"data":{"musLists":[{"id":7,"musics":[8]}]}}'
        : body;
    return ResponseBody.fromString(data, 200, headers: {
      Headers.contentTypeHeader: ['application/json']
    });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('playlist picker detects duplicates and posts to the selected playlist', () async {
    final adapter = _Adapter()
      ..body = '{"code":200,"data":{"total":2,"records":[{"id":7,"name":"A","isPrivate":1,"imgUrls":["/cover.png"]},{"id":9,"name":"B","isPrivate":false,"musicCount":"0"}]}}';
    final dio = Dio(BaseOptions(baseUrl: 'https://example.com/client'))
      ..httpClientAdapter = adapter;
    final repo = MineRepository(dio: dio);
    final choices = await repo.playlistChoices(8, () => true);
    expect(choices.first.included, isTrue);
    expect(choices.first.image, '/cover.png');
    expect(choices.first.count, 1);
    expect(choices.first.isPrivate, isTrue);
    expect(choices.last.isPrivate, isFalse);
    expect(choices.last.count, 0);
    expect(choices.last.included, isFalse);
    await repo.addSong(choices.last.id, 8);
    expect(adapter.request!.path, MusicU.setMusOnList);
    expect(adapter.request!.data, {'id': 9, 'musicIds': [8], 'behavior': 'add'});
  });

  test('library handles SQL counts, cover arrays and pagination', () async {
    final adapter = _Adapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://example.com/client'))
      ..httpClientAdapter = adapter;
    final repo = MineRepository(dio: dio);
    final page = await repo.page(MusicU.musList, 2, CancelToken());
    expect(adapter.request!.queryParameters, {'pageNo': 2, 'pageSize': 20});
    expect(page.total, 21);
    expect(page.records.single.musicCount, 12);
    expect(page.records.single.image, '/cover.png');
    expect(page.records.single.raw['isPrivate'], true);
    await repo.page(MineU.favorite, 1, CancelToken(), type: '3');
    expect(adapter.request!.queryParameters['type'], '3');
    adapter.body = '{"code":200,"data":{"records":[],"total":0}}';
    expect(
        (await repo.page(MineU.favorite, 1, CancelToken(), type: '1')).records,
        isEmpty);
    adapter.body = '{"code":403,"message":"登录失效"}';
    await expectLater(repo.page(MusicU.musList, 1, CancelToken()),
        throwsA(isA<ApiRequestException>()));
  });
}
