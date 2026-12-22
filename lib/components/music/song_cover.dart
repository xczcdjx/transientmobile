import 'package:flutter/material.dart';
import 'package:transientmobile/extensions/assetsImage.dart';

import '../../utils/NetImage.dart';
import '../../utils/reqUrl.dart';
import 'playing_bars.dart';

/// Keep both axes equal even when a compact ListTile caps the leading height.
class SongCover extends StatelessWidget {
  const SongCover({
    super.key,
    required this.url,
    required this.playing,
    this.paused = false,
  });

  final String? url;
  final bool playing;
  final bool paused;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final image = url.coverUrl(size: 150);
    final fallback = Image.asset('logo'.imgStr(), fit: BoxFit.cover);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 48, maxHeight: 48),
      child: AspectRatio(
        aspectRatio: 1,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: ColoredBox(
            color: colors.surfaceContainerHighest,
            child: Stack(fit: StackFit.expand, children: [
              if (image.isNotEmpty)
                NetImage(
                  url: image,
                  cache: true,
                  fit: BoxFit.cover,
                  loadingWidget: (_, __) => fallback,
                  errorWidget: (_, __, ___) => fallback,
                )
              else
                fallback,
              if (playing || paused)
                ColoredBox(
                  color: const Color(0x80000000),
                  child: Center(
                      child: playing
                          ? const PlayingBars(color: Colors.white)
                          : const Icon(Icons.pause_rounded,
                              color: Colors.white, size: 22)),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}
