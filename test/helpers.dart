import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/core/providers.dart';
import 'package:studyflow/core/router.dart';
import 'package:studyflow/core/strings.dart';
import 'package:studyflow/core/theme.dart';
import 'package:studyflow/data/database.dart';

/// Boots the real app shell (router + shell + pages) on top of an in-memory db.
Future<void> pumpApp(WidgetTester tester) async {
  final db = AppDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      databaseProvider.overrideWith((ref) => db),
    ],
    child: Consumer(
      builder: (context, ref, _) => MaterialApp.router(
        theme: AppTheme.light,
        locale: const Locale('fa'),
        supportedLocales: S.supportedLocales,
        localizationsDelegates: const [
          S.delegate,
          DefaultMaterialLocalizations.delegate,
          DefaultWidgetsLocalizations.delegate,
        ],
        routerConfig: ref.watch(routerProvider),
        builder: (context, child) => Directionality(
          textDirection: S.of(context).textDirection,
          child: child ?? const SizedBox.shrink(),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

/// Reads the app's provider container from a widget in the (test) tree.
ProviderContainer containerOf(WidgetTester tester) => ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).first),
      listen: false,
    );

/// Sets a wide viewport so the navigation-rail layout is used.
void useWideViewport() {
  TestWidgetsFlutterBinding.instance.platformDispatcher.views.first
      .physicalSize = const Size(1200, 2000);
}

void resetViewport() {
  TestWidgetsFlutterBinding.instance.platformDispatcher.views.first
      .resetPhysicalSize();
}
