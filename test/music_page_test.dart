import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/components/common/PagedListView.dart';
import 'package:transientmobile/models/req/recent_up_entity.dart';
import 'package:transientmobile/pages/mainTab/musicPage.dart';
import 'package:transientmobile/store/index.dart';
import 'package:transientmobile/styles/theme.dart';
import 'package:transientmobile/utils/AudioHandler.dart';

import 'audio_handler_test.dart' show TestPlayer;

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
        'Library keeps long titles and controls clear of player ($brightness)',
        (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final handler = AudioPlayerHandlerImpl(player: TestPlayer());
      final slice = MusPlaySlice(handler);
      final items = List.generate(
          15,
          (i) => RecentUpEntity.fromJson({
                'createDate': '2026-01-01',
                'id': i,
                'duration': 210,
                'name': 'Move Your Body (Alan Walker Remix) $i',
                'payload': {
                  'singers': [
                    {'name': 'Alan Walker'},
                    {'name': 'Sia'}
                  ]
                },
              }));
      await tester.pumpWidget(ProviderScope(
        overrides: [musPlayProvider.overrideWith((ref) => slice)],
        child: MaterialApp(
          theme: buildAppTheme(brightness, const Color(0xffa6d78b)),
          home: MediaQuery(
            data: const MediaQueryData(
                size: Size(320, 720),
                padding: EdgeInsets.only(bottom: 152),
                textScaler: TextScaler.linear(1.4)),
            child: MusicPage(
                fetchPage: (_, size) async =>
                    PageResult(items: items, total: items.length)),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Alan Walker、Sia'), findsWidgets);
      expect(
          tester.getRect(find.text(items.first.name)).right,
          lessThanOrEqualTo(tester
              .getRect(find.byIcon(Icons.favorite_border_rounded).first)
              .left));
      await tester.fling(find.byType(ListView), const Offset(0, -1500), 3000);
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byType(ListTile).last).bottom,
          lessThanOrEqualTo(720 - 152));
      expect(find.text(items.last.name).hitTestable(), findsOneWidget);
      await tester.tap(find.byIcon(Icons.favorite_border_rounded).last);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.more_horiz_rounded).last);
      await tester.pumpAndSettle();
      expect(slice.curMedia, isNull);
      expect(find.byType(PopupMenuItem<String>), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        await handler.dispose();
      });
    });
  }
}
