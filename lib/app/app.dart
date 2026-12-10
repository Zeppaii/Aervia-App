import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router/app_router.dart';
import 'theme/aervia_theme.dart';

class AerviaApp extends ConsumerWidget {
  const AerviaApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
    title: 'Aervia',
    debugShowCheckedModeBanner: false,
    theme: Aviation.theme,
    routerConfig: ref.watch(routerProvider),
  );
}
