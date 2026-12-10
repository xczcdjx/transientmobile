import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// The server-provided link contains the context needed for device management.
class LinkWebviewPage extends StatefulWidget {
  LinkWebviewPage({super.key, required this.uri, this.title});

  final Uri uri;
  String? title;

  @override
  State<LinkWebviewPage> createState() => _LinkWebviewPageState();
}

class _LinkWebviewPageState extends State<LinkWebviewPage> {
  WebViewController? _controller;
  String? _error;
  int _progress = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _error = null;
      _progress = 0;
    });
    try {
      final controller = _controller ??= WebViewController();
      await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
      await controller.setNavigationDelegate(NavigationDelegate(
        onProgress: (progress) {
          if (mounted) setState(() => _progress = progress);
        },
        onPageStarted: (_) {
          if (mounted) setState(() => _error = null);
        },
        onWebResourceError: (error) {
          if (!mounted || error.isForMainFrame == false) return;
          setState(() => _error = '网页加载失败，请检查网络后重试');
        },
        onNavigationRequest: (request) {
          final uri = Uri.tryParse(request.url);
          return uri != null && (uri.scheme == 'http' || uri.scheme == 'https')
              ? NavigationDecision.navigate
              : NavigationDecision.prevent;
        },
      ));
      if (!mounted) return;
      await controller.loadRequest(widget.uri);
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) setState(() => _error = '无法打开网页，请重试');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(widget.title ?? ""),
          actions: [
            IconButton(
              tooltip: '刷新网页',
              onPressed: _load,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: Column(children: [
          if (_error == null && _progress < 100)
            LinearProgressIndicator(value: _progress / 100),
          Expanded(
            child: _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_error!, textAlign: TextAlign.center),
                          const SizedBox(height: 16),
                          FilledButton(
                              onPressed: _load, child: const Text('重试')),
                        ],
                      ),
                    ),
                  )
                : _controller == null
                    ? const Center(child: CircularProgressIndicator())
                    : WebViewWidget(controller: _controller!),
          ),
          /*const SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Text('处理完成后，请返回重新登录', style: TextStyle(fontSize: 12)),
            ),
          ),*/
        ]),
      );
}
