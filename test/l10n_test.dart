import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weekly_planner/core/calendar/calendar_systems.dart';
import 'package:weekly_planner/core/l10n/app_strings.dart';
import 'package:weekly_planner/core/models/app_settings.dart';
import 'package:weekly_planner/data/storage/planner_repository.dart';
import 'package:weekly_planner/features/planner/state/planner_providers.dart';
import 'package:weekly_planner/main.dart';

void main() {
  test('AppSettings serializes and restores AppLanguage', () {
    const enSettings = AppSettings(language: AppLanguage.english);
    final decoded = AppSettings.fromJson(enSettings.toJson());
    expect(decoded.language, AppLanguage.english);

    const itSettings = AppSettings();
    expect(AppSettings.fromJson(itSettings.toJson()).language, AppLanguage.italian);
  });

  test('CalendarUtils formats weekday and month names in IT and EN', () {
    expect(CalendarUtils.weekdayName(1, languageCode: 'it'), 'Lunedì');
    expect(CalendarUtils.weekdayName(1, languageCode: 'en'), 'Monday');
    expect(
      CalendarUtils.weekdayName(7, abbreviated: true, languageCode: 'en'),
      'Sun',
    );
    expect(CalendarUtils.monthName(5, languageCode: 'en'), 'May');
    expect(
      CalendarUtils.monthName(12, abbreviated: true, languageCode: 'en'),
      'Dec',
    );
  });

  testWidgets('Lateral menu exposes Language selector and switches UI to English', (tester) async {
    AppStrings.currentLanguage = AppLanguage.italian;
    final repo = PlannerRepository(InMemoryPlannerStorage());
    final boot = await repo.bootstrap();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(repo),
          bootstrapDataProvider.overrideWithValue(
            BootstrapData(planners: boot.planners, settings: boot.settings),
          ),
        ],
        child: const WeeklyPlannerApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Open the right-side overflow menu
    await tester.tap(find.byTooltip('Altre opzioni'));
    await tester.pumpAndSettle();

    final langItem = find.text('Lingua');
    await tester.ensureVisible(langItem);
    await tester.pumpAndSettle();
    expect(langItem, findsOneWidget);
    await tester.tap(langItem);
    await tester.pumpAndSettle();

    expect(find.text('Scegli lingua'), findsOneWidget);
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    expect(AppStrings.currentLanguage, AppLanguage.english);
    // Weekday headers and menu tooltip are now in English
    expect(find.textContaining('Monday'), findsWidgets);
    expect(find.byTooltip('More options'), findsOneWidget);

    // Reset static state for subsequent tests
    AppStrings.currentLanguage = AppLanguage.italian;
  });
}
