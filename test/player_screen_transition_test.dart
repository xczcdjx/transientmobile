import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/components/music/player_screen_transition.dart';

void main() {
  testWidgets(
      'hide the outer cover before rotation and restore after the return viewport settles',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    const cover = ValueKey('outer-cover');
    var opened = 0;
    late VoidCallback open;
    await tester.pumpWidget(MaterialApp(
        home: PlayerScreenTransition(
      destination: (context) {
        opened++;
        // The previous image must already be out of the tree when native
        // rotation can begin, not merely hidden behind a half-open route.
        expect(find.byKey(cover), findsNothing);
        return Scaffold(
            body: Center(
                child: TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('返回'),
        )));
      },
      builder: (context, onOpen) {
        open = onOpen;
        return Scaffold(
            body: Column(children: [
          SizedBox.square(
              key: cover, dimension: MediaQuery.sizeOf(context).width - 20),
          TextButton(onPressed: onOpen, child: const Text('沉浸播放')),
        ]));
      },
    )));
    expect(find.byKey(cover), findsOneWidget);
    await tester.tap(find.text('沉浸播放'));
    open(); // Repeated taps cannot open another route during the fade.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 160));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    expect(opened, 1);
    expect(find.byKey(cover, skipOffstage: false), findsNothing);

    tester.view.physicalSize = const Size(844, 390);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byKey(cover, skipOffstage: false), findsNothing);
    await tester.tap(find.text('返回'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    await tester.pump();
    expect(find.byKey(cover), findsNothing);
    tester.view.physicalSize = const Size(390, 844);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // Another metrics update restarts the quiet period (e.g. safe-area change).
    tester.view.physicalSize = const Size(390, 840);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.byKey(cover), findsNothing);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 160));
    expect(find.byKey(cover), findsOneWidget);
    expect(tester.getSize(find.byKey(cover)), const Size(370, 370));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
