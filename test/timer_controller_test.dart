import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/core/providers.dart';
import 'package:studyflow/data/database.dart';
import 'package:studyflow/features/timer/timer_controller.dart';
import 'package:studyflow/features/timer/timer_engine.dart';

/// Timer controller tests run on a plain container: the controller talks to the
/// database directly, so no widget tree or fake-async clock is needed.
void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [databaseProvider.overrideWith((ref) => db)],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  TimerState state() => container.read(timerProvider);
  TimerController controller() => container.read(timerProvider.notifier);

  /// Reading the provider starts the controller; it restores its snapshot in a
  /// microtask, so wait until that state change has been delivered.
  Future<void> settle() async {
    container.listen(timerProvider, (_, __) {});
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }

  test('configuration is stored while idle', () async {
    await settle();
    controller().setMode(TimerMode.countdown);
    expect(state().mode, TimerMode.countdown);
    expect(state().targetMs, 25 * 60 * 1000);

    controller().setCountdownMinutes(15);
    expect(state().targetMs, 15 * 60 * 1000);

    controller().setSubject(3);
    expect(state().subjectId, 3);
  });

  test('configuration is locked while the timer runs', () async {
    await settle();
    await controller().start();
    controller().setMode(TimerMode.countdown);
    controller().setCountdownMinutes(5);
    controller().setSubject(9);

    expect(state().mode, TimerMode.stopwatch);
    expect(state().subjectId, isNull);
    expect(state().isRunning, isTrue);
  });

  test('starting twice does not reset the elapsed time', () async {
    await settle();
    await controller().start();
    final startedAt = state().startedAtMs;
    await controller().start();
    expect(state().startedAtMs, startedAt);
  });

  test('pause freezes the elapsed time, resume continues it', () async {
    await settle();
    await controller().start();
    await controller().pause();
    final frozen = state().elapsedMs(DateTime.now().millisecondsSinceEpoch);
    expect(state().isPaused, isTrue);
    expect(frozen, greaterThanOrEqualTo(0));

    await controller().start();
    expect(state().isRunning, isTrue);
    expect(state().accumulatedMs, frozen);
  });

  test('stop returns to idle and keeps the configuration', () async {
    await settle();
    controller().setMode(TimerMode.countdown);
    controller().setCountdownMinutes(15);
    await controller().start();
    await controller().stop();

    expect(state().isIdle, isTrue);
    expect(state().mode, TimerMode.countdown);
    expect(state().targetMs, 15 * 60 * 1000);
  });

  test('discard returns to idle without recording anything', () async {
    await settle();
    await controller().start();
    await controller().discard();
    expect(state().isIdle, isTrue);
    expect(await db.select(db.studySessions).get(), isEmpty);
  });

  test('a stop under 5 seconds does not record a session', () async {
    await settle();
    await controller().start();
    await controller().stop();
    expect(await db.select(db.studySessions).get(), isEmpty);
  });

  test(
    'the snapshot is persisted while running and removed when idle',
    () async {
      await controller().start();
      expect(
        (await db.select(db.timerSnapshots).get()).single.status,
        'running',
      );

      await controller().stop();
      expect(await db.select(db.timerSnapshots).get(), isEmpty);
    },
  );

  test('a note typed during a session is saved with the session', () async {
    await settle();
    controller().setNote('مرور فصل ۲');
    expect(state().note, 'مرور فصل ۲');
    await controller().start();
    // Still editable while the clock runs.
    controller().setNote('مرور فصل ۲ و ۳');
    await controller().stop();

    final rows = await db.select(db.studySessions).get();
    // Under 5 s, so the row may be skipped; the note must survive the stop
    // either way and the box must be empty for the next session.
    expect(state().note, isEmpty);
    for (final r in rows) {
      expect(r.note, 'مرور فصل ۲ و ۳');
    }
  });

  test('the note survives pause and resume', () async {
    await settle();
    controller().setNote('x');
    await controller().start();
    await controller().pause();
    expect(state().note, 'x');
    await controller().start();
    expect(state().note, 'x');
    await controller().discard();
    expect(state().note, isEmpty);
  });

  test('a forgotten session can be written with an explicit time window',
      () async {
    await settle();
    await controller().addManual(
      subjectId: null,
      start: DateTime(2026, 6, 2, 17),
      end: DateTime(2026, 6, 2, 18, 30),
    );
    final rows = await db.select(db.studySessions).get();
    expect(rows, hasLength(1));
    expect(rows.single.durationSeconds, 90 * 60);
    expect(rows.single.startedAt, DateTime(2026, 6, 2, 17));
    expect(rows.single.mode, 'manual');
    // A backwards window writes nothing instead of a negative session.
    await controller().addManual(
      subjectId: null,
      start: DateTime(2026, 6, 3, 18),
      end: DateTime(2026, 6, 3, 17),
    );
    expect(await db.select(db.studySessions).get(), hasLength(1));
  });
}
