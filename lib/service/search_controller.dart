import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../constants/index.dart';
import '../models/search_result.dart';
import '../utils/HiveUtil.dart';
import '../utils/app_log.dart';
import '../utils/settings_storage.dart';
import 'search_repository.dart';

class SearchHistoryStore {
  List<String> read() => (SettingsStorage.get<List>('searchHistory') ?? [])
      .whereType<String>()
      .where((s) => s.trim().isNotEmpty)
      .take(10)
      .toList();
  Future<void> write(List<String> values) async {
    if (HiveUtil.isBoxOpen(HiveKeys.settings)) {
      await SettingsStorage.set('searchHistory', values);
    }
  }
}

class SearchBucket {
  const SearchBucket(
      {this.records = const [],
      this.total = 0,
      this.page = 0,
      this.loading = false,
      this.error,
      this.lastPageEmpty = false});
  final List<SearchEntry> records;
  final int total;
  final int page;
  final bool loading;
  final String? error;
  final bool lastPageEmpty;
  bool get hasMore => !lastPageEmpty && page * 20 < total;
}

class MusicSearchController extends ChangeNotifier {
  MusicSearchController(this.repository, {SearchHistoryStore? historyStore})
      : historyStore = historyStore ?? SearchHistoryStore() {
    history = this.historyStore.read();
  }
  final SearchRepository repository;
  final SearchHistoryStore historyStore;
  String input = '';
  String keyword = '';
  SearchKind? selected;
  bool editing = false;
  bool hintLoading = false;
  bool hintFailed = false;
  List<String> history = [];
  Map<SearchKind, SearchBucket> results = {};
  Map<SearchKind, List<SearchEntry>> hints = {};
  Timer? _debounce;
  CancelToken? _hintToken;
  CancelToken? _searchToken;
  int _hintRevision = 0;
  int _revision = 0;
  bool _disposed = false;

  void edit(String text, {bool composing = false}) {
    input = text;
    editing = true;
    _cancelHints();
    hints = {};
    hintFailed = false;
    hintLoading = false;
    final value = text.trim();
    if (value.isNotEmpty && !composing) {
      hintLoading = true;
      final revision = _hintRevision;
      _debounce = Timer(
          const Duration(milliseconds: 300), () => _loadHints(value, revision));
    }
    notifyListeners();
  }

  void _cancelHints() {
    _debounce?.cancel();
    _hintToken?.cancel('Input changed');
    ++_hintRevision;
  }

  Future<void> _loadHints(String value, int revision) async {
    final token = _hintToken = CancelToken();
    var failures = 0;
    await Future.wait(SearchKind.values.map((kind) async {
      try {
        final page =
            await repository.search(value, kind, 1, token, hints: true);
        if (!_disposed && revision == _hintRevision) {
          hints = {...hints, kind: page.records};
        }
      } catch (_) {
        failures++;
      }
    }));
    if (_disposed || revision != _hintRevision) return;
    hintLoading = false;
    hintFailed = failures == SearchKind.values.length;
    notifyListeners();
  }

  Future<void> remember(String value) async {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return;
    history = [
      trimmed,
      ...history.where((s) => s.toLowerCase() != trimmed.toLowerCase())
    ].take(10).toList();
    notifyListeners();
    await _saveHistory();
  }

  Future<void> removeHistory(String value) async {
    history = history.where((s) => s != value).toList();
    notifyListeners();
    await _saveHistory();
  }

  Future<void> clearHistory() async {
    history = [];
    notifyListeners();
    await _saveHistory();
  }

  Future<void> _saveHistory() async {
    try {
      await historyStore.write(List.of(history));
    } catch (error, stack) {
      AppLog.warning('保存搜索历史失败', error, stack);
    }
  }

  Future<void> submit(String text) async {
    final value = text.trim();
    if (value.isEmpty) return;
    _cancelHints();
    hints = {};
    hintLoading = false;
    editing = false;
    keyword = input = value;
    selected = null;
    _searchToken?.cancel('New search');
    final token = _searchToken = CancelToken();
    final revision = ++_revision;
    results = {};
    unawaited(remember(value));
    await Future.wait(
        SearchKind.values.map((kind) => _load(kind, 1, revision, token)));
  }

  void select(SearchKind? kind) {
    selected = kind;
    editing = false;
    notifyListeners();
  }

  Future<void> loadMore(SearchKind kind) {
    final bucket = results[kind] ?? const SearchBucket();
    if (bucket.loading || (!bucket.hasMore && bucket.error == null)) {
      return Future.value();
    }
    return _load(kind, bucket.page + 1, _revision, _searchToken!);
  }

  Future<void> retry(SearchKind kind) =>
      _load(kind, (results[kind]?.page ?? 0) + 1, _revision, _searchToken!);

  Future<void> _load(
      SearchKind kind, int page, int revision, CancelToken token) async {
    final before = results[kind] ?? const SearchBucket();
    if (before.loading) return;
    results = {
      ...results,
      kind: SearchBucket(
          records: before.records,
          total: before.total,
          page: before.page,
          loading: true)
    };
    notifyListeners();
    try {
      final response = await repository.search(keyword, kind, page, token);
      if (_disposed || revision != _revision) return;
      final entries = {
        for (final entry in [...before.records, ...response.records])
          entry.id: entry
      };
      results = {
        ...results,
        kind: SearchBucket(
            records: entries.values.toList(),
            total: response.total,
            page: page,
            lastPageEmpty: response.records.isEmpty)
      };
    } catch (error, stack) {
      if (_disposed || revision != _revision) return;
      results = {
        ...results,
        kind: SearchBucket(
            records: before.records,
            total: before.total,
            page: before.page,
            error: '${kind.label}加载失败，请重试')
      };
      AppLog.warning('搜索${kind.label}失败', error, stack);
    }
    if (!_disposed && revision == _revision) notifyListeners();
  }

  void clear() {
    _cancelHints();
    _searchToken?.cancel('Cleared');
    ++_revision;
    input = keyword = '';
    hints = {};
    results = {};
    selected = null;
    editing = true;
    hintLoading = false;
    hintFailed = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelHints();
    _searchToken?.cancel('Disposed');
    super.dispose();
  }
}
