import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../components/search/search_result_tile.dart';
import '../../models/search_result.dart';
import '../../service/search_controller.dart';
import '../../service/search_repository.dart';
import '../other/search_catalog_page.dart';

class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});
  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  late final MusicSearchController _search;
  bool _wasComposing = false;

  @override
  void initState() {
    super.initState();
    _search = MusicSearchController(ref.read(searchRepositoryProvider));
    _search.addListener(_changed);
    _text.addListener(_inputChanged);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _inputChanged() {
    final composing =
        _text.value.composing.isValid && !_text.value.composing.isCollapsed;
    if (_text.text == _search.input && composing == _wasComposing) return;
    _wasComposing = composing;
    _search.edit(_text.text, composing: composing);
  }

  void _submit(String value) {
    if (_text.value.composing.isValid && !_text.value.composing.isCollapsed) {
      return;
    }
    final keyword = value.trim();
    if (keyword.isEmpty) return;
    _text.removeListener(_inputChanged);
    _text.text = keyword;
    _text.selection = TextSelection.collapsed(offset: keyword.length);
    _text.addListener(_inputChanged);
    _focus.unfocus();
    _resetScroll();
    _search.submit(keyword);
  }

  void _resetScroll() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _select(SearchKind? kind) {
    _resetScroll();
    _search.select(kind);
  }

  void _catalog(SearchKind kind, SearchEntry entry) {
    _focus.unfocus();
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => SearchCatalogPage(kind: kind, entry: entry)));
  }

  @override
  void dispose() {
    _search.removeListener(_changed);
    _search.dispose();
    _text.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar:
          AppBar(title: const Text('搜索'), backgroundColor: Colors.transparent),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: TextField(
                controller: _text,
                focusNode: _focus,
                textInputAction: TextInputAction.search,
                onSubmitted: _submit,
                onTap: () {
                  if (_search.input.isNotEmpty) _search.edit(_text.text);
                },
                decoration: InputDecoration(
                  hintText: '搜索歌曲、歌手、专辑',
                  filled: true,
                  fillColor:
                      colors.surfaceContainerHighest.withValues(alpha: 0.6),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none),
                  prefixIcon: const Icon(Icons.search),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  suffixIcon: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (_text.text.isNotEmpty)
                      IconButton(
                          tooltip: '清空输入',
                          onPressed: () {
                            _text.clear();
                            _search.clear();
                            _focus.requestFocus();
                          },
                          icon: const Icon(Icons.close, size: 20)),
                    IconButton(
                        tooltip: '开始搜索',
                        onPressed: () => _submit(_text.text),
                        icon: Icon(Icons.arrow_forward, color: colors.primary)),
                  ]),
                ),
              ),
            ),
            if (_search.keyword.isNotEmpty && !_search.editing)
              SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(children: [
                    _chip('全部', null),
                    for (final kind in SearchKind.values)
                      _chip(
                          '${kind.label}${_search.results[kind]?.page != 0 && _search.results[kind]?.page != null ? ' ${_search.results[kind]!.total}' : ''}',
                          kind),
                  ])),
            Expanded(
                child: ListView(
              key: const PageStorageKey('search-results'),
              controller: _scroll,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.only(
                  top: 12, bottom: 24 + MediaQuery.paddingOf(context).bottom),
              children: _content(),
            )),
          ]),
        ),
      ),
    );
  }

  Widget _chip(String label, SearchKind? kind) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
            label: Text(label),
            selected: _search.selected == kind,
            onSelected: (_) => _select(kind)),
      );

  List<Widget> _content() {
    if (_search.input.trim().isEmpty) return _history();
    if (_search.editing) return _suggestions();
    if (_search.keyword.isEmpty) return _history();
    final selected = _search.selected;
    if (selected != null) return _section(selected, preview: false);
    return [
      for (final kind in SearchKind.values) ..._section(kind, preview: true),
    ];
  }

  List<Widget> _history() => [
        Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(children: [
              Expanded(
                  child: Text('最近搜索',
                      style: Theme.of(context).textTheme.titleMedium)),
              if (_search.history.isNotEmpty)
                TextButton(
                    onPressed: () => _search.clearHistory(),
                    child: const Text('清空历史')),
            ])),
        if (_search.history.isEmpty)
          const Padding(
              padding: EdgeInsets.all(40),
              child: Column(children: [
                Icon(Icons.travel_explore, size: 48),
                SizedBox(height: 16),
                Text('发现喜欢的音乐'),
                SizedBox(height: 8),
                Text('输入歌曲、歌手或专辑名称开始搜索', textAlign: TextAlign.center),
              ])),
        Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final value in _search.history)
                  InputChip(
                    label: Text(value, overflow: TextOverflow.ellipsis),
                    onPressed: () => _submit(value),
                    onDeleted: () => _search.removeHistory(value),
                    deleteButtonTooltipMessage: '删除 $value',
                  ),
              ],
            )),
      ];

  List<Widget> _suggestions() => [
        ListTile(
            leading: const Icon(Icons.search),
            title: Text('搜索“${_search.input.trim()}”'),
            onTap: () => _submit(_search.input)),
        if (_search.hintLoading)
          const Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: CircularProgressIndicator())),
        if (_search.hintFailed)
          const Padding(
              padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              child: Text('搜索建议暂不可用，可直接搜索')),
        for (final kind in SearchKind.values)
          if (_search.hints[kind]?.isNotEmpty == true) ...[
            Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 4),
                child: Text(kind.label,
                    style: Theme.of(context).textTheme.labelLarge)),
            for (final hint in _search.hints[kind]!)
              ListTile(
                leading: kind == SearchKind.songs
                    ? const Icon(Icons.music_note_outlined)
                    : SearchArtwork(entry: hint, kind: kind, size: 36),
                title: Text(hint.name,
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: hint.subtitle.isEmpty
                    ? null
                    : Text(hint.subtitle,
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                onTap: () {
                  if (kind == SearchKind.songs) {
                    _submit(hint.name);
                  } else {
                    _search.remember(hint.name);
                    _catalog(kind, hint);
                  }
                },
              ),
          ],
      ];

  List<Widget> _section(SearchKind kind, {required bool preview}) {
    final bucket = _search.results[kind] ?? const SearchBucket(loading: true);
    final entries = preview ? bucket.records.take(6) : bucket.records;
    return [
      if (preview)
        Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 16, 4),
            child: Row(children: [
              Expanded(
                  child: Text('相关${kind.label}',
                      style: Theme.of(context).textTheme.titleMedium)),
              if (bucket.records.isNotEmpty)
                TextButton(
                    onPressed: () => _select(kind), child: const Text('查看全部')),
            ])),
      for (final entry in entries)
        if (kind == SearchKind.songs)
          SearchSongTile(entry: entry)
        else
          SearchCatalogTile(
              entry: entry, kind: kind, onTap: () => _catalog(kind, entry)),
      if (bucket.loading)
        const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator())),
      if (bucket.error != null)
        Center(
            child: TextButton.icon(
                onPressed: () => _search.retry(kind),
                icon: const Icon(Icons.refresh),
                label: Text(bucket.error!))),
      if (!bucket.loading && bucket.error == null && bucket.records.isEmpty)
        Padding(
            padding: const EdgeInsets.all(24),
            child: Center(child: Text('没有匹配到${kind.label}'))),
      if (!preview && !bucket.loading && bucket.error == null && bucket.hasMore)
        Center(
            child: TextButton(
                onPressed: () => _search.loadMore(kind),
                child: const Text('加载更多'))),
    ];
  }
}
