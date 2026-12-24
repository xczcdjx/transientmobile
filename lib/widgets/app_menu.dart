import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:transientmobile/extensions/customColors.dart';

import '../utils/formatDate.dart';

class AppMenuItem {
  const AppMenuItem({
    required this.label,
    this.icon,
    this.iconColor,
    this.leading,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  final String label;
  final IconData? icon;
  final Color? iconColor;
  final Widget? leading;
  final Widget? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
}

/// 在根导航器上展示底部操作面板。
Future<void> showAppMenu(
  BuildContext context, {
  required List<AppMenuItem> items,
  String? title,
  String? subtitle,
  Duration? duration,
  Widget? artwork,
  double? maxHeight,
}) async {
  if (items.isEmpty) return;
  final colors = Theme.of(context).colorScheme;
  final dark = colors.brightness == Brightness.dark;
  final foreground = dark ? const Color(0xfff2f2f3) : colors.onSurface;
  final selected = await showModalBottomSheet<AppMenuItem>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    showDragHandle: false,
    isScrollControlled: true,
    constraints: maxHeight == null
        ? null
        : BoxConstraints(maxHeight: maxHeight, maxWidth: 640),
    backgroundColor: dark ? const Color(0xff1c1c20) : colors.surface,
    barrierColor: Colors.black54,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    clipBehavior: Clip.antiAlias,
    builder: (sheet) => SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 9, bottom: 10),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: foreground.withValues(alpha: .18),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.only(bottom: 16),
              children: [
                if (title != null && title.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(26, 12, 24, 17),
                    child: Row(
                      children: [
                        if (artwork != null) ...[
                          SizedBox.square(dimension: 54, child: artwork),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: foreground,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (subtitle != null && subtitle.isNotEmpty) ...[
                                const SizedBox(height: 5),
                                Text(
                                  subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: foreground.withValues(alpha: .55),
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        Text(
                          tranTime(duration!),
                          style: TextStyle(
                            color: colors.onSurfaceVariant.withValues(alpha: 0.7),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(
                    height: 1,
                    thickness: .5,
                    color: foreground.withValues(alpha: .09),
                  ),
                  const SizedBox(height: 8),
                ],
                for (final item in items)
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 22),
                    minTileHeight: item.subtitle == null ? 48 : 70,
                    horizontalTitleGap: 16,
                    minLeadingWidth: 22,
                    textColor: foreground.withValues(
                      alpha: item.onTap == null ? 0.5 : 1,
                    ),
                    iconColor:
                        item.iconColor ??
                        foreground.withValues(
                          alpha: item.onTap == null ? 0.5 : 1,
                        ),
                    leading:
                        item.leading ??
                        (item.icon == null ? null : Icon(item.icon, size: 22)),
                    subtitle: item.subtitle,
                    trailing: item.trailing,
                    title: Text(
                      item.label,
                      maxLines: item.subtitle == null ? null : 1,
                      overflow: item.subtitle == null
                          ? null
                          : TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: item.subtitle == null
                            ? FontWeight.normal
                            : FontWeight.w600,
                      ),
                    ),
                    enabled: item.onTap != null,
                    onTap: item.onTap == null
                        ? null
                        : () => Navigator.pop(sheet, item),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
  if (context.mounted) selected?.onTap?.call();
}

/// 仅在打开自定义右键菜单时临时关闭浏览器菜单。
void Function(PointerDownEvent) menuPointerHandler(
  BuildContext context,
  AsyncCallback onOpen,
) => (event) async {
  if (event.buttons != kSecondaryMouseButton) return;
  final restore = kIsWeb && BrowserContextMenu.enabled;
  if (restore) await BrowserContextMenu.disableContextMenu();
  try {
    if (context.mounted) await onOpen();
  } finally {
    if (restore) await BrowserContextMenu.enableContextMenu();
  }
};
