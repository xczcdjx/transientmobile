import 'package:dio/dio.dart';

import '../api/index.dart';
import '../models/comModels.dart';
import '../models/music_playback_source.dart';

class MusicPlaybackRepository {
  MusicPlaybackRepository({Dio? dio}) : _dio = dio ?? Http().dio;
  final Dio _dio;

  Future<List<MusicPlaybackSource>> load(
      String musicId, CancelToken token) async {
    final response = await _dio.post<dynamic>(
      '${MusicU.playback}/${Uri.encodeComponent(musicId)}',
      cancelToken: token,
    );
    final body =
        BaseRes.listDecoder(MusicPlaybackSource.fromJson)(response.data);
    if (!body.ok) {
      throw ApiRequestException(message: body.message, businessCode: body.code);
    }
    return List.unmodifiable(
        (body.data ?? []).where((source) => source.musUrl.trim().isNotEmpty));
  }
}
