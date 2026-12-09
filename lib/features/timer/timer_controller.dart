import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart' show SystemSound, SystemSoundType;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/notifier.dart';
import '../../core/providers.dart';
import '../../data/database.dart';
import 'timer_engine.dart';

final timerProvider = NotifierProvider<TimerController, TimerState>(
  TimerController.new,
);

class TimerController extends Notifier<TimerState> {
  Timer? _ticker;
  bool _disposed = false;
  static const _minSessionMs = 5000;

  AppDatabase get _db => ref.read(databaseProvider);
  int get _now => DateTime.now().millisecondsSinceEpoch;

  @override
  TimerState build() {
    ref.onDispose(() {
      _disposed = true;
      _ticker?.cancel();
    });
    Future.microtask(_restore);
    return TimerState.idle();
  }

  // ---- configuration (only while idle) ----
  void setMode(TimerMode m) {
    if (!state.isIdle) return;
    state = TimerState.idle(mode: m, subjectId: state.subjectId);
    unawaited(_persist());
  }

  void setSubject(int? id) {
    if (!state.isIdle) return;
    state = TimerState.idle(
      mode: state.mode,
      targetMs: state.targetMs,
      subjectId: id,
    );
    unawaited(_persist());
  }

  void setCountdownMinutes(int minutes) {
    if (!state.isIdle || state.mode != TimerMode.countdown || minutes <= 0) {
      return;
    }
    state = TimerState.idle(
      mode: TimerMode.countdown,
      targetMs: minutes * 60 * 1000,
      subjectId: state.subjectId,
    );
    unawaited(_persist());
  }

  // ---- controls ----
  Future<void> start() async {
    if (state.isRunning) return;
    state = state.start(_now);
    _startTicker();
    await _persist();
  }

  Future<void> pause() async {
    if (!state.isRunning) return;
    state = state.pause(_now);
    _ticker?.cancel();
    await _persist();
  }

  /// Finish early: saves the elapsed time (if long enough) and resets.
  Future<void> stop() async {
    if (state.isIdle) return;
    final elapsed = state.elapsedMs(_now);
    if (state.isCountable) await _record(elapsed);
    _ticker?.cancel();
    state = state.toIdle();
    await _persist();
  }

  /// Throws the running timer away without recording anything.
  Future<void> discard() async {
    if (state.isIdle) return;
    _ticker?.cancel();
    state = state.toIdle();
    await _persist();
  }

  // ---- internals ----
  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      unawaited(_check());
    });
  }

  Future<void> _check() async {
    if (_disposed) return;
    final now = _now;
    if (!state.isFinished(now)) return;
    SystemSound.play(SystemSoundType.alert);
    // Remind even if the app is in the background: the phone buzzes when a
    // focus block or a break is over.
    final focusEnded =
        state.mode == TimerMode.pomodoro && state.phase == PomodoroPhase.focus;
    unawaited(
      NotifierService.instance.phaseFinished(
        focusEnded: focusEnded,
        faBody: 'بلوک تمرکز تمام شد؛ چند دقیقه استراحت کن.',
        enBody: 'Break is over; back to focus.',
      ),
    );
    switch (state.mode) {
      case TimerMode.stopwatch:
        return;
      case TimerMode.countdown:
        await _record(state.targetMs!);
        _ticker?.cancel();
        state = state.toIdle();
      case TimerMode.pomodoro:
        if (state.phase == PomodoroPhase.focus) await _record(state.targetMs!);
        state = state.nextPomodoro(now);
        unawaited(_persist());
        return;
    }
    await _persist();
  }

  Future<void> _record(int ms) async {
    if (ms < _minSessionMs) return;
    final end = DateTime.now();
    try {
      await ref
          .read(repoProvider)
          .addSession(
            subjectId: state.subjectId,
            start: end.subtract(Duration(milliseconds: ms)),
            end: end,
            seconds: ms ~/ 1000,
            mode: state.mode.name,
          );
    } catch (_) {
      // Never let a failed write kill the timer.
    }
  }

  Future<void> _persist() async {
    try {
      final t = _db.timerSnapshots;
      if (state.isIdle) {
        await (_db.delete(t)..where((r) => r.id.equals(1))).go();
        return;
      }
      await _db
          .into(t)
          .insertOnConflictUpdate(
            TimerSnapshotsCompanion.insert(
              id: const Value(1),
              mode: state.mode.name,
              status: state.status.name,
              updatedAtMs: _now,
              subjectId: Value(state.subjectId),
              startedAtMs: Value(state.startedAtMs),
              accumulatedMs: Value(state.accumulatedMs),
              targetMs: Value(state.targetMs),
              pomodoroPhase: Value(state.phase.name),
              cycle: Value(state.cycle),
            ),
          );
    } catch (_) {
      // Persistence is best-effort; never crash the timer UI.
    }
  }

  Future<void> _restore() async {
    if (_disposed) return;
    try {
      final t = _db.timerSnapshots;
      final row = await (_db.select(
        t,
      )..where((r) => r.id.equals(1))).getSingleOrNull();
      if (row == null || _disposed) return;
      final restored = TimerState(
        mode: TimerMode.values.byName(row.mode),
        status: TimerStatus.values.byName(row.status),
        subjectId: row.subjectId,
        startedAtMs: row.startedAtMs,
        accumulatedMs: row.accumulatedMs,
        targetMs: row.targetMs,
        phase: PomodoroPhase.values.byName(
          row.pomodoroPhase ?? PomodoroPhase.focus.name,
        ),
        cycle: row.cycle,
      );
      if (restored.isIdle) return;
      // Do not clobber a timer the user started while the restore was running.
      if (!state.isIdle) return;
      state = restored;
      if (state.isRunning) {
        _startTicker();
        await _check(); // finished while the app was closed
      }
    } catch (_) {
      // A corrupt/legacy snapshot must never block startup.
      if (!_disposed) state = TimerState.idle();
      try {
        await (_db.delete(
          _db.timerSnapshots,
        )..where((r) => r.id.equals(1))).go();
      } catch (_) {}
    }
  }
}
