import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/core/design.dart';
import 'package:studyflow/core/format.dart';
import 'package:studyflow/core/providers.dart';
import 'package:studyflow/core/router.dart';
import 'package:studyflow/core/strings.dart';
import 'package:studyflow/features/subjects/subject_history.dart';
import 'package:studyflow/features/timer/timer_controller.dart';

import 'helpers.dart';

const _fa = Locale('fa');
String t(String key) => S(_fa).t(key);

Future<void> openTab(WidgetTester tester, String key) async {
  final finder = find.text(t(key)).first;
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  void phone(WidgetTester tester, {double height = 2400}) {
    tester.view.physicalSize = Size(390 * 3, height * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }

  testWidgets('a subject can be renamed and re-goaled from the list',
      (tester) async {
    phone(tester);
    await pumpApp(tester);
    final repo = containerOf(tester).read(repoProvider);
    await repo.addSubject('Chem', 0xFF7EE0C1, 0, importance: 4);
    await openTab(tester, 'subjects');

    // Tapping the card opens the same dialog that added it.
    await tester.tap(find.text('Chem').first);
    await tester.pumpAndSettle();
    expect(find.text(t('editSubject')), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'Chemistry');
    await tester.enterText(find.byType(TextFormField).last, '۳۰۰');
    await tester.tap(find.text(t('save')).last);
    await tester.pumpAndSettle();

    final subjects = await repo.watchSubjectsFirst();
    expect(subjects.single.name, 'Chemistry');
    // Persian digits are accepted in a number field.
    expect(subjects.single.weeklyGoalMinutes, 300);
    expect(subjects.single.importance, 4);
    expect(tester.takeException(), isNull);
    await tearDownApp(tester);
  });

  testWidgets('the history sheet lists the days a subject was studied',
      (tester) async {
    phone(tester);
    await pumpApp(tester);
    final repo = containerOf(tester).read(repoProvider);
    final id = await repo.addSubject('Math', 0xFFD9F94A, 0);
    final day = DateTime(DateTime.now().year, DateTime.now().month, 1, 10);
    await repo.addSession(
      subjectId: id,
      start: day,
      end: day.add(const Duration(minutes: 50)),
      seconds: 50 * 60,
      mode: 'stopwatch',
    );
    await openTab(tester, 'subjects');

    await tester.tap(find.byIcon(Icons.history).first);
    await tester.pumpAndSettle();

    expect(find.text(t('subjectHistory')), findsOneWidget);
    expect(find.text(t('subjectDays')), findsOneWidget);
    // 50 minutes is spoken as minutes, not dumped as "50 min".
    expect(find.text(durLabel(50, S(_fa))), findsWidgets);
    expect(tester.takeException(), isNull);
    await tearDownApp(tester);
  });

  testWidgets('the history sheet survives a subject with no study at all',
      (tester) async {
    phone(tester);
    await pumpApp(tester);
    final repo = containerOf(tester).read(repoProvider);
    await repo.addSubject('New', 0xFF7FD3FF, 0);
    await openTab(tester, 'subjects');
    await tester.tap(find.byIcon(Icons.history).first);
    await tester.pumpAndSettle();
    expect(find.text(t('subjectNever')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tearDownApp(tester);
  });

  testWidgets('the history sheet paints straight from a data list',
      (tester) async {
    // Pure widget assertion: no database, no router.
    await tester.pumpWidget(
      MaterialApp(
        locale: _fa,
        supportedLocales: S.supportedLocales,
        localizationsDelegates: const [
          S.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: StudyFlowTheme(
          brightness: Brightness.light,
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: SubjectHistorySheet(
                name: 'ریاضی',
                color: const Color(0xFFD9F94A),
                days: [
                  (day: DateTime(2026, 6, 1), minutes: 45, blocks: 2),
                  (day: DateTime(2026, 6, 5), minutes: 120, blocks: 1),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('ریاضی'), findsOneWidget);
    expect(find.text(durLabel(120, S(_fa))), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the minimal look repaints the shell and stays flat',
      (tester) async {
    phone(tester);
    await pumpApp(tester);
    final container = containerOf(tester);
    container.read(styleProvider.notifier).state = NStyle.minimal;
    await tester.pumpAndSettle();

    expect(N.isMinimal, isTrue);
    expect(N.isGlass, isFalse);
    expect(N.paper, NPalette.forStyle(NStyle.minimal).paper);
    // No decoration: the card grid loses its shadow.
    expect(N.shadow(), isEmpty);
    expect(N.border, 1.0);
    expect(tester.takeException(), isNull);
    await tearDownApp(tester);
  });

  testWidgets('the timer writes a locked log entry for the subject',
      (tester) async {
    phone(tester);
    await pumpApp(tester);
    final container = containerOf(tester);
    final repo = container.read(repoProvider);
    final id = await repo.addSubject('Math', 0xFFD9F94A, 0);

    // Recording happens through the controller, like a real session stop.
    await container.read(timerProvider.notifier).addManual(
          subjectId: id,
          start: DateTime.now().subtract(const Duration(minutes: 40)),
          end: DateTime.now(),
          note: 'vectors',
        );

    final today = DateTime.now();
    // A one-shot read: a `.first` on a drift stream would be a pending timer
    // when the test ends.
    final logs = await repo.allLogsOnce();
    expect(logs, hasLength(1));
    expect(logs.single.sessionId, isNotNull);
    expect(logs.single.minutes, 40);
    expect(logs.single.subjectId, id);
    expect(logs.single.body, 'vectors');

    // The log page shows it with a timer badge, and opening the editor locks
    // the minutes field.
    container.read(logDayProvider.notifier).state =
        DateTime(today.year, today.month, today.day);
    container.read(routerProvider).go('/log');
    await tester.pumpAndSettle();
    expect(find.text('Math'), findsWidgets);
    await tester.tap(find.text(t('edit')).first);
    // pumpAndSettle would also wait for the sheet's finish animation, which
    // never ends while a route is being pushed on top of a live shell.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(t('durationLocked')), findsOneWidget);
    // The locked minutes field is the only disabled TextField in the sheet,
    // so find it by its state, not by a fragile index (the log page also
    // owns a search field now).
    final field = tester.widget<TextField>(
      find.byWidgetPredicate((w) => w is TextField && w.enabled == false),
    );
    expect(field.enabled, isFalse);
    expect(tester.takeException(), isNull);
    await tearDownApp(tester);
  });
}
