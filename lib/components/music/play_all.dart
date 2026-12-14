import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api/index.dart';
import '../../models/music/playlist_detail_entity.dart';
import '../../service/playlist_detail_repository.dart';
import '../../store/index.dart';

Future<void> playPlaylist(
    BuildContext context, WidgetRef ref, PlaylistDetailKind kind,
    {String? id, required int total}) async {
  final url = PlaylistDetailRepository.pathFor(
      PlaylistDetailRequest(kind: kind, id: id));
  await playAllSongs(context, ref, url: url, total: total);
}

Future<void> playAllSongs(BuildContext context, WidgetRef ref,
    {required String url, required int total}) async {
  try {
    await ref.read(musPlayProvider.notifier).playAll(url: url, total: total);
  } catch (error) {
    if (!context.mounted) return;
    final message = error is ApiRequestException ? error.message : '播放全部失败，请重试';
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}
