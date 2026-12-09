import 'package:flutter/material.dart';

class AppTheme {
  static const _seed = Color(0xFF2F80ED);

  static ThemeData _base(Brightness b) {
    final scheme = ColorScheme.fromSeed(seedColor: _seed, brightness: b);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      // Font family matches the assets declared in pubspec.yaml; Flutter falls
      // back to the platform font for glyphs Vazirmatn does not cover.
      fontFamily: 'Vazirmatn',
      fontFamilyFallback: const ['Segoe UI', 'Roboto', 'Noto Sans', 'Arial'],
      scaffoldBackgroundColor:
          b == Brightness.light ? const Color(0xFFF7FAFF) : null,
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: b == Brightness.light ? const Color(0xFFF7FAFF) : null,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
      ),
      snackBarTheme:
          const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      ),
    );
  }

  static final light = _base(Brightness.light);
  static final dark = _base(Brightness.dark);
}
