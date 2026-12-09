import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/core/design.dart';
import 'package:studyflow/core/providers.dart';
import 'package:studyflow/core/strings.dart';

import 'helpers.dart';

const _fa = Locale('fa');
String t(String key) => S(_fa).t(key);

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
  testWidgets('the palette flips with the theme and stays readable',
      (tester) async {
    final light = NPalette.light;
    final dark = NPalette.dark;

    // Light: dark ink on cream paper.
    expect(_contrast(light.ink, light.paper), greaterThan(7));
    expect(_contrast(light.ink, light.cream), greaterThan(7));
    // Dark: light ink on near-black.
    expect(_contrast(dark.ink, dark.paper), greaterThan(7));
    expect(_contrast(dark.ink, dark.cream), greaterThan(7));
    // Text on an accent fill is solid ink in both themes.
    expect(_contrast(dark.onAccent, dark.lime), greaterThan(7));
    expect(_contrast(light.onAccent, light.pink), greaterThan(7));
    // Secondary text is dimmer than the body text but still legible.
    expect(_contrast(dark.muted, dark.paper), greaterThan(4.5));
    expect(_contrast(light.muted, light.paper), greaterThan(4.5));
  });

  testWidgets('choosing the dark theme repaints and persists', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text(t('settings')).first);
    await tester.pumpAndSettle();

    final container = containerOf(tester);
    container.read(themeModeProvider.notifier).state = ThemeMode.dark;
    await tester.pumpAndSettle();
    expect(container.read(themeModeProvider), ThemeMode.dark);
    // The palette that is painting the tree really flipped (N resolves from
    // the zone that rendered the last frame).
    await tester.pump();
    expect(N.isDark, isTrue);
    expect(N.paper, NPalette.dark.paper);
    expect(N.ink, NPalette.dark.ink);
  });

  testWidgets('the reminders switch is on by default and can be turned off',
      (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text(t('settings')).first);
    await tester.pumpAndSettle();

    final container = containerOf(tester);
    expect(container.read(notificationsEnabledProvider), isTrue);

    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();

    expect(container.read(notificationsEnabledProvider), isFalse);
  });
}
