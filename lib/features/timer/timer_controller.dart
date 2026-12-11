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

  /// The session note. Editable at any time (also while the clock runs), and
  /// stored with the session when it is saved.
  void setNote(String note) {
    state = state.withNote(note);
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
    // The note now belongs to the saved session, so the next one starts clean.
    state = state.toIdle();
    await _persist();
  }

  /// Throws the running timer away without recording anything.
  /// Records a study block the timer never saw: "I studied yesterday from 17:00
  /// to 18:30 and forgot to start it". Writes a normal session row, so it shows
  /// up in the calendar, the analytics and the log exactly like a timed one.
  Future<void> addManual({
    required int? subjectId,
    required DateTime start,
    required DateTime end,
    String? note,
  }) async {
    final seconds = end.difference(start).inSeconds;
    if (seconds <= 0) return;
    final id = await ref.read(repoProvider).addSession(
          subjectId: subjectId,
          start: start,
          end: end,
          seconds: seconds,
          mode: 'manual',
          note: note,
        );
    // A typed-in block is a study block like any other: it goes to the log too,
    // so the day's notebook is the whole story and not half of it.
    if (subjectId != null) {
      await _logBlock(
        sessionId: id,
        subjectId: subjectId,
        start: start,
        seconds: seconds,
        note: note,
      );
    }
  }

  /// Writes the log entry that belongs to a finished session. Never throws: a
  /// notebook entry failing must not take the recorded session with it.
  Future<void> _logBlock({
    required int sessionId,
    required int subjectId,
    required DateTime start,
    required int seconds,
    String? note,
  }) async {
    try {
      await ref.read(repoProvider).logSession(
            sessionId: sessionId,
            subjectId: subjectId,
            start: start,
            seconds: seconds,
            note: note,
          );
    } catch (_) {
      // The session is already saved; the log entry is a convenience.
    }
  }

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
    // focus block, a break or a countdown is over. The copy follows what just
    // happened instead of always saying "back to focus".
    unawaited(NotifierService.instance.phaseFinished(state));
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
    final start = end.subtract(Duration(milliseconds: ms));
    final subjectId = state.subjectId;
    // The note is cleared when the state goes idle, so take it now.
    final note = state.note;
    try {
      final id = await ref.read(repoProvider).addSession(
            subjectId: subjectId,
            start: start,
            end: end,
            seconds: ms ~/ 1000,
            mode: state.mode.name,
            note: note,
          );
      if (subjectId != null) {
        await _logBlock(
          sessionId: id,
          subjectId: subjectId,
          start: start,
          seconds: ms ~/ 1000,
          note: note,
        );
      }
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
      await _db.into(t).insertOnConflictUpdate(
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
      )..where((r) => r.id.equals(1)))
          .getSingleOrNull();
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
        )..where((r) => r.id.equals(1)))
            .go();
      } catch (_) {}
    }
  }
}
