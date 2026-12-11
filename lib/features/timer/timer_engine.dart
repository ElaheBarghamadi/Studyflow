import 'dart:math';

enum TimerMode { stopwatch, countdown, pomodoro }

enum TimerStatus { idle, running, paused }

enum PomodoroPhase { focus, shortBreak, longBreak }

class PomodoroConfig {
  static const focusMs = 25 * 60 * 1000;
  static const shortMs = 5 * 60 * 1000;
  static const longMs = 15 * 60 * 1000;
  static const cyclesBeforeLong = 4;

  static int durationOf(PomodoroPhase p) => switch (p) {
        PomodoroPhase.focus => focusMs,
        PomodoroPhase.shortBreak => shortMs,
        PomodoroPhase.longBreak => longMs,
      };
}

/// Immutable timer state. Elapsed time is ALWAYS derived from timestamps
/// (startedAtMs + accumulatedMs), never from a ticking counter, so it stays
/// correct across backgrounding, app kills and restarts.
class TimerState {
  const TimerState({
    required this.mode,
    required this.status,
    this.subjectId,
    this.startedAtMs,
    this.accumulatedMs = 0,
    this.targetMs,
    this.phase = PomodoroPhase.focus,
    this.cycle = 0,
    this.note = '',
  });

  factory TimerState.idle({
    TimerMode mode = TimerMode.stopwatch,
    int? targetMs,
    int? subjectId,
  }) =>
      TimerState(
        mode: mode,
        status: TimerStatus.idle,
        subjectId: subjectId,
        targetMs: switch (mode) {
          TimerMode.stopwatch => null,
          TimerMode.countdown => targetMs ?? 25 * 60 * 1000,
          TimerMode.pomodoro => PomodoroConfig.focusMs,
        },
      );

  final TimerMode mode;
  final TimerStatus status;
  final int? subjectId;
  final int? startedAtMs;
  final int accumulatedMs;
  final int? targetMs;
  final PomodoroPhase phase;
  final int cycle;

  /// What this session is about. Kept in memory (not in the crash snapshot):
  /// it is written to the session row when the timer finishes.
  final String note;

  bool get isIdle => status == TimerStatus.idle;
  bool get isRunning => status == TimerStatus.running;
  bool get isPaused => status == TimerStatus.paused;

  /// Whether the time currently being measured counts as study time.
  bool get isCountable =>
      mode != TimerMode.pomodoro || phase == PomodoroPhase.focus;

  int elapsedMs(int nowMs) {
    if (isRunning && startedAtMs != null) {
      return accumulatedMs + max(0, nowMs - startedAtMs!);
    }
    return accumulatedMs;
  }

  int? remainingMs(int nowMs) {
    if (targetMs == null) return null;
    return max(0, targetMs! - elapsedMs(nowMs));
  }

  bool isFinished(int nowMs) =>
      isRunning && targetMs != null && elapsedMs(nowMs) >= targetMs!;

  /// Starts from idle, or resumes from paused.
  /// Starting an already running timer is a no-op (double taps must not reset
  /// the elapsed clock).
  TimerState start(int nowMs) => isRunning
      ? this
      : TimerState(
          mode: mode,
          status: TimerStatus.running,
          subjectId: subjectId,
          startedAtMs: nowMs,
          accumulatedMs: accumulatedMs,
          targetMs: targetMs,
          phase: phase,
          cycle: cycle,
          note: note,
        );

  TimerState pause(int nowMs) => !isRunning
      ? this
      : TimerState(
          mode: mode,
          status: TimerStatus.paused,
          subjectId: subjectId,
          accumulatedMs: elapsedMs(nowMs),
          targetMs: targetMs,
          phase: phase,
          cycle: cycle,
          note: note,
        );

  /// A copy with a different note (the only field the UI edits in place).
  TimerState withNote(String value) => TimerState(
        mode: mode,
        status: status,
        subjectId: subjectId,
        startedAtMs: startedAtMs,
        accumulatedMs: accumulatedMs,
        targetMs: targetMs,
        phase: phase,
        cycle: cycle,
        note: value,
      );

  /// Back to idle, keeping mode, subject and (for countdown) the target.
  /// The note is cleared unless one is passed in.
  TimerState toIdle({String note = ''}) =>
      TimerState.idle(mode: mode, targetMs: targetMs, subjectId: subjectId)
          .withNote(note);

  /// Pomodoro: the running state of the phase that follows the current one.
  TimerState nextPomodoro(int nowMs) {
    var nextCycle = cycle;
    PomodoroPhase next;
    if (phase == PomodoroPhase.focus) {
      nextCycle = cycle + 1;
      next = nextCycle % PomodoroConfig.cyclesBeforeLong == 0
          ? PomodoroPhase.longBreak
          : PomodoroPhase.shortBreak;
    } else {
      next = PomodoroPhase.focus;
    }
    return TimerState(
      mode: TimerMode.pomodoro,
      status: TimerStatus.running,
      subjectId: subjectId,
      startedAtMs: nowMs,
      targetMs: PomodoroConfig.durationOf(next),
      phase: next,
      cycle: nextCycle,
    );
  }
}
