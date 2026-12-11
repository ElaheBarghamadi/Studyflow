import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/design.dart';
import 'core/providers.dart';
import 'core/router.dart';
import 'core/strings.dart';
import 'core/notifier.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotifierService.instance.init();
  NotifierService.instance.enabled = true;
  runApp(const ProviderScope(child: StudyFlowApp()));
  // Android 13+ only shows the notification dialog when the app asks from a
  // live activity, so ask right after the first frame instead of waiting for
  // the user to find the settings page. Refusing is fine: the reminders simply
  // stay silent and Settings shows the real OS state.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    NotifierService.instance.ensurePermission();
  });
}

class StudyFlowApp extends ConsumerWidget {
  const StudyFlowApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Kick off loading saved language/theme once; the UI reads the resulting
    // state (localeProvider / themeModeProvider) and rebuilds when it changes.
    ref.watch(bootProvider);
    final locale = ref.watch(localeProvider);
    final mode = ref.watch(themeModeProvider);
    final brightness = switch (mode) {
      ThemeMode.dark => Brightness.dark,
      ThemeMode.light => Brightness.light,
      ThemeMode.system => MediaQuery.platformBrightnessOf(context),
    };
    return MaterialApp.router(
      title: 'StudyFlow',
      debugShowCheckedModeBanner: false,
      theme: N.theme(),
      darkTheme: N.theme(brightness: Brightness.dark),
      themeMode: mode,
      locale: locale,
      supportedLocales: S.supportedLocales,
      localizationsDelegates: const [
        S.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) => StudyFlowTheme(
        brightness: brightness,
        child: Directionality(
          textDirection: S.of(context).textDirection,
          child: child ?? const SizedBox.shrink(),
        ),
      ),
    );
  }
}
