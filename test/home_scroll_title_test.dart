import 'package:transientmobile/utils/AudioHandler.dart';
import 'audio_handler_test.dart' show TestPlayer;
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:transientmobile/components/common/user_avatar.dart';
import 'package:transientmobile/store/index.dart';
import 'package:transientmobile/models/req/user_entity.dart';
import 'package:transientmobile/api/index.dart';
import 'package:transientmobile/components/common/bannerCom.dart';
import 'package:transientmobile/pages/mainTab/homePage.dart';
import 'package:transientmobile/styles/theme.dart';

class _SignedInUser extends UserSlice {
  _SignedInUser() {
    state = UserStore(token: 'test', info: const UserEntity(id: 1));
    Http().dio.options.headers['Authorization'] = state.token;
  }
}

void main() {
  testWidgets('home scrolls and fades the toolbar only when content overflows',
      (tester) async {
    final requests = <String>[];
    final old = Http().dio;
    addTearDown(() => Http().dio = old);
    Http().dio = Dio()
      ..interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
        requests.add(options.path);
        handler
            .resolve(Response(requestOptions: options, statusCode: 200, data: {
          'code': 200,
          'data': {
            'records': [],
            'total': 0,
            'banners': [
              {'title': '湖畔'}
            ]
          }
        }));
      }));
    final selected = <int>[];
    final handler = AudioPlayerHandlerImpl(player: TestPlayer());
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        userProvider.overrideWith((ref) => _SignedInUser()),
        musPlayProvider.overrideWith((ref) => MusPlaySlice(handler)),
      ],
      child: MaterialApp(
        theme: buildAppTheme(Brightness.dark, Colors.green),
        home: MediaQuery(
          data: const MediaQueryData(padding: EdgeInsets.only(top: 15)),
          child: HomePage(switchPage: selected.add),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.getBottomLeft(find.byType(AppBar)).dy, 15 + 48);
    final hint = find.byIcon(Icons.headphones_outlined);
    expect(tester.getTopLeft(hint).dy, 15 + 48);
    expect(tester.getTopLeft(find.byType(BannerWidget)).dy,
        greaterThan(tester.getBottomLeft(hint).dy));
    final controller = tester
        .widget<SingleChildScrollView>(find.byType(SingleChildScrollView))
        .controller!;
    expect(find.text('湖畔'), findsOneWidget);
    expect(controller.position.maxScrollExtent, 0);
    await tester.drag(
        find.byType(SingleChildScrollView), const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(controller.offset, 0);

    final banner = tester.state(find.byType(BannerWidget));
    requests.clear();
    await tester.drag(
        find.byType(SingleChildScrollView), const Offset(0, 420));
    await tester.pumpAndSettle();
    expect(requests, unorderedEquals([
      HomeU.recentUp,
      HomeU.adMusListUp,
      HomeU.exqMusListUp,
      MineU.recentPlay,
    ]));
    expect(tester.state(find.byType(BannerWidget)), same(banner));

    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(800, 220));
    await tester.pumpAndSettle();
    expect(controller.position.maxScrollExtent, greaterThanOrEqualTo(80));
    for (final (offset, opacity) in [
      (24.0, 0.0),
      (52.0, .5),
      (80.0, 1.0),
      (0.0, 0.0)
    ]) {
      controller.jumpTo(offset);
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
      expect(
          tester
              .widget<ColoredBox>(
                  find.byKey(const ValueKey('scroll-title-background')))
              .color
              .a,
          opacity);
      final label = find.text('Transient');
      expect(label, findsOneWidget);
      expect(tester.getCenter(label).dx,
          opacity == 1 ? lessThan(120) : closeTo(400, 1));
    }
    await tester.tap(find.byType(UserAvatar));
    expect(selected, [3]);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(handler.dispose);
  });
}
