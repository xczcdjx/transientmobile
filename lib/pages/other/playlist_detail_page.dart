import 'package:flutter/material.dart';
import '../../models/music/playlist_detail_entity.dart';
import '../../models/search_result.dart';
import 'playlist_detail_view.dart';

/// Playlist route entry; request ownership is independent of the shared layout.
class PlaylistDetailPage extends StatelessWidget {
  const PlaylistDetailPage(
      {super.key,
      required this.entry,
      this.saved = false,
      this.onShare,
      this.onComment,
      this.onCollect,
      this.onDownload,
      this.onPlayAll});
  final SearchEntry entry;
  final bool saved;
  final VoidCallback? onShare;
  final VoidCallback? onComment;
  final VoidCallback? onCollect;
  final VoidCallback? onDownload;
  final VoidCallback? onPlayAll;

  @override
  Widget build(BuildContext context) => PlaylistDetailView(
        kind: saved ? PlaylistDetailKind.saved : PlaylistDetailKind.created,
        entry: entry,
        onShare: onShare,
        onComment: onComment,
        onCollect: onCollect,
        onDownload: onDownload,
        onPlayAll: onPlayAll,
      );
}
