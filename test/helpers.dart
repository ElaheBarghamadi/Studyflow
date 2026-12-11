import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/core/providers.dart';
import 'package:studyflow/core/router.dart';
import 'package:studyflow/core/strings.dart';
import 'package:studyflow/core/design.dart';
import 'package:studyflow/data/database.dart';

/// Boots the real app shell (router + shell + pages) on top of an in-memory db.
Future<void> pumpApp(
  WidgetTester tester, {
  Locale locale = const Locale('fa'),

  /// Forces the mode; pass null to let the app's own provider decide (and be
  /// switched from the settings page, like the real app).
  ThemeMode? themeMode,
}) async {
  final db = AppDatabase(NativeDatabase.memory());
  await tester.pumpWidget(
    ProviderScope(
      overrides: [databaseProvider.overrideWith((ref) => db)],
      child: Consumer(
        builder: (context, ref, _) => MaterialApp.router(
          // The chosen look drives the whole theme, exactly like main.dart.
          theme: N.theme(style: ref.watch(styleProvider)),
          darkTheme: N.theme(
            brightness: Brightness.dark,
            style: ref.watch(styleProvider),
          ),
          themeMode: themeMode ?? ref.watch(themeModeProvider),
          locale: locale,
          supportedLocales: S.supportedLocales,
          // The real global delegates are needed for Material widgets (the
          // Default* ones do not implement the fa locales).
          localizationsDelegates: const [
            S.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          routerConfig: ref.watch(routerProvider),
          builder: (context, child) => StudyFlowTheme(
            brightness: Theme.of(context).brightness,
            style: ref.watch(styleProvider),
            child: Directionality(
              textDirection: S.of(context).textDirection,
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Disposes the app and lets drift's shutdown work run, so no timers are left
/// pending when flutter_test checks invariants.
Future<void> tearDownApp(WidgetTester tester) async {
  final container = containerOf(tester);
  container.read(databaseProvider).close();
  await tester.pumpWidget(const SizedBox());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1));
}

/// Reads the app's provider container from a widget in the (test) tree.
ProviderContainer containerOf(WidgetTester tester) => ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).first),
      listen: false,
    );
