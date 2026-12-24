import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/components/music/song_actions.dart';
import 'package:transientmobile/store/index.dart';
import 'package:transientmobile/utils/AudioHandler.dart';
import 'audio_handler_test.dart' show TestPlayer, track;

void main() {
  testWidgets('root menu survives row disposal and ignores concurrent opens', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    final handler = AudioPlayerHandlerImpl(player: TestPlayer());
    final player = MusPlaySlice(handler);
    final visible = ValueNotifier(true);
    addTearDown(visible.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [musPlayProvider.overrideWith((_) => player)],
        child: MaterialApp(
          navigatorKey: navigator,
          builder: (_, child) =>
              SongMenuHost(navigatorKey: navigator, child: child!),
          home: Scaffold(
            body: ValueListenableBuilder(
              valueListenable: visible,
              builder: (context, show, _) => show
                  ? TextButton(
                      onPressed: () {
                        final menu = SongMenu.of(context);
                        menu.open(track('a'));
                        menu.open(track('b'));
                        visible.value = false;
                      },
                      child: const Text('更多'),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('更多'));
    await tester.pumpAndSettle();
    expect(find.text('更多'), findsNothing);
    expect(find.byType(SongMenuHost), findsOneWidget);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Title a'), findsOneWidget);
    await tester.tap(find.text('加入播放队列'));
    await tester.pumpAndSettle();
    expect(player.curMedia?.id, 'a');
    expect(find.byType(BottomSheet), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() => handler.dispose());
  });
}
