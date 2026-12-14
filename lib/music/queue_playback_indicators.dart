import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';

import '../utils/AudioHandler.dart';

/// Listen only inside the current row so position ticks don't rebuild the queue.
class QueueProgress extends StatelessWidget {
  const QueueProgress({super.key, required this.handler, required this.item});

  final AudioPlayerHandlerImpl handler;
  final MediaItem item;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return StreamBuilder<MediaItem?>(
      stream: handler.currentItemStream,
      initialData: handler.mediaItem.value,
      builder: (context, snapshot) {
        final active = snapshot.data;
        final duration =
            (active?.duration ?? item.duration)?.inMilliseconds ?? 0;
        if (active?.id != item.id || duration <= 0) {
          return const SizedBox.shrink();
        }
        return StreamBuilder<Duration>(
          stream: handler.positionStream,
          initialData: handler.currentPosition,
          builder: (context, position) {
            final elapsed = position.data?.inMilliseconds ?? 0;
            return FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: (elapsed / duration).clamp(0.0, 1.0),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [
                    color.withValues(alpha: .08),
                    color.withValues(alpha: .2),
                  ]),
                  /*border: Border(
                      right: BorderSide(color: color.withValues(alpha: .55))
                  ),*/
                ),
              ),
            );
          },
        );
      },
    );
  }
}
