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
  if (session.token?.isNotEmpty != true) {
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
