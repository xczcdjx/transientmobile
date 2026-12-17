import 'package:flutter/material.dart';
import 'package:transientmobile/extensions/customColors.dart';
import '../../extensions/assetsImage.dart';
import '../../utils/NetImage.dart';
import '../../utils/reqUrl.dart';

/// 圆形用户头像。未提供图片或加载失败时显示 fallback，默认使用应用图标。
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    this.url,
    this.size = 40,
    this.fallback,
    this.onTap,
  }) : assert(size != null && size > 0);

  /// 用头像填满父容器，供个人主页的模糊背景使用。
  const UserAvatar.background({super.key, this.url, this.fallback, this.onTap})
      : size = null;

  final String? url;

  /// 圆形头像直径，默认 40 个逻辑像素。
  final double? size;
  final Widget? fallback;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final diameter = size;
    final image =
        replaceSizeUrl(url?.trim(), size: (diameter ?? 480) <= 48 ? 160 : 480);
    final placeholder =
        fallback ?? Icon(Icons.account_circle, color: context.pc, size: 25);
    final content = image == null || image.isEmpty
        ? placeholder
        : NetImage(
            url: image,
            cache: true,
            fit: BoxFit.cover,
            loadingWidget: (_, __) => placeholder,
            errorWidget: (_, __, ___) => placeholder,
          );
    final child = onTap == null
        ? content
        : Stack(fit: StackFit.expand, children: [
            content,
            Material(
              type: MaterialType.transparency,
              child: InkWell(onTap: onTap),
            ),
          ]);
    if (diameter == null) return SizedBox.expand(child: child);
    return SizedBox.square(
      dimension: diameter,
      child: ClipOval(
        child: ColoredBox(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: child,
        ),
      ),
    );
  }
}
