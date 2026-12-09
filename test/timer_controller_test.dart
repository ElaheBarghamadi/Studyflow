import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/features/timer/timer_controller.dart';
import 'package:studyflow/features/timer/timer_engine.dart';

import 'helpers.dart';

void main() {
  void test(String description, Future<void> Function(WidgetTester) body) {
    testWidgets(description, (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await body(tester);
      // Unmount the app (disposes the provider container and its drift
      // streams) and let drift's zero-duration cleanup timers run.
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
    });
  }

  test('configuration updates the timer state', (tester) async {
    await pumpApp(tester);
    // Let the restore microtask run.
    await tester.pumpAndSettle();

    final container = containerOf(tester);
    final c = container.read(timerProvider.notifier);
    c.setMode(TimerMode.countdown);
    c.setCountdownMinutes(15);
    await tester.pumpAndSettle();

    final st = container.read(timerProvider);
    expect(st.mode, TimerMode.countdown);
    expect(st.targetMs, 15 * 60 * 1000);
  });

  test('configuration is locked while the timer is running', (tester) async {
    await pumpApp(tester);
    await tester.pumpAndSettle();

    final container = containerOf(tester);
    final c = container.read(timerProvider.notifier);

    await c.start();
    c.setMode(TimerMode.countdown); // must be ignored
    expect(container.read(timerProvider).mode, TimerMode.stopwatch);

    // Stop early: under 5s so nothing is recorded, and back to idle.
    await c.stop();
    expect(container.read(timerProvider).isIdle, isTrue);
  });

  test('discard throws the timer away', (tester) async {
    await pumpApp(tester);
    await tester.pumpAndSettle();

    final container = containerOf(tester);
    final c = container.read(timerProvider.notifier);

    await c.start();
    expect(container.read(timerProvider).isRunning, isTrue);
    await c.discard();
    expect(container.read(timerProvider).isIdle, isTrue);
  });
}
