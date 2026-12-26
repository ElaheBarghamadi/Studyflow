import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/core/jalali.dart';
import 'package:studyflow/core/providers.dart';
import 'package:studyflow/data/database.dart';
import 'package:studyflow/data/repository.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWith((ref) {
          ref.onDispose(db.close);
          return db;
        }),
      ],
    );
  });

  tearDown(() => container.dispose());

  test('database creates and stores a subject', () async {
    await db.into(db.subjects).insert(SubjectsCompanion.insert(name: 'Math'));
    expect((await db.select(db.subjects).get()).single.name, 'Math');
  });

  test('boot applies persisted settings', () async {
    final repo = Repo(db);
    await repo.setSetting('locale', 'en');
    await repo.setSetting('dark', '1');
    await repo.setSetting('dailyGoal', '60');

    await container.read(bootProvider.future);
    expect(container.read(localeProvider).languageCode, 'en');
    expect(container.read(themeModeProvider), ThemeMode.dark);
    expect(container.read(dailyGoalProvider), 60);
  });

  test('boot ignores garbage settings instead of crashing', () async {
    final repo = Repo(db);
    await repo.setSetting('locale', 'klingon');
    await repo.setSetting('dailyGoal', 'not-a-number');
    await container.read(bootProvider.future);
    expect(container.read(localeProvider).languageCode, 'fa');
    expect(container.read(dailyGoalProvider), 0);
  });

  test('subjects stream reacts to new rows', () async {
    final sub = container.listen(subjectsProvider, (_, __) {});
    await pumpEventQueue();

    await container.read(repoProvider).addSubject('Physics', 1, 0);
    await pumpEventQueue();

    expect(
      container.read(subjectsProvider).valueOrNull!.map((e) => e.name),
      contains('Physics'),
    );
    sub.close();
  });

  test('week sessions only include the current Iranian week', () async {
    final repo = container.read(repoProvider);
    final sub = container.listen(weekSessionsProvider, (_, __) {});
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    // Iranian week starts Saturday; 0 = Saturday, 6 = Friday.
    final weekStart =
        today.subtract(Duration(days: JDate.fromGregorian(today).weekday));
    await repo.addSession(
      subjectId: null,
      start: weekStart.subtract(const Duration(days: 1)),
      end: weekStart.subtract(const Duration(days: 1)),
      seconds: 600,
      mode: 'stopwatch',
    );
    await repo.addSession(
      subjectId: null,
      start: today,
      end: today,
      seconds: 300,
      mode: 'stopwatch',
    );
    await pumpEventQueue();
    final sessions = container.read(weekSessionsProvider).valueOrNull!;
    expect(sessions.map((s) => s.durationSeconds), [300]);
    sub.close();
  });

  test('deleting a subject keeps its sessions but clears the link', () async {
    final repo = container.read(repoProvider);
    await repo.addSubject('Math', 1, 0);
    final id = (await db.select(db.subjects).get()).single.id;
    expect(id, isPositive);
    final now = DateTime.now();
    await repo.addSession(
      subjectId: id,
      start: now,
      end: now,
      seconds: 120,
      mode: 'stopwatch',
    );
    await repo.deleteSubject(id);
    final session = (await db.select(db.studySessions).get()).single;
    expect(session.subjectId, isNull);
    expect(session.durationSeconds, 120);
  });
}
