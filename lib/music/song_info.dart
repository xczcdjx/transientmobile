import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/search_result.dart';
import '../service/search_repository.dart';
import '../utils/formatDate.dart';

class SongInfo extends StatelessWidget {
  const SongInfo({super.key, required this.song});
  final MediaItem song;

  @override
  Widget build(BuildContext context) {
    final ink = Theme.of(context).colorScheme.onSurface;
    final muted = ink.withValues(alpha: .7);
    final subtitle = [song.artist, song.album]
        .whereType<String>()
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toSet()
        .join(' · ');
    return Semantics(
      button: true,
      label: '查看歌曲介绍',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => showModalBottomSheet<void>(
          context: context,
          showDragHandle: true,
          isScrollControlled: true,
          useSafeArea: true,
          builder: (_) => _SongDetails(song: song),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(song.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: ink, fontSize: 22, fontWeight: FontWeight.w700)),
          const SizedBox(height: 3),
          Row(children: [
            Flexible(
                child: Text(subtitle.isEmpty ? '歌曲介绍' : subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: muted, fontSize: 15))),
            const SizedBox(width: 3),
            Icon(Icons.chevron_right_rounded, size: 18, color: muted),
          ]),
        ]),
      ),
    );
  }
}

class _SongDetails extends ConsumerWidget {
  const _SongDetails({required this.song});
  final MediaItem song;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = songDetailsProvider(song.id);
    final result = ref.watch(provider);
    final data = result.valueOrNull ?? const <String, dynamic>{};
    String names(String key) => (data[key] as List? ?? const [])
        .map((item) => searchMap(item)['name'])
        .whereType<String>()
        .where((s) => s.isNotEmpty)
        .join('、');
    final singers = names('singers');
    final album = searchMap(data['album'])['name']?.toString().trim() ?? '';
    final description = data['desc']?.toString().trim() ?? '';
    final fields = {
      '歌手': singers.isNotEmpty ? singers : song.artist,
      '专辑': album.isNotEmpty ? album : song.album,
      '曲风': names('types'),
      if (song.duration != null) '时长': tranTime(song.duration!),
    };
    final theme = Theme.of(context);
    return SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * .75),
          child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
              children: [
                Text(song.title, style: theme.textTheme.titleLarge),
                const SizedBox(height: 16),
                for (final entry in fields.entries)
                  if (entry.value?.trim().isNotEmpty == true)
                    Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                  width: 64,
                                  child: Text(entry.key,
                                      style: TextStyle(
                                          color: theme
                                              .colorScheme.onSurfaceVariant))),
                              Expanded(child: Text(entry.value!)),
                            ])),
                const Divider(height: 28),
                Text('歌曲介绍', style: theme.textTheme.titleMedium),
                const SizedBox(height: 10),
                if (result.isLoading)
                  const LinearProgressIndicator()
                else if (result.hasError)
                  TextButton(
                      onPressed: () => ref.invalidate(provider),
                      child: const Text('介绍加载失败，点击重试'))
                else
                  Text(description.isEmpty ? '暂无歌曲介绍' : description,
                      style:
                          theme.textTheme.bodyMedium?.copyWith(height: 1.65)),
              ]),
        ));
  }
}
