import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/models/req/user_entity.dart';
import 'package:transientmobile/models/search_result.dart';
import 'package:transientmobile/pages/mainTab/minePage.dart';
import 'package:transientmobile/service/mine_repository.dart';
import 'package:transientmobile/store/index.dart';
import 'package:transientmobile/styles/theme.dart';

class _User extends UserSlice {
  _User() {
    state = UserStore(
        token: 'test-session',
        info: const UserEntity(id: 1, nickname: 'ADMIN', desc: '音乐陪伴每一天'));
  }
}

void main() {
  testWidgets('toolbar fades in as profile name scrolls behind it and reverses',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(
        overrides: [
          userProvider.overrideWith((ref) => _User()),
          minePageProvider.overrideWith((ref, query) async => SearchResultsPage(
              total: 20,
              records: List.generate(
                  20, (i) => SearchEntry(id: '$i', name: '歌单 $i')))),
        ],
        child: MaterialApp(
            theme: buildAppTheme(Brightness.dark, Colors.green),
            home: const MinePage())));
    await tester.pumpAndSettle();
    double opacity() => tester
        .widget<Opacity>(find.byKey(const ValueKey('scroll-title-opacity')))
        .opacity;
    Color backgroundColor() => tester
        .widget<ColoredBox>(
            find.byKey(const ValueKey('scroll-title-background')))
        .color;
    expect(opacity(), 0);
    expect(backgroundColor().a, 0);
    expect(
        tester.getRect(find.byKey(const ValueKey('scroll-title-background'))),
        tester.getRect(find.byType(AppBar)));
    final profile = find.byWidgetPredicate(
        (w) => w is Text && w.data == 'ADMIN' && w.key is GlobalKey);
    final top = tester.getTopLeft(profile).dy;
    final height = tester.getSize(profile).height;
    final barBottom = tester.getBottomLeft(find.byType(AppBar)).dy;
    final scroll = tester
        .widget<SingleChildScrollView>(find.byType(SingleChildScrollView).first)
        .controller!;
    scroll.jumpTo(top - barBottom + height / 2);
    await tester.pumpAndSettle();
    expect(opacity(), closeTo(.5, .02));
    expect(backgroundColor().a, closeTo(.5, .02));
    scroll.jumpTo(top - barBottom + height + 20);
    await tester.pumpAndSettle();
    expect(opacity(), 1);
    expect(backgroundColor().a, 1);
    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    expect(opacity(), 0);
    expect(backgroundColor().a, 0);
    expect(tester.takeException(), isNull);
  });
}
