import 'package:transientmobile/components/music/song_actions.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:transientmobile/router/routes.dart';
import 'package:transientmobile/components/search/search_result_tile.dart';
import 'package:transientmobile/styles/theme.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:transientmobile/components/music/playing_bars.dart';
import 'package:transientmobile/components/music/song_cover.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/models/search_result.dart';
import 'package:transientmobile/pages/mainTab/searchPage.dart';
import 'package:transientmobile/service/search_repository.dart';
import 'package:transientmobile/store/index.dart';
import 'package:transientmobile/utils/AudioHandler.dart';
import 'audio_handler_test.dart' show TestPlayer;
import 'search_controller_test.dart' show FakeSearchRepository;

void main() {
  late ProviderContainer activeContainer;
  late AudioPlayerHandlerImpl activeHandler;
  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() async {
      activeContainer.dispose();
      await activeHandler.dispose();
    });
  }

  Future<ProviderContainer> mount(
      WidgetTester tester, FakeSearchRepository repo,
      {GlobalKey? capture, Brightness brightness = Brightness.dark}) async {
    if (const bool.fromEnvironment('SEARCH_CAPTURE')) {
      await tester.runAsync(() async {
        for (final font in {
          'SearchPreview': const String.fromEnvironment('SEARCH_FONT'),
          'MaterialIcons': const String.fromEnvironment('SEARCH_ICONS'),
        }.entries) {
          if (font.value.isEmpty) continue;
          final loader = FontLoader(font.key)
            ..addFont(Future.value(
                ByteData.sublistView(await File(font.value).readAsBytes())));
          await loader.load();
        }
      });
    }
    tester.view.physicalSize = const Size(370, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final handler = AudioPlayerHandlerImpl(player: TestPlayer());
    final slice = MusPlaySlice(handler);
    handler.resolveCurrentItem = () => slice.curMedia;
    handler.resolvePlaybackItem = (item) async =>
        item.copyWith(extras: {'musUrl': 'https://example.com/song.mp3'});
    final container = ProviderContainer(overrides: [
      searchRepositoryProvider.overrideWithValue(repo),
      musPlayProvider.overrideWith((ref) => slice),
    ]);
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
          navigatorKey: key,
          builder: (_, child) => SongMenuHost(navigatorKey: key, child: child!),
          theme: buildAppTheme(brightness, const Color(0xffa6d78b)).copyWith(
            textTheme: const bool.fromEnvironment('SEARCH_CAPTURE')
                ? buildAppTheme(brightness, const Color(0xffa6d78b))
                    .textTheme
                    .apply(fontFamily: 'SearchPreview')
                : null,
          ),
          home: RepaintBoundary(key: capture, child: const SearchPage())),
    ));
    activeContainer = container;
    activeHandler = handler;
    return container;
  }

  testWidgets('guest song actions push login without touching the queue',
      (tester) async {
    final handler = AudioPlayerHandlerImpl(player: TestPlayer());
    final slice = MusPlaySlice(handler);
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => const Scaffold(
          body: SearchSongTile(entry: SearchEntry(id: '42', name: '歌曲')))),
      GoRoute(path: Routes.login, builder: (_, __) => const Scaffold(body: Text('登录页'))),
    ]);
    await tester.pumpWidget(ProviderScope(
        overrides: [musPlayProvider.overrideWith((ref) => slice)],
        child: MaterialApp.router(
          routerConfig: router,
          builder: (_, child) => SongMenuHost(
              navigatorKey: router.routerDelegate.navigatorKey, child: child!),
        )));
    for (final label in ['添加至喜欢', '收藏到歌单']) {
      await tester.tap(find.byTooltip('歌曲操作'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(find.text('登录页'), findsOneWidget);
      expect(slice.curMedia, isNull);
      router.pop();
      await tester.pumpAndSettle();
    }
    await tester.pumpWidget(const SizedBox.shrink());
    router.dispose();
    await tester.runAsync(() => handler.dispose());
  });

  testWidgets(
      'empty search, suggestions, catalog navigation and playback work on a narrow screen',
      (tester) async {
    final repo = FakeSearchRepository();
    final container = await mount(tester, repo);
    expect(find.text('发现喜欢的音乐'), findsOneWidget);
    expect(repo.calls, isEmpty);
    await tester.enterText(find.byType(TextField), '周');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('周 单曲'), findsOneWidget);
    expect(find.text('周 歌手'), findsOneWidget);
    await tester.tap(find.text('周 专辑'));
    await tester.pumpAndSettle();
    expect(find.text('详情歌曲'), findsOneWidget);
    await tester.tap(find.text('详情歌曲'));
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(PlayingBars), findsOneWidget);
    expect(container.read(musPlayProvider).curSong?.id, 'detail-song');
    expect(container.read(musPlayProvider).isPlaying, isTrue);
    final cover = find.ancestor(
        of: find.byType(PlayingBars), matching: find.byType(SongCover));
    expect(tester.getSize(cover), const Size.square(48));
    final row = find.ancestor(of: cover, matching: find.byType(ListTile));
    expect(tester.getSize(row).height, inInclusiveRange(60, 66));
    expect(tester.getCenter(find.byType(PlayingBars)), tester.getCenter(cover));
    await tester.tap(find.byTooltip('歌曲操作').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('播放 / 暂停'), findsOneWidget);
    await tester.tap(find.text('播放 / 暂停'));
    await tester.pumpAndSettle();
    expect(find.byType(PlayingBars), findsNothing);
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets(
      'results paginate, queue actions work, and history remains after clearing input',
      (tester) async {
    final repo = FakeSearchRepository();
    repo.onSearch = (query, kind, page, hints) async => SearchResultsPage(
        records: List.generate(
            page == 1 ? 20 : 2,
            (i) => SearchEntry(
                id: '${(page - 1) * 20 + i}',
                name: '${kind.label} ${(page - 1) * 20 + i}',
                subtitle: '歌手')),
        total: 22);
    final container = await mount(tester, repo, brightness: Brightness.light);
    await tester.enterText(find.byType(TextField), '音乐');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, '单曲 22'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('歌曲操作').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('加入播放队列'));
    await tester.pumpAndSettle();
    expect(container.read(musPlayProvider).playList.first.id, '0');
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('加载更多'), 400,
        scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text('加载更多'));
    await tester.pumpAndSettle();
    expect(repo.calls.any((c) => c.page == 2 && c.kind == SearchKind.songs),
        isTrue);
    await tester.tap(find.byTooltip('清空输入'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(InputChip, '音乐'), findsOneWidget);
    await tester.tap(find.text('清空历史'));
    await tester.pumpAndSettle();
    expect(find.byType(InputChip), findsNothing);
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets(
      'composition end requests suggestions even when committed text is unchanged',
      (tester) async {
    final repo = FakeSearchRepository();
    await mount(tester, repo);
    await tester.showKeyboard(find.byType(TextField));
    tester.testTextInput.updateEditingValue(const TextEditingValue(
        text: '周',
        selection: TextSelection.collapsed(offset: 1),
        composing: TextRange(start: 0, end: 1)));
    await tester.pump(const Duration(milliseconds: 400));
    expect(repo.calls, isEmpty);
    tester.testTextInput.updateEditingValue(const TextEditingValue(
        text: '周', selection: TextSelection.collapsed(offset: 1)));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(repo.calls, hasLength(3));
    await unmount(tester);
  });

  testWidgets('search layout supports enlarged text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await mount(tester, FakeSearchRepository());
    await tester.enterText(find.byType(TextField), '音乐');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets('search result layout fits narrow screens', (tester) async {
    final repo = FakeSearchRepository();
    repo.onSearch =
        (query, kind, page, hints) async => SearchResultsPage(records: [
              SearchEntry(
                  id: kind.name,
                  name: '晴天',
                  subtitle: '周杰伦 · 叶惠美',
                  musicCount: 12,
                  albumCount: 3),
            ], total: 1);
    final capture = GlobalKey();
    await mount(tester, repo, capture: capture);
    await tester.enterText(find.byType(TextField), '晴天');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.image(const AssetImage('assets/images/logo.png')),
        findsNWidgets(3));
    if (const bool.fromEnvironment('SEARCH_CAPTURE')) {
      final boundary =
          capture.currentContext!.findRenderObject() as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('build/search-page-preview.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
    await unmount(tester);
  });
}
