import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/features/timer/timer_engine.dart';

void main() {
  test(
    'stopwatch derives elapsed from timestamps and survives pause/resume',
    () {
      var s = TimerState.idle().start(1000);
      expect(s.elapsedMs(4000), 3000);
      s = s.pause(4000);
      expect(s.elapsedMs(999999), 3000); // frozen while paused
      s = s.start(10000);
      expect(s.elapsedMs(12000), 5000);
    },
  );

  test('countdown finishes at target and remaining never goes negative', () {
    final s = TimerState.idle(
      mode: TimerMode.countdown,
      targetMs: 60000,
    ).start(0);
    expect(s.isFinished(59999), isFalse);
    expect(s.isFinished(60000), isTrue);
    expect(s.remainingMs(90000), 0);
  });

  test('clock going backwards never yields negative elapsed', () {
    final s = TimerState.idle().start(5000);
    expect(s.elapsedMs(1000), 0);
  });

  test('pomodoro: long break after the 4th focus, then back to focus', () {
    var s = TimerState.idle(mode: TimerMode.pomodoro).start(0);
    for (var i = 1; i <= 3; i++) {
      s = s.nextPomodoro(0);
      expect(s.phase, PomodoroPhase.shortBreak);
      s = s.nextPomodoro(0);
      expect(s.phase, PomodoroPhase.focus);
    }
    s = s.nextPomodoro(0);
    expect(s.phase, PomodoroPhase.longBreak);
    expect(s.targetMs, PomodoroConfig.longMs);
    expect(s.nextPomodoro(0).phase, PomodoroPhase.focus);
  });

  test('pomodoro breaks do not count as study time', () {
    var s = TimerState.idle(mode: TimerMode.pomodoro).start(0);
    expect(s.isCountable, isTrue); // focus
    s = s.nextPomodoro(0);
    expect(s.phase, PomodoroPhase.shortBreak);
    expect(s.isCountable, isFalse);
    s = s.nextPomodoro(0); // back to focus
    expect(s.isCountable, isTrue);
  });

  test('starting an already running timer is a no-op', () {
    final s = TimerState.idle().start(1000).start(5000);
    expect(s.startedAtMs, 1000);
  });

  test('pausing a timer that is not running is a no-op', () {
    final idle = TimerState.idle();
    expect(identical(idle.pause(999), idle), isTrue);
  });

  test('toIdle keeps mode and countdown target', () {
    final s = TimerState.idle(
      mode: TimerMode.countdown,
      targetMs: 90000,
    ).start(0).toIdle();
    expect(s.isIdle, isTrue);
    expect(s.targetMs, 90000);
  });

  test('toIdle keeps the chosen subject', () {
    final s = TimerState.idle(subjectId: 7).start(0).toIdle();
    expect(s.subjectId, 7);
  });

  test('idle targets: stopwatch has none, countdown defaults to 25 min', () {
    expect(TimerState.idle().targetMs, isNull);
    expect(TimerState.idle(mode: TimerMode.countdown).targetMs, 25 * 60 * 1000);
    expect(
      TimerState.idle(mode: TimerMode.pomodoro).targetMs,
      PomodoroConfig.focusMs,
    );
  });
}
