import 'package:flutter/material.dart';

/// Neo-brutalist design tokens for StudyFlow.
///
/// The look is deliberately loud: warm paper background, thick ink outlines,
/// hard (un-blurred) offset shadows and a small, saturated palette.
class N {
  N._();

  // ---- palette ----
  static const ink = Color(0xFF111111); // outlines + primary text
  static const paper = Color(0xFFF3EEE1); // app background
  static const paperAlt = Color(0xFFE9E2D2); // subtle fills
  static const lime = Color(0xFFD9F94A); // primary accent
  static const pink = Color(0xFFFF8FBD); // secondary accent
  static const blue = Color(0xFF3D5AFE); // tertiary accent / links
  static const cream = Color(0xFFFFFDF6); // card surface
  static const white = Color(0xFFFFFFFF);

  // ---- geometry ----
  static const border = 3.0;
  static const radius = 16.0;
  static const radiusSmall = 12.0;
  static const gap = 16.0;

  /// Bottom padding for scrolling pages (clears the floating nav bar).
  static const listBottom = 104.0;


  /// Hard, un-blurred offset shadow — the signature of the style.
  static List<BoxShadow> shadow(
          [Offset offset = const Offset(5, 5), Color c = ink]) =>
      [BoxShadow(color: c, offset: offset, blurRadius: 0, spreadRadius: 0)];

  /// Slightly larger shadow for "loud" surfaces (hero cards, buttons).
  static List<BoxShadow> shadowBig(
          [Offset offset = const Offset(7, 7), Color c = ink]) =>
      [BoxShadow(color: c, offset: offset, blurRadius: 0, spreadRadius: 0)];

  static Border get borderSide => Border.all(color: ink, width: border);

  // ---- type scale ----
  static const _family = 'Vazirmatn';

  static const display = TextStyle(
    fontFamily: _family,
    fontWeight: FontWeight.w900,
    fontSize: 56,
    height: 1.0,
    letterSpacing: -1,
    color: ink,
  );

  static const hero = TextStyle(
    fontFamily: _family,
    fontWeight: FontWeight.w900,
    fontSize: 34,
    height: 1.05,
    letterSpacing: -0.5,
    color: ink,
  );

  static const title = TextStyle(
    fontFamily: _family,
    fontWeight: FontWeight.w800,
    fontSize: 18,
    height: 1.2,
    color: ink,
  );

  static const body = TextStyle(
    fontFamily: _family,
    fontWeight: FontWeight.w500,
    fontSize: 14,
    height: 1.45,
    color: ink,
  );

  /// Tiny uppercase-ish label used above numbers.
  static const label = TextStyle(
    fontFamily: _family,
    fontWeight: FontWeight.w800,
    fontSize: 11.5,
    height: 1.2,
    letterSpacing: 0.2,
    color: ink,
  );

  static const mono = TextStyle(
    fontFamily: _family,
    fontWeight: FontWeight.w900,
    fontSize: 20,
    height: 1.1,
    color: ink,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static ThemeData theme() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: _family,
      fontFamilyFallback: const ['Segoe UI', 'Roboto', 'Noto Sans', 'Arial'],
      colorScheme: ColorScheme.fromSeed(
        seedColor: blue,
        brightness: Brightness.light,
      ).copyWith(
        primary: ink,
        onPrimary: lime,
        secondary: pink,
        onSecondary: ink,
        surface: cream,
        onSurface: ink,
        outline: ink,
        error: const Color(0xFFE53935),
      ),
      scaffoldBackgroundColor: paper,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
    );

    return base.copyWith(
      textTheme: base.textTheme.copyWith(
        displayLarge: display,
        displayMedium: hero,
        headlineMedium: hero,
        titleLarge: title,
        titleMedium: title,
        bodyMedium: body,
        bodySmall: body,
        labelLarge: label,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: N.paper,
        surfaceTintColor: Colors.transparent,
        foregroundColor: N.ink,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: N.hero,
      ),
      cardTheme: CardThemeData(
        color: cream,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: const BorderSide(color: ink, width: border),
        ),
      ),
      dividerTheme:
          const DividerThemeData(color: ink, thickness: border, space: 24),
      // Form fields: thick outline + white fill.
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        labelStyle: N.body.copyWith(fontWeight: FontWeight.w700),
        hintStyle: N.body.copyWith(color: ink.withValues(alpha: 0.5)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSmall),
          borderSide: const BorderSide(color: ink, width: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSmall),
          borderSide: const BorderSide(color: ink, width: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSmall),
          borderSide: const BorderSide(color: ink, width: border),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSmall),
          borderSide: const BorderSide(color: Color(0xFFE53935), width: border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cream,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: const BorderSide(color: ink, width: border),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: ink,
        contentTextStyle:
            N.body.copyWith(color: white, fontWeight: FontWeight.w700),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusSmall)),
      ),
      checkboxTheme: CheckboxThemeData(
        side: const BorderSide(color: ink, width: border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? lime : white,
        ),
        checkColor: const WidgetStatePropertyAll(ink),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: const WidgetStatePropertyAll(ink),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? lime : paperAlt,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(ink),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: white,
        selectedColor: lime,
        side: const BorderSide(color: ink, width: border),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusSmall)),
        labelStyle: N.label.copyWith(fontSize: 13),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: ink,
        linearTrackColor: paperAlt,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: pink,
        foregroundColor: ink,
        elevation: 0,
        highlightElevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: const BorderSide(color: ink, width: border),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: cream,
        surfaceTintColor: Colors.transparent,
      ),
    );
  }
}
