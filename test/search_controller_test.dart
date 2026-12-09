import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/models/search_result.dart';
import 'package:transientmobile/service/search_controller.dart';
import 'package:transientmobile/service/search_repository.dart';

class MemorySearchHistory extends SearchHistoryStore {
  List<String> values = [];
  @override
  List<String> read() => List.of(values);
  @override
  Future<void> write(List<String> values) async {
    this.values = List.of(values);
  }
}

class FakeSearchRepository extends SearchRepository {
  FakeSearchRepository() : super(dio: Dio());
  final calls = <({
    String keyword,
    SearchKind kind,
    int page,
    bool hints,
    CancelToken token
  })>[];
  Future<SearchResultsPage> Function(String, SearchKind, int, bool)? onSearch;
  @override
  Future<SearchResultsPage> search(
      String keyword, SearchKind kind, int page, CancelToken token,
      {bool hints = false}) async {
    calls.add(
        (keyword: keyword, kind: kind, page: page, hints: hints, token: token));
    if (onSearch != null) return onSearch!(keyword, kind, page, hints);
    return SearchResultsPage(records: [
      SearchEntry(id: '${kind.name}-1', name: '$keyword ${kind.label}')
    ], total: 1);
  }

  @override
  Future<CatalogDetail> detail(SearchKind kind, SearchEntry entry, int page,
          CancelToken token) async =>
      CatalogDetail(
          entry: entry,
          songs: const SearchResultsPage(
              records: [SearchEntry(id: 'detail-song', name: '详情歌曲')],
              total: 1));
}

void main() {
  late FakeSearchRepository repository;
  late MusicSearchController controller;
  late MemorySearchHistory history;
  setUp(() {
    repository = FakeSearchRepository();
    history = MemorySearchHistory();
    controller = MusicSearchController(repository, historyStore: history);
  });
  tearDown(() => controller.dispose());

  test('submit loads all three categories and preserves partial success',
      () async {
    repository.onSearch = (query, kind, page, hints) async {
      if (kind == SearchKind.artists) throw StateError('Offline');
      return const SearchResultsPage(
          records: [SearchEntry(id: '1', name: 'Song')], total: 1);
    };
    await controller.submit('  周杰伦  ');
    expect(repository.calls, hasLength(3));
    expect(repository.calls.every((call) => call.keyword == '周杰伦'), isTrue);
    expect(controller.results[SearchKind.songs]?.records, hasLength(1));
    expect(controller.results[SearchKind.artists]?.error, isNotNull);
    expect(history.values, ['周杰伦']);
  });

  testWidgets(
      'suggestions debounce, suppress composition and discard stale responses',
      (tester) async {
    controller.edit('周', composing: true);
    await tester.pump(const Duration(milliseconds: 400));
    expect(repository.calls, isEmpty);
    controller.edit('周');
    await tester.pump(const Duration(milliseconds: 299));
    expect(repository.calls, isEmpty);
    await tester.pump(const Duration(milliseconds: 1));
    expect(repository.calls.where((call) => call.hints), hasLength(3));
    expect(controller.hints[SearchKind.artists], isNotEmpty);
    final pending = <Completer<SearchResultsPage>>[];
    repository.onSearch = (_, __, ___, ____) {
      final c = Completer<SearchResultsPage>();
      pending.add(c);
      return c.future;
    };
    controller.edit('old');
    await tester.pump(const Duration(milliseconds: 300));
    final token = repository.calls.last.token;
    controller.edit('new');
    expect(token.isCancelled, isTrue);
    for (final c in pending) {
      c.complete(const SearchResultsPage(
          records: [SearchEntry(id: 'old', name: 'old')], total: 1));
    }
    await tester.pump();
    expect(controller.hints, isEmpty);
    controller.clear();
    await tester.pump(const Duration(milliseconds: 400));
    expect(controller.hints, isEmpty);
  });

  test('older searches cannot replace the latest query', () async {
    final pending = <Completer<SearchResultsPage>>[];
    repository.onSearch = (query, kind, page, hints) async {
      if (query == 'old') {
        final c = Completer<SearchResultsPage>();
        pending.add(c);
        return c.future;
      }
      return const SearchResultsPage(
          records: [SearchEntry(id: 'new', name: 'new')], total: 1);
    };
    final old = controller.submit('old');
    await controller.submit('new');
    for (final c in pending) {
      c.complete(const SearchResultsPage(
          records: [SearchEntry(id: 'old', name: 'old')], total: 1));
    }
    await old;
    expect(controller.keyword, 'new');
    expect(
        controller.results.values
            .every((bucket) => bucket.records.single.id == 'new'),
        isTrue);
  });

  test('pagination retries the failed page without dropping existing rows',
      () async {
    var fail = true;
    repository.onSearch = (query, kind, page, hints) async {
      if (page == 2 && fail) throw StateError('Offline');
      return SearchResultsPage(
          records: List.generate(page == 1 ? 20 : 2,
              (i) => SearchEntry(id: '${(page - 1) * 20 + i}', name: 'Song')),
          total: 22);
    };
    await controller.submit('test');
    await controller.loadMore(SearchKind.songs);
    expect(controller.results[SearchKind.songs]?.records, hasLength(20));
    expect(controller.results[SearchKind.songs]?.page, 1);
    fail = false;
    await controller.retry(SearchKind.songs);
    expect(controller.results[SearchKind.songs]?.records, hasLength(22));
    expect(controller.results[SearchKind.songs]?.hasMore, isFalse);
    expect(controller.results[SearchKind.artists]?.records, hasLength(20));
  });

  test('history deduplicates ignoring case, caps at ten and persists deletion',
      () async {
    for (var i = 0; i < 12; i++) {
      await controller.remember('song$i');
    }
    await controller.remember('SONG11');
    expect(controller.history, hasLength(10));
    expect(controller.history.first, 'SONG11');
    expect(controller.history.where((s) => s.toLowerCase() == 'song11'),
        hasLength(1));
    await controller.removeHistory('SONG11');
    expect(history.values, controller.history);
    await controller.clearHistory();
    expect(history.values, isEmpty);
  });

  test('disposing during a pending response does not notify listeners',
      () async {
    final pending = Completer<SearchResultsPage>();
    final other = MusicSearchController(repository, historyStore: history);
    repository.onSearch = (_, __, ___, ____) => pending.future;
    final request = other.submit('query');
    other.dispose();
    pending.complete(const SearchResultsPage(records: [], total: 0));
    await request;
  });
}
