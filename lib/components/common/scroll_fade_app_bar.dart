import 'package:flutter/material.dart';

/// 与页面滚动视图共用 controller。默认按滚动距离渐显，也可绑定正文中的 anchorKey。
/// 普通页面配合 Scaffold.extendBodyBehindAppBar，sliver 模式放在 slivers 首位。
class ScrollFadeAppBar extends StatefulWidget implements PreferredSizeWidget {
  const ScrollFadeAppBar({
    super.key,
    required this.controller,
    this.title,
    required this.backgroundColor,
    this.toolbarHeight = kToolbarHeight,
    this.leading,
    this.actions,
    this.afterLeading,
    this.afterTitle,
    this.afterActions,
    this.automaticallyImplyLeading = true,
    this.sliver = false,
    this.anchorKey,
    this.afterAnchor = false,
    this.startOffset = 0,
    this.fadeDistance,
    this.leadingWidth,
  })  : assert(toolbarHeight >= 0),
        assert(fadeDistance == null || fadeDistance > 0),
        assert(!afterAnchor || anchorKey != null);

  final ScrollController controller;

  /// 初始标题，未设置 afterTitle 时保持显示。
  final Widget? title;

  /// 滚动后替换初始标题。仅设置 afterTitle 时随背景渐显。
  final Widget? afterTitle;
  final Color backgroundColor;

  /// 工具栏高度，不包含系统状态栏或桌面窗口拖动区域。
  final double toolbarHeight;
  final Widget? leading;
  final List<Widget>? actions;

  /// 标题完全显示时替换左侧内容，未传时保留原来的 leading。
  final Widget? afterLeading;

  /// 标题完全显示时替换整个右侧区域，多个按钮可用最小宽度的 Row。
  final Widget? afterActions;

  final bool automaticallyImplyLeading;
  final bool sliver;
  final GlobalKey? anchorKey;

  /// 为 true 时等锚点完全滑过顶栏后才开始渐显。
  final bool afterAnchor;
  // 开始渐显的滚动距离
  final double startOffset;
  // 从透明到完全显示所需的滚动距离
  final double? fadeDistance;
  final double? leadingWidth;

  @override
  Size get preferredSize => Size.fromHeight(toolbarHeight);

  @override
  State<ScrollFadeAppBar> createState() => _ScrollFadeAppBarState();
}

class _ScrollFadeAppBarState extends State<ScrollFadeAppBar> {
  final _barKey = GlobalKey();
  final _opacity = ValueNotifier<double>(0);
  bool _scheduled = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_scheduleUpdate);
  }

  @override
  void didUpdateWidget(ScrollFadeAppBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_scheduleUpdate);
      widget.controller.addListener(_scheduleUpdate);
    }
  }

  void _scheduleUpdate() {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted || !widget.controller.hasClients) return;
      var distance = widget.fadeDistance ?? kToolbarHeight;
      var offset = widget.controller.offset;
      if (widget.anchorKey != null) {
        final anchor = widget.anchorKey!.currentContext?.findRenderObject();
        final bar = _barKey.currentContext?.findRenderObject();
        if (anchor is! RenderBox ||
            bar is! RenderBox ||
            !anchor.hasSize ||
            !bar.hasSize ||
            anchor.size.height == 0) {
          return;
        }
        final edge = widget.afterAnchor ? anchor.size.height : 0.0;
        offset = bar.localToGlobal(Offset(0, bar.size.height)).dy -
            anchor.localToGlobal(Offset(0, edge)).dy;
        if (!widget.afterAnchor && widget.fadeDistance == null) {
          distance = anchor.size.height;
        }
      }
      final wasVisible = _opacity.value == 1;
      _opacity.value =
          ((offset - widget.startOffset) / distance).clamp(0.0, 1.0);
      // 只在跨过切换点时重建顶栏，滚动过程中仍只更新标题和背景。
      if (wasVisible != (_opacity.value == 1) &&
          (widget.afterLeading != null ||
              widget.afterActions != null ||
              (widget.title != null && widget.afterTitle != null))) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_scheduleUpdate);
    _opacity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _scheduleUpdate();
    final background = SizedBox.expand(
      key: _barKey,
      child: ValueListenableBuilder<double>(
        valueListenable: _opacity,
        builder: (_, value, __) => ColoredBox(
          key: const ValueKey('scroll-title-background'),
          color: widget.backgroundColor.withValues(alpha: value),
        ),
      ),
    );
    final visible = _opacity.value == 1;
    final title = widget.title == null && widget.afterTitle != null
        ? ValueListenableBuilder<double>(
            valueListenable: _opacity,
            child: widget.afterTitle,
            builder: (_, value, child) => Opacity(
              key: const ValueKey('scroll-title-opacity'),
              opacity: value,
              child: value == 0 ? const SizedBox.shrink() : child,
            ),
          )
        : visible
            ? widget.afterTitle ?? widget.title
            : widget.title;
    final leading =
        visible ? widget.afterLeading ?? widget.leading : widget.leading;
    final actions = visible && widget.afterActions != null
        ? [widget.afterActions!]
        : widget.actions;
    if (widget.sliver) {
      return SliverAppBar(
        toolbarHeight: widget.toolbarHeight,
        pinned: true,
        leadingWidth: widget.leadingWidth,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        automaticallyImplyLeading: widget.automaticallyImplyLeading,
        leading: leading,
        actions: actions,
        flexibleSpace: background,
        title: title,
      );
    }
    return AppBar(
      toolbarHeight: widget.toolbarHeight,
      backgroundColor: Colors.transparent,
      leadingWidth: widget.leadingWidth,
      scrolledUnderElevation: 0,
      centerTitle: true,
      automaticallyImplyLeading: widget.automaticallyImplyLeading,
      leading: leading,
      actions: actions,
      flexibleSpace: background,
      title: title,
    );
  }
}
