import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/data/database.dart';
import 'package:studyflow/data/repository.dart';

void main() {
  test('export then import restores data into a fresh database', () async {
    final a = Repo(AppDatabase(NativeDatabase.memory()));
    await a.addSubject('Math', 0xFF2F80ED, 120);
    await a.addNote('n', 'body');
    await a.addTask('t', DateTime(2026, 1, 2));
    final json = await a.exportJson();

    final b = Repo(AppDatabase(NativeDatabase.memory()));
    await b.importJson(json);
    expect((await b.db.select(b.db.subjects).get()).single.name, 'Math');
    expect((await b.db.select(b.db.notes).get()).single.body, 'body');
    expect(
      (await b.db.select(b.db.tasks).get()).single.dueDate,
      DateTime(2026, 1, 2),
    );
    await a.db.close();
    await b.db.close();
  });

  test('settings survive a backup round-trip', () async {
    final a = Repo(AppDatabase(NativeDatabase.memory()));
    await a.setSetting('locale', 'en');
    await a.setSetting('dailyGoal', '45');
    final json = await a.exportJson();

    final b = Repo(AppDatabase(NativeDatabase.memory()));
    await b.importJson(json);
    expect(await b.getSetting('locale'), 'en');
    expect(await b.getSetting('dailyGoal'), '45');
    await a.db.close();
    await b.db.close();
  });

  test('invalid backup throws FormatException and writes nothing', () async {
    final r = Repo(AppDatabase(NativeDatabase.memory()));
    expect(() => r.importJson('nope'), throwsFormatException);
    // An unknown future version is refused instead of silently half-read.
    expect(() => r.importJson('{"version":3}'), throwsFormatException);
    // Right version, wrong shape.
    expect(
      () => r.importJson('{"version":2,"subjects":"x"}'),
      throwsFormatException,
    );
    expect(
      () => r.importJson('{"version":1,"subjects":[{"id":"x"}]}'),
      throwsFormatException,
    );
    expect(await r.db.select(r.db.subjects).get(), isEmpty);
    await r.db.close();
  });

  test('a malformed row anywhere leaves the database untouched', () async {
    final r = Repo(AppDatabase(NativeDatabase.memory()));
    // Valid subjects, but a task row with an unusable date: nothing may land.
    final bad = jsonEncode({
      'version': 1,
      'subjects': [
        {
          'id': 1,
          'name': 'Math',
          'colorValue': 1,
          'weeklyGoalMinutes': 0,
          'archived': false,
          'createdAt': 0,
        },
      ],
      'tasks': [
        {
          'id': 1,
          'subjectId': null,
          'title': 'x',
          'dueDate': 'not-a-date',
          'priority': 1,
          'done': false,
        },
      ],
    });
    await expectLater(r.importJson(bad), throwsFormatException);
    expect(await r.db.select(r.db.subjects).get(), isEmpty);
    expect(await r.db.select(r.db.tasks).get(), isEmpty);
    await r.db.close();
  });

  test('importing replaces rows with the same id', () async {
    final r = Repo(AppDatabase(NativeDatabase.memory()));
    await r.addSubject('Old', 1, 0);
    final id = (await r.db.select(r.db.subjects).get()).single.id;
    await r.importJson(
      jsonEncode({
        'version': 1,
        'subjects': [
          {
            'id': id,
            'name': 'New',
            'colorValue': 1,
            'weeklyGoalMinutes': 0,
            'archived': false,
            'createdAt': 0,
          },
        ],
      }),
    );
    expect((await r.db.select(r.db.subjects).get()).single.name, 'New');
    await r.db.close();
  });

  test(
    'large weekly goal values are stored as-is (no overflow / truncation)',
    () async {
      final r = Repo(AppDatabase(NativeDatabase.memory()));
      await r.addSubject('Big', 1, 100000);
      expect(
        (await r.db.select(r.db.subjects).get()).single.weeklyGoalMinutes,
        100000,
      );
      await r.db.close();
    },
  );

  test('a full restore removes rows the backup does not contain', () async {
    // The bug: restoring used to merge, so anything created after the backup
    // survived and the user ended up with a mixture of two states.
    final a = Repo(AppDatabase(NativeDatabase.memory()));
    await a.addSubject('Math', 1, 0);
    await a.addTask('keep me', null);
    final json = await a.exportJson();

    final b = Repo(AppDatabase(NativeDatabase.memory()));
    await b.addSubject('Chemistry', 1, 0);
    await b.addTask('delete me', null);
    await b.addNote('stale', 'x');

    await b.importJson(json, merge: false);
    expect(
      (await b.db.select(b.db.subjects).get()).map((r) => r.name),
      ['Math'],
    );
    expect(
      (await b.db.select(b.db.tasks).get()).map((r) => r.title),
      ['keep me'],
    );
    expect(await b.db.select(b.db.notes).get(), isEmpty);
    await a.db.close();
    await b.db.close();
  });

  test('a merge restore keeps rows that are not in the backup', () async {
    final a = Repo(AppDatabase(NativeDatabase.memory()));
    await a.addTask('from backup', null);
    final json = await a.exportJson();

    final b = Repo(AppDatabase(NativeDatabase.memory()));
    // Two rows, so the backup's id 1 is not the last row in the target.
    await b.addTask('already here', null);
    await b.addTask('and here', null);
    await b.importJson(json); // merge is the default
    final titles = (await b.db.select(b.db.tasks).get()).map((r) => r.title);
    // Id 1 is overwritten (that is what "merge" means), the others survive.
    expect(titles, containsAll(['from backup', 'and here']));
    expect(titles, hasLength(2));
    await a.db.close();
    await b.db.close();
  });

  test('a backup can be inspected before restoring it', () async {
    final r = Repo(AppDatabase(NativeDatabase.memory()));
    await r.addSubject('Math', 1, 0);
    await r.addTask('t1', null);
    await r.addTask('t2', null);
    final counts = await r.inspectJson(await r.exportJson());
    expect(counts, isNotNull);
    expect(counts!['subjects'], 1);
    expect(counts['tasks'], 2);
    expect(await r.inspectJson('nonsense'), isNull);
    expect(await r.inspectJson('{"version":9}'), isNull);
    await r.db.close();
  });

  test('the backup file name is dated and unambiguous', () async {
    final r = Repo(AppDatabase(NativeDatabase.memory()));
    expect(r.exportFileName, startsWith('studyflow-backup-'));
    expect(r.exportFileName, endsWith('.json'));
    expect(r.exportFileName,
        hasLength('studyflow-backup-YYYYMMDD-HHMM.json'.length));
    await r.db.close();
  });

  test('a session keeps the note it was saved with', () async {
    final r = Repo(AppDatabase(NativeDatabase.memory()));
    final start = DateTime(2026, 3, 4, 9);
    await r.addSession(
      subjectId: null,
      start: start,
      end: start.add(const Duration(minutes: 25)),
      seconds: 1500,
      mode: 'pomodoro',
      note: '  فصل ۳  ',
    );
    await r.addSession(
      subjectId: null,
      start: start.add(const Duration(hours: 1)),
      end: start.add(const Duration(hours: 2)),
      seconds: 3600,
      mode: 'stopwatch',
      note: '   ',
    );
    final rows = await r.watchSessionsOn(start).first;
    expect(rows, hasLength(2));
    expect(rows.map((x) => x.note), contains('فصل ۳'));
    // An empty/whitespace note is stored as null, not as an empty string.
    expect(rows.map((x) => x.note), contains(null));
    await r.db.close();
  });

  test('a study log entry keeps its text, minutes and day', () async {
    final r = Repo(AppDatabase(NativeDatabase.memory()));
    final day = DateTime(2026, 4, 12);
    final id = await r.addLog(
      date: day,
      title: 'حل تمرین فصل ۴',
      body: 'تمرین ۱ تا ۱۲',
      minutes: 55,
    );
    await r.updateLog(
      id,
      title: 'حل تمرین فصل ۴',
      body: 'تمرین ۱ تا ۱۸',
      minutes: 70,
    );
    final rows = await r.watchLogsOn(day).first;
    expect(rows, hasLength(1));
    expect(rows.single.minutes, 70);
    expect(rows.single.body, 'تمرین ۱ تا ۱۸');
    // Another day sees nothing.
    expect(
        await r.watchLogsOn(day.add(const Duration(days: 1))).first, isEmpty);
    await r.db.close();
  });

  test('log entries survive a backup round trip', () async {
    final a = Repo(AppDatabase(NativeDatabase.memory()));
    await a.addLog(
      date: DateTime(2026, 5, 1),
      title: 'ریاضی',
      body: 'مشتق',
      minutes: 40,
    );
    final json = await a.exportJson();
    final b = Repo(AppDatabase(NativeDatabase.memory()));
    await b.importJson(json, merge: false);
    final rows = await b.watchAllLogs().first;
    expect(rows, hasLength(1));
    expect(rows.single.title, 'ریاضی');
    expect(rows.single.minutes, 40);
    // The old (v1) shape still restores; it simply has no logs.
    final c = Repo(AppDatabase(NativeDatabase.memory()));
    await c.importJson(jsonEncode({'version': 1}));
    expect(await c.watchAllLogs().first, isEmpty);
    await a.db.close();
    await b.db.close();
    await c.db.close();
  });
}
