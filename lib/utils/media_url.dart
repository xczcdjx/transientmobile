/// Media URL rules shared with the web client. External URLs stay unchanged.
String? mergeStaticImgLink(String? link, [String? domain]) {
  if (link == null || link.isEmpty || domain == null || domain.isEmpty) {
    return link;
  }
  final path = link.replaceFirst(RegExp(r'^/static(?=/)'), '');
  return RegExp(
              r'^/(mediaLet|mediaLg|mediaMus|mediaMul|mediaMusHandler)(?=[/?#]|$)')
          .hasMatch(path)
      ? domain.replaceFirst(RegExp(r'/+$'), '') + path
      : link;
}

/// Encode path segments without double-encoding existing %XX sequences.
/// A # inside our media filename is data, while query strings remain intact.
String mergeStaticLink(String link, [String? domain]) {
  final url = mergeStaticImgLink(link, domain)!;
  final media = RegExp(
    r'^((?:https?://[^/?#]+)?(?:/static)?)(/(?:mediaLet|mediaLg|mediaMus|mediaMul|mediaMusHandler)/[^?]*)(\?.*)?$',
  ).firstMatch(url);
  if (media == null) return url;
  final path = media.group(2)!.split('/').map((segment) {
    return segment.splitMapJoin(
      RegExp(r'%[\da-f]{2}', caseSensitive: false),
      onMatch: (match) => match[0]!,
      onNonMatch: Uri.encodeComponent,
    );
  }).join('/');
  return '${media.group(1)}$path${media.group(3) ?? ''}';
}

String concatImgNodeUrl(String html, [String? domain]) {
  if (html.isEmpty || domain == null || domain.isEmpty) return html;
  return html.replaceAllMapped(
    RegExp(r'''(\ssrc\s*=\s*)(["'])(.*?)\2''', caseSensitive: false),
    (match) {
      final path = match[3]!;
      final upload =
          RegExp(r'^/(?:static/)?(mediaLet|mediaLg|mediaMul)(?=[/?#]|$)')
              .hasMatch(path);
      return upload
          ? '${match[1]}${match[2]}${mergeStaticLink(path, domain)}${match[2]}'
          : match[0]!;
    },
  );
}
