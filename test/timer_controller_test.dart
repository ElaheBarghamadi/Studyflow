import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/features/timer/timer_controller.dart';
import 'package:studyflow/features/timer/timer_engine.dart';

import 'helpers.dart';

void main() {
  setUp(useWideViewport);
  tearDown(resetViewport);

  testWidgets('configuration updates the timer state', (tester) async {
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

  testWidgets('configuration is locked while the timer is running',
      (tester) async {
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

  testWidgets('discard throws the timer away', (tester) async {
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
