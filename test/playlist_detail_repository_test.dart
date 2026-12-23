import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/api/index.dart';
import 'package:transientmobile/models/music/home_playlist_detail_entity.dart';
import 'package:transientmobile/models/music/playlist_detail_entity.dart';
import 'package:transientmobile/service/playlist_detail_repository.dart';

class _Adapter implements HttpClientAdapter {
  String body =
      '{"code":200,"data":{"records":[{"id":2,"name":"喜欢的歌"}],"total":"21"}}';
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
  test('liked songs use favorite pagination and records', () async {
    final adapter = _Adapter();
    final repo =
        PlaylistDetailRepository(dio: Dio()..httpClientAdapter = adapter);
    final result = await repo.page(
        const PlaylistDetailRequest(kind: PlaylistDetailKind.liked, pageNo: 2),
        CancelToken());
    expect(adapter.request!.path, MineU.favorite);
    expect(adapter.request!.queryParameters,
        {'type': 1, 'pageNo': 2, 'pageSize': 20});
    expect(result.songs.single.id, '2');
    expect(result.total, 21);
    expect(result.detail, isNull);
  });

  for (final kind in [PlaylistDetailKind.created, PlaylistDetailKind.saved]) {
    test('$kind uses its PC endpoint and parses metadata and musics', () async {
      final adapter = _Adapter()
        ..body = '''{"code":200,"data":{
        "musListDetail":{"id":7,"name":"旅行","desc":"介绍","isPrivate":1,
          "account":{"id":1,"username":"作者"}},
        "musics":[{"id":2,"name":"歌曲","payload":{"album":"专辑",
          "singers":[{"id":3,"name":"歌手"}],"imgUrl":"/cover.png"}}],"total":1}}''';
      final repo =
          PlaylistDetailRepository(dio: Dio()..httpClientAdapter = adapter);
      final result = await repo.page(
          PlaylistDetailRequest(kind: kind, id: '7'), CancelToken());
      expect(
          adapter.request!.path,
          kind == PlaylistDetailKind.created
              ? '${MusicU.musList}/7'
              : '${ExploreU.musListdetail}/7');
      expect(adapter.request!.queryParameters, {'pageNo': 1, 'pageSize': 20});
      if (kind == PlaylistDetailKind.saved) {
        expect(result, isA<HomePlaylistDetailPageEntity>());
      }
      expect(result.detail!.isPrivate, isTrue);
      expect(result.detail!.account!.username, '作者');
      expect(result.songs.single.subtitle, '歌手');
      expect(result.songs.single.image, '/cover.png');
      adapter.body = '{"code":403,"message":"无权访问"}';
      await expectLater(
          repo.page(PlaylistDetailRequest(kind: kind, id: '7'), CancelToken()),
          throwsA(isA<ApiRequestException>()));
    });
  }
}
