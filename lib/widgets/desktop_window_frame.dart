import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';
import '../service/desktop_window.dart';

/// Shared window chrome above every route, including dialogs and player pages.
class DesktopWindowFrame extends StatefulWidget {
  const DesktopWindowFrame({super.key, required this.child});
  final Widget child;

  @override
  State<DesktopWindowFrame> createState() => _DesktopWindowFrameState();
}

class _DesktopWindowFrameState extends State<DesktopWindowFrame>
    with WindowListener {
  static const _dragHeight = 32.0;
  bool _fullScreen = false;

  @override
  void initState() {
    super.initState();
    if (hasDesktopWindow) windowManager.addListener(this);
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  @override
  void onWindowEnterFullScreen() => setState(() => _fullScreen = true);

  @override
  void onWindowLeaveFullScreen() => setState(() => _fullScreen = false);

  @override
  Widget build(BuildContext context) {
    if (!hasDesktopWindow) return widget.child;
    final macOS = defaultTargetPlatform == TargetPlatform.macOS;
    final media = MediaQuery.of(context);
    final top = _fullScreen ? 0.0 : _dragHeight;
    final frame = Stack(fit: StackFit.expand, children: [
      // Keep page backgrounds edge-to-edge while SafeArea/AppBar leave space
      // for dragging. Route overlays inherit the same protected top inset.
      MediaQuery(
        data: media.copyWith(
          padding: media.padding.copyWith(top: media.padding.top + top),
          viewPadding:
              media.viewPadding.copyWith(top: media.viewPadding.top + top),
        ),
        child: widget.child,
      ),
      if (!_fullScreen)
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: _dragHeight,
          child: macOS
              ? const Padding(
                  padding: EdgeInsets.only(left: 80), // Native traffic lights.
                  child: DragToMoveArea(
                    child: SizedBox.expand(key: ValueKey('desktop-drag-area')),
                  ),
                )
              : WindowCaption(
                  backgroundColor: Colors.transparent,
                  brightness: Theme.of(context).brightness,
                ),
        ),
    ]);
    // Frameless Linux needs resize handles; Windows retains its side/bottom
    // native borders and uses the package's top resize handles.
    return macOS ? frame : VirtualWindowFrame(child: frame);
  }
}
