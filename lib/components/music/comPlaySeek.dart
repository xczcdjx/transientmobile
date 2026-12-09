import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:transientmobile/store/index.dart';

import '../../hooks/useStore.dart';
import '../../music/common.dart';

import '../../utils/AudioHandler.dart';

class ComMusSeek extends ConsumerWidget {
  final AudioPlayerHandlerImpl audioHandler;
  final Widget? bottomCenter;
  final bool showDuration;
  const ComMusSeek(
      {super.key,
      required this.audioHandler,
      this.bottomCenter,
      this.showDuration = true});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final musStore = useSelector(ref, musProvider, (s) => s);
    final musPStore = useSelector(ref, musPlayProvider, (s) => s);
    final bar = SeekBar(
      key: ValueKey(musPStore.curSong?.id),
      showDuration: showDuration,
      duration: musPStore.curSong?.duration ?? const Duration(seconds: 0),
      position: musStore.position,
      bufferedPosition: musStore.bufferedPosition,
      isBuffering: musStore.isBuffering,
      onChangeEnd: (newPosition) {
        audioHandler.seek(newPosition);
      },
    );
    if (bottomCenter == null) return bar;
    return Stack(
      children: [
        bar,
        Positioned(
          left: 80,
          right: 80,
          bottom: -2,
          child: Center(child: bottomCenter),
        ),
      ],
    );
  }
}
