import 'package:flutter/material.dart';

import '../../models/music/playlist_detail_entity.dart';
import '../../models/search_result.dart';
import 'playlist_detail_view.dart';

class MusiclistDetailPage extends StatelessWidget {
  const MusiclistDetailPage({super.key, required this.id, this.title});

  final String id;
  final String? title;

  @override
  Widget build(BuildContext context) => PlaylistDetailView(
    key: ValueKey(id),
    kind: PlaylistDetailKind.saved,
    entry: SearchEntry(id: id, name: title ?? '歌单'),
  );
}
