// TEMPORARY: renders screens to base64 text so CI can hand them back for a
// visual check. Deleted once the look has been reviewed.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/core/design.dart';
import 'package:studyflow/core/providers.dart';
import 'package:studyflow/core/router.dart';

import 'helpers.dart';

Future<void> _loadFonts() async {
  for (final (family, path) in [
    ('Vazirmatn', 'assets/fonts/Vazirmatn-Regular.ttf'),
    ('Vazirmatn', 'assets/fonts/Vazirmatn-Bold.ttf'),
    ('Vazirmatn', 'assets/fonts/Vazirmatn-Black.ttf'),
  ]) {
    final loader = FontLoader(family)
      ..addFont(
        Future.value(ByteData.sublistView(File(path).readAsBytesSync())),
      );
    await loader.load();
  }
}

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
  for (var i = 0; i < 14; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }

  final boundary = tester.firstRenderObject<RenderRepaintBoundary>(
    find.byType(RepaintBoundary),
  );
  final image = await boundary.toImage(pixelRatio: 0.6);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  Directory('.ci').createSync(recursive: true);
  File('.ci/snap-$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  File('.ci/snap-$name.txt')
      .writeAsStringSync(base64Encode(bytes.buffer.asUint8List()));

  await tearDownApp(tester);
}

void main() {
  setUpAll(_loadFonts);
  for (final style in [NStyle.glassLime, NStyle.glassIce]) {
    for (final (route, name) in [
      ('/home', 'dashboard'),
      ('/timer', 'timer'),
    ]) {
      testWidgets('snap ${style.name} $name', (tester) async {
        await _shoot(tester, style, route, '${style.name}-$name');
      });
    }
  }
}
