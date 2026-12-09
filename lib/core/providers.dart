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

/// Loads persisted settings once at startup.
final bootProvider = FutureProvider<void>((ref) async {
  final repo = ref.read(repoProvider);
  final lang = await repo.getSetting('locale');
  final dark = await repo.getSetting('dark');
  if (lang != null) ref.read(localeProvider.notifier).state = Locale(lang);
  final goal = int.tryParse(await repo.getSetting('dailyGoal') ?? '');
  if (goal != null) ref.read(dailyGoalProvider.notifier).state = goal;
  if (dark != null) {
    ref.read(themeModeProvider.notifier).state =
        dark == '1' ? ThemeMode.dark : ThemeMode.light;
  }
});

final subjectsProvider =
    StreamProvider<List<Subject>>((ref) => ref.watch(repoProvider).watchSubjects());
final tasksProvider =
    StreamProvider<List<Task>>((ref) => ref.watch(repoProvider).watchTasks());
final notesProvider =
    StreamProvider<List<Note>>((ref) => ref.watch(repoProvider).watchNotes());
final examsProvider =
    StreamProvider<List<Exam>>((ref) => ref.watch(repoProvider).watchExams());

/// Sessions from the start of the day 6 days ago (covers "last 7 days").
final weekSessionsProvider = StreamProvider.autoDispose<List<StudySession>>((ref) {
  final now = DateTime.now();
  final since = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 6));
  return ref.watch(repoProvider).watchSessionsSince(since);
});
