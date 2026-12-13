import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/components/common/botNavBar.dart';
import 'package:transientmobile/widgets/frosted_surface.dart';

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  for (final brightness in Brightness.values) {
    testWidgets(
        'Linux panels remain interactive without backdrop sampling ($brightness)',
        (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      var selected = 0;
      var playing = false;
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(brightness: brightness),
        home: Scaffold(body: StatefulBuilder(builder: (context, setState) {
          return Row(children: [
            BotNavBar(
                isTablet: true,
                selectedIndex: selected,
                onTabChange: (value) => setState(() => selected = value)),
            Expanded(
              child: FrostedSurface(
                child: TextButton(
                  onPressed: () => setState(() => playing = !playing),
                  child: Text(playing ? '暂停' : '播放'),
                ),
              ),
            ),
          ]);
        })),
      ));
      expect(find.byType(BackdropFilter), findsNothing);
      await tester.tap(find.text('我的'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(selected, 3);
      await tester.tap(find.text('播放'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('暂停'), findsOneWidget);
      expect(find.byType(BackdropFilter), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      debugDefaultTargetPlatformOverride = null;
    });
  }

  for (final platform in [TargetPlatform.macOS, TargetPlatform.windows]) {
    testWidgets('$platform retains the blurred panel', (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      await tester.pumpWidget(const MaterialApp(
          home: Scaffold(body: FrostedSurface(child: Text('controls')))));
      expect(find.byType(BackdropFilter), findsOneWidget);
      expect(find.text('controls'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      debugDefaultTargetPlatformOverride = null;
    });
  }
}
