import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/music_playback_source.dart';
import '../../service/playback_sources_controller.dart';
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
                backgroundColor: Theme.of(context).colorScheme.surface,
                constraints: const BoxConstraints(maxWidth: 560),
                builder: (_) => _QualitySheet(state: state),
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

class _QualitySheet extends StatelessWidget {
  const _QualitySheet({required this.state});
  final PlaybackSourcesState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .72),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 6, 16),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('当前歌曲音质',
                        style: theme.textTheme.titleLarge?.copyWith(
                            fontSize: 20, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text('${state.sources.length} 种音质可选，切换时保留播放进度',
                        style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant, fontSize: 13)),
                  ]),
            ),
            for (final source in state.sources)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _QualityOption(
                    source: source, selected: source.id == state.selectedId),
              ),
          ],
        ),
      ),
    );
  }
}

class _QualityOption extends StatelessWidget {
  const _QualityOption({required this.source, required this.selected});
  final MusicPlaybackSource source;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final accent = selected ? colors.primary : colors.onSurface;
    final muted =
        theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);
    final format = source.format.trim().toUpperCase();
    final codec = source.codec?.trim().toUpperCase() ?? '';
    final specs = [
      ...source.audioSpecs,
      if (codec.isNotEmpty &&
          codec != format &&
          !(format == 'MP3' && codec == 'MPEG 1 LAYER 3'))
        codec,
    ];
    final radius = BorderRadius.circular(16);
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: (selected ? colors.primary : colors.onSurface)
            .withValues(alpha: selected ? .11 : .04),
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: selected
              ? BorderSide(color: colors.primary.withValues(alpha: .55))
              : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: () => Navigator.pop(context, source.id),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                    child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(source.label,
                        style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600, color: accent)),
                    if (format.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: .09),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(format,
                            style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w700, color: accent)),
                      ),
                  ],
                )),
                if (source.sizeLabel case final size?) ...[
                  const SizedBox(width: 8),
                  Text(size, style: muted),
                ],
                const SizedBox(width: 10),
                Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.circle_outlined,
                    size: 20,
                    color: selected ? colors.primary : colors.outline),
              ]),
              if (specs.isNotEmpty) ...[
                const SizedBox(height: 5),
                Wrap(spacing: 14, runSpacing: 4, children: [
                  for (final spec in specs) Text(spec, style: muted),
                ]),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}
