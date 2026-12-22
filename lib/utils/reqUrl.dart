// 本地播放记录中的 URI 可能已将花括号转义。
final _imageSize = RegExp(r'\{size\}|%7Bsize%7D', caseSensitive: false);

String? replaceSizeUrl(String? url, {int size = 480}) =>
    url?.replaceAll(_imageSize, size.toString());

extension CoverUrl on String? {
  String coverUrl({int size = 480}) =>
      replaceSizeUrl(this?.trim(), size: size) ?? '';
}

/// 类似 TS: scaleSizeUrlEmpty
/// 如果包含 /mediaLet | /mediaLg | /mediaMus | /mediaMul/ 直接加 ?size
/// 否则走 replaceSizeUrl
String? scaleSizeUrlEmpty(String? url, {int? size}) {
  if (url == null || url.isEmpty) return url;

  url = replaceSizeUrl(url, size: size ?? 480)!;
  final regex = RegExp(r'/media(?:Let|Lg|Mus|Mul)/');

  if (regex.hasMatch(url)) {
    if (size != null) {
      return '$url?size=${size}x$size';
    }
    return url;
  }

  return url;
}
