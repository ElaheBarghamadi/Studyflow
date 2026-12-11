import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';

/// One resolved palette (light or dark).
///
/// The names are semantic, not literally colours: in the light theme `ink` is
/// near-black and `paper` is cream; in the dark theme they swap roles so that
/// `ink` always means "text and outlines" and `paper` always means "page
/// background". Every widget reads colours through [N], which resolves them
/// from the palette of the current theme.
@immutable
class NPalette {
  const NPalette({
    required this.brightness,
    required this.ink,
    required this.paper,
    required this.paperAlt,
    required this.cream,
    required this.raised,
    required this.lime,
    required this.pink,
    required this.blue,
    required this.onAccent,
    required this.spotlight,
    required this.onSpotlight,
    required this.spotlightMuted,
    required this.muted,
    required this.shadow,
    required this.danger,
    required this.weekend,
    required this.hairline,
  });

  final Brightness brightness;

  /// Text + outlines.
  final Color ink;

  /// Page background.
  final Color paper;

  /// Subtle fills (track of a progress bar, "done" rows).
  final Color paperAlt;

  /// Card surface.
  final Color cream;

  /// Slightly higher-contrast card surface (plain white cards).
  final Color raised;

  // Accents. They keep their identity in both themes; contents drawn on top of
  // them use [onAccent].
  final Color lime;
  final Color pink;
  final Color blue;
  final Color onAccent;

  /// The loud inverted card ("focus today"): flip between ink and lime.
  final Color spotlight;
  final Color onSpotlight;
  final Color spotlightMuted;

  /// Secondary text.
  final Color muted;

  /// Hard-shadow colour (blur is always 0).
  final Color shadow;

  final Color danger;
  final Color weekend;

  /// Thin separators where a full 3 px ink border would be too heavy.
  final Color hairline;

  bool get isDark => brightness == Brightness.dark;

  static const light = NPalette(
    brightness: Brightness.light,
    ink: Color(0xFF111111),
    paper: Color(0xFFF3EEE1),
    paperAlt: Color(0xFFE9E2D2),
    cream: Color(0xFFFFFDF6),
    raised: Color(0xFFFFFFFF),
    lime: Color(0xFFD9F94A),
    pink: Color(0xFFFF8FBD),
    blue: Color(0xFF3D5AFE),
    onAccent: Color(0xFF111111),
    spotlight: Color(0xFF111111),
    onSpotlight: Color(0xFFD9F94A),
    spotlightMuted: Color(0xFFFFFDF6),
    muted: Color(0xFF6E6858),
    shadow: Color(0xFF111111),
    danger: Color(0xFFE53935),
    weekend: Color(0xFFB23A48),
    hairline: Color(0xFF111111),
  );

  /// Dark theme: same brutalist grammar on a near-black ground. The lime and
  /// pink are lifted a touch so they still read as accents instead of glowing,
  /// and every shadow goes pure black because a light shadow would look broken.
  static const dark = NPalette(
    brightness: Brightness.dark,
    ink: Color(0xFFF6F2E7),
    paper: Color(0xFF101014),
    paperAlt: Color(0xFF1E1F24),
    cream: Color(0xFF191A1F),
    raised: Color(0xFF23242B),
    lime: Color(0xFFD4F53F),
    pink: Color(0xFFFF9CC5),
    blue: Color(0xFF7C93FF),
    onAccent: Color(0xFF111111),
    spotlight: Color(0xFFD4F53F),
    onSpotlight: Color(0xFF111111),
    spotlightMuted: Color(0xFF3A3B15),
    muted: Color(0xFFA9A493),
    shadow: Color(0xFF000000),
    danger: Color(0xFFFF6B6B),
    weekend: Color(0xFFFF9AA2),
    hairline: Color(0xFF3A3B42),
  );

  static NPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

/// The palette currently in scope.
///
/// [N] is a *static* API used from several thousand places (`N.ink`,
/// `N.lime`, ...). To let those stay untouched while becoming theme-aware,
/// [StudyFlowTheme] publishes the active palette in a zone-local variable and
/// every getter below reads it. A `const` cannot be built from these anymore,
/// which is exactly why no widget may cache a colour in a `const` expression.
class _ActivePalette {
  static NPalette? _current;
  static NPalette get current => _current ?? NPalette.light;
}

/// Marks the widget tree as needing a repaint when the active palette changes.
///
/// [N]'s colours are plain getters, so a widget that reads `N.paper` does not
/// register a dependency on the theme by itself. Every page of this app is
/// rebuilt anyway when the locale, router or any provider changes, but a
/// theme switch only changes the enclosing [Theme], so this inherited widget
/// is what makes those getters repaint. It is installed once, high in the
/// tree, and rebuilds its descendants when the brightness flips.
class PaletteScope extends InheritedWidget {
  const PaletteScope({
    super.key,
    required this.palette,
    required super.child,
  });

  final NPalette palette;

  /// The palette in scope (falls back to the light one outside the app).
  static NPalette of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PaletteScope>()?.palette ??
      NPalette.light;

  @override
  bool updateShouldNotify(PaletteScope oldWidget) =>
      oldWidget.palette.brightness != palette.brightness;
}

/// Neo-brutalist design tokens for StudyFlow.
///
/// Warm paper background in the light theme, near-black in the dark one, thick
/// outlines, hard (un-blurred) shadow offsets and a small, saturated palette.
class N {
  N._();

  static void activate(NPalette palette) => _ActivePalette._current = palette;

  // ---- palette (theme aware) ----
  static Color get ink => _ActivePalette.current.ink;
  static Color get paper => _ActivePalette.current.paper;
  static Color get paperAlt => _ActivePalette.current.paperAlt;
  static Color get lime => _ActivePalette.current.lime;
  static Color get pink => _ActivePalette.current.pink;
  static Color get blue => _ActivePalette.current.blue;
  static Color get cream => _ActivePalette.current.cream;

  /// Card surface ("white" cards). Kept under the old name so existing widgets
  /// keep working; it resolves to a near-white card in light mode and a lifted
  /// charcoal card in dark mode.
  static Color get white => _ActivePalette.current.raised;

  /// Content colour on top of an accent fill.
  static Color get onAccent => _ActivePalette.current.onAccent;

  /// The inverted "look at me" surface (today's focus on the dashboard).
  static Color get spotlight => _ActivePalette.current.spotlight;
  static Color get onSpotlight => _ActivePalette.current.onSpotlight;
  static Color get spotlightMuted => _ActivePalette.current.spotlightMuted;

  static Color get muted => _ActivePalette.current.muted;
  static Color get shadowColor => _ActivePalette.current.shadow;
  static Color get danger => _ActivePalette.current.danger;
  static Color get weekend => _ActivePalette.current.weekend;
  static Color get hairline => _ActivePalette.current.hairline;
  static bool get isDark => _ActivePalette.current.isDark;

  // ---- geometry ----
  static const border = 3.0;

  /// Thinner outline for dense widgets (day cells, chips).
  static const borderThin = 2.0;
  static const radius = 18.0;
  static const radiusSmall = 12.0;

  /// Vertical rhythm. Screens use [gapS] between the label of a block and its
  /// content, [gap] between blocks inside a section and [gapL] between
  /// sections, so nothing ever sits flush against a box edge.
  static const gapS = 10.0;
  static const gap = 16.0;
  static const gapL = 28.0;

  /// Horizontal page padding.
  static const pagePad = 18.0;

  /// Padding used inside cards so text never touches the border.
  static const cardPad = EdgeInsets.fromLTRB(18, 16, 18, 16);

  /// Bottom padding for scrolling pages (clears the floating nav bar).
  static const listBottom = 120.0;

  /// Hard, un-blurred offset shadow — the signature of the style.
  static List<BoxShadow> shadow([
    Offset offset = const Offset(5, 5),
    Color? color,
  ]) =>
      [
        BoxShadow(
          color: color ?? shadowColor,
          offset: offset,
          blurRadius: 0,
          spreadRadius: 0,
        ),
      ];

  /// Slightly larger shadow for "loud" surfaces (hero cards, buttons).
  static List<BoxShadow> shadowBig([Offset offset = const Offset(7, 7)]) =>
      shadow(offset);

  static Border get borderSide => Border.all(color: ink, width: border);

  // ---- type scale ----
  static const _family = 'Vazirmatn';

  static TextStyle get display => TextStyle(
        fontFamily: _family,
        fontWeight: FontWeight.w900,
        fontSize: 56,
        height: 1.0,
        letterSpacing: -1,
        color: ink,
      );

  static TextStyle get hero => TextStyle(
        fontFamily: _family,
        fontWeight: FontWeight.w900,
        fontSize: 34,
        height: 1.15,
        letterSpacing: -0.5,
        color: ink,
      );

  static TextStyle get title => TextStyle(
        fontFamily: _family,
        fontWeight: FontWeight.w800,
        fontSize: 18,
        height: 1.35,
        color: ink,
      );

  static TextStyle get body => TextStyle(
        fontFamily: _family,
        fontWeight: FontWeight.w500,
        fontSize: 14,
        // Persian needs more air than Latin between lines; 1.55 clipped the
        // descenders of words like «گچ» against the line below.
        height: 1.7,
        color: ink,
      );

  /// Small caps-ish label used above numbers.
  static TextStyle get label => TextStyle(
        fontFamily: _family,
        fontWeight: FontWeight.w800,
        fontSize: 11.5,
        height: 1.35,
        letterSpacing: 0.2,
        color: ink,
      );

  static TextStyle get mono => TextStyle(
        fontFamily: _family,
        fontWeight: FontWeight.w900,
        fontSize: 20,
        height: 1.15,
        color: ink,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  /// Builds the Material theme around a palette.
  static ThemeData theme({Brightness brightness = Brightness.light}) {
    final p = brightness == Brightness.dark ? NPalette.dark : NPalette.light;
    activate(p);

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: _family,
      fontFamilyFallback: const ['Segoe UI', 'Roboto', 'Noto Sans', 'Arial'],
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF3D5AFE),
        brightness: brightness,
      ).copyWith(
        primary: p.lime,
        onPrimary: p.onAccent,
        secondary: p.pink,
        onSecondary: p.onAccent,
        surface: p.cream,
        onSurface: p.ink,
        outline: p.ink,
        error: p.danger,
      ),
      scaffoldBackgroundColor: p.paper,
      canvasColor: p.paper,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      dividerColor: p.hairline,
      iconTheme: IconThemeData(color: p.ink),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: p.ink,
        selectionColor: p.lime.withValues(alpha: 0.45),
        selectionHandleColor: p.ink,
      ),
    );

    final display = base.textTheme.displayLarge?.copyWith(
      fontFamily: _family,
      fontWeight: FontWeight.w900,
      fontSize: 56,
      height: 1.0,
      color: p.ink,
    );
    final hero = base.textTheme.displayMedium?.copyWith(
      fontFamily: _family,
      fontWeight: FontWeight.w900,
      fontSize: 34,
      height: 1.15,
      color: p.ink,
    );
    final title = base.textTheme.titleLarge?.copyWith(
      fontFamily: _family,
      fontWeight: FontWeight.w800,
      fontSize: 18,
      height: 1.35,
      color: p.ink,
    );
    final body = base.textTheme.bodyMedium?.copyWith(
      fontFamily: _family,
      fontWeight: FontWeight.w500,
      fontSize: 14,
      height: 1.55,
      color: p.ink,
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
        labelLarge: label.copyWith(color: p.ink),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: p.paper,
        surfaceTintColor: Colors.transparent,
        foregroundColor: p.ink,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: hero,
      ),
      cardTheme: CardThemeData(
        color: p.cream,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(color: p.ink, width: border),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: p.hairline,
        thickness: 1,
        space: 22,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.raised,
        // Roomier inputs: text used to sit close to the 3 px border, which read
        // as cramped next to the airy cards.
        contentPadding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
        labelStyle: TextStyle(
          fontFamily: _family,
          fontWeight: FontWeight.w700,
          fontSize: 14,
          color: p.muted,
        ),
        floatingLabelStyle: TextStyle(
          fontFamily: _family,
          fontWeight: FontWeight.w800,
          fontSize: 13,
          color: p.ink,
        ),
        hintStyle: TextStyle(
          fontFamily: _family,
          fontSize: 13.5,
          height: 1.5,
          color: p.muted,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSmall),
          borderSide: BorderSide(color: p.ink, width: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSmall),
          borderSide: BorderSide(color: p.ink, width: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSmall),
          borderSide: BorderSide(color: p.lime, width: border),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSmall),
          borderSide: BorderSide(color: p.danger, width: border),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSmall),
          borderSide: BorderSide(color: p.danger, width: border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.cream,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius + 4),
          side: BorderSide(color: p.ink, width: border),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.cream,
        contentTextStyle: TextStyle(
          fontFamily: _family,
          fontWeight: FontWeight.w700,
          fontSize: 13,
          color: p.ink,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusSmall),
          side: BorderSide(color: p.ink, width: 2),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        side: BorderSide(color: p.ink, width: border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.lime : p.raised,
        ),
        checkColor: WidgetStatePropertyAll(p.onAccent),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStatePropertyAll(p.onAccent),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.lime : p.paperAlt,
        ),
        trackOutlineColor: WidgetStatePropertyAll(p.ink),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.raised,
        selectedColor: p.lime,
        side: BorderSide(color: p.ink, width: 2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusSmall),
        ),
        labelStyle: TextStyle(
          fontFamily: _family,
          fontWeight: FontWeight.w800,
          fontSize: 13,
          color: p.ink,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: p.ink,
        linearTrackColor: p.paperAlt,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: p.pink,
        foregroundColor: p.onAccent,
        elevation: 0,
        highlightElevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(color: p.ink, width: border),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.cream,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          side: BorderSide(color: p.ink, width: border),
        ),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thickness: const WidgetStatePropertyAll(6),
        radius: const Radius.circular(3),
        thumbColor: WidgetStatePropertyAll(p.ink.withValues(alpha: 0.28)),
        crossAxisMargin: 2,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.raised,
        surfaceTintColor: Colors.transparent,
        textStyle: TextStyle(
          fontFamily: _family,
          fontWeight: FontWeight.w700,
          fontSize: 14,
          color: p.ink,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusSmall),
          side: BorderSide(color: p.ink, width: 2),
        ),
      ),
      listTileTheme: ListTileThemeData(textColor: p.ink, iconColor: p.ink),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: p.raised,
          border: Border.all(color: p.ink, width: 2),
          borderRadius: BorderRadius.circular(8),
        ),
        textStyle: TextStyle(
          fontFamily: _family,
          fontWeight: FontWeight.w700,
          fontSize: 12,
          color: p.ink,
        ),
      ),
    );
  }
}

/// Publishes the active palette for [N]'s static getters.
///
/// Wraps the whole app once, so a single place decides which palette the
/// widget tree paints with — no per-widget plumbing, and `N.*` keeps working
/// everywhere.
class StudyFlowTheme extends StatelessWidget {
  const StudyFlowTheme({
    super.key,
    required this.child,
    required this.brightness,
  });

  final Widget child;
  final Brightness brightness;

  @override
  Widget build(BuildContext context) {
    final palette =
        brightness == Brightness.dark ? NPalette.dark : NPalette.light;
    N.activate(palette);
    return PaletteScope(palette: palette, child: child);
  }
}
