import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../api/index.dart';
import '../models/search_result.dart';

final searchRepositoryProvider =
    Provider<SearchRepository>((ref) => SearchRepository());

final songDetailsProvider =
    FutureProvider.autoDispose.family<Map<String, dynamic>, String>((ref, id) {
  final token = CancelToken();
  ref.onDispose(() => token.cancel());
  return ref.watch(searchRepositoryProvider).songDetails(id, token);
});

class SearchRepository {
  SearchRepository({Dio? dio}) : _dio = dio ?? Http().dio;
  final Dio _dio;

  Future<Map<String, dynamic>> _get(
      String path, Map<String, dynamic> query, CancelToken token) async {
    final response = await _dio.get<dynamic>(path,
        queryParameters: query, cancelToken: token);
    final body = searchMap(response.data);
    if (body['code'] != 200) {
      throw ApiRequestException(message: body['message']?.toString() ?? '加载失败');
    }
    return searchMap(body['data']);
  }

  Future<SearchResultsPage> search(
          String keyword, SearchKind kind, int page, CancelToken token,
          {bool hints = false}) async =>
      SearchResultsPage.fromJson(await _get(
          hints ? ExploreU.searchHint : ExploreU.search,
          {
            'keyword': keyword,
            'type': kind.apiValue,
            'pageNo': page,
            'pageSize': hints ? (kind == SearchKind.songs ? 5 : 3) : 20
          },
          token));

  Future<Map<String, dynamic>> songDetails(String id, CancelToken token) async {
    final data = await _get(
        '${ExploreU.musdetail}/${Uri.encodeComponent(id)}', const {}, token);
    return searchMap(data['musicDetail']);
  }

  Future<CatalogDetail> detail(
      SearchKind kind, SearchEntry entry, int page, CancelToken token) async {
    final data = await _get(
        kind == SearchKind.artists
            ? ExploreU.singerDetail
            : ExploreU.albumDetail,
        {'id': entry.id, 'pageNo': page, 'pageSize': 20},
        token);
    final raw =
        searchMap(data[kind == SearchKind.artists ? 'singer' : 'album']);
    return CatalogDetail(
      entry: raw.isEmpty ? entry : SearchEntry.fromJson(raw),
      songs: SearchResultsPage.fromJson(data, key: 'musics'),
    );
  }
}
