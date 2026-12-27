import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/data/database.dart';
import 'package:studyflow/data/repository.dart';

/// Phase 13: timer blocks land in the log by themselves, the log entry of a
/// timer block keeps its recorded duration, a subject can be renamed/re-goaled,
/// and its history lists the days it was actually studied on.
void main() {
  test('a session can write its own log entry, and only once', () async {
    final r = Repo(AppDatabase(NativeDatabase.memory()));
    final subject = await r.addSubject('Math', 1, 0);
    final start = DateTime(2026, 6, 2, 17);
    final id = await r.addSession(
      subjectId: subject,
      start: start,
      end: start.add(const Duration(minutes: 50)),
      seconds: 50 * 60,
      mode: 'stopwatch',
      note: 'chapter 4',
    );

    await r.logSession(
      sessionId: id,
      subjectId: subject,
      start: start,
      seconds: 50 * 60,
      note: 'chapter 4',
    );
    // Calling it twice must not duplicate the entry.
    await r.logSession(
      sessionId: id,
      subjectId: subject,
      start: start,
      seconds: 50 * 60,
      note: 'chapter 4',
    );

    final logs = await r.watchLogsOn(start).first;
    expect(logs, hasLength(1));
    expect(logs.single.minutes, 50);
    expect(logs.single.sessionId, id);
    expect(logs.single.subjectId, subject);
    expect(logs.single.body, 'chapter 4');
    // It is titled after the subject, so the day reads at a glance.
    expect(logs.single.title, 'Math');
    await r.db.close();
  });

  test('touching only the text of a locked entry keeps its minutes', () async {
    final r = Repo(AppDatabase(NativeDatabase.memory()));
    final subject = await r.addSubject('Math', 1, 0);
    final start = DateTime(2026, 6, 3, 9);
    final session = await r.addSession(
      subjectId: subject,
      start: start,
      end: start.add(const Duration(minutes: 25)),
      seconds: 25 * 60,
      mode: 'pomodoro',
    );
    await r.logSession(
      sessionId: session,
      subjectId: subject,
      start: start,
      seconds: 25 * 60,
    );
    final entry = (await r.watchLogsOn(start).first).single;

    // No `minutes` argument: the duration is the timer's, not a form value.
    await r.updateLog(entry.id, title: 'Derivatives', body: 'exercises 1-9');
    final after = (await r.watchLogsOn(start).first).single;
    expect(after.minutes, 25);
    expect(after.title, 'Derivatives');
    expect(after.body, 'exercises 1-9');
    await r.db.close();
  });

  test('a subject can be renamed and re-goaled without touching the rest', () async {
    final r = Repo(AppDatabase(NativeDatabase.memory()));
    final id = await r.addSubject('Chem', 0xFF00FF00, 0, importance: 5);
    await r.updateSubject(id, name: 'Chemistry', weeklyGoal: 240);
    final s = (await r.watchSubjectsFirst()).single;
    expect(s.name, 'Chemistry');
    expect(s.weeklyGoalMinutes, 240);
    expect(s.importance, 5); // untouched
    expect(s.colorValue, 0xFF00FF00);
    await r.db.close();
  });

  test('the subject history lists the days it was studied, not duplicates',
      () async {
    final r = Repo(AppDatabase(NativeDatabase.memory()));
    final subject = await r.addSubject('Math', 1, 0);
    final other = await r.addSubject('Art', 2, 0);
    final day1 = DateTime(2026, 6, 1, 10);
    final day2 = DateTime(2026, 6, 2, 18);

    // Two sessions on day 1 and one auto-logged entry, which must not count
    // twice (its minutes mirror the session's seconds).
    final a = await r.addSession(
      subjectId: subject,
      start: day1,
      end: day1.add(const Duration(minutes: 30)),
      seconds: 30 * 60,
      mode: 'stopwatch',
    );
    await r.logSession(
      sessionId: a,
      subjectId: subject,
      start: day1,
      seconds: 30 * 60,
    );
    await r.addSession(
      subjectId: subject,
      start: day1.add(const Duration(hours: 2)),
      end: day1.add(const Duration(hours: 2, minutes: 15)),
      seconds: 15 * 60,
      mode: 'countdown',
    );
    // A hand-written entry counts too.
    await r.addLog(date: day2, title: 'reading', minutes: 20, subjectId: subject);
    // Another subject's time never leaks in.
    await r.addSession(
      subjectId: other,
      start: day2,
      end: day2.add(const Duration(minutes: 40)),
      seconds: 40 * 60,
      mode: 'stopwatch',
    );

    final days = await r.subjectHistory(subject);
    expect(days, hasLength(2));
    expect(days.first.day, DateTime(2026, 6, 1));
    expect(days.first.minutes, 45); // 30 + 15, the mirror entry not added again
    expect(days.first.blocks, 2);
    expect(days.last.day, DateTime(2026, 6, 2));
    expect(days.last.minutes, 20);
    await r.db.close();
  });

  test('an entry written by hand still edits its minutes', () async {
    final r = Repo(AppDatabase(NativeDatabase.memory()));
    final id = await r.addLog(date: DateTime(2026, 6, 4), title: 'x', minutes: 10);
    await r.updateLog(id, title: 'x', body: '', minutes: 90);
    expect((await r.watchLogsOn(DateTime(2026, 6, 4)).first).single.minutes, 90);
    await r.db.close();
  });

  test('deleting a timer-linked log entry also removes the session', () async {
    final r = Repo(AppDatabase(NativeDatabase.memory()));
    final subject = await r.addSubject('Math', 1, 0);
    final start = DateTime(2026, 6, 5, 17);
    final session = await r.addSession(
      subjectId: subject,
      start: start,
      end: start.add(const Duration(minutes: 25)),
      seconds: 25 * 60,
      mode: 'pomodoro',
    );
    await r.logSession(
      sessionId: session,
      subjectId: subject,
      start: start,
      seconds: 25 * 60,
    );
    final entry = (await r.watchLogsOn(start).first).single;
    expect(entry.sessionId, session);

    await r.deleteLogEntry(entry.id);

    final logs = await r.watchLogsOn(start).first;
    expect(logs, isEmpty);
    // The timer's own record is gone too — the block vanishes from the
    // calendar, the charts and the balance screen.
    final sessions = await r.allSessionsOnce();
    expect(sessions.where((s) => s.id == session), isEmpty);
    await r.db.close();
  });

  test('deleting a hand-written log entry leaves its timer alone', () async {
    final r = Repo(AppDatabase(NativeDatabase.memory()));
    final start = DateTime(2026, 6, 6, 12);
    // A timer session that is NOT linked to this log entry: it must survive.
    await r.addSession(
      subjectId: null,
      start: start,
      end: start.add(const Duration(minutes: 30)),
      seconds: 30 * 60,
      mode: 'stopwatch',
    );
    final entry = await r.addLog(
      date: start,
      title: 'reading',
      minutes: 40,
    );

    await r.deleteLogEntry(entry);

    final logs = await r.watchLogsOn(start).first;
    expect(logs, isEmpty);
    final sessions = await r.allSessionsOnce();
    expect(sessions, hasLength(1));
    await r.db.close();
  });

  test('a block studied without a subject still reaches the log', () async {
    final r = Repo(AppDatabase(NativeDatabase.memory()));
    final start = DateTime(2026, 6, 3, 9);
    final id = await r.addSession(
      subjectId: null,
      start: start,
      end: start.add(const Duration(seconds: 40)),
      seconds: 40,
      mode: 'stopwatch',
    );
    await r.logSession(
      sessionId: id,
      subjectId: null,
      start: start,
      seconds: 40,
    );

    final logs = await r.watchLogsOn(start).first;
    expect(logs, hasLength(1));
    // Under a minute it is still a whole minute in the notebook, and the
    // spoken label says seconds.
    expect(logs.single.minutes, 1);
    expect(logs.single.subjectId, isNull);
    expect(logs.single.sessionId, id);
  });
}
