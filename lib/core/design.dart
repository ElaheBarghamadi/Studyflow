import 'dart:math' as math;
import 'dart:ui' as ui;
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
    required this.border,
    required this.glow,
    required this.auroraA,
    required this.auroraB,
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

  /// Outline colour of cards and controls. In the classic themes this is the
  /// ink itself (thick brutalist strokes); the glass themes use a 1px light
  /// edge instead, so the tokens below carry their own values.
  final Color border;

  /// Accent used for progress, chart fills and glow.
  final Color glow;

  /// The two aurora blobs painted behind a glass screen.
  final Color auroraA;
  final Color auroraB;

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
    border: Color(0xFF111111),
    glow: Color(0xFFD9F94A),
    auroraA: Color(0xFFF3EEE1),
    auroraB: Color(0xFFFFFDF6),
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
    border: Color(0xFFF6F2E7),
    glow: Color(0xFFD4F53F),
    auroraA: Color(0xFF101014),
    auroraB: Color(0xFF23242B),
  );

  NPalette copyWith({
    Color? ink,
    Color? paper,
    Color? paperAlt,
    Color? cream,
    Color? raised,
    Color? lime,
    Color? pink,
    Color? blue,
    Color? onAccent,
    Color? spotlight,
    Color? onSpotlight,
    Color? spotlightMuted,
    Color? muted,
    Color? shadow,
    Color? danger,
    Color? weekend,
    Color? hairline,
    Color? border,
    Color? glow,
    Color? auroraA,
    Color? auroraB,
  }) =>
      NPalette(
        brightness: brightness,
        ink: ink ?? this.ink,
        paper: paper ?? this.paper,
        paperAlt: paperAlt ?? this.paperAlt,
        cream: cream ?? this.cream,
        raised: raised ?? this.raised,
        lime: lime ?? this.lime,
        pink: pink ?? this.pink,
        blue: blue ?? this.blue,
        onAccent: onAccent ?? this.onAccent,
        spotlight: spotlight ?? this.spotlight,
        onSpotlight: onSpotlight ?? this.onSpotlight,
        spotlightMuted: spotlightMuted ?? this.spotlightMuted,
        muted: muted ?? this.muted,
        shadow: shadow ?? this.shadow,
        danger: danger ?? this.danger,
        weekend: weekend ?? this.weekend,
        hairline: hairline ?? this.hairline,
        border: border ?? this.border,
        glow: glow ?? this.glow,
        auroraA: auroraA ?? this.auroraA,
        auroraB: auroraB ?? this.auroraB,
      );

  static NPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;

  /// The palette of a given style. The eight glass styles are dark by design;
  /// `classic` follows the light/dark switch.
  static NPalette forStyle(NStyle style,
          {Brightness brightness = Brightness.light}) =>
      switch (style) {
        NStyle.classic => brightness == Brightness.dark ? dark : light,
        NStyle.glassLime => _glassLime,
        NStyle.glassPeach => _glassPeach,
        NStyle.glassIce => _glassIce,
        NStyle.glassDarkBlue => _glassDarkBlue,
        NStyle.glassEmerald => _glassEmerald,
        NStyle.glassRose => _glassRose,
        NStyle.glassAmber => _glassAmber,
        NStyle.minimal => _minimal,
        NStyle.onyx => _onyx,
      };
}

/// The ten looks the app ships with. `classic` is the original neo-brutalist
/// theme; the glass ones share a layout and differ only in their colour
/// temperature, exactly like the mockups in `design/`. `onyx` is the pure
/// black look: a black ground with pastel red/blue/green accents.
enum NStyle {
  classic,
  glassLime,
  glassPeach,
  glassIce,
  glassDarkBlue,
  glassEmerald,
  glassRose,
  glassAmber,
  minimal,
  onyx;

  bool get isGlass =>
      this != NStyle.classic && this != NStyle.minimal;

  /// The quiet look: paper, hairlines, no decoration.
  bool get isMinimal => this == NStyle.minimal;

  /// String used in `app_settings` so a choice survives a restart/backup.
  String get id => switch (this) {
        NStyle.classic => 'classic',
        NStyle.glassLime => 'glassLime',
        NStyle.glassPeach => 'glassPeach',
        NStyle.glassIce => 'glassIce',
        NStyle.glassDarkBlue => 'glassDarkBlue',
        NStyle.glassEmerald => 'glassEmerald',
        NStyle.glassRose => 'glassRose',
        NStyle.glassAmber => 'glassAmber',
        NStyle.minimal => 'minimal',
        NStyle.onyx => 'onyx',
      };

  static NStyle fromId(String? id) => NStyle.values.firstWhere(
        (s) => s.id == id,
        orElse: () => NStyle.classic,
      );

  /// Name shown in Settings (Persian/English live in `strings.dart`).
  String get labelKey => switch (this) {
        NStyle.classic => 'styleClassic',
        NStyle.glassLime => 'styleGlassLime',
        NStyle.glassPeach => 'styleGlassPeach',
        NStyle.glassIce => 'styleGlassIce',
        NStyle.glassDarkBlue => 'styleGlassDarkBlue',
        NStyle.glassEmerald => 'styleGlassEmerald',
        NStyle.glassRose => 'styleGlassRose',
        NStyle.glassAmber => 'styleGlassAmber',
        NStyle.minimal => 'styleMinimal',
        NStyle.onyx => 'styleOnyx',
      };

  /// Swatches for the picker: background, card, accent.
  List<Color> get swatch => switch (this) {
        NStyle.classic => const [
            Color(0xFFF3EEE1),
            Color(0xFFFFFFFF),
            Color(0xFFD9F94A)
          ],
        NStyle.glassLime => const [
            Color(0xFF14161A),
            Color(0xFF23262B),
            Color(0xFFD9F94A)
          ],
        NStyle.glassPeach => const [
            Color(0xFF2A1226),
            Color(0xFF3C1F30),
            Color(0xFFFF8F7A)
          ],
        NStyle.glassIce => const [
            Color(0xFF0E1726),
            Color(0xFF17446B),
            Color(0xFF7FD3FF)
          ],
        NStyle.glassDarkBlue => const [
            Color(0xFF070D22),
            Color(0xFF17244C),
            Color(0xFF7C9CFF)
          ],
        NStyle.glassEmerald => const [
            Color(0xFF0C1A16),
            Color(0xFF0A332A),
            Color(0xFFE8C56A)
          ],
        NStyle.glassRose => const [
            Color(0xFF1D0F1E),
            Color(0xFF33202C),
            Color(0xFFFF8FA3)
          ],
        NStyle.glassAmber => const [
            Color(0xFF1B120A),
            Color(0xFF2F2113),
            Color(0xFFFFB454)
          ],
        NStyle.minimal => const [
            Color(0xFFFCFCFA),
            Color(0xFFFFFFFF),
            Color(0xFF14140F)
          ],
        NStyle.onyx => const [
            Color(0xFF0A0A0C),
            Color(0xFF1B1B22),
            Color(0xFFA9E5B2)
          ],
      };
}

/// Deep-navy / charcoal glass with an acid-lime edge.
const _glassLime = NPalette(
  brightness: Brightness.dark,
  ink: Color(0xFFF1F3EC),
  paper: Color(0xFF101216),
  paperAlt: Color(0xFF191C21),
  cream: Color(0xFF171A1F),
  raised: Color(0xFF1E2228),
  lime: Color(0xFFD9F94A),
  pink: Color(0xFFA8E86A),
  blue: Color(0xFF8FD3C8),
  onAccent: Color(0xFF111111),
  spotlight: Color(0xFF1B1F24),
  onSpotlight: Color(0xFFF1F3EC),
  spotlightMuted: Color(0xFF9AA095),
  muted: Color(0xFF98A08F),
  shadow: Color(0xFF000000),
  danger: Color(0xFFFF7A6B),
  weekend: Color(0xFFD9F94A),
  hairline: Color(0x22FFFFFF),
  border: Color(0x24FFFFFF),
  glow: Color(0xFFD9F94A),
  auroraA: Color(0xFF3E5A1E),
  auroraB: Color(0xFF1E5A46),
);

/// Plum ground with coral and apricot light.
const _glassPeach = NPalette(
  brightness: Brightness.dark,
  ink: Color(0xFFFBEBDD),
  paper: Color(0xFF190C18),
  paperAlt: Color(0xFF26111F),
  cream: Color(0xFF231220),
  raised: Color(0xFF2E1826),
  lime: Color(0xFFFF9A6B),
  pink: Color(0xFFFF7B72),
  blue: Color(0xFFCA9BE8),
  onAccent: Color(0xFF1A0A12),
  spotlight: Color(0xFF2C1523),
  onSpotlight: Color(0xFFFBEBDD),
  spotlightMuted: Color(0xFFD7B2A6),
  muted: Color(0xFFC49A92),
  shadow: Color(0xFF000000),
  danger: Color(0xFFFF6B6B),
  weekend: Color(0xFFFFB27A),
  hairline: Color(0x22FFD9C2),
  border: Color(0x2EFFD9C2),
  glow: Color(0xFFFF9A6B),
  auroraA: Color(0xFF7A3E51),
  auroraB: Color(0xFF522E3F),
);

/// Icy slate blue with cyan light.
const _glassIce = NPalette(
  brightness: Brightness.dark,
  ink: Color(0xFFEAF4FF),
  paper: Color(0xFF08111D),
  paperAlt: Color(0xFF0F2336),
  cream: Color(0xFF0D1E30),
  raised: Color(0xFF123049),
  lime: Color(0xFF7FD3FF),
  pink: Color(0xFFB7E6FF),
  blue: Color(0xFF3D8BE0),
  onAccent: Color(0xFF04121E),
  spotlight: Color(0xFF102B44),
  onSpotlight: Color(0xFFEAF4FF),
  spotlightMuted: Color(0xFF9EC0DA),
  muted: Color(0xFF8FAAC4),
  shadow: Color(0xFF000000),
  danger: Color(0xFFFF7B8A),
  weekend: Color(0xFF7FD3FF),
  hairline: Color(0x22FFFFFF),
  border: Color(0x2EFFFFFF),
  glow: Color(0xFF7FD3FF),
  auroraA: Color(0xFF1F324A),
  auroraB: Color(0xFF246295),
);

/// Deep royal-blue glass with indigo light. Distinct from the icy ice look:
/// the ground is more indigo, the accents lean periwinkle/lavender, and the
/// aurora blobs stay in deep blue-indigo rather than slate.
const _glassDarkBlue = NPalette(
  brightness: Brightness.dark,
  ink: Color(0xFFE9EEFB),
  paper: Color(0xFF070D22),
  paperAlt: Color(0xFF0E1A38),
  cream: Color(0xFF0C1530),
  raised: Color(0xFF17244C),
  lime: Color(0xFF7C9CFF),
  pink: Color(0xFFC4B5FD),
  blue: Color(0xFF64B5FF),
  onAccent: Color(0xFF050B1F),
  spotlight: Color(0xFF14224A),
  onSpotlight: Color(0xFFE9EFFF),
  spotlightMuted: Color(0xFFA3B7E6),
  muted: Color(0xFF8A97BC),
  shadow: Color(0xFF000000),
  danger: Color(0xFFFF7B8A),
  weekend: Color(0xFF7C9CFF),
  hairline: Color(0x22BFD0FF),
  border: Color(0x2E6F93FF),
  glow: Color(0xFF7C9CFF),
  auroraA: Color(0xFF1B2452),
  auroraB: Color(0xFF2A4D8F),
);

/// Forest green with mint and gold.
const _glassEmerald = NPalette(
  brightness: Brightness.dark,
  ink: Color(0xFFF3F0E4),
  paper: Color(0xFF07120F),
  paperAlt: Color(0xFF0D211B),
  cream: Color(0xFF0B1C17),
  raised: Color(0xFF0F2A22),
  lime: Color(0xFFE8C56A),
  pink: Color(0xFF7DF0C4),
  blue: Color(0xFF9BE8C6),
  onAccent: Color(0xFF0A1512),
  spotlight: Color(0xFF0E2D24),
  onSpotlight: Color(0xFFF3F0E4),
  spotlightMuted: Color(0xFFA8C7B6),
  muted: Color(0xFF93B5A4),
  shadow: Color(0xFF000000),
  danger: Color(0xFFFF7B6B),
  weekend: Color(0xFFE8C56A),
  hairline: Color(0x22F3F0E4),
  border: Color(0x2EF3F0E4),
  glow: Color(0xFFE8C56A),
  auroraA: Color(0xFF184231),
  auroraB: Color(0xFF2C6B44),
);

/// Deep plum with rose-gold light: a romantic counterpoint to the lime and peach
/// looks — the same glass grammar, a warm pink-plum temperature.
const _glassRose = NPalette(
  brightness: Brightness.dark,
  ink: Color(0xFFFCE8F0),
  paper: Color(0xFF1D0F1E),
  paperAlt: Color(0xFF2B1729),
  cream: Color(0xFF261520),
  raised: Color(0xFF33202C),
  lime: Color(0xFFFF8FA3),
  pink: Color(0xFFFFC2A8),
  blue: Color(0xFFC3A6FF),
  onAccent: Color(0xFF2B0F1E),
  spotlight: Color(0xFF3A1E33),
  onSpotlight: Color(0xFFFCE8F0),
  spotlightMuted: Color(0xFFE0B0C4),
  muted: Color(0xFFC89BB4),
  shadow: Color(0xFF000000),
  danger: Color(0xFFFF7B8A),
  weekend: Color(0xFFFF8FA3),
  hairline: Color(0x22FFB4C8),
  border: Color(0x30FFD0D9),
  glow: Color(0xFFFF8FA3),
  auroraA: Color(0xFF6E2A55),
  auroraB: Color(0xFF3B1F3F),
);

/// Deep bronze with amber light: the warm counterpoint to the emerald look —
/// worn-bronze ground, gold accents, a coral secondary accent.
const _glassAmber = NPalette(
  brightness: Brightness.dark,
  ink: Color(0xFFFDF0DC),
  paper: Color(0xFF1B120A),
  paperAlt: Color(0xFF2B1D0F),
  cream: Color(0xFF231710),
  raised: Color(0xFF2F2113),
  lime: Color(0xFFFFB454),
  pink: Color(0xFFFF7A5C),
  blue: Color(0xFFF5E0B0),
  onAccent: Color(0xFF231005),
  spotlight: Color(0xFF3A2410),
  onSpotlight: Color(0xFFFDF0DC),
  spotlightMuted: Color(0xFFE8CFA3),
  muted: Color(0xFFC9A87E),
  shadow: Color(0xFF000000),
  danger: Color(0xFFFF6B5B),
  weekend: Color(0xFFFFB454),
  hairline: Color(0x24FFBE78),
  border: Color(0x33FFBE78),
  glow: Color(0xFFFFB454),
  auroraA: Color(0xFF6E3E12),
  auroraB: Color(0xFF69282F),
);

/// Plain white paper, one grey, one ink. Deliberately *not* glass: the minimal
/// look is the absence of decoration — no aurora, no tinted cards, no shadow
/// stack, just type on paper with thin rules. Everything else in the app reads
/// through [N], so the whole app quiets down the moment this palette is active.
const _minimal = NPalette(
  brightness: Brightness.light,
  ink: Color(0xFF14140F),
  paper: Color(0xFFFCFCFA),
  paperAlt: Color(0xFFF2F2EE),
  cream: Color(0xFFFFFFFF),
  raised: Color(0xFFFFFFFF),
  lime: Color(0xFF14140F),
  pink: Color(0xFF14140F),
  blue: Color(0xFF5B5B52),
  onAccent: Color(0xFFFFFFFF),
  spotlight: Color(0xFFFFFFFF),
  onSpotlight: Color(0xFF14140F),
  spotlightMuted: Color(0xFF8A8A80),
  muted: Color(0xFF8A8A80),
  shadow: Color(0x00000000),
  danger: Color(0xFFB03A2E),
  weekend: Color(0xFFB03A2E),
  hairline: Color(0xFFDCDCD4),
  border: Color(0xFFD9D9D2),
  glow: Color(0xFFF2F2EE),
  auroraA: Color(0xFFFCFCFA),
  auroraB: Color(0xFFF2F2EE),
);

/// The black look: a true near-black ground, frosted-black cards and four
/// drifting light sources in dark slate/plum, with pastel red/blue/green
/// accents for the important things (the primary accent is the pastel green).
/// Neutral text stays warm near-white; every accent is low-chroma so the
/// surfaces never glow like the other glass looks.
const _onyx = NPalette(
  brightness: Brightness.dark,
  ink: Color(0xFFF2F0EC),
  paper: Color(0xFF0A0A0C),
  paperAlt: Color(0xFF15151B),
  cream: Color(0xFF1B1B22),
  raised: Color(0xFF232330),
  lime: Color(0xFFA9E5B2),
  pink: Color(0xFFF4A19A),
  blue: Color(0xFFA9C6EF),
  onAccent: Color(0xFF101014),
  spotlight: Color(0xFF1E1E27),
  onSpotlight: Color(0xFFF2F0EC),
  spotlightMuted: Color(0xFFA3A3AC),
  muted: Color(0xFF9FA0AA),
  shadow: Color(0xFF000000),
  danger: Color(0xFFFF8B6E),
  weekend: Color(0xFFF4A19A),
  hairline: Color(0x1AFFFFFF),
  border: Color(0x29FFFFFF),
  glow: Color(0xFFA9E5B2),
  auroraA: Color(0xFF20212C),
  auroraB: Color(0xFF1B1A24),
);

/// The palette currently in scope.
///
/// [N] is a *static* API used from several thousand places (`N.ink`,
/// `N.lime`, ...). To let those stay untouched while becoming theme-aware,
/// [StudyFlowTheme] publishes the active palette in a zone-local variable and
/// every getter below reads it. A `const` cannot be built from these anymore,
/// which is exactly why no widget may cache a colour in a `const` expression.
class _ActivePalette {
  static NPalette? _current;
  static NStyle _style = NStyle.classic;
  static NPalette get current => _current ?? NPalette.light;
  static NStyle get style => _style;
}

/// Marks the widget tree as needing a repaint when the active palette changes.
///
/// [N]'s colours are plain getters, so a widget that reads `N.paper` does not
/// register a dependency on the theme by itself. Every page of this app is
/// rebuilt anyway when the locale, router or any provider changes, but a
/// theme switch only changes the enclosing [Theme], so this inherited widget
/// is what makes those getters repaint. It is installed once, high in the
/// tree, and rebuilds its descendants on ANY palette change (including a
/// same-brightness switch between two glass looks, or between the classic
/// light look and a minimal look).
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
      oldWidget.palette != palette;
}

/// Neo-brutalist design tokens for StudyFlow.
///
/// Warm paper background in the light theme, near-black in the dark one, thick
/// outlines, hard (un-blurred) shadow offsets and a small, saturated palette.
class N {
  N._();

  static void activate(NPalette palette, {NStyle? style}) {
    _ActivePalette._current = palette;
    if (style != null) _ActivePalette._style = style;
  }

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

  /// Outline colour for anything drawn with `Border.all`.
  static Color get borderColor => _ActivePalette.current.border;
  static Color get glow => _ActivePalette.current.glow;
  static Color get auroraA => _ActivePalette.current.auroraA;
  static Color get auroraB => _ActivePalette.current.auroraB;
  static bool get isDark => _ActivePalette.current.isDark;

  /// The active look. Glass styles relax the brutalist geometry: 1px edges,
  /// bigger radii and soft blurred shadows instead of hard offset blocks.
  static NStyle get style => _ActivePalette.style;
  static bool get isGlass => style.isGlass;
  static bool get isMinimal => style.isMinimal;

  // ---- geometry ----
  // These used to be `const`; they are now style aware, so glass screens get
  // hairline edges and rounder corners while the classic theme keeps its
  // chunky 3px strokes.
  static double get border => isMinimal ? 1.0 : (isGlass ? 1.0 : 3.0);

  /// Thinner outline for dense widgets (day cells, chips).
  static double get borderThin => (isGlass || isMinimal) ? 1.0 : 2.0;
  static double get radius => isMinimal ? 14.0 : (isGlass ? 24.0 : 18.0);
  static double get radiusSmall =>
      isMinimal ? 10.0 : (isGlass ? 16.0 : 12.0);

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
      isMinimal
          ? const []
          : isGlass
          // Glass cards float: no hard offset blocks, just a wide soft shadow
          // (and a whisper of inner light along the top edge).
          ? [
              // A wide, very soft drop: the contact shadow of a floating pane.
              // Lighter than before (0.35 read as a grey smear under each card).
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.22),
                offset: Offset(0, offset.dy * 1.6),
                blurRadius: 26,
                spreadRadius: -6,
              ),
            ]
          : [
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

  static Border get borderSide =>
      Border.all(color: N.borderColor, width: border);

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
  static ThemeData theme({
    Brightness brightness = Brightness.light,
    NStyle style = NStyle.classic,
  }) {
    final p = NPalette.forStyle(style, brightness: brightness);
    activate(p, style: style);
    final glass = style.isGlass;
    // Glass styles are dark by design and the minimal look is light by design;
    // the Material theme follows that, not the light/dark switch.
    brightness = glass ? Brightness.dark : style.isMinimal
        ? Brightness.light
        : brightness;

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
      scaffoldBackgroundColor: glass ? Colors.transparent : p.paper,
      canvasColor: glass ? Colors.transparent : p.paper,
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
          side: BorderSide(color: p.border, width: border),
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
          borderSide: BorderSide(color: p.border, width: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSmall),
          borderSide: BorderSide(color: p.border, width: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSmall),
          borderSide: BorderSide(color: p.lime, width: glass ? 2 : border),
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
          side: BorderSide(color: p.border, width: border),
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
        side: BorderSide(color: p.border, width: glass ? 1 : 2),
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
          side: BorderSide(color: p.border, width: border),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.cream,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          side: BorderSide(color: p.border, width: border),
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
          side: BorderSide(color: p.border, width: glass ? 1 : 2),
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
    this.style = NStyle.classic,
  });

  final Widget child;
  final Brightness brightness;
  final NStyle style;

  @override
  Widget build(BuildContext context) {
    final palette = NPalette.forStyle(style, brightness: brightness);
    N.activate(palette, style: style);
    return PaletteScope(
      palette: palette,
      child: style.isGlass
          ? _GlassBackdrop(palette: palette, child: child)
          : child,
    );
  }
}

/// The aurora behind every glass screen: the palette's page colour, two large
/// soft radial glows and a faint vignette.
///
/// It moves — very slowly — so the glass never looks like a still image, and it
/// runs on its own [TickerProvider] instead of rebuilding the app: the whole
/// tree paints once, and only this painter is repainted every frame. That is
/// what keeps the animation cheap enough to feel fluid on a phone.
class _GlassBackdrop extends StatefulWidget {
  const _GlassBackdrop({required this.palette, required this.child});

  final NPalette palette;
  final Widget child;

  @override
  State<_GlassBackdrop> createState() => _GlassBackdropState();
}

class _GlassBackdropState extends State<_GlassBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 18),
  );

  /// Built once per app run (see [_buildGrainTile]).
  static ui.Image? _grain;
  ui.Image? get _tile => _grain ??= _buildGrainTile();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Respect "reduce motion" (the OS accessibility switch or a platform-level
    // override): a still aurora is still pretty, and a paused one lets widget
    // tests reach a fixed point.
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    return DecoratedBox(
      // A near-black base wash, then the moving aurora above it. The paint is
      // opaque from the first pixel, so scrolling content never shows a sharp
      // edge or a band of "unpainted" background.
      decoration: BoxDecoration(color: p.paper),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color.lerp(p.paper, p.auroraA, 0.45)!,
                      p.paper,
                      Color.lerp(p.paper, p.auroraB, 0.30)!,
                    ],
                    stops: const [0.0, 0.42, 1.0],
                  ),
                ),
                child: CustomPaint(
                  painter: _AuroraPainter(p, _controller),
                  isComplex: true,
                  willChange: true,
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: RepaintBoundary(
              child: IgnorePointer(
                child: CustomPaint(painter: _GrainPainter(_tile)),
              ),
            ),
          ),
          Positioned.fill(
            child: RepaintBoundary(child: widget.child),
          ),
        ],
      ),
    );
  }
}

/// A faint, static grain layer.
///
/// Dark gradients over big areas show 8-bit banding — the eye reads those steps
/// as smudges/"لک" on the glass themes. A sub-1% dither of random dots breaks
/// the steps up without being visible as texture. It is built once, painted in
/// its own layer, and never repaints.
class _GrainPainter extends CustomPainter {
  _GrainPainter(this.tile);
  final ui.Image? tile;

  @override
  void paint(Canvas canvas, Size size) {
    final image = tile;
    if (image == null) return;
    final shader = ImageShader(
      image,
      TileMode.repeated,
      TileMode.repeated,
      Matrix4.identity().storage,
    );
    // Kept below 8% so it reads as "smooth surface", never as visible texture.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = shader
        ..color = Colors.white.withValues(alpha: 0.07),
    );
  }

  @override
  bool shouldRepaint(covariant _GrainPainter old) => old.tile != tile;
}

/// Builds one 96x96 tile of white noise (alpha-only), used by [_GrainPainter].
ui.Image _buildGrainTile() {
  const size = 96;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final random = math.Random(7); // fixed seed: the same grain every launch
  final paint = Paint();
  for (var i = 0; i < 2600; i++) {
    final v = 0.35 + random.nextDouble() * 0.65;
    paint.color = Colors.white.withValues(alpha: v);
    final r = 0.6 + random.nextDouble() * 0.9;
    canvas.drawCircle(
      Offset(random.nextDouble() * size, random.nextDouble() * size),
      r,
      paint,
    );
  }
  return recorder.endRecording().toImageSync(size, size);
}

class _AuroraPainter extends CustomPainter {
  _AuroraPainter(this.palette, this.animation) : super(repaint: animation);
  final NPalette palette;
  final Animation<double> animation;

  @override
  void paint(Canvas canvas, Size size) {
    void blob(Offset center, double radius, Color color, double alpha) {
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [color.withValues(alpha: alpha), color.withValues(alpha: 0)],
        ).createShader(
          Rect.fromCircle(center: center, radius: radius),
        );
      canvas.drawCircle(center, radius, paint);
    }

    // Four light sources, each drifting on its own slow orbit. The periods are
    // deliberately unequal (18s, 24s, 31s, 41s) so the field never repeats in
    // a way the eye can catch — it just breathes.
    final t = animation.value * 2 * math.pi;
    Offset drift(double phase, double amp, double ex, double ey) => Offset(
          math.cos(t + phase) * size.width * amp * ex,
          math.sin(t * 0.8 + phase) * size.height * amp * ey,
        );

    final w = size.width;
    final h = size.height;

    // Top-right: a large, faint wash.
    blob(Offset(w * 0.92, -h * 0.02) + drift(0, 0.030, 1, 1), w * 0.88,
        palette.lime, 0.20);
    // Upper left: the main coloured light.
    blob(Offset(w * 0.01, h * 0.16) + drift(1.7, 0.045, 1, 1), w * 0.66,
        palette.auroraA, 0.52);
    // Bottom: the second light, counter-orbiting.
    blob(Offset(w * 0.16, h * 0.98) + drift(3.4, 0.050, 1, 0.6), w * 0.84,
        palette.auroraB, 0.44);
    // Right edge: a warm rim.
    blob(Offset(w * 0.98, h * 0.70) + drift(5.1, 0.040, 0.7, 1), w * 0.58,
        palette.pink, 0.14);
  }

  @override
  bool shouldRepaint(covariant _AuroraPainter old) =>
      old.animation != animation || old.palette != palette;
}
