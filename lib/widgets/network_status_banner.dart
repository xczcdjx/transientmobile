import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';

import '../utils/app_log.dart';

/// A device without an active connection keeps this notice across all routes.
/// Connectivity does not imply backend availability; requests handle that.
class NetworkStatusBanner extends StatefulWidget {
  const NetworkStatusBanner({
    super.key,
    required this.child,
    this.checkConnectivity,
    this.connectivityChanges,
    this.onNetworkAvailable,
  });

  final Widget child;
  final Future<ConnectivityResult> Function()? checkConnectivity;
  final Stream<ConnectivityResult>? connectivityChanges;

  /// Called on the first online result and on each offline-to-online transition.
  /// The argument distinguishes restoration from the initial connectivity check.
  final Future<void> Function(bool restored)? onNetworkAvailable;

  @override
  State<NetworkStatusBanner> createState() => _NetworkStatusBannerState();
}

class _NetworkStatusBannerState extends State<NetworkStatusBanner>
    with WidgetsBindingObserver {
  StreamSubscription<ConnectivityResult>? _subscription;
  bool _offline = false;
  bool _hasConnectionResult = false;
  int _revision = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _subscription =
        (widget.connectivityChanges ?? Connectivity().onConnectivityChanged)
            .listen((result) {
      ++_revision;
      _update(result);
    }, onError: (Object error, StackTrace stack) {
      AppLog.error('网络状态监听失败', error, stack);
    });
    unawaited(_check());
  }

  Future<void> _check() async {
    final revision = ++_revision;
    try {
      final result = await (widget.checkConnectivity ??
          Connectivity().checkConnectivity)();
      // A live event is newer than an in-flight initial/resume check.
      if (mounted && revision == _revision) _update(result);
    } catch (error, stack) {
      AppLog.error('网络状态检查失败', error, stack);
    }
  }

  void _update(ConnectivityResult result) {
    if (!mounted) return;
    final offline = result == ConnectivityResult.none;
    final restored = _hasConnectionResult && _offline && !offline;
    final available = !offline && (!_hasConnectionResult || _offline);
    _hasConnectionResult = true;
    if (_offline != offline) setState(() => _offline = offline);
    if (available) unawaited(_notifyNetworkAvailable(restored));
  }

  Future<void> _notifyNetworkAvailable(bool restored) async {
    try {
      await widget.onNetworkAvailable?.call(restored);
    } catch (error, stack) {
      AppLog.error('网络恢复后刷新失败', error, stack);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_check());
  }

  @override
  void dispose() {
    ++_revision;
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(children: [
      if (_offline)
        Material(
          color: colors.errorContainer,
          child: SafeArea(
            bottom: false,
            child: Semantics(
              liveRegion: true,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(children: [
                  Icon(Icons.wifi_off_rounded,
                      size: 18, color: colors.onErrorContainer),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('网络未连接，请开启 Wi-Fi 或移动网络',
                        style: TextStyle(
                            color: colors.onErrorContainer, fontSize: 13)),
                  ),
                ]),
              ),
            ),
          ),
        ),
      Expanded(
        child: MediaQuery.removePadding(
          context: context,
          removeTop: _offline,
          child: widget.child,
        ),
      ),
    ]);
  }
}
