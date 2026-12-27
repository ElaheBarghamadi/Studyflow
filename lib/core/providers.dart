import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database.dart';
import 'design.dart' show NStyle;
import 'jalali.dart';
import 'notifier.dart';
import '../data/repository.dart';
import 'balance.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});
final repoProvider = Provider<Repo>((ref) => Repo(ref.watch(databaseProvider)));

final localeProvider = StateProvider<Locale>((_) => const Locale('fa'));
final themeModeProvider = StateProvider<ThemeMode>((_) => ThemeMode.light);

/// The chosen look. Persisted as `style` in `app_settings`, so it survives a
/// restart and travels inside a backup.
final styleProvider = StateProvider<NStyle>((_) => NStyle.classic);
final dailyGoalProvider = StateProvider<int>((_) => 0);

/// Reminders (exam countdowns, task due dates, pomodoro transitions).
final notificationsEnabledProvider = StateProvider<bool>((_) => true);

/// Settings are loaded once from the database and then kept in memory.
/// Deliberately NOT a FutureProvider watched from `build()`: that would rebuild
/// the whole MaterialApp (and reset the router) when the future completes.
final bootProvider = FutureProvider<void>((ref) async {
  final repo = ref.read(repoProvider);
  final lang = await repo.getSetting('locale');
  final theme = await repo.getSetting('themeMode');
  final style = await repo.getSetting('style');
  final dark = await repo.getSetting('dark'); // legacy flag
  final goal = int.tryParse(await repo.getSetting('dailyGoal') ?? '');
  final notif = await repo.getSetting('notifications');
  final monthGoal = int.tryParse(await repo.getSetting('monthlyGoal') ?? '');

  // Never overwrite a choice the user made while startup was still running.
  if (lang != null &&
      (lang == 'fa' || lang == 'en') &&
      ref.read(localeProvider).languageCode == 'fa') {
    ref.read(localeProvider.notifier).state = Locale(lang);
  }
  // A glass style is a complete look of its own; it wins over the old
  // light/dark switch, which stays available for the classic theme.
  final savedStyle = NStyle.fromId(style);
  if (savedStyle != NStyle.classic) {
    ref.read(styleProvider.notifier).state = savedStyle;
  }
  final saved = ThemeMode.values.where((m) => m.name == theme).firstOrNull;
  if (saved != null && ref.read(themeModeProvider) == ThemeMode.light) {
    ref.read(themeModeProvider.notifier).state = saved;
  } else if (dark != null && ref.read(themeModeProvider) == ThemeMode.light) {
    // Migrate the old on/off flag once.
    ref.read(themeModeProvider.notifier).state =
        dark == '1' ? ThemeMode.dark : ThemeMode.light;
  }
  if (goal != null && goal >= 0 && ref.read(dailyGoalProvider) == 0) {
    ref.read(dailyGoalProvider.notifier).state = goal;
  }
  // Notifications default to on; only an explicit "0" turns them off.
  if (notif == '0' && ref.read(notificationsEnabledProvider)) {
    ref.read(notificationsEnabledProvider.notifier).state = false;
  }
  // Mirror the real OS state: if the user refused the permission (or revoked
  // it later), the switch reflects that instead of pretending to be on.
  final osAllowed = await NotifierService.instance.ensurePermission();
  if (!osAllowed) {
    ref.read(notificationsEnabledProvider.notifier).state = false;
  }
  if (monthGoal != null &&
      monthGoal >= 0 &&
      ref.read(monthlyGoalProvider) == 0) {
    ref.read(monthlyGoalProvider.notifier).state = monthGoal;
  }
});

/// Re-evaluates every minute so "today"/"this week" roll over correctly if
/// the app stays open across midnight (or through a long study session).
final clockProvider = StreamProvider.autoDispose<DateTime>((ref) async* {
  yield DateTime.now();
  yield* Stream.periodic(const Duration(minutes: 1), (_) => DateTime.now());
});

final subjectsProvider = StreamProvider<List<Subject>>(
  (ref) => ref.watch(repoProvider).watchSubjects(),
);
final tasksProvider = StreamProvider<List<Task>>(
  (ref) => ref.watch(repoProvider).watchTasks(),
);
final notesProvider = StreamProvider<List<Note>>(
  (ref) => ref.watch(repoProvider).watchNotes(),
);
final examsProvider = StreamProvider<List<Exam>>(
  (ref) => ref.watch(repoProvider).watchExams(),
);

/// Sessions from the start of the current Iranian week (Saturday 00:00).
/// The app's week runs Saturday → Friday, so this is not a trailing 7-day
/// window: on a Saturday the week starts today.
final weekSessionsProvider = StreamProvider.autoDispose<List<StudySession>>((
  ref,
) {
  final now = ref.watch(clockProvider).valueOrNull ?? DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final since = today.subtract(
    Duration(days: JDate.fromGregorian(now).weekday),
  );
  return ref.watch(repoProvider).watchSessionsSince(since);
});

/// Log entries from the start of the current Iranian week (Saturday → Friday).
/// Hand-written entries (no linked session) are the only additions to the
/// weekly sessions in the dashboard; timer-linked entries duplicate their
/// session's minutes and are left out, exactly like the balance screen.
final weekLogsProvider = StreamProvider.autoDispose<List<StudyLog>>((ref) {
  final now = ref.watch(clockProvider).valueOrNull ?? DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final since = today.subtract(
    Duration(days: JDate.fromGregorian(now).weekday),
  );
  return ref.watch(repoProvider).watchLogsSince(since);
});

/// Every session ever recorded, oldest first. Used by the calendar (which can
/// be moved back months/years) and by the "everything" range in analytics.
/// Drift re-runs the query on every write, so the heatmap updates live.
final allSessionsProvider = StreamProvider.autoDispose<List<StudySession>>((
  ref,
) async* {
  yield* ref.watch(repoProvider).watchSessionsSince(DateTime(2000));
});

/// Sessions from today (local midnight to midnight), newest first. Used by the
/// timer page to show the notes written during the day.
final todaySessionsProvider =
    StreamProvider.autoDispose<List<StudySession>>((ref) {
  final now = ref.watch(clockProvider).valueOrNull ?? DateTime.now();
  return ref.watch(repoProvider).watchSessionsOn(now);
});

/// The Jalali month the calendar page is showing (persisted across restarts).
final calendarMonthProvider = StateProvider<JDate>((_) {
  return JDate.fromGregorian(DateTime.now()).monthStart;
});

/// Analytics range: 0 = the current Iranian week, 1 = last 30 days,
/// 2 = the current Jalali month, 3 = everything.
final analyticsRangeProvider = StateProvider<int>((_) => 0);

/// The day the study-log page is showing (always start-of-day).
final logDayProvider = StateProvider<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
});

/// The dashboard's own view of today, independent of the day the log page is
/// browsing.
final todayLogsProvider = StreamProvider.autoDispose<List<StudyLog>>((ref) {
  final now = ref.watch(clockProvider).valueOrNull ?? DateTime.now();
  return ref.watch(repoProvider).watchLogsOn(now);
});

final logEntriesProvider = StreamProvider.autoDispose<List<StudyLog>>((ref) {
  final day = ref.watch(logDayProvider);
  return ref.watch(repoProvider).watchLogsOn(day);
});

/// Every attachment row (the log page shows thumbnails without one query per
/// entry).
final allAttachmentsProvider =
    StreamProvider.autoDispose<List<LogAttachment>>((ref) async* {
  final repo = ref.watch(repoProvider);
  // Re-emit whenever an entry changes, since attachments hang off entries.
  await for (final _ in repo.watchAllLogs()) {
    yield await repo.allAttachments();
  }
});

/// Files of one log entry (auto-disposed with the sheet that shows them).
final logAttachmentsProvider =
    StreamProvider.autoDispose.family<List<LogAttachment>, int>(
  (ref, logId) => ref.watch(repoProvider).watchAttachments(logId),
);

/// Minutes studied per day, loaded from settings (0 = no goal).
final monthlyGoalProvider = StateProvider<int>((_) => 0);

// ---------------------------------------------------------------------------
// Subject balance
// ---------------------------------------------------------------------------

/// Study time per subject, over everything ever recorded, with the importance
/// weight applied. Timer sessions and hand-written log minutes both count: a
/// 90-minute block typed into the manual entry is study time like any other,
/// and leaving it out would make the balance screen lie.
///
/// `allSessionsProvider` and `subjectsProvider` are drift streams, so this
/// recomputes the moment anything is added, edited or restored.
final balanceProvider = StreamProvider.autoDispose<BalanceReport>((ref) {
  final repo = ref.watch(repoProvider);
  // One stream that fires whenever any of the three tables changes. Watching
  // them separately and combining by hand would emit a half-updated report
  // (new sessions, old subjects) for a frame.
  return repo.watchBalanceRows().map((rows) => buildBalance(rows: rows));
});
