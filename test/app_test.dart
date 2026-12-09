import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/core/strings.dart';

import 'helpers.dart';

const _fa = Locale('fa');
String t(String key) => S(_fa).t(key);

void main() {
  setUp(useWideViewport);
  tearDown(resetViewport);

  testWidgets('starts on the dashboard in RTL', (tester) async {
    await pumpApp(tester);

    expect(find.text('StudyFlow'), findsOneWidget);
    expect(find.text(t('dashboard')), findsWidgets);
    expect(Directionality.of(tester.element(find.text('StudyFlow'))),
        TextDirection.rtl);
  });

  testWidgets('every tab is reachable from the navigation rail',
      (tester) async {
    await pumpApp(tester);

    for (final (icon, key) in [
      (Icons.menu_book_outlined, 'subjects'),
      (Icons.timer_outlined, 'timer'),
      (Icons.event_note_outlined, 'planner'),
      (Icons.quiz_outlined, 'exams'),
      (Icons.bar_chart_outlined, 'analytics'),
      (Icons.sticky_note_2_outlined, 'notes'),
      (Icons.settings_outlined, 'settings'),
    ]) {
      await tester.tap(find.byIcon(icon).first);
      await tester.pumpAndSettle();
      // The selected destination's page (with its app bar) is shown.
      expect(find.text(t(key)), findsWidgets,
          reason: '$key page should render');
      expect(find.byType(Scaffold), findsWidgets);
    }

    // Back to the dashboard.
    await tester.tap(find.byIcon(Icons.dashboard_outlined).first);
    await tester.pumpAndSettle();
    expect(find.text('StudyFlow'), findsOneWidget);
  });

  testWidgets('adding a subject shows up in the list', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byIcon(Icons.menu_book_outlined).first);
    await tester.pumpAndSettle();
    expect(find.text(t('empty')), findsOneWidget);

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'ریاضی');
    await tester.tap(find.text(t('save')));
    await tester.pumpAndSettle();

    expect(find.text('ریاضی'), findsOneWidget);
  });

  testWidgets('an empty subject name is rejected', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byIcon(Icons.menu_book_outlined).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('save')));
    await tester.pumpAndSettle();

    expect(find.text(t('required')), findsOneWidget); // dialog stays open
    expect(find.byType(TextFormField), findsOneWidget);
  });

  testWidgets('a non-numeric weekly goal is rejected', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byIcon(Icons.menu_book_outlined).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'شیمی');
    await tester.enterText(find.byType(TextFormField).last, 'abc');
    await tester.tap(find.text(t('save')));
    await tester.pumpAndSettle();

    expect(find.text(t('invalidNumber')), findsOneWidget);
  });

  testWidgets('timer starts, runs and can be stopped', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byIcon(Icons.timer_outlined).first);
    await tester.pumpAndSettle();
    expect(find.text('۰۰:۰۰'), findsOneWidget);

    await tester.tap(find.text(t('start')));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text(t('pause')), findsOneWidget);
    expect(find.text('۰۰:۰۰'), findsNothing); // clock has advanced

    await tester.tap(find.text(t('stop')));
    await tester.pumpAndSettle();
    expect(find.text(t('start')), findsOneWidget);
    expect(find.text('۰۰:۰۰'), findsOneWidget);
  });

  testWidgets('switching to English flips the layout to LTR', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byIcon(Icons.settings_outlined).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    expect(find.text('Settings'), findsWidgets);
    expect(Directionality.of(tester.element(find.text('Settings').last)),
        TextDirection.ltr);
  });
}
