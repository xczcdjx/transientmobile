import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/components/common/scroll_fade_app_bar.dart';

void main() {
  for (final sliver in [false, true]) {
    for (final (left, right) in [(true, false), (false, true), (true, true)]) {
      testWidgets(
          'scroll swaps toolbar sides and restores them (sliver=$sliver, left=$left, right=$right)',
          (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);
        final bar = ScrollFadeAppBar(
          controller: controller,
          sliver: sliver,
          toolbarHeight: 48,
          title: const Text('Title'),
          afterTitle: left ? const Text('Scrolled') : null,
          backgroundColor: Colors.white,
          leading: const Icon(Icons.menu),
          actions: const [Icon(Icons.settings), Icon(Icons.add)],
          afterLeading: left ? const Icon(Icons.close) : null,
          afterActions: right ? const Icon(Icons.search) : null,
          fadeDistance: 60,
        );
        await tester.pumpWidget(MaterialApp(
            home: Scaffold(
          appBar: sliver ? null : bar,
          body: CustomScrollView(controller: controller, slivers: [
            if (sliver) bar,
            const SliverToBoxAdapter(child: SizedBox(height: 1400)),
          ]),
        )));
        expect(tester.getSize(find.byType(AppBar)).height, 48);
        for (final offset in [0.0, 30.0, 60.0, 120.0, 0.0]) {
          controller.jumpTo(offset);
          await tester.pumpAndSettle();
          final showLeft = left && offset >= 60;
          final showRight = right && offset >= 60;
          expect(find.text('Title'), showLeft ? findsNothing : findsOneWidget);
          expect(
              find.text('Scrolled'), showLeft ? findsOneWidget : findsNothing);
          expect(find.byIcon(Icons.menu),
              showLeft ? findsNothing : findsOneWidget);
          expect(find.byIcon(Icons.close),
              showLeft ? findsOneWidget : findsNothing);
          expect(find.byIcon(Icons.settings),
              showRight ? findsNothing : findsOneWidget);
          expect(find.byIcon(Icons.add),
              showRight ? findsNothing : findsOneWidget);
          expect(find.byIcon(Icons.search),
              showRight ? findsOneWidget : findsNothing);
        }
      });
    }
  }
}
