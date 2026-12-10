import 'package:flutter/material.dart';
import 'package:oktoast/oktoast.dart';

import '../api/index.dart';

/// Connect request errors only after OKToast has built its overlay.
class RequestErrorHost extends StatefulWidget {
  const RequestErrorHost({super.key, required this.child});

  final Widget child;

  @override
  State<RequestErrorHost> createState() => _RequestErrorHostState();
}

class _RequestErrorHostState extends State<RequestErrorHost> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Http().setErrorPresenter(_showError);
    });
  }

  void _showError(String message) {
    if (mounted) showToast(message);
  }

  @override
  void dispose() {
    Http().setErrorPresenter(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => OKToast(child: widget.child);
}
