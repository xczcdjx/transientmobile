import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/api/index.dart';
import 'package:transientmobile/models/search_result.dart';
import 'package:transientmobile/pages/mainTab/mine_library.dart';
import 'package:transientmobile/pages/mainTab/mine_music_section.dart';
import 'package:transientmobile/service/mine_repository.dart';
import 'package:transientmobile/styles/theme.dart';

void main() {
  testWidgets('two tab levels filter a flat playlist list on a narrow screen',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(
        overrides: [
          minePageProvider.overrideWith((ref, query) async => SearchResultsPage(
                total: query.type == '1' ? 70 : 1,
                records: query.type == '1'
                    ? []
                    : [
                        SearchEntry(
                          id: query.type == '3' ? 'saved' : 'created',
                          name: query.path == MusicU.musList ? '旅行歌单' : '收藏歌单',
                          musicCount: 30,
                        )
                      ],
              )),
        ],
        child: MaterialApp(
          theme: buildAppTheme(Brightness.dark, const Color(0xffa6d78b)),
          home: const Scaffold(
              body: SingleChildScrollView(
                  child: MineMusicSection(loggedIn: true))),
        )));
    await tester.pumpAndSettle();
    expect(find.text('音乐'), findsOneWidget);
    expect(find.byType(MinePlaylistRow), findsNWidgets(3));
    expect(find.text('歌单 · 70 首'), findsOneWidget);
    await tester.tap(find.text('我喜欢'));
    await tester.pumpAndSettle();
    expect(find.byType(MinePlaylistRow), findsOneWidget);
    expect(find.text('我喜欢的音乐'), findsOneWidget);
    await tester.tap(find.text('创建'));
    await tester.pumpAndSettle();
    expect(find.text('旅行歌单'), findsOneWidget);
    expect(find.text('收藏歌单'), findsNothing);
    expect(find.text('我喜欢的音乐'), findsNothing);
    await tester.tap(find.text('收藏'));
    await tester.pumpAndSettle();
    expect(find.text('收藏歌单'), findsOneWidget);
    expect(find.text('旅行歌单'), findsNothing);
    await tester.tap(find.text('全部'));
    await tester.pumpAndSettle();
    expect(find.byType(MinePlaylistRow), findsNWidgets(3));
    expect(tester.takeException(), isNull);
  });
}
