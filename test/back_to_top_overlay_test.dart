import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/components/common/back_to_top_button.dart';

void main() {
  testWidgets('tabs keep independent vertical targets above the player',
      (tester) async {
    final first = ScrollController();
    final second = ScrollController();
    final horizontal = ScrollController();
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    addTearDown(horizontal.dispose);
    final tabs = [
      BackToTopOverlay(
        child: Scaffold(
          body: SingleChildScrollView(
            controller: first,
            child: const SizedBox(height: 1800, width: 300),
          ),
        ),
      ),
      BackToTopOverlay(
        child: Column(children: [
          SingleChildScrollView(
            controller: horizontal,
            scrollDirection: Axis.horizontal,
            child: const SizedBox(width: 2000, height: 50),
          ),
          Expanded(
              child: ListView.builder(
            controller: second,
            itemCount: 60,
            itemExtent: 62,
            itemBuilder: (_, index) => Text('Song $index'),
          )),
        ]),
      ),
    ];
    Future<void> select(int index) async {
      await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(padding: EdgeInsets.only(bottom: 152)),
          child: IndexedStack(index: index, children: tabs),
        ),
      ));
      await tester.pumpAndSettle();
    }

    final button = find.byTooltip('回到顶部');
    await select(0);
    expect(button, findsNothing);
    first.jumpTo(149);
    await tester.pumpAndSettle();
    expect(button, findsNothing);
    first.jumpTo(150);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    final fade =
        find.ancestor(of: button, matching: find.byType(Opacity)).first;
    final opacity = tester.widget<Opacity>(fade).opacity;
    expect(opacity, inExclusiveRange(0, 1));
    first.jumpTo(120);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.widget<Opacity>(fade).opacity, lessThan(opacity));
    expect(button.hitTestable(), findsNothing);
    first.jumpTo(280);
    await tester.pumpAndSettle();
    expect(button.hitTestable(), findsOneWidget);
    expect(tester.getBottomRight(button).dy,
        lessThan(tester.getBottomRight(find.byType(IndexedStack)).dy - 152));
    await select(1);
    horizontal.jumpTo(150);
    await tester.pumpAndSettle();
    expect(button, findsNothing);
    second.jumpTo(160);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(second.offset, 0);
    expect(horizontal.offset, 150);
    expect(first.offset, 280);
    expect(button, findsNothing);
    await select(0);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(first.offset, 0);
    expect(button, findsNothing);
  });
}
