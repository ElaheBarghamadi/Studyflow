import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'database.g.dart';

class Subjects extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 80)();
  IntColumn get colorValue =>
      integer().withDefault(const Constant(0xFF2F80ED))();
  IntColumn get weeklyGoalMinutes => integer().withDefault(const Constant(0))();

  /// How much this subject matters compared to the others (0 = "I barely care",
  /// 5 = the exam that decides everything). Time is compared against these
  /// weights, which is what the balance screen is built on.
  IntColumn get importance => integer().withDefault(const Constant(3))();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class Topics extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get subjectId =>
      integer().references(Subjects, #id, onDelete: KeyAction.cascade)();
  TextColumn get title => text()();
  BoolColumn get done => boolean().withDefault(const Constant(false))();
}

@TableIndex(name: 'idx_sessions_started', columns: {#startedAt})
class StudySessions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get subjectId => integer().nullable().references(
        Subjects,
        #id,
        onDelete: KeyAction.setNull,
      )();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime()();
  IntColumn get durationSeconds => integer()();
  TextColumn get mode => text().withDefault(const Constant('stopwatch'))();
  TextColumn get note => text().nullable()();
}

/// Single-row table (id = 1): persisted timer state for crash/background recovery.
/// Elapsed time is always derived from timestamps, never from ticking counters.
class TimerSnapshots extends Table {
  IntColumn get id => integer().withDefault(const Constant(1))();
  TextColumn get mode => text()();
  TextColumn get status => text()(); // idle | running | paused
  IntColumn get subjectId => integer().nullable()();
  IntColumn get startedAtMs => integer().nullable()();
  IntColumn get accumulatedMs => integer().withDefault(const Constant(0))();
  IntColumn get targetMs => integer().nullable()();
  TextColumn get pomodoroPhase => text().nullable()();
  IntColumn get cycle => integer().withDefault(const Constant(0))();
  IntColumn get updatedAtMs => integer()();
  @override
  Set<Column> get primaryKey => {id};
}

class Exams extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get subjectId => integer().nullable().references(
        Subjects,
        #id,
        onDelete: KeyAction.setNull,
      )();
  TextColumn get title => text()();
  DateTimeColumn get examDate => dateTime()();
  RealColumn get score => real().nullable()();
  RealColumn get maxScore => real().nullable()();
}

class Tasks extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get subjectId => integer().nullable().references(
        Subjects,
        #id,
        onDelete: KeyAction.setNull,
      )();
  TextColumn get title => text()();
  DateTimeColumn get dueDate => dateTime().nullable()();
  IntColumn get priority => integer().withDefault(const Constant(1))();
  BoolColumn get done => boolean().withDefault(const Constant(false))();
}

class Notes extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get subjectId => integer().nullable().references(
        Subjects,
        #id,
        onDelete: KeyAction.setNull,
      )();
  TextColumn get title => text()();
  TextColumn get body => text().withDefault(const Constant(''))();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

/// One hand-written entry in a day's study log ("what did I actually do").
/// The timer writes study sessions; this is the diary next to them, with
/// attachments (screenshots, photos of a notebook, a scanned handout).
class StudyLogs extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get subjectId => integer().nullable().references(
        Subjects,
        #id,
        onDelete: KeyAction.setNull,
      )();
  DateTimeColumn get date => dateTime()();
  IntColumn get minutes => integer().withDefault(const Constant(0))();
  TextColumn get title => text()();
  TextColumn get body => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  /// The timer session this entry was written for, when it was written for one.
  /// Set on the automatic entry every finished session creates, so the log can
  /// lock its duration (it is the timer's own number, not a typo the user can
  /// fix) while the title, note and attachments stay editable.
  IntColumn get sessionId => integer().nullable().references(
        StudySessions,
        #id,
        onDelete: KeyAction.setNull,
      )();
}

/// A file attached to a [StudyLogs] row. Only the path is stored: pictures and
/// handouts live in the app's documents folder (and inside the backup file).
class LogAttachments extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get logId =>
      integer().references(StudyLogs, #id, onDelete: KeyAction.cascade)();
  TextColumn get path => text()();
  TextColumn get name => text()();
  BoolColumn get isImage => boolean().withDefault(const Constant(false))();
}

class Goals extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get kind => text()(); // daily | weekly
  IntColumn get targetMinutes => integer()();
  IntColumn get subjectId => integer().nullable().references(
        Subjects,
        #id,
        onDelete: KeyAction.cascade,
      )();
}

class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  @override
  Set<Column> get primaryKey => {key};
}

@DriftDatabase(
  tables: [
    Subjects,
    Topics,
    StudySessions,
    TimerSnapshots,
    Exams,
    Tasks,
    Notes,
    StudyLogs,
    LogAttachments,
    Goals,
    AppSettings,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? e])
      : super(e ?? driftDatabase(name: 'studyflow'));

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        // `customStatement` lives on the database, not on the OpeningDetails passed
        // to this callback in newer drift versions.
        beforeOpen: (d) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, from, to) async {
          // v2: the daily study log (entries + attachments). Existing installs
          // get the two tables added; everything else is untouched.
          if (from < 2) {
            await m.createTable(studyLogs);
            await m.createTable(logAttachments);
          }
          // v3: subjects get an importance weight. Existing subjects start at
          // the middle of the scale, so the balance screen works immediately
          // and nothing the user already has is changed by the upgrade.
          if (from < 3) {
            await m.addColumn(subjects, subjects.importance);
          }
          // v4: log entries can belong to a timer session. Old entries keep
          // NULL and behave exactly as before.
          if (from < 4) {
            await m.addColumn(studyLogs, studyLogs.sessionId);
          }
        },
      );
}
