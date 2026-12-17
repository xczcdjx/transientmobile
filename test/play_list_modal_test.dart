import 'package:transientmobile/components/music/playing_bars.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/service/play_list_controller.dart';
import 'package:transientmobile/music/playMainList.dart';
import 'package:transientmobile/components/music/song_cover.dart';
import 'package:transientmobile/models/store/mus_play_state.dart';
import 'package:transientmobile/music/queue_playback_indicators.dart';
import 'package:transientmobile/service/mus_player_controller.dart';
import 'package:transientmobile/store/index.dart';
import 'package:transientmobile/utils/AudioHandler.dart';
import 'audio_handler_test.dart' show TestPlayer, track;

void main() {
  testWidgets('queue previews individual drags until reset or commit',
      (tester) async {
    tester.view.physicalSize = const Size(320, 540);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final player = TestPlayer();
    final handler = AudioPlayerHandlerImpl(player: player);
    final slice = MusPlaySlice(handler);
    await slice.setQueue([track('a'), track('b'), track('c')],
        startIndex: 1, autoPlay: false);
    await tester.pumpWidget(ProviderScope(
      overrides: [musPlayProvider.overrideWith((ref) => slice)],
      child: const MaterialApp(home: Scaffold(body: PlayMainList())),
    ));
    await tester.pumpAndSettle();
    Future<void> drag(int index, int rows) async {
      final title = find.textContaining('Title ').at(index);
      final gesture = await tester.startGesture(tester.getCenter(title));
      await tester.pump(const Duration(milliseconds: 600));
      for (var i = 0; i < 8; i++) {
        await gesture.moveBy(Offset(0, rows * 62.0 / 8));
        await tester.pump(const Duration(milliseconds: 40));
      }
      await gesture.up();
      await tester.pumpAndSettle();
    }

    String visibleOrder() => tester
        .widgetList<Text>(find.textContaining('Title '))
        .map((t) => t.data!.split(' ').last)
        .join();
    String savedOrder() => slice.state.playList.map((t) => t.id).join();
    expect(find.byTooltip('更多'), findsNWidgets(3));
    await tester.drag(find.text('Title b'), const Offset(0, -62));
    await tester.pumpAndSettle();
    expect(find.text('完成'), findsNothing);
    await drag(1, -1);
    expect(visibleOrder(), 'bac');
    expect(savedOrder(), 'abc');
    await tester.tap(find.text('重置'));
    await tester.pumpAndSettle();
    expect(visibleOrder(), 'abc');
    await drag(0, 2);
    expect(visibleOrder(), 'bca');
    await drag(1, -1);
    expect(visibleOrder(), 'cba');
    expect(savedOrder(), 'abc');
    await tester.tap(find.text('完成'));
    await tester.pumpAndSettle();
    expect(savedOrder(), 'cba');
    expect(find.text('重置'), findsNothing);
    expect(slice.state.curSong?.id, 'b');
    expect(player.urls, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(handler.dispose);
  });

  testWidgets('long queue can return to top and locate the paused song',
      (tester) async {
    tester.view.physicalSize = const Size(320, 540);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final handler = AudioPlayerHandlerImpl(player: TestPlayer());
    final slice = MusPlaySlice(handler);
    final songs = List.generate(50, (index) => track('$index'));
    await slice.setQueue(songs, startIndex: 28, autoPlay: false);
    await tester.pumpWidget(ProviderScope(
      overrides: [musPlayProvider.overrideWith((ref) => slice)],
      child: const MaterialApp(home: Scaffold(body: PlayMainList())),
    ));
    await tester.pumpAndSettle();
    final list = find.byType(ReorderableListView);
    final controller =
        tester.widget<ReorderableListView>(list).scrollController!;
    final top = find.byTooltip('回到顶部');
    final locate = find.byTooltip('定位当前歌曲');
    expect(find.text('Title 28').hitTestable(), findsOneWidget);
    await tester.tap(top);
    await tester.pumpAndSettle();
    expect(controller.offset, 0);
    expect(find.text('Title 0').hitTestable(), findsOneWidget);
    await tester.tap(locate);
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.byType(QueueProgress)).dy,
        closeTo(tester.getCenter(list).dy, 2));
    expect(slice.state.curIndex, 28);
    expect(slice.state.isPlaying, isFalse);
    await slice.setQueue(songs, startIndex: 49, autoPlay: false);
    await tester.pumpAndSettle();
    await tester.tap(locate);
    await tester.pumpAndSettle();
    expect(controller.offset, controller.position.maxScrollExtent);
    expect(find.text('Title 49').hitTestable(), findsOneWidget);
    await slice.setQueue([songs.first], autoPlay: false);
    await tester.pumpAndSettle();
    expect(top, findsNothing);
    expect(locate, findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(handler.dispose);
  });

  testWidgets('current row follows position, pause, duration and track changes',
      (tester) async {
    final player = TestPlayer();
    final handler = AudioPlayerHandlerImpl(player: player);
    final slice = MusPlaySlice(handler);
    await slice.setQueue([track('a')]);
    slice.insertAt(1, track('b'));
    await tester.pumpWidget(ProviderScope(
      overrides: [musPlayProvider.overrideWith((ref) => slice)],
      child: const MaterialApp(home: Scaffold(body: PlayMainList())),
    ));
    await tester.pump();
    expect(find.byType(PlayingBars), findsOneWidget);
    expect(find.byType(QueueProgress), findsOneWidget);
    double progress() => tester
        .widget<FractionallySizedBox>(find.descendant(
          of: find.byType(QueueProgress),
          matching: find.byType(FractionallySizedBox),
        ))
        .widthFactor!;
    Future<void> tick() async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }

    player.positions.add(const Duration(seconds: 5));
    await tick();
    expect(progress(), .5);
    final covers = find.byType(SongCover);
    expect(
        tester.getTopLeft(covers.last).dy - tester.getTopLeft(covers.first).dy,
        62);
    for (final mode in [PlayMode.random, PlayMode.single, PlayMode.sequence]) {
      final currentMode = slice.state.mode;

      await tester.tap(find.byIcon(currentMode.icon));
      await tick();
      expect(slice.state.mode, mode);
      final subtitle = find.text('2 首歌曲 · ${mode.label}');
      expect(tester.getTopLeft(subtitle).dy,
          greaterThan(tester.getBottomLeft(find.text('播放列表')).dy));
      expect(find.byIcon(mode.icon), findsOneWidget);
      expect(slice.state.curSong?.id, 'a');
      expect(slice.state.isPlaying, isTrue);
      expect(progress(), .5);
      expect(player.urls, hasLength(1));
    }
    player.durations.add(const Duration(seconds: 20));
    await tick();
    expect(progress(), .25);
    await tester.tap(find.text('Title a'));
    await tester.pumpAndSettle();
    expect(find.byType(PlayingBars), findsNothing);
    expect(find.byIcon(Icons.pause_rounded), findsOneWidget);
    expect(progress(), .25);
    await handler.seek(const Duration(seconds: 16));
    await tick();
    expect(progress(), .8);
    await tester.tap(find.text('Title a'));
    await tick();
    expect(player.resumes, 1);
    expect(player.urls, hasLength(1));
    expect(progress(), .8);
    await tester.tap(find.text('Title b'));
    await tick();
    expect(find.byType(PlayingBars), findsOneWidget);
    expect(
        tester.widget<QueueProgress>(find.byType(QueueProgress)).item.id, 'b');
    expect(progress(), 0);
    await tester.tap(find.text('Title b'));
    await tester.pumpAndSettle();
    expect(slice.state.isPlaying, isFalse);
    expect(player.urls, hasLength(2));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(handler.dispose);
  });

  testWidgets('back closes queue before underlying player overlay',
      (tester) async {
    late BuildContext pageContext;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) {
      pageContext = context;
      return const Scaffold(body: Text('underlying page'));
    })));
    final player = PlayerModalRoute(
        child: Builder(
            builder: (context) => Material(
                child: Center(
                    child: TextButton(
                        child: const Text('open queue'),
                        onPressed: () => GlobalBottomSheet.show(
                            context: context,
                            child: Builder(
                                builder: (context) => Center(
                                        child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                          const Text('queue contents'),
                                          TextButton(
                                              onPressed: () => GlobalBottomSheet
                                                  .confirmClear(context),
                                              child: const Text('ask clear')),
                                        ])))))))));
    Navigator.of(pageContext).push(player);
    await tester.pumpAndSettle();
    await tester.tap(find.text('open queue'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // The sheet must already paint above the player during entry, not jump
    // above it only after the transition completes.
    expect(find.text('queue contents').hitTestable(), findsOneWidget);
    await tester.pumpAndSettle();
    expect(GlobalBottomSheet.isShowing, isTrue);
    expect(find.text('queue contents').hitTestable(), findsOneWidget);
    await tester.tap(find.text('ask clear'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('清空播放列表？').hitTestable(), findsOneWidget);
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(GlobalBottomSheet.isShowing, isTrue);
    expect(find.text('queue contents').hitTestable(), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(GlobalBottomSheet.isShowing, isFalse);
    expect(player.isCurrent, isTrue);
    expect(find.text('open queue').hitTestable(), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(player.isActive, isFalse);
  });

  testWidgets('queue supports removal, empty state and close action',
      (tester) async {
    final handler = AudioPlayerHandlerImpl(player: TestPlayer());
    final slice = MusPlaySlice(handler);
    tester.view.physicalSize = const Size(320, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await slice.setQueue([track('a')], autoPlay: false);
    await tester.pumpWidget(ProviderScope(
        overrides: [musPlayProvider.overrideWith((ref) => slice)],
        child: MaterialApp(
            home: Builder(
                builder: (context) => Scaffold(
                    body: TextButton(
                        onPressed: () =>
                            GlobalBottomSheet.show(context: context),
                        child: const Text('open queue')))))));
    await tester.tap(find.text('open queue'));
    await tester.pumpAndSettle();
    expect(find.text('1 首歌曲 · 顺序播放'), findsOneWidget);
    await tester.tap(find.text('全部清除'));
    await tester.pumpAndSettle();
    expect(find.text('清空播放列表？'), findsOneWidget);
    expect(slice.state.playList.length, 1);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(GlobalBottomSheet.isShowing, isTrue);
    expect(slice.state.playList.length, 1);
    await tester.tap(find.text('全部清除'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(slice.state.playList.length, 1);
    await tester.tap(find.byTooltip('移除 Title a'));
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pumpAndSettle();
    expect(find.text('播放列表为空'), findsOneWidget);
    expect(find.text('0 首歌曲 · 顺序播放'), findsOneWidget);
    await slice.setQueue([track('a'), track('b')]);
    // The playing indicator continuously animates while the queue is open.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('全部清除'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('确认清空'));
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pumpAndSettle();
    expect(slice.state.playList, isEmpty);
    expect(handler.playbackState.value.playing, isFalse);
    expect(find.text('播放列表为空'), findsOneWidget);
    await tester.tap(find.byTooltip('关闭播放列表'));
    await tester.pumpAndSettle();
    expect(GlobalBottomSheet.isShowing, isFalse);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(handler.dispose);
  });
}
