import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/l10n/app_strings.dart';
import 'data/storage/planner_repository.dart';
import 'features/planner/presentation/home_screen.dart';
import 'features/planner/state/planner_providers.dart';
import 'features/security/presentation/app_lock_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = await HivePlannerStorage.init();
  final repository = PlannerRepository(storage);
  final boot = await repository.bootstrap();

  runApp(
    ProviderScope(
      overrides: [
        repositoryProvider.overrideWithValue(repository),
        bootstrapDataProvider.overrideWithValue(
          BootstrapData(planners: boot.planners, settings: boot.settings),
        ),
      ],
      child: const WeeklyPlannerApp(),
    ),
  );
}

/// Root application widget configured with dynamic per-planner theme & Italian locale.
class WeeklyPlannerApp extends ConsumerWidget {
  const WeeklyPlannerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (themeMode, fontFamily, language) = ref.watch(
      settingsProvider.select((s) => (s.themeMode, s.fontFamily, s.language)),
    );
    AppStrings.currentLanguage = language;
    final activePlannerId = ref.watch(
      activePlannerProvider.select((p) => p.id),
    );
    final appColorValue = ref.watch(
      effectiveSettingsProvider(activePlannerId).select((e) => e.appColorValue),
    );
    final seedColor = Color(appColorValue);

    return MaterialApp(
      title: 'Planner Settimanale'.tr,
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      locale: language.locale,
      supportedLocales: const [
        Locale('it', 'IT'),
        Locale('en', 'US'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: seedColor,
        brightness: Brightness.light,
        fontFamily: fontFamily,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: seedColor,
        brightness: Brightness.dark,
        fontFamily: fontFamily,
      ),
      home: const AppLockGate(child: HomeScreen()),
    );
  }
}
