import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../api/index.dart';
import '../models/music/home_playlist_detail_entity.dart';
import '../models/music/playlist_detail_entity.dart';
import '../models/search_result.dart';

final playlistDetailRepositoryProvider =
    Provider((ref) => PlaylistDetailRepository());

class PlaylistDetailRepository {
  PlaylistDetailRepository({Dio? dio}) : _dio = dio ?? Http().dio;
  final Dio _dio;

  static String pathFor(PlaylistDetailRequest request) {
    if (request.kind != PlaylistDetailKind.liked &&
        (request.id == null || request.id!.isEmpty)) {
      throw ArgumentError('歌单 ID 不能为空');
    }
    return switch (request.kind) {
      PlaylistDetailKind.liked => MineU.favorite,
      PlaylistDetailKind.created =>
        '${MusicU.musList}/${Uri.encodeComponent(request.id!)}',
      PlaylistDetailKind.saved =>
        '${ExploreU.musListdetail}/${Uri.encodeComponent(request.id!)}',
    };
  }

  Future<PlaylistDetailPageEntity> page(
      PlaylistDetailRequest request, CancelToken token) async {
    final path = pathFor(request);
    final response = await _dio.get<dynamic>(path,
        queryParameters: request.toJson(), cancelToken: token);
    final body = searchMap(response.data);
    if (body['code'] != 200) {
      throw ApiRequestException(
          message: body['message']?.toString() ?? '歌单加载失败');
    }
    final data = searchMap(body['data']);
    if (request.kind == PlaylistDetailKind.saved) {
      return HomePlaylistDetailPageEntity.fromJson(data);
    }
    return PlaylistDetailPageEntity.fromJson(data, kind: request.kind);
  }
}
