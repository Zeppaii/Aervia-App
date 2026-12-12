import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'features/design_preview/design_preview.dart';

void main() {
  if (!kDebugMode) {
    throw UnsupportedError('The design preview requires a debug build.');
  }
  runApp(const DesignPreviewApp());
}
