import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../../app/theme/aervia_theme.dart';
import '../../app/theme/design_tokens.dart';
import '../../core/design/buttons.dart';
import '../../core/design/layout.dart';

import '../../core/design/navigation.dart';
import 'specimens.dart';

class DesignPreviewApp extends StatefulWidget {
  const DesignPreviewApp({super.key});
  @override
  State<DesignPreviewApp> createState() => _DesignPreviewAppState();
}

class _DesignPreviewAppState extends State<DesignPreviewApp> {
  ThemeMode mode = ThemeMode.system;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Aervia Studio',
    debugShowCheckedModeBanner: false,
    theme: Aviation.theme,
    darkTheme: Aviation.darkTheme,
    themeMode: mode,
    locale: const Locale('id'),
    supportedLocales: const [Locale('id')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: DesignPreviewScreen(
      onAppearanceChanged: (dark) =>
          setState(() => mode = dark ? ThemeMode.dark : ThemeMode.light),
    ),
  );
}

class DesignPreviewScreen extends StatefulWidget {
  const DesignPreviewScreen({super.key, required this.onAppearanceChanged});
  final ValueChanged<bool> onAppearanceChanged;
  @override
  State<DesignPreviewScreen> createState() => _PreviewState();
}

class _PreviewState extends State<DesignPreviewScreen> {
  int selected = 0;
  static const pages = [
    CardSpecimens(),
    ControlSpecimens(),
    StyleSpecimens(),
    FeedbackSpecimens(),
  ];
  static const titles = [
    'Tiket & kartu',
    'Kontrol & formulir',
    'Warna & tipografi',
    'Gerak & umpan balik',
  ];
  static const items = [
    NavItem(
      'Kartu',
      Icons.confirmation_number_outlined,
      Icons.confirmation_number,
    ),
    NavItem('Kontrol', Icons.tune_outlined, Icons.tune),
    NavItem('Gaya', Icons.palette_outlined, Icons.palette),
    NavItem('Respons', Icons.bubble_chart_outlined, Icons.bubble_chart),
  ];
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ContentWidth(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, c) {
                          final stacked =
                              c.maxWidth <
                              205 * MediaQuery.textScalerOf(context).scale(1);
                          final brand = Text(
                            'Aervia',
                            style: context.type.titleLarge!.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1.2,
                            ),
                          );
                          final studio = Text(
                            'Design studio',
                            style: context.type.bodyMedium!.copyWith(
                              color: context.ink.muted,
                            ),
                          );
                          if (stacked) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [brand, studio],
                            );
                          }
                          return Row(
                            children: [
                              brand,
                              const SizedBox(width: 12),
                              Container(
                                width: 1,
                                height: 18,
                                color: context.ink.line,
                              ),
                              const SizedBox(width: 12),
                              Flexible(child: studio),
                            ],
                          );
                        },
                      ),
                    ),
                    AerviaIconButton(
                      icon: dark
                          ? Icons.light_mode_outlined
                          : Icons.dark_mode_outlined,
                      label: dark ? 'Tema terang' : 'Tema gelap',
                      onPressed: () => widget.onAppearanceChanged(!dark),
                    ),
                  ],
                ),
              ),
              const Divider(),
              Expanded(
                child: IndexedStack(
                  index: selected,
                  children: [
                    for (var i = 0; i < pages.length; i++)
                      TickerMode(
                        enabled: i == selected,
                        child: SingleChildScrollView(
                          key: PageStorageKey(i),
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
                          child: DesignColumn(
                            gap: Space.xl,
                            children: [
                              Semantics(
                                header: true,
                                child: Text(
                                  titles[i],
                                  style: context.type.headlineMedium,
                                ),
                              ),
                              pages[i],
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: AerviaNavigation(
        items: items,
        selected: selected,
        onSelect: (index) {
          FocusManager.instance.primaryFocus?.unfocus();
          setState(() => selected = index);
        },
      ),
    );
  }
}
