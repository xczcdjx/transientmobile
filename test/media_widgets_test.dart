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
import 'package:transientmobile/models/music_playback_source.dart';
import 'playback_sources_test.dart' show lossless;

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
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const high = MusicPlaybackSource(
      id: '1',
      quality: 'high',
      format: 'mp3',
      musUrl: '/mediaMus/a.mp3',
      bitrate: 320000,
      sampleRate: 48000,
      channels: 2,
      size: '13316915',
      codec: 'MPEG 1 Layer 3',
    );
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
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.4)),
          child: child!,
        ),
        home: const Scaffold(body: QualitySelector()),
      ),
    ));
    await tester.tap(find.text('高品质'));
    await tester.pumpAndSettle();
    expect(find.text('当前歌曲音质'), findsOneWidget);
    expect(find.text('FLAC'), findsOneWidget);
    expect(find.text('MP3'), findsOneWidget);
    expect(find.text('MPEG 1 LAYER 3'), findsNothing);
    expect(find.text('12.7 MB'), findsOneWidget);
    expect(find.text('320 kbps'), findsOneWidget);
    expect(find.text('48 kHz'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    await tester.ensureVisible(find.text('无损'));
    await tester.pumpAndSettle();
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
