import 'dart:convert';

import 'package:audio_service/audio_service.dart';
import 'package:transientmobile/api/index.dart';
import '../models/search_result.dart';

class ComReq {
  ComReq._();

  static final _http = Http();

  static Future<List<MediaItem>> playAllMusic(
      {required String url, required int total}) async {
    // 页面上的数量可能过期，实际以接口返回的 total 为准。
    final size = total > 0 ? total.clamp(1, 200) : 200;
    final songs = <String, MediaItem>{};
    for (var page = 1;; page++) {
      final response = await _http.safeGet<dynamic>(url, queryParameters: {
        'pageNo': page,
        'pageSize': size,
        if (url == MineU.favorite) 'type': 1,
      });
      final body = searchMap(response.success?.data);
      if (!response.ok || body['code'] != 200) {
        throw ApiRequestException(
            message: response.error ?? body['message']?.toString() ?? '歌单加载失败');
      }
      final data = searchMap(body['data']);
      final records = data['musics'] ?? data['records'];
      final rows = records is String ? jsonDecode(records) : records;
      final count = int.tryParse('${data['total']}');
      if (rows is! List || count == null || count < 0) {
        throw const FormatException('歌单数据异常');
      }
      final previous = songs.length;
      for (final row in rows) {
        final entry = SearchEntry.fromJson(searchMap(row));
        if (entry.id.isEmpty) throw const FormatException('歌曲缺少 ID');
        songs.putIfAbsent(entry.id, entry.toMediaItem);
      }
      if (songs.length >= count) return songs.values.toList();
      if (previous == songs.length) {
        throw const FormatException('歌单加载不完整');
      }
    }
  }
}
