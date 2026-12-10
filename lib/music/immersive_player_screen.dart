import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../components/music/comControl.dart';
import '../components/music/comPlaySeek.dart';
import '../service/audioHandlerService.dart';
import '../service/play_list_controller.dart';
import '../store/index.dart';
import '../styles/custom.dart';
import '../styles/theme.dart';
import '../styles/theme_palette.dart';
import '../utils/AudioHandler.dart';
import '../utils/NetImage.dart';
import '../utils/app_log.dart';
import 'newlyricScreen.dart';

/// A separate display route; playback and lyrics keep their existing owners.
class ImmersivePlayerScreen extends ConsumerStatefulWidget {
  const ImmersivePlayerScreen({super.key, this.audioHandler});

  final AudioPlayerHandlerImpl? audioHandler;

  @override
  ConsumerState<ImmersivePlayerScreen> createState() =>
      _ImmersivePlayerScreenState();
}

class _ImmersivePlayerScreenState extends ConsumerState<ImmersivePlayerScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(_displayMode(true));
  }

  Future<void> _displayMode(bool immersive) async {
    try {
      await Future.wait([
        SystemChrome.setPreferredOrientations(immersive
            ? [
                DeviceOrientation.landscapeLeft,
                DeviceOrientation.landscapeRight
              ]
            : []),
        SystemChrome.setEnabledSystemUIMode(
            immersive ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge),
      ]);
    } on PlatformException catch (error, stack) {
      // Some tablets/windows do not allow orientation locking. The layout below
      // also rotates within a portrait viewport, so the player remains usable.
      AppLog.warning('沉浸播放屏幕模式切换失败', error, stack);
    }
  }

  @override
  void dispose() {
    unawaited(_displayMode(false));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final song = ref.watch(musPlayProvider.select((s) => s.curSong));
    final preset = songThemePreset(song?.id);
    final ink = Color.lerp(preset.color, Colors.white, 0.25)!;
    final background = Color.lerp(const Color(0xFF101012), preset.color, 0.14)!;
    final base = buildAppTheme(Brightness.dark, ink);
    final theme = base.copyWith(
      colorScheme: base.colorScheme.copyWith(
          primary: ink,
          onPrimary: background,
          surface: background,
          onSurface: ink),
      scaffoldBackgroundColor: background,
      textTheme: base.textTheme.apply(bodyColor: ink, displayColor: ink),
      iconTheme: IconThemeData(color: ink),
      extensions: [
        base.extension<CustomColors>()!.copyWith(
            bg: background, fc: ink, pc: ink, musicStickBg: background)
      ],
    );
    final handler = widget.audioHandler ?? AudioHandlerService.instance.handler;
    return Theme(
      data: theme,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: background),
        child: Scaffold(
          body: SafeArea(
            child: LayoutBuilder(builder: (context, viewport) {
              final rotated = viewport.maxHeight > viewport.maxWidth;
              // Keep a landscape composition even when the OS ignores rotation.
              return RotatedBox(
                quarterTurns: rotated ? 1 : 0,
                child: MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    size: rotated
                        ? Size(viewport.maxHeight, viewport.maxWidth)
                        : Size(viewport.maxWidth, viewport.maxHeight),
                    padding: EdgeInsets.zero,
                    viewPadding: EdgeInsets.zero,
                  ),
                  child: _ImmersiveStage(audioHandler: handler),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class _ImmersiveStage extends ConsumerWidget {
  const _ImmersiveStage({required this.audioHandler});
  final AudioPlayerHandlerImpl audioHandler;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final song = ref.watch(musPlayProvider.select((s) => s.curSong));
    final preset = songThemePreset(song?.id);
    final ink = Theme.of(context).colorScheme.primary;
    final cover = song?.artUri?.toString().trim() ?? '';
    return LayoutBuilder(builder: (context, constraints) {
      final compact = constraints.maxHeight < 420;
      final fontSize = (constraints.maxHeight * 0.064).clamp(18.0, 34.0);
      final placeholder = ColoredBox(
        color: ink.withValues(alpha: 0.06),
        child: Center(
            child: Icon(Icons.music_note_rounded,
                color: ink.withValues(alpha: 0.4), size: 64)),
      );
      final topInset = constraints.maxHeight * 0.11;
      final sideInset = constraints.maxWidth * 0.085;
      return Stack(
        children: [
          Positioned.fill(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1600),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                      sideInset, topInset, sideInset, topInset),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 43,
                        child: LayoutBuilder(builder: (context, space) {
                          final size =
                              math.min(space.maxWidth, space.maxHeight);
                          return Align(
                            alignment: Alignment.topCenter,
                            child: SizedBox.square(
                              dimension: size,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: cover.isEmpty
                                    ? placeholder
                                    : NetImage(
                                        url: cover,
                                        cache: true,
                                        fit: BoxFit.cover,
                                        loadingWidget: (_, __) => placeholder,
                                        errorWidget: (_, __, ___) =>
                                            placeholder,
                                      ),
                              ),
                            ),
                          );
                        }),
                      ),
                      SizedBox(width: constraints.maxWidth * 0.045),
                      Expanded(
                        flex: 57,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              song == null
                                  ? '等待一首好音乐'
                                  : [
                                      song.title,
                                      if (song.artist?.trim().isNotEmpty ==
                                          true)
                                        song.artist!
                                    ].join(' - '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: fontSize,
                                  fontWeight: FontWeight.w500),
                            ),
                            SizedBox(height: compact ? 4 : 16),
                            Expanded(
                                child: NewLyricScreen(
                              audioHandler: audioHandler,
                              immersive: true,
                              defaultSize: fontSize,
                              defaultExtSize: fontSize * 0.7,
                              lineGap: compact ? 18 : 28,
                            )),
                            ComMusSeek(audioHandler: audioHandler),
                            SizedBox(height: compact ? 2 : 12),
                            ComControlBtn(audioHandler,
                                immersive: true,
                                compact: compact,
                                openPlayList: () =>
                                    GlobalBottomSheet.show(context: context)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: math.max(4, sideInset - 52),
            top: topInset - 20,
            child: IconButton(
              tooltip: '退出沉浸播放',
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          Positioned(
            top: 10,
            right: 24,
            child: Text(preset.name,
                style:
                    TextStyle(fontSize: 11, color: ink.withValues(alpha: 0.5))),
          ),
        ],
      );
    });
  }
}
