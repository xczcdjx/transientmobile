import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/widgets/app_menu.dart';

void main() {
  testWidgets(
    'right click opens on root navigator and dismisses without selection',
    (tester) async {
      final root = GlobalKey<NavigatorState>();
      var calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: root,
          home: Navigator(
            onGenerateRoute: (_) => MaterialPageRoute(
              builder: (context) => Scaffold(
                body: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: menuPointerHandler(
                    context,
                    () => showAppMenu(
                      context,
                      title: '歌曲',
                      subtitle: '歌手',
                      artwork: const Icon(Icons.album),
                      items: [
                        const AppMenuItem(label: '不可用'),
                        AppMenuItem(label: '执行', onTap: () => calls++),
                      ],
                    ),
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        ),
      );
      Future<void> open() async {
        await tester.tapAt(
          const Offset(100, 100),
          kind: PointerDeviceKind.mouse,
          buttons: kSecondaryMouseButton,
        );
        await tester.pumpAndSettle();
        expect(root.currentState!.canPop(), isTrue);
        expect(
          tester.getBottomLeft(find.byType(BottomSheet)).dy,
          tester.getBottomLeft(find.byType(Scaffold)).dy,
        );
        expect(find.text('歌曲'), findsOneWidget);
        expect(find.text('歌手'), findsOneWidget);
        expect(tester.getSize(find.byIcon(Icons.album)), const Size.square(54));
        expect(
          tester.getCenter(find.text('歌手')).dy,
          lessThan(tester.getCenter(find.text('不可用')).dy),
        );
      }

      await open();
      await tester.tap(find.text('不可用'));
      await tester.pumpAndSettle();
      expect(find.text('执行'), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(calls, 0);
      expect(find.text('执行'), findsNothing);
      await open();
      await tester.flingFrom(
        tester.getRect(find.byType(BottomSheet)).topCenter +
            const Offset(0, 16),
        const Offset(0, 250),
        1000,
      );
      await tester.pumpAndSettle();
      expect(calls, 0);
      expect(find.byType(BottomSheet), findsNothing);
      await open();
      await tester.tap(find.text('执行'));
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(root.currentState!.canPop(), isFalse);
    },
  );
}
