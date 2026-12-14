import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/store/mus_play_state.dart';
import '../../store/index.dart';

/// Defaults to the queue icon. Player controls can supply their own button style.
class PlayModeButton extends ConsumerWidget {
  const PlayModeButton({super.key, this.builder});

  final Widget Function(PlayMode mode, VoidCallback onPressed)? builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(musPlayProvider.select((s) => s.mode));
    void cycle() => ref.read(musPlayProvider.notifier).cycleMode();

    return builder?.call(mode, cycle) ??
        IconButton(
          tooltip: '切换播放模式（当前：${mode.label}）',
          onPressed: cycle,
          icon: Icon(mode.icon,
              size: 22, color: Theme.of(context).colorScheme.primary),
        );
  }
}
