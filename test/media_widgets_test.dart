import 'package:audio_service/audio_service.dart';
import 'package:transientmobile/components/images/rotatingAlbumCover.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:transientmobile/components/music/quality_selector.dart';
import 'package:transientmobile/models/req/sys_config_entity.dart';
import 'package:transientmobile/service/playback_sources_controller.dart';
import 'package:transientmobile/store/index.dart';
import 'package:transientmobile/utils/AudioHandler.dart';
import 'package:transientmobile/utils/NetImage.dart';
import 'audio_handler_test.dart' show TestPlayer;
import 'playback_sources_test.dart' show high, lossless;

class _Config extends SysConfigSlice {
  _Config(String domain) {
    setDomain(domain);
  }
  void setDomain(String domain) {
    state = SysConfigEntity(staticUrl: domain);
  }
}

void main() {
  testWidgets(
      'wide vinyl cover keeps its dimensions and uses the local fallback',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Center(
          child: RotatingAlbumCover(
        imageUrl: '',
        playing: false,
        size: 280,
        vinyl: true,
        pad: EdgeInsets.zero,
      )),
    ));
    await tester.pumpAndSettle();
    expect(
        find.image(const AssetImage('assets/images/logo.png')), findsOneWidget);
    expect(
        tester.getSize(find.byType(RotatingAlbumCover)), const Size(280, 280));
    expect(tester.takeException(), isNull);
  });

  testWidgets('rotating cover stays circular in a short mini-player slot',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Center(
        child: SizedBox(
          width: 55,
          height: 45,
          child: RotatingAlbumCover(
              imageUrl: '', playing: true, size: 55, pad: EdgeInsets.all(3.5)),
        ),
      ),
    ));
    final initial = tester.getSize(find.byType(RotationTransition));
    expect(initial.width, initial.height);
    expect(initial.height, lessThanOrEqualTo(45));
    await tester.pump(const Duration(seconds: 3));
    expect(tester.getSize(find.byType(RotationTransition)), initial);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'images react to the static domain without altering external links',
      (tester) async {
    final config = _Config('https://cdn.example.com/static');
    final container = ProviderContainer(overrides: [
      sysConfigProvider.overrideWith((ref) => config),
    ]);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(
          home: Column(children: [
        NetImage(url: '/static/mediaLg/cover#1.png'),
        NetImage(url: 'https://other.example.com/cover.png'),
      ])),
    ));
    List<String> urls() => tester
        .widgetList<Image>(find.byType(Image))
        .map((image) => (image.image as NetworkImage).url)
        .toList();
    expect(urls(), [
      'https://cdn.example.com/static/mediaLg/cover%231.png',
      'https://other.example.com/cover.png',
    ]);
    config.setDomain('https://second.example.com');
    await tester.pump();
    expect(urls().first, 'https://second.example.com/mediaLg/cover%231.png');
    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
  });

  testWidgets('quality sheet shows formats and changes quality while paused',
      (tester) async {
    final handler = AudioPlayerHandlerImpl(player: TestPlayer());
    final slice = MusPlaySlice(handler);
    await slice
        .setQueue([const MediaItem(id: '1', title: 'Song')], autoPlay: false);
    handler.resolveCurrentItem = () => slice.curMedia;
    final sources = PlaybackSourcesController(
      loadSources: (_, __) async => [high, lossless],
      staticDomain: () => 'https://cdn.example.com',
      readQuality: () => null,
      saveQuality: (_) async {},
    );
    sources.setTrack('1');
    await tester.runAsync(() => sources.resolve(slice.curMedia!));
    final container = ProviderContainer(overrides: [
      musPlayProvider.overrideWith((ref) => slice),
      playbackSourcesProvider.overrideWith((ref) => sources),
    ]);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: Scaffold(body: QualitySelector())),
    ));
    await tester.tap(find.text('高品质'));
    await tester.pumpAndSettle();
    expect(find.text('当前歌曲音质'), findsOneWidget);
    expect(find.text('FLAC'), findsOneWidget);
    await tester.tap(find.text('无损'));
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pumpAndSettle();
    expect(sources.state.selectedId, '2');
    expect(handler.playbackState.value.playing, isFalse);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
    await tester.runAsync(handler.dispose);
  });
}
