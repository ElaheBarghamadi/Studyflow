import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'database.g.dart';

class Subjects extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 80)();
  IntColumn get colorValue =>
      integer().withDefault(const Constant(0xFF2F80ED))();
  IntColumn get weeklyGoalMinutes => integer().withDefault(const Constant(0))();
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
    Goals,
    AppSettings,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? e])
      : super(e ?? driftDatabase(name: 'studyflow'));

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        // `customStatement` lives on the database, not on the OpeningDetails passed
        // to this callback in newer drift versions.
        beforeOpen: (d) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, from, to) async {
          // Add stepwise migrations here as schemaVersion grows.
        },
      );
}
