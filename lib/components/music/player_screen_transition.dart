import 'dart:async';

import 'package:flutter/material.dart';

/// Hide the portrait player before the destination requests OS rotation. Keep
/// it out of layout until the return viewport has settled, so its cover cannot
/// stretch or switch to the tablet layout behind the route animation.
class PlayerScreenTransition extends StatefulWidget {
  const PlayerScreenTransition({
    super.key,
    required this.destination,
    required this.builder,
  });

  final WidgetBuilder destination;
  final Widget Function(BuildContext context, VoidCallback open) builder;

  @override
  State<PlayerScreenTransition> createState() => _PlayerScreenTransitionState();
}

class _PlayerScreenTransitionState extends State<PlayerScreenTransition>
    with WidgetsBindingObserver {
  bool _active = false;
  bool _hidden = false;
  bool _suspended = false;
  Timer? _metricsTimer;
  Completer<void>? _metricsReady;
  bool? _returnLandscape;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeMetrics() => _scheduleMetricsReady();

  void _scheduleMetricsReady() {
    final ready = _metricsReady;
    if (ready == null || ready.isCompleted) return;
    _metricsTimer?.cancel();
    final size = View.of(context).physicalSize;
    if ((size.width > size.height) != _returnLandscape) return;
    _metricsTimer = Timer(const Duration(milliseconds: 180), () {
      if (!ready.isCompleted) ready.complete();
    });
  }

  Future<void> _open() async {
    if (_active) return;
    _active = true;
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    try {
      setState(() => _hidden = true);
      await Future<void>.delayed(const Duration(milliseconds: 160));
      if (!mounted) return;
      setState(() => _suspended = true);
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final route = PageRouteBuilder<void>(
        pageBuilder: (context, _, __) => widget.destination(context),
        transitionDuration: const Duration(milliseconds: 180),
        reverseTransitionDuration: const Duration(milliseconds: 180),
        transitionsBuilder: (_, animation, __, child) =>
            FadeTransition(opacity: animation, child: child),
      );
      await Navigator.of(context).push(route);
      // Screen mode restoration runs when the destination is disposed.
      await route.completed;
      if (!mounted) return;
      _returnLandscape = landscape;
      final ready = Completer<void>();
      _metricsReady = ready;
      _scheduleMetricsReady();
      // A tablet/window may reject orientation locking; never leave it blank.
      await ready.future.timeout(const Duration(seconds: 1), onTimeout: () {});
    } finally {
      _metricsTimer?.cancel();
      _metricsReady = null;
      _returnLandscape = null;
      if (mounted) {
        setState(() => _suspended = false);
        await WidgetsBinding.instance.endOfFrame;
        if (mounted) setState(() => _hidden = false);
      }
      _active = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _metricsTimer?.cancel();
    final ready = _metricsReady;
    if (ready != null && !ready.isCompleted) ready.complete();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_suspended) {
      return ColoredBox(color: Theme.of(context).scaffoldBackgroundColor);
    }
    return AnimatedOpacity(
      opacity: _hidden ? 0 : 1,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOut,
      child: IgnorePointer(
        ignoring: _active,
        child: widget.builder(context, _open),
      ),
    );
  }
}
