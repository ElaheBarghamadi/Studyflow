import 'dart:convert';

import 'package:drift/drift.dart';

import 'database.dart';

class Repo {
  Repo(this.db);
  final AppDatabase db;

  // Subjects
  Stream<List<Subject>> watchSubjects() => (db.select(db.subjects)
        ..where((s) => s.archived.equals(false))
        ..orderBy([(s) => OrderingTerm.asc(s.name)]))
      .watch();
  Future<void> addSubject(String name, int color, int weeklyGoal) =>
      db.into(db.subjects).insert(
            SubjectsCompanion.insert(
              name: name,
              colorValue: Value(color),
              weeklyGoalMinutes: Value(weeklyGoal),
            ),
          );

  /// Deletes a subject and detaches it from everything that referenced it.
  /// Done explicitly so it never depends on SQLite's `foreign_keys` pragma.
  Future<void> deleteSubject(int id) => db.transaction(() async {
        await (db.update(db.studySessions)
              ..where((s) => s.subjectId.equals(id)))
            .write(const StudySessionsCompanion(subjectId: Value(null)));
        await (db.update(db.exams)..where((e) => e.subjectId.equals(id))).write(
          const ExamsCompanion(subjectId: Value(null)),
        );
        await (db.update(db.tasks)..where((t) => t.subjectId.equals(id))).write(
          const TasksCompanion(subjectId: Value(null)),
        );
        await (db.update(db.notes)..where((n) => n.subjectId.equals(id))).write(
          const NotesCompanion(subjectId: Value(null)),
        );
        await (db.delete(db.topics)..where((t) => t.subjectId.equals(id))).go();
        await (db.delete(db.goals)..where((g) => g.subjectId.equals(id))).go();
        await (db.delete(db.subjects)..where((s) => s.id.equals(id))).go();
      });

  // Sessions
  Stream<List<StudySession>> watchSessionsSince(DateTime since) =>
      (db.select(db.studySessions)
            ..where((s) => s.startedAt.isBiggerOrEqualValue(since))
            ..orderBy([(s) => OrderingTerm.desc(s.startedAt)]))
          .watch();
  Future<void> addSession({
    required int? subjectId,
    required DateTime start,
    required DateTime end,
    required int seconds,
    required String mode,
  }) =>
      db.into(db.studySessions).insert(
            StudySessionsCompanion.insert(
              startedAt: start,
              endedAt: end,
              durationSeconds: seconds,
              subjectId: Value(subjectId),
              mode: Value(mode),
            ),
          );

  // Tasks
  Stream<List<Task>> watchTasks() => (db.select(db.tasks)
        ..orderBy([
          // Pending first; SQLite sorts NULL due dates first on ASC.
          (t) => OrderingTerm.asc(t.done),
          (t) => OrderingTerm.asc(t.dueDate),
        ]))
      .watch();
  Future<void> addTask(String title, DateTime? due) => db
      .into(db.tasks)
      .insert(TasksCompanion.insert(title: title, dueDate: Value(due)));
  Future<void> toggleTask(Task t) =>
      (db.update(db.tasks)..where((x) => x.id.equals(t.id))).write(
        TasksCompanion(done: Value(!t.done)),
      );
  Future<void> deleteTask(int id) =>
      (db.delete(db.tasks)..where((t) => t.id.equals(id))).go();

  // Exams
  Stream<List<Exam>> watchExams() => (db.select(
        db.exams,
      )..orderBy([(e) => OrderingTerm.asc(e.examDate)]))
          .watch();
  Future<void> addExam(String title, DateTime date) => db
      .into(db.exams)
      .insert(ExamsCompanion.insert(title: title, examDate: date));
  Future<void> setExamScore(int id, double? score, double? max) =>
      (db.update(db.exams)..where((e) => e.id.equals(id))).write(
        ExamsCompanion(score: Value(score), maxScore: Value(max)),
      );
  Future<void> deleteExam(int id) =>
      (db.delete(db.exams)..where((e) => e.id.equals(id))).go();

  // Notes
  Stream<List<Note>> watchNotes() => (db.select(
        db.notes,
      )..orderBy([(n) => OrderingTerm.desc(n.updatedAt)]))
          .watch();
  Future<void> addNote(String title, String body) => db
      .into(db.notes)
      .insert(NotesCompanion.insert(title: title, body: Value(body)));
  Future<void> updateNote(int id, String title, String body) =>
      (db.update(db.notes)..where((n) => n.id.equals(id))).write(
        NotesCompanion(
          title: Value(title),
          body: Value(body),
          updatedAt: Value(DateTime.now()),
        ),
      );
  Future<void> deleteNote(int id) =>
      (db.delete(db.notes)..where((n) => n.id.equals(id))).go();

  // Backup (JSON, no file-picker dependency so it works on every platform)
  Future<String> exportJson() async => jsonEncode({
        'version': 1,
        'subjects': [
          for (final r in await db.select(db.subjects).get()) r.toJson(),
        ],
        'topics': [
          for (final r in await db.select(db.topics).get()) r.toJson()
        ],
        'sessions': [
          for (final r in await db.select(db.studySessions).get()) r.toJson(),
        ],
        'exams': [for (final r in await db.select(db.exams).get()) r.toJson()],
        'tasks': [for (final r in await db.select(db.tasks).get()) r.toJson()],
        'notes': [for (final r in await db.select(db.notes).get()) r.toJson()],
        'goals': [for (final r in await db.select(db.goals).get()) r.toJson()],
        'settings': [
          for (final r in await db.select(db.appSettings).get()) r.toJson(),
        ],
      });

  /// Merges a backup into the database (same ids are overwritten).
  /// Throws FormatException on invalid input; nothing is written in that case
  /// (rows are decoded first, then written inside a single transaction).
  Future<void> importJson(String text) async {
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } catch (_) {
      throw const FormatException('not json');
    }
    if (decoded is! Map || decoded['version'] != 1) {
      throw const FormatException('bad backup');
    }
    // Typed up front: `decoded` is not promoted inside the closure below.
    final Map<dynamic, dynamic> doc = decoded;
    List<Map<String, dynamic>> rows(String k) => [
          for (final e in (doc[k] as List? ?? const []))
            Map<String, dynamic>.from(e as Map),
        ];

    // Decode everything before touching the database so a malformed row can
    // never leave a half-imported backup behind.
    final List<Subject> subjects;
    final List<Topic> topics;
    final List<StudySession> sessions;
    final List<Exam> exams;
    final List<Task> tasks;
    final List<Note> notes;
    final List<Goal> goals;
    final List<AppSetting> settings;
    try {
      subjects = [for (final j in rows('subjects')) Subject.fromJson(j)];
      topics = [for (final j in rows('topics')) Topic.fromJson(j)];
      sessions = [for (final j in rows('sessions')) StudySession.fromJson(j)];
      exams = [for (final j in rows('exams')) Exam.fromJson(j)];
      tasks = [for (final j in rows('tasks')) Task.fromJson(j)];
      notes = [for (final j in rows('notes')) Note.fromJson(j)];
      goals = [for (final j in rows('goals')) Goal.fromJson(j)];
      settings = [for (final j in rows('settings')) AppSetting.fromJson(j)];
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException('bad data'); // type errors in malformed rows
    }

    await db.transaction(() async {
      for (final r in subjects) {
        await db.into(db.subjects).insertOnConflictUpdate(r);
      }
      for (final r in topics) {
        await db.into(db.topics).insertOnConflictUpdate(r);
      }
      for (final r in sessions) {
        await db.into(db.studySessions).insertOnConflictUpdate(r);
      }
      for (final r in exams) {
        await db.into(db.exams).insertOnConflictUpdate(r);
      }
      for (final r in tasks) {
        await db.into(db.tasks).insertOnConflictUpdate(r);
      }
      for (final r in notes) {
        await db.into(db.notes).insertOnConflictUpdate(r);
      }
      for (final r in goals) {
        await db.into(db.goals).insertOnConflictUpdate(r);
      }
      for (final r in settings) {
        await db.into(db.appSettings).insertOnConflictUpdate(r);
      }
    });
  }

  // Settings
  Future<String?> getSetting(String key) async => (await (db.select(
        db.appSettings,
      )..where((t) => t.key.equals(key)))
              .getSingleOrNull())
          ?.value;
  Future<void> setSetting(String key, String value) =>
      db.into(db.appSettings).insertOnConflictUpdate(
            AppSettingsCompanion.insert(key: key, value: value),
          );
}
