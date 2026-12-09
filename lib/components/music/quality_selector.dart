import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../store/index.dart';

class QualitySelector extends ConsumerWidget {
  const QualitySelector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trackId = ref.watch(musPlayProvider.select((s) => s.curSong?.id));
    final state = ref.watch(playbackSourcesProvider);
    final current = trackId != null && state.musicId == trackId;
    final available = current && state.sources.isNotEmpty;
    final loading = current && state.loading;
    final failed = current && state.error != null;
    final label = loading
        ? '正在加载音质'
        : failed
            ? '音源加载失败，重试'
            : current
                ? state.selected?.label ?? '音质'
                : '音质';
    return TextButton(
      style: TextButton.styleFrom(
        foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
        textStyle: const TextStyle(fontSize: 11, height: 1.2),
        minimumSize: Size.zero,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: loading || (!available && !failed)
          ? null
          : () async {
              if (failed) {
                try {
                  await ref.read(musPlayProvider.notifier).play();
                } catch (_) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('无法获取播放地址，请稍后重试')));
                  }
                }
                return;
              }
              final id = await showModalBottomSheet<String>(
                context: context,
                isScrollControlled: true,
                showDragHandle: true,
                builder: (context) => SafeArea(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                        maxHeight: MediaQuery.sizeOf(context).height * 0.7),
                    child: ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 20),
                      children: [
                        ListTile(
                          title: const Text('当前歌曲音质'),
                          subtitle:
                              Text('${state.sources.length} 种音质可选，切换后继续当前进度'),
                        ),
                        for (final source in state.sources)
                          ListTile(
                            title: Text(source.label),
                            subtitle: source.description.isEmpty
                                ? null
                                : Text(source.description),
                            selected: source.id == state.selectedId,
                            leading: Icon(source.id == state.selectedId
                                ? Icons.radio_button_checked
                                : Icons.radio_button_unchecked),
                            onTap: () => Navigator.pop(context, source.id),
                          ),
                      ],
                    ),
                  ),
                ),
              );
              if (id == null || !context.mounted) return;
              // The queue may have changed while the sheet was open.
              if (ref.read(musPlayProvider).curSong?.id != trackId) return;
              try {
                await ref
                    .read(playbackSourcesProvider.notifier)
                    .select(id, ref.read(musPlayProvider.notifier).handler);
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('切换音质失败，请重试或选择其他音质')));
                }
              }
            },
      child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }
}
