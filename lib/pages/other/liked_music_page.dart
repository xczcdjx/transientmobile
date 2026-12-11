import 'package:flutter/material.dart';
import '../../models/music/playlist_detail_entity.dart';
import 'playlist_detail_view.dart';

/// Separate route entry so liked music can evolve independently of playlists.
class LikedMusicPage extends StatelessWidget {
  const LikedMusicPage(
      {super.key,
      this.onShare,
      this.onComment,
      this.onCollect,
      this.onDownload,
      this.onPlayAll});
  final VoidCallback? onShare;
  final VoidCallback? onComment;
  final VoidCallback? onCollect;
  final VoidCallback? onDownload;
  final VoidCallback? onPlayAll;

  @override
  Widget build(BuildContext context) => PlaylistDetailView(
        kind: PlaylistDetailKind.liked,
        onShare: onShare,
        onComment: onComment,
        onCollect: onCollect,
        onDownload: onDownload,
        onPlayAll: onPlayAll,
      );
}
