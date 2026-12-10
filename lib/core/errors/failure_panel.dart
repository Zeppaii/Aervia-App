import 'package:flutter/material.dart';

class FailurePanel extends StatelessWidget {
  const FailurePanel({super.key, required this.message, this.retry});
  final String message;
  final VoidCallback? retry;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Semantics(
        liveRegion: true,
        child: Text(message, textAlign: TextAlign.center),
      ),
      if (retry != null) ...[
        const SizedBox(height: 16),
        FilledButton(onPressed: retry, child: const Text('Coba lagi')),
      ],
    ],
  );
}
