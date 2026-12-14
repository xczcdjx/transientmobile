import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/music/musScreen.dart';
import 'package:transientmobile/store/index.dart';
import 'package:transientmobile/styles/app_glass.dart';
import 'package:transientmobile/utils/AudioHandler.dart';
import 'audio_handler_test.dart' show TestPlayer, track;
import 'package:transientmobile/models/store/music_state.dart';
import 'package:transientmobile/utils/musFun.dart';

class _PreviewMusic extends StateNotifier<MusicState> implements MusSlice {
  _PreviewMusic() : super(MusicState(lyric: '[00:00]让旋律慢下来\n[00:03]让心情自由流动'));
  @override
  LrcParser get lrc => LrcParser.from(state.lyric);
  @override
  List<Map<String, dynamic>> get lines => lrc.lines;
  void setLyrics(String text) => state = MusicState(lyric: text);
}

void main() {
  for (final size in [
    const Size(320, 568),
    const Size(414, 812),
    const Size(568, 320)
  ]) {
    testWidgets('封面页双行歌词和两排控制 $size', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.runAsync(AppGlass.initialize);
      final handler = AudioPlayerHandlerImpl(player: TestPlayer());
      final slice = MusPlaySlice(handler);
      final title = 'Title 42' * 12;
      await tester.runAsync(() => slice.setQueue(
          [track('42').copyWith(title: title), track('43')],
          autoPlay: false));
      final music = _PreviewMusic();

      await tester.pumpWidget(ProviderScope(
          overrides: [
            musPlayProvider.overrideWith((ref) => slice),
            musProvider.overrideWith((ref) => music),
          ],
          child: MaterialApp(
              builder: (context, child) => AppGlass.wrap(child!),
              home: Scaffold(
                appBar: AppBar(toolbarHeight: 50),
                body: MusScreen(onImageTap: () {}),
              ))));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
      expect(find.text('让心情自由流动'), findsOneWidget);
      expect(tester.getCenter(find.text('让心情自由流动')).dy,
          lessThan(tester.getCenter(find.text(title)).dy));
      expect(find.text('让旋律慢下来'), findsOneWidget);
      music.setLyrics('[00:12]第一句');
      await tester.pump();
      expect(find.text('•••'), findsOneWidget);
      expect(find.text('第一句'), findsOneWidget);
      music.setLyrics('');
      await tester.pump();
      expect(find.text('暂无歌词'), findsOneWidget);
      expect(find.text('第一句'), findsNothing);
      final mode = find.byIcon(Icons.repeat_rounded);
      expect(
          tester.getCenter(mode).dy,
          greaterThan(
              tester.getCenter(find.byIcon(Icons.play_arrow_rounded)).dy));
      await tester.ensureVisible(mode);
      await tester.pump();
      expect(find.byIcon(Icons.shuffle_rounded), findsNothing);
      await tester.tap(mode);
      await tester.pump();
      expect(slice.state.isShuffling, isTrue);
      expect(mode, findsNothing);
      await tester.tap(find.byIcon(Icons.shuffle_rounded));
      await tester.pump();
      expect(slice.state.isShuffling, isFalse);
      await tester.tap(find.byIcon(Icons.repeat_one_rounded));
      await tester.pump();
      expect(mode, findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(handler.dispose);
      await tester.pump(const Duration(seconds: 1));
      debugDefaultTargetPlatformOverride = null;
    });
  }
}
