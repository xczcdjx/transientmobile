import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../components/search/search_result_tile.dart';
import '../../components/music/favorite_actions.dart';
import '../../store/index.dart';
import '../../models/search_result.dart';
import '../../service/search_repository.dart';

class SearchCatalogPage extends ConsumerStatefulWidget {
  const SearchCatalogPage({super.key, required this.kind, required this.entry});
  final SearchKind kind;
  final SearchEntry entry;
  @override
  ConsumerState<SearchCatalogPage> createState() => _SearchCatalogPageState();
}

class _SearchCatalogPageState extends ConsumerState<SearchCatalogPage> {
  final _token = CancelToken();
  List<SearchEntry> _songs = [];
  SearchEntry? _entry;
  int _page = 0;
  int _total = 0;
  bool _loading = false;
  bool _lastEmpty = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await ref
          .read(searchRepositoryProvider)
          .detail(widget.kind, widget.entry, _page + 1, _token);
      if (!mounted) return;
      setState(() {
        _entry = response.entry;
        _songs = {
          for (final song in [..._songs, ...response.songs.records])
            song.id: song
        }.values.toList();
        _total = response.songs.total;
        _lastEmpty = response.songs.records.isEmpty;
        _page++;
      });
    } catch (_) {
      if (mounted) setState(() => _error = '歌曲加载失败，请重试');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _token.cancel('Page closed');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entry = _entry ?? widget.entry;
    final singer = widget.kind == SearchKind.artists;
    final followed = singer && ref.watch(userProvider.select(
        (s) => s.containsFavorite(FavoriteKind.singer, widget.entry.id)));
    return Scaffold(
      appBar: AppBar(title: Text(widget.kind.label), actions: [
        if (singer)
          TextButton.icon(
            onPressed: () => toggleUserFavorite(context, ref,
                FavoriteKind.singer, widget.entry.id),
            icon: Icon(followed ? Icons.check : Icons.add),
            label: Text(followed ? '取消关注' : '关注歌手'),
          ),
      ]),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child:
              ListView(padding: const EdgeInsets.only(bottom: 32), children: [
            Padding(
                padding: const EdgeInsets.all(24),
                child: Row(children: [
                  SearchArtwork(entry: entry, kind: widget.kind, size: 88),
                  const SizedBox(width: 20),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text(entry.name,
                            style: Theme.of(context).textTheme.titleLarge),
                        if (entry.subtitle.isNotEmpty) Text(entry.subtitle),
                        if (_page > 0)
                          Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text('$_total 首歌曲')),
                      ])),
                ])),
            ..._songs.map((song) => SearchSongTile(entry: song)),
            if (_loading)
              const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator())),
            if (_error != null)
              Center(
                  child: TextButton.icon(
                      onPressed: _load,
                      icon: const Icon(Icons.refresh),
                      label: Text(_error!))),
            if (!_loading && _error == null && _songs.isEmpty)
              const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: Text('暂无可播放歌曲'))),
            if (!_loading &&
                _error == null &&
                !_lastEmpty &&
                _page * 20 < _total)
              Center(
                  child: TextButton(
                      onPressed: _load, child: const Text('加载更多歌曲'))),
          ]),
        ),
      ),
    );
  }
}
