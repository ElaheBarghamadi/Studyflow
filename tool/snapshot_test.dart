// Renders the real screens to PNG files so the look can be judged by eye.
// Run with: flutter test tool/snapshot_test.dart  (outputs to build/snaps/)
// Not part of the app; kept out of test/ so `flutter test` stays clean.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/core/design.dart';

import '../test/helpers.dart';

Future<void> _shoot(
  WidgetTester tester,
  NStyle style,
  String route,
  String name,
) async {
  tester.view.physicalSize = const Size(1179, 2556);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  await pumpApp(tester);

  final container = containerOf(tester);
  container.read(styleProvider.notifier).state = style;
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));

  container.read(routerProvider).go(route);
  // The aurora never settles, so step time forward in fixed frames instead of
  // pumpAndSettle.
  for (var i = 0; i < 14; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }

  final boundary = tester.firstRenderObject<RenderRepaintBoundary>(
    find.byType(RepaintBoundary),
  );
  final image = await boundary.toImage(pixelRatio: 1);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  final dir = Directory('build/snaps')..createSync(recursive: true);
  File('${dir.path}/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());

  await tearDownApp(tester);
}

void main() {
  for (final style in [NStyle.glassLime, NStyle.glassIce]) {
    for (final (route, name) in [
      ('/home', 'dashboard'),
      ('/timer', 'timer'),
      ('/analytics', 'analytics'),
      ('/settings', 'settings'),
    ]) {
      testWidgets('snapshot $style $name', (tester) async {
        await _shoot(tester, style, route, '${style.name}_$name');
      });
    }
  }
}
