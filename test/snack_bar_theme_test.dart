import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/styles/theme.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('floating feedback above player in $brightness', (
      tester,
    ) async {
      final theme = buildAppTheme(brightness, Colors.green);
      const player = Key('player');
      for (final width in [320.0, 1080.0]) {
        await tester.binding.setSurfaceSize(Size(width, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: const Scaffold(
              bottomNavigationBar: SizedBox(key: player, height: 72),
            ),
          ),
        );
        final messenger = tester.state<ScaffoldMessengerState>(
          find.byType(ScaffoldMessenger),
        );
        messenger.showSnackBar(const SnackBar(content: Text('已添加至喜欢')));
        await tester.pumpAndSettle();
        final material = find.descendant(
          of: find.byType(SnackBar),
          matching: find.byType(Material),
        );
        final rect = tester.getRect(material.first);
        expect(rect.center.dx, width / 2);
        expect(rect.width, 280);
        expect(tester.getTopLeft(find.byKey(player)).dy - rect.bottom, 12);
        final background = tester.widget<Material>(material.first).color!;
        expect(ThemeData.estimateBrightnessForColor(background), brightness);
        expect(
          DefaultTextStyle.of(tester.element(find.text('已添加至喜欢'))).style.color,
          theme.colorScheme.onSurface,
        );
        messenger.removeCurrentSnackBar();
        await tester.pumpAndSettle();
      }
    });
  }
}
