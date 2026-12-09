import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/database.dart';
import '../data/repository.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});
final repoProvider = Provider<Repo>((ref) => Repo(ref.watch(databaseProvider)));

final localeProvider = StateProvider<Locale>((_) => const Locale('fa'));
final themeModeProvider = StateProvider<ThemeMode>((_) => ThemeMode.light);
final dailyGoalProvider = StateProvider<int>((_) => 0);

/// Settings are loaded once from the database and then kept in memory.
/// Deliberately NOT a FutureProvider watched from `build()`: that would rebuild
/// the whole MaterialApp (and reset the router) when the future completes.
final bootProvider = FutureProvider<void>((ref) async {
  final repo = ref.read(repoProvider);
  final lang = await repo.getSetting('locale');
  final dark = await repo.getSetting('dark');
  final goal = int.tryParse(await repo.getSetting('dailyGoal') ?? '');

  // Never overwrite a choice the user made while startup was still running.
  if (lang != null &&
      (lang == 'fa' || lang == 'en') &&
      ref.read(localeProvider).languageCode == 'fa') {
    ref.read(localeProvider.notifier).state = Locale(lang);
  }
  if (dark != null && ref.read(themeModeProvider) == ThemeMode.light) {
    ref.read(themeModeProvider.notifier).state =
        dark == '1' ? ThemeMode.dark : ThemeMode.light;
  }
  if (goal != null && goal >= 0 && ref.read(dailyGoalProvider) == 0) {
    ref.read(dailyGoalProvider.notifier).state = goal;
  }
});

/// Re-evaluates every minute so "today"/"last 7 days" roll over correctly if
/// the app stays open across midnight (or through a long study session).
final clockProvider = StreamProvider.autoDispose<DateTime>((ref) async* {
  yield DateTime.now();
  yield* Stream.periodic(const Duration(minutes: 1), (_) => DateTime.now());
});

final subjectsProvider = StreamProvider<List<Subject>>((ref) {
  ref.watch(clockProvider); // refresh at midnight
  return ref.watch(repoProvider).watchSubjects();
});
final tasksProvider =
    StreamProvider<List<Task>>((ref) => ref.watch(repoProvider).watchTasks());
final notesProvider =
    StreamProvider<List<Note>>((ref) => ref.watch(repoProvider).watchNotes());
final examsProvider =
    StreamProvider<List<Exam>>((ref) => ref.watch(repoProvider).watchExams());

/// Sessions from the start of the day 6 days ago (covers "last 7 days").
final weekSessionsProvider =
    StreamProvider.autoDispose<List<StudySession>>((ref) {
  final now = ref.watch(clockProvider).valueOrNull ?? DateTime.now();
  final since = DateTime(now.year, now.month, now.day)
      .subtract(const Duration(days: 6));
  return ref.watch(repoProvider).watchSessionsSince(since);
});
