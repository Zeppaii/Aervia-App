import 'package:flutter/material.dart';

abstract final class Aviation {
  static const navy = Color(0xFF10213B);
  static const blue = Color(0xFF2463D9);
  static const sky = Color(0xFF83B8F8);
  static const surface = Color(0xFFF0F5FC);
  static const white = Color(0xFFFFFFFF);

  static ThemeData get theme => ThemeData(
    useMaterial3: true,
    fontFamily: 'Plus Jakarta Sans',
    scaffoldBackgroundColor: surface,
    colorScheme: ColorScheme.fromSeed(seedColor: blue).copyWith(
      primary: blue,
      onPrimary: white,
      secondary: sky,
      surface: surface,
      onSurface: navy,
      error: const Color(0xFFB42318),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      ),
    ),
  );
}
