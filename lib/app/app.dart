import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flutter_localizations/flutter_localizations.dart';

import 'router/app_router.dart';
import 'theme/aervia_theme.dart';
import '../features/profile/data/travel_library.dart';

class AerviaApp extends ConsumerWidget {
  const AerviaApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
    title: 'Aervia',
    locale: const Locale('id'),
    supportedLocales: const [Locale('id')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    debugShowCheckedModeBanner: false,
    theme: Aviation.theme,
    themeMode: ref.watch(appearanceProvider),
    darkTheme: Aviation.darkTheme,
    routerConfig: ref.watch(routerProvider),
  );
}
