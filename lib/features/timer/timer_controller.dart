import 'dart:async';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart' show SystemSound, SystemSoundType;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers.dart';
import '../../data/database.dart';
import 'timer_engine.dart';

final timerProvider =
    NotifierProvider<TimerController, TimerState>(TimerController.new);

class TimerController extends Notifier<TimerState> {
  Timer? _ticker;
  static const _minSessionMs = 5000;

  AppDatabase get _db => ref.read(databaseProvider);
  int get _now => DateTime.now().millisecondsSinceEpoch;

  @override
  TimerState build() {
    ref.onDispose(() => _ticker?.cancel());
    Future.microtask(_restore);
    return TimerState.idle();
  }

  // ---- configuration (only while idle) ----
  void setMode(TimerMode m) {
    if (!state.isIdle) return;
    state = TimerState.idle(mode: m, subjectId: state.subjectId);
  }

  void setSubject(int? id) {
    if (!state.isIdle) return;
    state = TimerState.idle(mode: state.mode, targetMs: state.targetMs, subjectId: id);
  }

  void setCountdownMinutes(int minutes) {
    if (!state.isIdle || state.mode != TimerMode.countdown) return;
    state = TimerState.idle(
        mode: TimerMode.countdown,
        targetMs: minutes * 60 * 1000,
        subjectId: state.subjectId);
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
    final countable =
        state.mode != TimerMode.pomodoro || state.phase == PomodoroPhase.focus;
    if (countable) await _record(elapsed);
    _ticker?.cancel();
    state = state.toIdle();
    await _persist();
  }

  // ---- internals ----
  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _check());
  }

  Future<void> _check() async {
    final now = _now;
    if (!state.isFinished(now)) return;
    SystemSound.play(SystemSoundType.alert);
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
    }
    await _persist();
  }

  Future<void> _record(int ms) async {
    if (ms < _minSessionMs) return;
    final end = DateTime.now();
    await ref.read(repoProvider).addSession(
          subjectId: state.subjectId,
          start: end.subtract(Duration(milliseconds: ms)),
          end: end,
          seconds: ms ~/ 1000,
          mode: state.mode.name,
        );
  }

  Future<void> _persist() async {
    try {
      final t = _db.timerSnapshots;
      if (state.isIdle) {
        await (_db.delete(t)..where((r) => r.id.equals(1))).go();
        return;
      }
      await _db.into(t).insertOnConflictUpdate(TimerSnapshotsCompanion.insert(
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
          ));
    } catch (_) {
      // Persistence is best-effort; never crash the timer UI.
    }
  }

  Future<void> _restore() async {
    try {
      final t = _db.timerSnapshots;
      final row = await (_db.select(t)..where((r) => r.id.equals(1))).getSingleOrNull();
      if (row == null) return;
      final restored = TimerState(
        mode: TimerMode.values.byName(row.mode),
        status: TimerStatus.values.byName(row.status),
        subjectId: row.subjectId,
        startedAtMs: row.startedAtMs,
        accumulatedMs: row.accumulatedMs,
        targetMs: row.targetMs,
        phase: PomodoroPhase.values
            .byName(row.pomodoroPhase ?? PomodoroPhase.focus.name),
        cycle: row.cycle,
      );
      if (restored.isIdle) return;
      state = restored;
      if (state.isRunning) {
        _startTicker();
        await _check(); // finished while the app was closed
      }
    } catch (_) {
      state = TimerState.idle();
    }
  }
}
