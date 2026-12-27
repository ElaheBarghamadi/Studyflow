import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';

import '../core/balance.dart' show BalanceRow;
import '../core/files.dart' show attachmentPathFor;
import '../core/format.dart' show dateKey;
import 'database.dart';

class Repo {
  Repo(this.db);
  final AppDatabase db;

  // Subjects
  Stream<List<Subject>> watchSubjects() => (db.select(db.subjects)
        ..where((s) => s.archived.equals(false))
        ..orderBy([(s) => OrderingTerm.asc(s.name)]))
      .watch();
  Future<int> addSubject(
    String name,
    int color,
    int weeklyGoal, {
    int importance = 3,
  }) =>
      db.into(db.subjects).insert(
            SubjectsCompanion.insert(
              name: name,
              colorValue: Value(color),
              weeklyGoalMinutes: Value(weeklyGoal),
              importance: Value(importance.clamp(0, 5)),
            ),
          );

  /// Renames/recolours a subject, or sets its weekly goal and weight.
  Future<void> updateSubject(
    int id, {
    String? name,
    int? color,
    int? weeklyGoal,
    int? importance,
  }) =>
      (db.update(db.subjects)..where((s) => s.id.equals(id))).write(
        SubjectsCompanion(
          name: name == null ? const Value.absent() : Value(name),
          colorValue: color == null ? const Value.absent() : Value(color),
          weeklyGoalMinutes:
              weeklyGoal == null ? const Value.absent() : Value(weeklyGoal),
          importance: importance == null
              ? const Value.absent()
              : Value(importance.clamp(0, 5)),
        ),
      );

  /// Deletes a subject and detaches it from everything that referenced it.
  /// Done explicitly so it never depends on SQLite's `foreign_keys` pragma.
  Future<void> deleteSubject(int id) => db.transaction(() async {
        final logIds = await (db.select(db.studyLogs)
              ..where((l) => l.subjectId.equals(id)))
            .map((l) => l.id)
            .get();
        if (logIds.isNotEmpty) {
          await (db.delete(db.logAttachments)
                ..where((a) => a.logId.isIn(logIds)))
              .go();
        }
        await (db.update(db.studyLogs)..where((l) => l.subjectId.equals(id)))
            .write(const StudyLogsCompanion(subjectId: Value(null)));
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

  // Study log
  /// Every entry of the day [day], newest first, with its attachment count.
  Stream<List<StudyLog>> watchLogsOn(DateTime day) {
    final start = DateTime(day.year, day.month, day.day);
    final end = start.add(const Duration(days: 1));
    return (db.select(db.studyLogs)
          ..where((l) =>
              l.date.isBiggerOrEqualValue(start) &
              l.date.isSmallerThanValue(end))
          ..orderBy([
            (l) => OrderingTerm.desc(l.createdAt),
            (l) => OrderingTerm.desc(l.id),
          ]))
        .watch();
  }

  /// Entries whose day is on or after [since], oldest first (the weekly goal
  /// tracker on the dashboard reads one window of this).
  Stream<List<StudyLog>> watchLogsSince(DateTime since) {
    final start = DateTime(since.year, since.month, since.day);
    return (db.select(db.studyLogs)
          ..where((l) => l.date.isBiggerOrEqualValue(start))
          ..orderBy([(l) => OrderingTerm.asc(l.date)]))
        .watch();
  }

  /// Every entry ever written (the log page derives thumbnails from it).
  Stream<List<StudyLog>> watchAllLogs() => db.select(db.studyLogs).watch();

  /// One entry and its files, for the detail sheet.
  Stream<List<StudyLog>> watchLog(int id) =>
      (db.select(db.studyLogs)..where((l) => l.id.equals(id))).watch();

  Stream<List<LogAttachment>> watchAttachments(int logId) =>
      (db.select(db.logAttachments)
            ..where((a) => a.logId.equals(logId))
            ..orderBy([(a) => OrderingTerm.asc(a.id)]))
          .watch();

  /// Ids of every attachment (used to keep the files folder and the database
  /// in sync, and to bundle the files into a backup).
  Future<List<LogAttachment>> allAttachments() =>
      db.select(db.logAttachments).get();

  Future<int> addLog({
    required DateTime date,
    required String title,
    String body = '',
    int minutes = 0,
    int? subjectId,
    int? sessionId,
    List<({String path, String name, bool isImage})> files = const [],
  }) =>
      db.transaction(() async {
        final id = await db.into(db.studyLogs).insert(
              StudyLogsCompanion.insert(
                date: DateTime(date.year, date.month, date.day),
                title: title,
                body: Value(body),
                minutes: Value(minutes),
                subjectId: Value(subjectId),
                sessionId: Value(sessionId),
              ),
            );
        for (final f in files) {
          await db.into(db.logAttachments).insert(
                LogAttachmentsCompanion.insert(
                  logId: id,
                  path: f.path,
                  name: f.name,
                  isImage: Value(f.isImage),
                ),
              );
        }
        return id;
      });

  /// Edits an entry. [minutes] is optional on purpose: an entry written for a
  /// timer session keeps the timer's duration, so its text can change without
  /// the recorded study time drifting.
  Future<void> updateLog(
    int id, {
    required String title,
    required String body,
    int? minutes,
    int? subjectId,
  }) =>
      (db.update(db.studyLogs)..where((l) => l.id.equals(id))).write(
        StudyLogsCompanion(
          title: Value(title),
          body: Value(body),
          minutes: minutes == null ? const Value.absent() : Value(minutes),
          subjectId: Value(subjectId),
        ),
      );

  /// The study-log entry a session writes, created once per session.
  ///
  /// A finished timer block is study time the user will want to write about
  /// ("chapter 4", "past paper 2019"), so it is logged automatically instead of
  /// asking them to retype it. The duration is the session's own number.
  /// [subjectId] may be null: a block studied without a subject still deserves
  /// an entry, it simply stays untagged (the balance screen never judges those).
  Future<void> logSession({
    required int sessionId,
    required int? subjectId,
    required DateTime start,
    required int seconds,
    String? note,
  }) async {
    final minutes = (seconds / 60).round();
    final existing = await (db.select(db.studyLogs)
          ..where((l) => l.sessionId.equals(sessionId)))
        .getSingleOrNull();
    if (existing != null) return;
    final subject = subjectId == null
        ? null
        : await (db.select(db.subjects)
              ..where((s) => s.id.equals(subjectId)))
            .getSingleOrNull();
    await addLog(
      date: start,
      // An untagged block is titled "study block" so the sheet is never blank;
      // the title is editable like any other.
      title: subject?.name ?? '',
      body: (note ?? '').trim(),
      minutes: minutes < 1 ? 1 : minutes,
      subjectId: subjectId,
      sessionId: sessionId,
    );
  }

  /// Removes an entry and reports the files that belonged to it, so the caller
  /// can delete them from disk too.
  Future<List<LogAttachment>> deleteLog(int id) => db.transaction(() async {
        final files = await (db.select(db.logAttachments)
              ..where((a) => a.logId.equals(id)))
            .get();
        await (db.delete(db.logAttachments)..where((a) => a.logId.equals(id)))
            .go();
        await (db.delete(db.studyLogs)..where((l) => l.id.equals(id))).go();
        return files;
      });

  /// Removes a log entry and — when the entry was written for a timer session —
  /// the timer session itself: the block is gone entirely, from the calendar,
  /// the analytics and the balance screen, not just from the log. Hand-written
  /// entries keep their timer sessions (deleting a log cannot reach into a
  /// session it never created).
  Future<List<LogAttachment>> deleteLogEntry(int id) => db.transaction(() async {
        final entry = await (db.select(db.studyLogs)
              ..where((l) => l.id.equals(id)))
            .getSingleOrNull();
        if (entry == null) return const [];
        final files = await (db.select(db.logAttachments)
              ..where((a) => a.logId.equals(id)))
            .get();
        await (db.delete(db.logAttachments)..where((a) => a.logId.equals(id)))
            .go();
        await (db.delete(db.studyLogs)..where((l) => l.id.equals(id))).go();
        final sid = entry.sessionId;
        if (sid != null) {
          await (db.delete(db.studySessions)..where((s) => s.id.equals(sid))).go();
        }
        return files;
      });

  Future<void> deleteAttachment(int id) =>
      (db.delete(db.logAttachments)..where((a) => a.id.equals(id))).go();

  Future<void> attachFiles(
    int logId,
    List<({String path, String name, bool isImage})> files,
  ) async {
    for (final f in files) {
      await db.into(db.logAttachments).insert(
            LogAttachmentsCompanion.insert(
              logId: logId,
              path: f.path,
              name: f.name,
              isImage: Value(f.isImage),
            ),
          );
    }
  }

  // Sessions
  /// Weighted balance rows: one per subject with its total seconds, session
  /// count and last-studied date, plus the untagged total as a null subject.
  ///
  /// Implemented as a single watch over the three tables: re-reading on every
  /// change is simpler than a SQL join and the dataset is tiny (a few thousand
  /// rows at most), while the UI never sees a half-updated picture.
  Stream<List<BalanceRow>> watchBalanceRows() {
    return db
        .customSelect(
          'SELECT 1',
          readsFrom: {db.subjects, db.studySessions, db.studyLogs},
        )
        .watch()
        .asyncMap((_) async {
          final subjects = await watchSubjectsFirst();
          final sessions = await allSessionsOnce();
          // An auto-created entry mirrors a session: its minutes are already
          // counted as that session's seconds, so only hand-written entries
          // (no session link) add time here.
          final logs = [
            for (final l in await allLogsOnce())
              if (l.sessionId == null) l,
          ];
          final out = <BalanceRow>[];
          for (final x in subjects) {
            final mine = sessions.where((s) => s.subjectId == x.id);
            final myLogs = logs.where((l) => l.subjectId == x.id);
            DateTime? last;
            for (final s in mine) {
              if (last == null || s.startedAt.isAfter(last)) last = s.startedAt;
            }
            for (final l in myLogs) {
              if (last == null || l.date.isAfter(last)) last = l.date;
            }
            out.add((
              id: x.id,
              name: x.name,
              color: x.colorValue,
              importance: x.importance,
              seconds: mine.fold<int>(0, (a, s) => a + s.durationSeconds) +
                  myLogs.fold<int>(0, (a, l) => a + l.minutes * 60),
              sessions: mine.length + myLogs.length,
              lastStudied: last,
            ));
          }
          return out;
        });
  }

  /// Every day a subject was studied on, with its minutes, oldest first.
  ///
  /// Two sources make up a study day: timer sessions (one row each) and the
  /// hand-written log entries that have no session behind them. Entries created
  /// automatically for a session are skipped, because their minutes are the
  /// session's seconds and counting both would double the day.
  Future<List<({DateTime day, int minutes, int blocks})>> subjectHistory(
    int subjectId,
  ) async {
    final sessions = await (db.select(db.studySessions)
          ..where((s) => s.subjectId.equals(subjectId)))
        .get();
    final logs = await (db.select(db.studyLogs)
          ..where((l) => l.subjectId.equals(subjectId) & l.sessionId.isNull()))
        .get();
    final perDay = <String, ({DateTime day, int minutes, int blocks})>{};
    void add(DateTime at, int minutes) {
      final day = DateTime(at.year, at.month, at.day);
      final key = dateKey(day);
      final prev = perDay[key];
      perDay[key] = (
        day: day,
        minutes: (prev?.minutes ?? 0) + minutes,
        blocks: (prev?.blocks ?? 0) + 1,
      );
    }

    for (final s in sessions) {
      final minutes = (s.durationSeconds / 60).round();
      if (minutes > 0) add(s.startedAt, minutes);
    }
    for (final l in logs) {
      if (l.minutes > 0) add(l.date, l.minutes);
    }
    final out = perDay.values.toList()
      ..sort((a, b) => a.day.compareTo(b.day));
    return out;
  }

  Future<List<Subject>> watchSubjectsFirst() => (db.select(db.subjects)
        ..where((s) => s.archived.equals(false))
        ..orderBy([(s) => OrderingTerm.asc(s.name)]))
      .get();

  /// Every session, read once (the balance screen needs the whole history).
  Future<List<StudySession>> allSessionsOnce() => (db.select(db.studySessions)
        ..orderBy([(s) => OrderingTerm.asc(s.startedAt)]))
      .get();

  /// Every study-log entry, read once.
  Future<List<StudyLog>> allLogsOnce() => db.select(db.studyLogs).get();

  Stream<List<StudySession>> watchSessionsSince(DateTime since) =>
      (db.select(db.studySessions)
            ..where((s) => s.startedAt.isBiggerOrEqualValue(since))
            ..orderBy([(s) => OrderingTerm.desc(s.startedAt)]))
          .watch();
  Future<int> addSession({
    required int? subjectId,
    required DateTime start,
    required DateTime end,
    required int seconds,
    required String mode,
    String? note,
  }) =>
      db.into(db.studySessions).insert(
            StudySessionsCompanion.insert(
              startedAt: start,
              endedAt: end,
              durationSeconds: seconds,
              subjectId: Value(subjectId),
              mode: Value(mode),
              note: Value(
                (note ?? '').trim().isEmpty ? null : note!.trim(),
              ),
            ),
          );

  /// Sessions written today, newest first — the timer page shows them so a
  /// note taken during a session is visible afterwards.
  Stream<List<StudySession>> watchSessionsOn(DateTime day) {
    final start = DateTime(day.year, day.month, day.day);
    final end = start.add(const Duration(days: 1));
    return (db.select(db.studySessions)
          ..where((s) =>
              s.startedAt.isBiggerOrEqualValue(start) &
              s.startedAt.isSmallerThanValue(end))
          ..orderBy([(s) => OrderingTerm.desc(s.startedAt)]))
        .watch();
  }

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
        'version': 2,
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
        'logs': [
          for (final r in await db.select(db.studyLogs).get()) r.toJson(),
        ],
        // Attachments are embedded as base64 so a single .json file really is
        // the whole library: pictures and handouts travel with it, and a
        // restore on another device recreates the files.
        'attachments': [
          for (final r in await db.select(db.logAttachments).get())
            {
              ...r.toJson(),
              'data': await _readBase64(r.path),
            },
        ],
      });

  /// Base64 of a file, or null when it is no longer on disk (a moved or
  /// deleted image must not break the whole backup).
  Future<String?> _readBase64(String path) async {
    try {
      final f = File(path);
      if (!await f.exists()) return null;
      return base64Encode(await f.readAsBytes());
    } catch (_) {
      return null;
    }
  }

  /// Backups are plain JSON so they survive anything that can read a file.
  /// [exportJson] is the readable form; [exportFileName] the suggested name.
  String get exportFileName {
    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return 'studyflow-backup-${now.year}${two(now.month)}${two(now.day)}'
        '-${two(now.hour)}${two(now.minute)}.json';
  }

  /// How many rows a backup file holds (for the "restore?" confirmation), or
  /// null when the text is not a valid backup.
  Future<Map<String, int>?> inspectJson(String text) async {
    try {
      final decoded = jsonDecode(text);
      if (decoded is! Map ||
          (decoded['version'] != 1 && decoded['version'] != 2)) {
        return null;
      }
      final out = <String, int>{};
      for (final entry in decoded.entries) {
        if (entry.key == 'version') continue;
        if (entry.value is List) {
          out['${entry.key}'] = (entry.value as List).length;
        }
      }
      return out;
    } catch (_) {
      return null;
    }
  }

  /// Restores a backup.
  ///
  /// [merge] keeps the current rows and only overwrites ids that appear in the
  /// backup (the old behaviour). [merge] = false first empties the database so
  /// the restore is exact, which is what "restore my backup" normally means.
  ///
  /// Throws FormatException on invalid input; nothing is written in that case
  /// (rows are decoded first, then written inside a single transaction).
  Future<void> importJson(String text, {bool merge = true}) async {
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } catch (_) {
      throw const FormatException('not json');
    }
    if (decoded is! Map ||
        (decoded['version'] != 1 && decoded['version'] != 2)) {
      throw const FormatException('bad backup');
    }
    // Typed up front: `decoded` is not promoted inside the closure below.
    final Map<dynamic, dynamic> doc = decoded;
    List<Map<String, dynamic>> rows(String k) {
      final raw = doc[k];
      if (raw == null) return const [];
      // A key that is not a list of objects is malformed data, not a crash.
      if (raw is! List) throw const FormatException('bad rows');
      try {
        return [
          for (final e in raw) Map<String, dynamic>.from(e as Map),
        ];
      } catch (_) {
        throw const FormatException('bad rows');
      }
    }

    // Backups written before v3 have no `importance` on subjects. Defaulting
    // here (rather than in the generated fromJson, which requires every
    // non-nullable column) is what keeps an older backup restorable.
    final subjectRows = [
      for (final j in rows('subjects'))
        {...j, 'importance': j['importance'] ?? 3},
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
    // v2: the study log. Older backups simply have no such keys.
    final List<StudyLog> logs;
    final List<Map<String, dynamic>> attachments;
    try {
      subjects = [for (final j in subjectRows) Subject.fromJson(j)];
      topics = [for (final j in rows('topics')) Topic.fromJson(j)];
      sessions = [for (final j in rows('sessions')) StudySession.fromJson(j)];
      exams = [for (final j in rows('exams')) Exam.fromJson(j)];
      tasks = [for (final j in rows('tasks')) Task.fromJson(j)];
      notes = [for (final j in rows('notes')) Note.fromJson(j)];
      goals = [for (final j in rows('goals')) Goal.fromJson(j)];
      settings = [for (final j in rows('settings')) AppSetting.fromJson(j)];
      logs = [for (final j in rows('logs')) StudyLog.fromJson(j)];
      attachments = rows('attachments');
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException('bad data'); // type errors in malformed rows
    }

    await db.transaction(() async {
      if (!merge) {
        // Children before parents, and no WHERE clause: a restore must not
        // leave rows behind that the backup does not contain. Written out
        // table by table because each `delete` is typed to its own table.
        await db.delete(db.studySessions).go();
        await db.delete(db.topics).go();
        await db.delete(db.exams).go();
        await db.delete(db.tasks).go();
        await db.delete(db.notes).go();
        await db.delete(db.logAttachments).go();
        await db.delete(db.studyLogs).go();
        await db.delete(db.goals).go();
        await db.delete(db.subjects).go();
        await db.delete(db.appSettings).go();
      }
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
      for (final r in logs) {
        await db.into(db.studyLogs).insertOnConflictUpdate(r);
      }
      // Files first, then the rows that point at them: a row whose picture
      // failed to decode is dropped instead of showing a broken image.
      final written = <LogAttachment>[];
      for (final j in attachments) {
        try {
          final row = LogAttachment.fromJson(j);
          final data = j['data'];
          if (data is String && data.isNotEmpty) {
            final file = File(await attachmentPathFor(row.name));
            await file.writeAsBytes(base64Decode(data), flush: true);
            written.add(
              LogAttachment(
                id: row.id,
                logId: row.logId,
                path: file.path,
                name: row.name,
                isImage: row.isImage,
              ),
            );
          } else {
            written.add(row);
          }
        } catch (_) {
          // Skip a file that cannot be decoded; the entry itself is kept.
        }
      }
      for (final r in written) {
        await db.into(db.logAttachments).insertOnConflictUpdate(r);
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
