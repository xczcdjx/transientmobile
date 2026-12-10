import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../store/index.dart';
import 'media_url.dart';
import 'image_request_headers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

final netImageCacheManagerProvider =
    Provider<BaseCacheManager>((ref) => NetImage._imageCacheManager);

class NetImage extends ConsumerWidget {
  static final CacheManager _imageCacheManager = CacheManager(
    Config(
      'imageCache',
      stalePeriod: const Duration(days: 30),
      maxNrOfCacheObjects: 200,
    ),
  );
  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final bool cache;
  final Widget Function(
    BuildContext context,
    String url,
  )? loadingWidget;
  final Widget Function(
    BuildContext context,
    String url,
    Object error,
  )? errorWidget;

  const NetImage(
      {Key? key,
      required this.url,
      this.width,
      this.height,
      this.fit = BoxFit.contain,
      this.loadingWidget,
      this.errorWidget,
      this.cache = false})
      : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final domain =
        ref.watch(sysConfigProvider.select((config) => config.staticUrl));
    final resolvedUrl = mergeStaticLink(url, domain);
    final headers = imageRequestHeaders(resolvedUrl);
    if (resolvedUrl.isEmpty) return const Icon(Icons.broken_image);
    if (Uri.tryParse(resolvedUrl)?.path.toLowerCase().endsWith('.svg') ==
        true) {
      // SVG 图片（flutter_svg 不自带缓存）
      return SvgPicture.network(
        resolvedUrl,
        headers: headers,
        width: width,
        height: height,
        fit: fit,
        placeholderBuilder: (context) =>
            const Center(child: CircularProgressIndicator()),
      );
    } else {
      // 普通图片：使用 cached_network_image
      if (cache) {
        return CachedNetworkImage(
          imageUrl: resolvedUrl,
          httpHeaders: headers,
          width: width,
          height: height,
          fit: fit,
          cacheManager: ref.watch(netImageCacheManagerProvider),
          // Disk cache hits still decode asynchronously. Do not prolong their
          // placeholder with the package's default fade animations.
          fadeInDuration: Duration.zero,
          fadeOutDuration: Duration.zero,
          placeholder: (context, url) => _DelayedImagePlaceholder(
            key: ValueKey(url),
            builder: (context) =>
                loadingWidget?.call(context, url) ??
                const Center(child: CircularProgressIndicator()),
          ),
          errorWidget: (context, url, error) =>
              errorWidget?.call(context, url, error) ??
              const Icon(Icons.broken_image),
        );
      } else {
        return Image.network(
          resolvedUrl,
          headers: headers,
          width: width,
          height: height,
          fit: fit,
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return loadingWidget?.call(context, url) ??
                const Center(child: CircularProgressIndicator());
          },
          errorBuilder: (context, error, stackTrace) =>
              errorWidget?.call(context, url, error) ??
              const Icon(Icons.broken_image),
        );
      }
    }
  }
}

/// Avoid flashing a spinner while a cached file is being read and decoded.
class _DelayedImagePlaceholder extends StatefulWidget {
  const _DelayedImagePlaceholder({super.key, required this.builder});
  final WidgetBuilder builder;

  @override
  State<_DelayedImagePlaceholder> createState() =>
      _DelayedImagePlaceholderState();
}

class _DelayedImagePlaceholderState extends State<_DelayedImagePlaceholder> {
  Timer? _timer;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 180), () {
      if (mounted) setState(() => _visible = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _visible ? widget.builder(context) : const SizedBox.expand();
}
