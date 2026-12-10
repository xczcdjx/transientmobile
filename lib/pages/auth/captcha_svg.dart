/// Older SVG renderers cannot resolve percentage sizes on captcha backgrounds.
/// Resolve only full-size rectangles against the SVG's explicit dimensions.
String normalizeCaptchaSvg(String svg) {
  final root = RegExp(r'<svg\b[^>]*>').firstMatch(svg)?.group(0);
  if (root == null) return svg;

  String? dimension(String name) {
    final value =
        RegExp('\\b$name="([0-9]+(?:\\.[0-9]+)?)"').firstMatch(root)?.group(1);
    return value != null && double.parse(value) > 0 ? value : null;
  }

  final width = dimension('width');
  final height = dimension('height');
  if (width == null || height == null) return svg;

  return svg.replaceAllMapped(RegExp(r'<rect\b[^>]*>'), (match) {
    return match
        .group(0)!
        .replaceAll('width="100%"', 'width="$width"')
        .replaceAll('height="100%"', 'height="$height"');
  });
}
