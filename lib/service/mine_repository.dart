import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../api/index.dart';
import '../models/search_result.dart';
import '../store/index.dart';

final mineRepositoryProvider = Provider((ref) => MineRepository());

// Watching the session also discards results when the account changes.
final minePageProvider = FutureProvider.autoDispose
    .family<SearchResultsPage, ({String path, String type, int page})>(
        (ref, query) async {
  final session = ref.watch(userProvider);
  if (!session.isLogin) {
    return const SearchResultsPage(records: [], total: 0);
  }
  final token = CancelToken();
  ref.onDispose(() => token.cancel());
  return ref
      .read(mineRepositoryProvider)
      .page(query.path, query.page, token, type: query.type);
});

class MineRepository {
  MineRepository({Dio? dio}) : _dio = dio ?? Http().dio;
  final Dio _dio;

  Future<SearchResultsPage> page(String path, int page, CancelToken token,
      {String type = ''}) async {
    final response = await _dio.get<dynamic>(path,
        queryParameters: {
          'pageNo': page,
          'pageSize': 20,
          if (type.isNotEmpty) 'type': type,
        },
        cancelToken: token);
    final body = searchMap(response.data);
    if (body['code'] != 200) {
      throw ApiRequestException(message: body['message']?.toString() ?? '加载失败');
    }
    final data = searchMap(body['data']);
    // Playlist counts from SQL COUNT may be strings.
    final rows = (data['records'] as List? ?? []).map((value) {
      final row = searchMap(value);
      if (row['musicCount'] is String) {
        row['musicCount'] = int.tryParse(row['musicCount']);
      }
      if (row['imgUrl'] == null || row['imgUrl'] == '') {
        Object? covers = row['imgUrls'];
        if (covers is String) {
          try {
            covers = jsonDecode(covers);
          } catch (_) {
            covers = null;
          }
        }
        if (covers is List) {
          row['imgUrl'] = covers
              .whereType<String>()
              .where((s) => s.trim().isNotEmpty)
              .firstOrNull;
        }
      }
      return row;
    }).toList();
    return SearchResultsPage.fromJson({...data, 'records': rows});
  }
}

typedef PlaylistChoice = ({
  int id,
  String name,
  String? image,
  int? count,
  bool? isPrivate,
  bool included,
});

extension PlaylistActions on MineRepository {
  Future<List<PlaylistChoice>> playlistChoices(
      int songId, bool Function() current) async {
    final response = await _dio.get<dynamic>(MusicU.musListMusIds);
    final body = searchMap(response.data);
    if (body['code'] != 200) {
      throw ApiRequestException(
          message: (body['msg'] ?? body['message'] ?? '加载歌单失败').toString());
    }
    final lists = searchMap(body['data'])['musLists'] as List;
    final songsByList = <String, List>{
      for (final list in lists) "${list['id']}": list['musics'] as List,
    };
    final result = <PlaylistChoice>[];
    for (var index = 1; current(); index++) {
      final data = await page(MusicU.musList, index, CancelToken());
      for (final item in data.records) {
        final songs = songsByList[item.id];
        result.add((
          id: int.parse(item.id),
          name: item.name,
          image: item.image,
          count: item.musicCount ?? songs?.length,
          isPrivate: switch (item.raw['isPrivate']) {
            true || 1 || '1' || 'true' => true,
            false || 0 || '0' || 'false' => false,
            _ => null,
          },
          included: songs?.any((id) => '$id' == '$songId') ?? false,
        ));
      }
      if (data.records.isEmpty || index * 20 >= data.total) break;
    }
    return result;
  }

  Future<void> addSong(int listId, int songId) async {
    final response = await _dio.post<dynamic>(MusicU.setMusOnList,
        data: {'id': listId, 'musicIds': [songId], 'behavior': 'add'});
    final body = searchMap(response.data);
    if (body['code'] != 200) {
      throw ApiRequestException(message: (body['msg'] ?? body['message'] ?? '收藏失败').toString());
    }
  }
}
