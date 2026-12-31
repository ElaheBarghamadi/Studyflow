import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/core/design.dart';
import 'package:studyflow/features/timer/active_timer_pill.dart';
import 'package:studyflow/features/timer/timer_controller.dart';

import 'helpers.dart';

void main() {
  testWidgets('a running timer shows its pill on the dashboard and hides it',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await pumpApp(tester);

    // No timer running: no pill.
    expect(find.byType(ActiveTimerPill), findsNothing);

    final container = containerOf(tester);
    await container.read(timerProvider.notifier).start();
    await tester.pump();

    expect(find.byType(ActiveTimerPill), findsOneWidget);

    await container.read(timerProvider.notifier).stop();
    await tester.pump();

    expect(find.byType(ActiveTimerPill), findsNothing);

    await tearDownApp(tester);
  });

  testWidgets('the pill shows a pause mark while the timer is paused',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await pumpApp(tester);

    final container = containerOf(tester);
    await container.read(timerProvider.notifier).start();
    await tester.pump();
    await container.read(timerProvider.notifier).pause();
    await tester.pump();

    expect(find.byIcon(Icons.pause_circle_outline), findsOneWidget);

    await container.read(timerProvider.notifier).stop();
    await tester.pump();
    await tearDownApp(tester);
  });
}
