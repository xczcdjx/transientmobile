import 'dart:math' as math;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../components/music/comControl.dart';
import '../components/music/comPlaySeek.dart';
import '../components/music/quality_selector.dart';
import '../extensions/assetsImage.dart';
import '../service/play_list_controller.dart';
import '../store/index.dart';
import '../styles/app_glass.dart';
import '../utils/NetImage.dart';
import 'steerLyricWidget.dart';

class MusScreen extends ConsumerWidget {
  const MusScreen({super.key, required this.onImageTap, this.onFavorite});
  final VoidCallback onImageTap;
  final ValueChanged<MediaItem>? onFavorite;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final song = ref.watch(musPlayProvider.select((s) => s.curSong));
    final handler = ref.watch(musPlayProvider.notifier).handler;
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      child: Center(
          child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: LayoutBuilder(builder: (context, bounds) {
          final url = song?.artUri?.toString().trim() ?? '';
          final placeholder = Image.asset('logo'.imgStr(), fit: BoxFit.contain);
          final radius = BorderRadius.circular(22);
          final height = math.max(460.0, bounds.maxHeight);
          return SingleChildScrollView(
              child: SizedBox(
                  height: height,
                  child: Column(children: [
                    Expanded(child: LayoutBuilder(builder: (context, space) {
                      final side = math.min(bounds.maxWidth * .82,
                          math.max(0.0, space.maxHeight - 16));
                      return Center(
                          child: GestureDetector(
                        onTap: onImageTap,
                        child: Container(
                          width: side,
                          height: side,
                          decoration: BoxDecoration(
                              borderRadius: radius,
                              boxShadow: const [
                                BoxShadow(
                                    color: Color(0x40000000),
                                    blurRadius: 28,
                                    offset: Offset(0, 12))
                              ]),
                          clipBehavior: Clip.antiAlias,
                          child: url.isEmpty
                              ? placeholder
                              : NetImage(
                                  url: url,
                                  cache: true,
                                  fit: BoxFit.cover,
                                  loadingWidget: (_, __) => placeholder,
                                  errorWidget: (_, __, ___) => placeholder),
                        ),
                      ));
                    })),
                    GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: onImageTap,
                        child: const SteerLyricWidget()),
                    if (song != null)
                      Padding(
                          padding: const EdgeInsets.fromLTRB(22, 8, 18, 6),
                          child: Row(children: [
                            Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  Text(song.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          color: colors.onSurface,
                                          fontSize: 22,
                                          fontWeight: FontWeight.w700)),
                                  const SizedBox(height: 3),
                                  Text(song.artist ?? '',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          color: colors.onSurface
                                              .withValues(alpha: .7),
                                          fontSize: 15)),
                                ])),
                            const SizedBox(width: 8),
                            GlassButton(
                                width: 44,
                                height: 44,
                                icon: const Icon(Icons.favorite_border_rounded),
                                iconSize: 22,
                                label: '我喜欢',
                                iconColor: colors.onSurface,
                                quality: AppGlass.quality,
                                enabled: onFavorite != null,
                                onTap: () => onFavorite?.call(song)),
                            const SizedBox(width: 8),
                            GlassButton(
                                width: 44,
                                height: 44,
                                icon: const Icon(Icons.more_horiz_rounded),
                                iconSize: 23,
                                label: '更多',
                                iconColor: colors.onSurface,
                                quality: AppGlass.quality,
                                onTap: () => _showDetails(context, song)),
                          ])),
                    SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                            activeTrackColor: colors.onSurface,
                            thumbColor: colors.onSurface),
                        child: ComMusSeek(
                            audioHandler: handler,
                            bottomCenter: DecoratedBox(
                                decoration: BoxDecoration(
                                    color:
                                        colors.onSurface.withValues(alpha: .12),
                                    borderRadius: BorderRadius.circular(10)),
                                child: const QualitySelector()))),
                    const SizedBox(height: 8),
                    ComControlBtn(handler,
                        openLyrics: onImageTap,
                        openPlayList: () =>
                            GlobalBottomSheet.show(context: context)),
                  ])));
        }),
      )),
    );
  }

  void _showDetails(BuildContext context, MediaItem song) {
    showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (sheet) => SafeArea(
              child: ListView(shrinkWrap: true, children: [
                ListTile(
                    title: Text(song.title),
                    subtitle: Text([song.artist, song.album]
                        .whereType<String>()
                        .where((s) => s.isNotEmpty)
                        .join(' · '))),
                ListTile(
                    leading: const Icon(Icons.lyrics_outlined),
                    title: const Text('查看完整歌词'),
                    onTap: () {
                      Navigator.pop(sheet);
                      onImageTap();
                    }),
                ListTile(
                    leading: const Icon(Icons.copy_rounded),
                    title: const Text('复制歌曲信息'),
                    onTap: () async {
                      Navigator.pop(sheet);
                      await Clipboard.setData(ClipboardData(
                          text: [song.title, song.artist]
                              .whereType<String>()
                              .join(' - ')));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('已复制歌曲信息')));
                      }
                    }),
              ]),
            ));
  }
}
