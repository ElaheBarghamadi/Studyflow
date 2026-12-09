import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/core/strings.dart';

import 'helpers.dart';

const _fa = Locale('fa');
String t(String key) => S(_fa).t(key);

void main() {
  /// Asserts without failing the whole test on the first miss (used to surface
  /// every relevant widget a failing screen did render).
  void describeState(WidgetTester tester) {
    final texts = tester
        .widgetList<Text>(find.byType(Text))
        .map((w) => w.data)
        .whereType<String>()
        .toList();
    // ignore: avoid_print
    print('TEXTS: ' + texts.join(' | '));
    // ignore: avoid_print
    print('LOCALE: ' +
        Localizations.localeOf(tester.element(find.byType(Scaffold).first))
            .toString());
  }

  void test(String description, Future<void> Function(WidgetTester) body) {
    testWidgets(description, (tester) async {
      // Tall enough that dialog action buttons are never scrolled out of view.
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await body(tester);
      await tearDownApp(tester);
    });
  }

  test('starts on the dashboard in RTL', (tester) async {
    await pumpApp(tester);

    expect(find.text('StudyFlow'), findsOneWidget);
    expect(find.text(t('dashboard')), findsWidgets);
    expect(Directionality.of(tester.element(find.text('StudyFlow'))),
        TextDirection.rtl);
  });

  test('every tab is reachable from the navigation rail', (tester) async {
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

  test('adding a subject shows up in the list', (tester) async {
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

  test('an empty subject name is rejected', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byIcon(Icons.menu_book_outlined).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('save')));
    await tester.pumpAndSettle();

    expect(find.text(t('required')), findsOneWidget); // dialog stays open
    expect(find.byType(TextFormField), findsNWidgets(2));
  });

  test('a non-numeric weekly goal is rejected', (tester) async {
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

  test('timer starts, runs and can be stopped', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byIcon(Icons.timer_outlined).first);
    await tester.pumpAndSettle();
    expect(find.text('۰۰:۰۰'), findsOneWidget);

    await tester.tap(find.text(t('start')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(find.text(t('pause')), findsOneWidget);
    expect(find.text(t('stop')), findsOneWidget);

    await tester.tap(find.text(t('stop')));
    await tester.pumpAndSettle();
    expect(find.text(t('start')), findsOneWidget);
    expect(find.text('۰۰:۰۰'), findsOneWidget);
  });

  test('switching to English flips the layout to LTR', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byIcon(Icons.settings_outlined).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    // Navigation rail labels come from S, so they prove the switch happened.
    describeState(tester);
    expect(find.text('Dashboard'), findsWidgets);
    expect(find.text('Settings'), findsWidgets);
    expect(Directionality.of(tester.element(find.text('Dashboard').first)),
        TextDirection.ltr);
  });
}
