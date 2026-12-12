import 'package:flutter/material.dart';

import '../design/feedback.dart';

class FailurePanel extends StatelessWidget {
  const FailurePanel({super.key, required this.message, this.retry});
  final String message;
  final VoidCallback? retry;
  @override
  Widget build(BuildContext context) =>
      StateMessage(title: message, error: true, onRetry: retry);
}
