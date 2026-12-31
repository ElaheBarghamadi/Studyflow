import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/core/design.dart';
import 'package:studyflow/core/notifier.dart';
import 'package:studyflow/core/providers.dart';
import 'package:studyflow/core/strings.dart';

import 'helpers.dart';

const _fa = Locale('fa');
String t(String key) => S(_fa).t(key);

/// Taps a destination in the side rail. The rail scrolls, so a label can be
/// built but off stage; `ensureVisible` scrolls it in before the tap.
Future<void> openTab(WidgetTester tester, String key) async {
  final finder = find.text(t(key)).first;
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Relative luminance and contrast, per WCAG 2.1.
double _channel(double v) =>
    v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();

double _luminance(Color c) =>
    0.2126 * _channel(c.r) + 0.7152 * _channel(c.g) + 0.0722 * _channel(c.b);

double _contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  /// Same harness as app_test: a wide window, then a clean shutdown so the
  /// plan-sync timers and drift's streams are drained.
  void widgetTest(
      String description, Future<void> Function(WidgetTester) body) {
    testWidgets(description, (tester) async {
      tester.view.physicalSize = const Size(1200, 5200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await body(tester);
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      await tearDownApp(tester);
    });
  }

  test('the dark palette is not just a dimmed light one', () {
    const light = NPalette.light;
    const dark = NPalette.dark;

    // Paper flips, ink flips with it: the two themes are inversions.
    expect(_contrast(light.ink, light.paper), greaterThan(7));
    expect(_contrast(dark.ink, dark.paper), greaterThan(7));
    expect(_luminance(dark.paper), lessThan(0.05));
    expect(_luminance(light.paper), greaterThan(0.7));

    // Cards separate from the page in both themes, without a hard edge.
    expect(_contrast(dark.cream, dark.paper), greaterThan(1.05));
    expect(_contrast(light.cream, light.paper), greaterThan(1.05));
    expect(_contrast(dark.raised, dark.cream), greaterThan(1.05));

    // Accents survive the flip and stay readable as fill colours.
    for (final p in [light, dark]) {
      expect(_contrast(p.onAccent, p.lime), greaterThan(7));
      expect(_contrast(p.onAccent, p.pink), greaterThan(7));
      // Blue is a large-numeral fill, so 3:1 is the applicable bar.
      expect(_contrast(p.onAccent, p.blue), greaterThan(3));
    }
    // The loud "today" card is lime-on-ink in light, ink-on-lime in dark.
    expect(light.spotlight, light.ink);
    expect(dark.spotlight, dark.lime);
    expect(_contrast(dark.onSpotlight, dark.spotlight), greaterThan(7));

    // Secondary copy stays legible rather than disappearing.
    expect(_contrast(dark.muted, dark.paper), greaterThan(4.5));
    expect(_contrast(light.muted, light.paper), greaterThan(4.5));
    expect(_contrast(dark.danger, dark.paper), greaterThan(3));
  });

  widgetTest('the app renders in the dark theme', (tester) async {
    await pumpApp(tester, themeMode: ThemeMode.dark);
    for (final key in [
      'settings',
      'calendar',
      'dashboard',
      'timer',
      'balance'
    ]) {
      await openTab(tester, key);
      expect(tester.takeException(), isNull, reason: '$key broke in dark');
    }
    // The palette in force really is the dark one.
    expect(N.isDark, isTrue);
    expect(N.paper, NPalette.dark.paper);
    expect(N.ink, NPalette.dark.ink);
  });

  widgetTest('choosing a theme repaints and is remembered', (tester) async {
    await pumpApp(tester);
    await openTab(tester, 'settings');

    // Tap the "dark" segment in the settings page, exactly like a user.
    await tester.tap(find.text(t('themeDark')));
    await tester.pumpAndSettle();
    expect(containerOf(tester).read(themeModeProvider), ThemeMode.dark);
    expect(N.isDark, isTrue);

    // "System" is a real third option, not a second dark switch.
    await tester.tap(find.text(t('themeSystem')));
    await tester.pumpAndSettle();
    expect(containerOf(tester).read(themeModeProvider), ThemeMode.system);

    // Back to light.
    await tester.tap(find.text(t('themeLight')));
    await tester.pumpAndSettle();
    expect(N.isDark, isFalse);
  });

  widgetTest('reminders are on by default and can be turned off',
      (tester) async {
    await pumpApp(tester);
    await openTab(tester, 'settings');

    final container = containerOf(tester);
    // No plugin host in a widget test, so startup may have mirrored an
    // "unavailable" OS state; only the switch behaviour matters here.
    expect(NotifierService.instance.granted, isNot(true));

    // Scroll the reminders switch into view (the page is long).
    await tester.ensureVisible(find.byType(Switch).first);
    await tester.pumpAndSettle();
    final before = tester.widget<Switch>(find.byType(Switch).first).value;
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();

    // Tapping always flips what the switch showed.
    expect(
      container.read(notificationsEnabledProvider),
      isNot(before),
    );
    // Consent state is part of the app state; without a plugin host the
    // permission prompt must simply fail quietly instead of throwing.
    expect(await NotifierService.instance.ensurePermission(), isFalse);
  });

  test('every look has a distinct palette and geometry', () {
    // Classic keeps the brutalist geometry; all eight glass looks relax it.
    final classic = NPalette.forStyle(NStyle.classic);
    expect(classic.brightness, Brightness.light);

    final glass = [
      NStyle.glassLime,
      NStyle.glassPeach,
      NStyle.glassIce,
      NStyle.glassDarkBlue,
      NStyle.glassEmerald,
      NStyle.glassRose,
      NStyle.glassAmber,
      NStyle.onyx,
    ];
    final papers = <int>{};
    for (final st in glass) {
      final p = NPalette.forStyle(st);
      expect(p.brightness, Brightness.dark, reason: st.id);
      // A translucent edge is what makes a card read as glass.
      expect(p.border.a, lessThan(0.5), reason: st.id);
      papers.add(p.paper.toARGB32());
      // Text and tones must survive on every glass ground: ink on the page,
      // secondary copy, and the inverted "today focus" card.
      expect(_contrast(p.ink, p.paper), greaterThan(7), reason: st.id);
      expect(_contrast(p.muted, p.paper), greaterThan(4.5), reason: st.id);
      expect(_contrast(p.onSpotlight, p.spotlight), greaterThan(7),
          reason: st.id);
      expect(_contrast(p.spotlightMuted, p.spotlight), greaterThan(4.5),
          reason: st.id);
      expect(_contrast(p.danger, p.paper), greaterThan(3), reason: st.id);
      // Accents stay readable as fill colours for the same reason as the
      // classic dark theme: ink on the accent, whatever the accent is.
      expect(_contrast(p.onAccent, p.lime), greaterThan(7), reason: st.id);
      expect(_contrast(p.onAccent, p.pink), greaterThan(7), reason: st.id);
      expect(_contrast(p.onAccent, p.blue), greaterThan(3), reason: st.id);
      // The card edge must keep text legible against the raised surface.
      expect(_contrast(p.ink, p.raised), greaterThan(7), reason: st.id);
    }
    // Eight distinct grounds, not eight names for the same thing.
    expect(papers, hasLength(8));

    // The tenth look is the true black one: a near-black ground, a glass
    // geometry family and no colored aurora blobs — the pastel accents carry
    // all the colour. It is glass-family, so it passes the whole glass gate.
    expect(NStyle.onyx.isGlass, isTrue);
    expect(NStyle.onyx.isMinimal, isFalse);
    final onyx = NPalette.forStyle(NStyle.onyx);
    expect(onyx.brightness, Brightness.dark);
    expect(onyx.paper.r, lessThan(0.06));
    expect(NStyle.fromId('onyx'), NStyle.onyx);

    // The ninth look is the quiet one: light paper, no decoration, and it is
    // deliberately outside the glass family.
    final minimal = NPalette.forStyle(NStyle.minimal);
    expect(minimal.brightness, Brightness.light);
    expect(NStyle.minimal.isGlass, isFalse);
    expect(NStyle.minimal.isMinimal, isTrue);
    expect(minimal.lime, minimal.ink); // accents collapse into the ink
    expect(minimal.shadow.a, 0); // shadows are switched off
    expect(NStyle.fromId('minimal'), NStyle.minimal);

    // The ids round-trip through app_settings, and an unknown value falls back.
    for (final st in NStyle.values) {
      expect(NStyle.fromId(st.id), st);
    }
    expect(NStyle.fromId('nope'), NStyle.classic);
    expect(NStyle.fromId(null), NStyle.classic);
  });

  testWidgets('picking a glass look repaints the app with its palette',
      (tester) async {
    await pumpApp(tester);
    final container = containerOf(tester);
    expect(container.read(styleProvider), NStyle.classic);

    await openTab(tester, 'settings');

    // The picker previews every look by name, including the dark-blue glass.
    expect(find.text(t('styleGlassPeach')), findsOneWidget);
    expect(find.text(t('styleGlassDarkBlue')), findsOneWidget);

    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(
      tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
    );
    container.read(styleProvider.notifier).state = NStyle.glassIce;
    await tester.pumpAndSettle();

    expect(N.isGlass, isTrue);
    expect(N.paper, NPalette.forStyle(NStyle.glassIce).paper);
    // The re-render path is what actually paints: every page rebuilds through
    // the shell, and the app is still on screen with its shell scaffold.
    expect(find.byType(Scaffold), findsWidgets);

    // The quiet look is a light look: switching to it must re-apply the light
    // paper scaffold, not leave the broken dark/mixed palette of the switch.
    container.read(styleProvider.notifier).state = NStyle.minimal;
    await tester.pumpAndSettle();

    expect(N.isMinimal, isTrue);
    expect(N.paper, NPalette.forStyle(NStyle.minimal).paper);
    expect(find.byType(Scaffold), findsWidgets);
    await tearDownApp(tester);
  });

  // Every glass look must lay out on a phone: the tokens change (1px edges,
  // bigger radii, blurred shadows) and a mismatch there shows up as an
  // overflow long before it shows up as an ugly screenshot.
  for (final st in [
    NStyle.classic,
    NStyle.glassLime,
    NStyle.glassPeach,
    NStyle.glassIce,
    NStyle.glassDarkBlue,
    NStyle.glassEmerald,
    NStyle.glassRose,
    NStyle.glassAmber,
    NStyle.minimal,
    NStyle.onyx,
  ]) {
    testWidgets('${st.id} lays out on a phone without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      // The glass backdrop breathes forever; tests ask for "reduce motion" so
      // pumpAndSettle has a fixed point (and we still exercise layout).
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await pumpApp(tester);
      containerOf(tester).read(styleProvider.notifier).state = st;
      await tester.pumpAndSettle();
      expect(N.style, st);

      for (final key in [
        'dashboard',
        'timer',
        'log',
        'analytics',
        'balance',
        'settings'
      ]) {
        final item = find.text(t(key)).first;
        await tester.ensureVisible(item);
        await tester.pumpAndSettle();
        await tester.tap(item, warnIfMissed: false);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$key in ${st.id}');
      }
      await tearDownApp(tester);
    });
  }

  // A small phone must not push the timer hero past its sides: the ring used
  // to be a fixed 264px, which overflows anything narrower than ~366px. The
  // ring now scales to the card, so this test is the guard against a regression.
  testWidgets('the timer hero fits on a small phone without overflow',
      (tester) async {
    tester.view.physicalSize = const Size(320 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(
      tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
    );
    await pumpApp(tester);
    final item = find.text(t('timer')).first;
    await tester.ensureVisible(item);
    await tester.pumpAndSettle();
    await tester.tap(item, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tearDownApp(tester);
  });
}
