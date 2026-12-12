import 'package:flutter/material.dart';

import 'design_tokens.dart';

abstract final class Aviation {
  static const navy = Color(0xff10213b),
      blue = Color(0xff2463d9),
      sky = Color(0xff83b8f8),
      surface = Color(0xfff0f5fc),
      white = Colors.white;
  static const success = Color(0xff16845b),
      warning = Color(0xffa66a00),
      error = Color(0xffb42318);
  static ThemeData get theme => _build(Brightness.light);
  static ThemeData get darkTheme => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final ink = dark ? AviationInk.dark : AviationInk.light;
    final scheme = ColorScheme.fromSeed(seedColor: blue, brightness: brightness)
        .copyWith(
          primary: dark ? sky : blue,
          onPrimary: dark ? navy : white,
          secondary: dark ? sky : const Color(0xff284b7c),
          surface: dark ? const Color(0xff172c46) : white,
          onSurface: dark ? const Color(0xffedf4fc) : navy,
          error: dark ? const Color(0xffffaea4) : error,
          outline: ink.muted,
          outlineVariant: ink.line,
          primaryContainer: ink.tint,
          secondaryContainer: ink.tint,
          onSecondaryContainer: ink.info,
          onSurfaceVariant: ink.muted,
        );
    TextStyle face(
      double size,
      FontWeight weight,
      double height, [
      double spacing = 0,
    ]) => TextStyle(
      fontFamily: 'Plus Jakarta Sans',
      fontSize: size,
      fontWeight: weight,
      height: height,
      letterSpacing: spacing,
      color: scheme.onSurface,
    );
    final type = TextTheme(
      headlineLarge: face(36, FontWeight.w700, 1.14, -1.5),
      headlineSmall: face(24, FontWeight.w700, 1.24, -.65),
      displaySmall: face(40, FontWeight.w800, 1.12, -1.8),
      headlineMedium: face(29, FontWeight.w700, 1.18, -1.1),
      titleLarge: face(22, FontWeight.w700, 1.25, -.6),
      titleMedium: face(16, FontWeight.w700, 1.35, -.2),
      bodyLarge: face(16, FontWeight.w400, 1.5),
      bodyMedium: face(14, FontWeight.w400, 1.48),
      bodySmall: face(12, FontWeight.w500, 1.4),
      labelLarge: face(14, FontWeight.w700, 1.4),
      labelMedium: face(12, FontWeight.w700, 1.4, .2),
      labelSmall: face(11, FontWeight.w700, 1.4, .8),
    );
    OutlineInputBorder border(Color c, [double w = GeometryTokens.hairline]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(GeometryTokens.control),
          borderSide: BorderSide(color: c, width: w),
        );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: 'Plus Jakarta Sans',
      textTheme: type,
      extensions: [ink],
      scaffoldBackgroundColor: dark ? const Color(0xff0c192b) : surface,
      dividerTheme: DividerThemeData(color: ink.line, thickness: 1, space: 1),
      appBarTheme: AppBarTheme(
        backgroundColor: dark ? const Color(0xff0c192b) : surface,
        foregroundColor: scheme.onSurface,
        scrolledUnderElevation: 0,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: Space.base,
          vertical: Space.base,
        ),
        border: border(ink.line),
        enabledBorder: border(ink.line),
        focusedBorder: border(scheme.primary, 2),
        errorBorder: border(scheme.error),
        focusedErrorBorder: border(scheme.error, 2),
        helperMaxLines: 3,
        errorMaxLines: 4,
        hintStyle: type.bodyMedium!.copyWith(color: ink.muted),
        labelStyle: type.bodyMedium!.copyWith(color: ink.muted),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
          textStyle: type.labelLarge,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(GeometryTokens.control),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GeometryTokens.control),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(GeometryTokens.sheet),
          ),
        ),
      ),
    );
  }
}
