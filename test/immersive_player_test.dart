import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/models/store/music_state.dart';
import 'package:transientmobile/music/immersive_player_screen.dart';
import 'package:transientmobile/service/play_list_controller.dart';
import 'package:transientmobile/store/index.dart';
import 'package:transientmobile/styles/theme_palette.dart';
import 'package:transientmobile/utils/AudioHandler.dart';
import 'package:transientmobile/utils/musFun.dart';

import 'audio_handler_test.dart' show TestPlayer, track;

class TestMusicSlice extends StateNotifier<MusicState> implements MusSlice {
  TestMusicSlice()
      : super(MusicState(
          lyric: '[00:00]让旋律慢下来\n[00:03]让心情自由流动\n[00:06]一首歌的时间\n[00:09]留住此刻的温柔',
          bufferedPosition: const Duration(seconds: 8),
        ));
  @override
  LrcParser? get lrc => LrcParser.from(state.lyric);
  @override
  List<Map<String, dynamic>> get lines => lrc!.lines;
}

void main() {
  test('歌曲 ID 固定映射到已有主题色，队列变化不影响配色', () {
    final used = <Color>{};
    for (var id = 1; id <= 200; id++) {
      final original = songThemePreset('$id');
      songThemePreset('${id + 1}');
      expect(songThemePreset('$id'), same(original));
      expect(songThemePreset('$id-queue-a'), same(original));
      expect(songThemePreset('$id-queue-b'), same(original));
      expect(themePresets, contains(original));
      used.add(original.color);
    }
    expect(used.length, themePresets.length);
    expect(songThemePreset(null), same(songThemePreset(null)));
  });

  for (final size in [
    const Size(844, 390),
    const Size(390, 844),
    const Size(568, 320),
    const Size(1024, 768)
  ]) {
    testWidgets('沉浸播放布局、切歌和退出恢复 ${size.width}x${size.height}', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final platformCalls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        platformCalls.add(call);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));
      final handler = AudioPlayerHandlerImpl(player: TestPlayer());
      final slice = MusPlaySlice(handler);
      await tester.runAsync(
          () => slice.setQueue([track('42'), track('43')], autoPlay: false));
      const preview = ValueKey('immersive-preview');
      await tester.pumpWidget(ProviderScope(
        overrides: [
          musPlayProvider.overrideWith((ref) => slice),
          musProvider.overrideWith((ref) => TestMusicSlice()),
        ],
        child: RepaintBoundary(
          key: preview,
          child: MaterialApp(
              home: Builder(
                  builder: (context) => Scaffold(
                        body: TextButton(
                          onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                  builder: (_) => ImmersivePlayerScreen(
                                      audioHandler: handler))),
                          child: const Text('打开沉浸播放'),
                        ),
                      ))),
        ),
      ));
      await tester.tap(find.text('打开沉浸播放'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Title 42 - Artist 42'), findsOneWidget);
      expect(find.text(songThemePreset('42').name), findsOneWidget);
      expect(
          platformCalls.any((c) =>
              c.method == 'SystemChrome.setPreferredOrientations' &&
              (c.arguments as List)
                  .contains('DeviceOrientation.landscapeLeft')),
          isTrue);

      final previewPath = Platform.environment['IMMERSIVE_PREVIEW_PATH'];
      if (previewPath != null && size == const Size(844, 390)) {
        await tester.runAsync(() async {
          final boundary =
              tester.renderObject<RenderRepaintBoundary>(find.byKey(preview));
          final image = await boundary.toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(previewPath).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }

      await tester.tap(find.byTooltip('播放'));
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
      expect(handler.playbackState.value.playing, isTrue);
      final slider = tester.widget<Slider>(find.byType(Slider));
      slider.onChanged!(5000);
      await tester.pump();
      tester.widget<Slider>(find.byType(Slider)).onChangeEnd!(5000);
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump();
      expect(handler.currentPosition, const Duration(seconds: 5));

      await tester.tap(find.byTooltip('下一首'));
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
      expect(slice.curMedia?.id, '43');
      expect(find.text(songThemePreset('43').name), findsOneWidget);
      await tester.tap(find.byTooltip('上一首'));
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text(songThemePreset('42').name), findsOneWidget);

      await tester.tap(find.byTooltip('播放列表'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(GlobalBottomSheet.isShowing, isTrue);
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(GlobalBottomSheet.isShowing, isFalse);
      expect(find.byType(ImmersivePlayerScreen), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(ImmersivePlayerScreen), findsNothing);
      expect(handler.playbackState.value.playing, isTrue);
      expect(
          platformCalls
              .where((c) => c.method == 'SystemChrome.setPreferredOrientations')
              .last
              .arguments,
          isEmpty);
      expect(
          platformCalls
              .where((c) => c.method == 'SystemChrome.setEnabledSystemUIMode')
              .last
              .arguments,
          'SystemUiMode.edgeToEdge');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(handler.dispose);
      await tester.pump(const Duration(seconds: 1));
    });
  }
}
