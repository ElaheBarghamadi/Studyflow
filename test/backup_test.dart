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
    expect(() => r.importJson('{"version":2}'), throwsFormatException);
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
}
