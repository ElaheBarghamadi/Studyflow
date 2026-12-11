import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/core/design.dart';
import 'package:studyflow/core/providers.dart';
import 'package:studyflow/core/router.dart';
import 'package:studyflow/core/strings.dart';

import 'helpers.dart';

const _fa = Locale('fa');
String t(String key) => S(_fa).t(key);

void main() {
  testWidgets('the balance screen explains an empty library', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    await pumpApp(tester);
    containerOf(tester).read(routerProvider).go('/balance');
    await tester.pumpAndSettle();

    expect(find.text(t('balanceEmpty')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tearDownApp(tester);
  });

  testWidgets('a weighted mix renders verdicts, bars and the plan',
      (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 2600 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    await pumpApp(tester);
    final repo = containerOf(tester).read(repoProvider);

    // Math gets real time, Physics has never been touched, Art is important
    // but neglected: exactly the three cases the screen exists for.
    await repo.addSubject('Math', 0xFFD9F94A.toInt(), 0, importance: 5);
    await repo.addSubject('Art', 0xFFFF8FBD.toInt(), 0, importance: 4);
    await repo.addSubject('Physics', 0xFF7FD3FF.toInt(), 0, importance: 5);
    final ids = {
      for (final s in await repo.watchSubjectsFirst()) s.name: s.id,
    };
    await repo.addSession(
      subjectId: ids['Math'],
      start: DateTime.now().subtract(const Duration(hours: 3)),
      end: DateTime.now().subtract(const Duration(hours: 1)),
      seconds: 7200,
      mode: 'stopwatch',
    );
    // 40 minutes typed into the log: it must count too.
    await repo.addLog(
      date: DateTime.now(),
      title: 'reading',
      body: '',
      minutes: 40,
      subjectId: ids['Art'],
      files: const [],
    );

    containerOf(tester).read(routerProvider).go('/balance');
    await tester.pumpAndSettle();

    // Verdicts.
    expect(find.text(t('mostStudied')), findsOneWidget);
    expect(find.text('Math'), findsWidgets);
    expect(find.text(t('neverStudiedTitle')), findsOneWidget);
    expect(find.text('Physics'), findsWidgets);
    // The plan card only appears when something is behind - it is.
    expect(find.text(t('planNextHour')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tearDownApp(tester);
  });

  testWidgets('a subject weight can be set from the balance screen',
      (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 2000 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    await pumpApp(tester);
    final repo = containerOf(tester).read(repoProvider);
    await repo.addSubject('Chem', 0xFF7EE0C1.toInt(), 0, importance: 2);
    final chem = (await repo.watchSubjectsFirst()).single.id;

    containerOf(tester).read(routerProvider).go('/balance');
    await tester.pumpAndSettle();

    // Open the weight sheet by tapping the subject's bar (the name also shows
    // up in the verdict cards above, which are not the tap target).
    final bar = find.byKey(ValueKey('balance-bar-$chem'));
    await tester.ensureVisible(bar);
    await tester.pumpAndSettle();
    await tester.tap(bar);
    await tester.pumpAndSettle();
    expect(find.text(t('importanceHint')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('diag-weight')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('۵').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('save')).last);
    await tester.pumpAndSettle();

    final subjects = await repo.watchSubjectsFirst();
    expect(subjects.firstWhere((s) => s.id == chem).importance, 5);
    expect(tester.takeException(), isNull);
    await tearDownApp(tester);
  });

  testWidgets('the balance screen survives every look', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 2600 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    await pumpApp(tester);
    final repo = containerOf(tester).read(repoProvider);
    await repo.addSubject('A', 0xFFD9F94A.toInt(), 0, importance: 5);
    await repo.addSubject('B', 0xFFFF8FBD.toInt(), 0, importance: 1);
    final a =
        (await repo.watchSubjectsFirst()).firstWhere((s) => s.name == 'A').id;
    await repo.addSession(
      subjectId: a,
      start: DateTime.now(),
      end: DateTime.now().add(const Duration(hours: 1)),
      seconds: 3600,
      mode: 'stopwatch',
    );

    for (final st in NStyle.values) {
      containerOf(tester).read(styleProvider.notifier).state = st;
      containerOf(tester).read(routerProvider).go('/balance');
      await tester.pumpAndSettle();
      expect(N.style, st);
      expect(tester.takeException(), isNull, reason: 'balance in ${st.id}');
    }
    await tearDownApp(tester);
  });
}
