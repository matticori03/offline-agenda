import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weekly_planner/core/models/rich_document.dart';
import 'package:weekly_planner/data/storage/planner_repository.dart';
import 'package:weekly_planner/features/holidays/presentation/holidays_screen.dart';
import 'package:weekly_planner/features/holidays/services/holiday_catalog.dart';
import 'package:weekly_planner/features/holidays/state/holidays_provider.dart';
import 'package:weekly_planner/features/planner/state/planner_providers.dart';
import 'package:weekly_planner/features/settings/presentation/settings_screen.dart';

void main() {
  group('Phase 9.1 — HolidayCatalog & HolidaysNotifier', () {
    test('computes Easter Sunday, Pasquetta, and all 12 Italian holidays', () {
      expect(HolidayCatalog.easterSunday(2026), DateTime(2026, 4, 5));
      expect(HolidayCatalog.easterSunday(2027), DateTime(2027, 3, 28));

      final it2026 = HolidayCatalog.holidaysForYear('IT', 2026);
      expect(it2026.length, 12);
      expect(
        it2026.any(
          (h) => h.date == DateTime(2026, 4, 6) && h.name.contains('Pasquetta'),
        ),
        isTrue,
      );
      expect(
        it2026.any(
          (h) =>
              h.date == DateTime(2026, 6, 2) &&
              h.name == 'Festa della Repubblica',
        ),
        isTrue,
      );

      expect(HolidayCatalog.holidaysForYear('FR', 2026), isNotEmpty);
      expect(HolidayCatalog.holidaysForYear('DE', 2026), isNotEmpty);
      expect(HolidayCatalog.holidaysForYear('US', 2026), isNotEmpty);
      expect(HolidayCatalog.holidaysForYear('GB', 2026), isNotEmpty);
      expect(HolidayCatalog.holidaysForYear('CH', 2026), isNotEmpty);
    });

    test('WCAG contrast warning detects low contrast combinations', () {
      expect(
        HolidayContrastUtils.hasLowTextContrast(
          textColor: const Color(0xFFFFFDF7),
          sheetBg: const Color(0xFFFFFDF7),
        ),
        isTrue,
      );
      expect(
        HolidayContrastUtils.hasLowTextContrast(
          textColor: const Color(0xFFC62828),
          sheetBg: const Color(0xFFFFFDF7),
        ),
        isFalse,
      );
    });

    test('imports holidays cleanly and removes only unmodified entries', () async {
      final repo = PlannerRepository(InMemoryPlannerStorage());
      final boot = await repo.bootstrap();
      final container = ProviderContainer(
        overrides: [
          repositoryProvider.overrideWithValue(repo),
          bootstrapDataProvider.overrideWithValue(
            BootstrapData(planners: boot.planners, settings: boot.settings),
          ),
        ],
      );
      addTearDown(container.dispose);

      final plannerId = boot.planners.first.id;
      final notifier = container.read(holidaysProvider.notifier);

      final firstImport = await notifier.importHolidays(
        plannerId: plannerId,
        countryCode: 'IT',
        years: const [2026],
        settings: boot.settings,
      );
      expect(firstImport.added, 12);
      expect(firstImport.skippedExisting, 0);

      final secondImport = await notifier.importHolidays(
        plannerId: plannerId,
        countryCode: 'IT',
        years: const [2026],
        settings: boot.settings,
      );
      expect(secondImport.added, 0);
      expect(secondImport.skippedExisting, 12);

      final ferragostoSheet = await repo.getOrCreateSheet(plannerId, '2026-08-15');
      final doc = SheetDocument.fromDeltaJson(ferragostoSheet.deltaJson);
      final editedDoc = doc.updateLine(
        0,
        (l) => l.copyWith(text: 'Ferragosto al mare (modificato)'),
      );
      await repo.saveSheet(
        ferragostoSheet.copyWith(
          plainText: editedDoc.toPlainText(),
          deltaJson: editedDoc.toDeltaJson(),
          timeColumnLines: editedDoc.toTimeColumnLines(),
        ),
      );

      final removedRes = await notifier.removeHolidays(
        plannerId: plannerId,
        countryCode: 'IT',
      );
      expect(removedRes.removed, 11);
      expect(removedRes.preservedManuallyEdited, 1);

      final preservedSheet = await repo.getOrCreateSheet(plannerId, '2026-08-15');
      expect(
        preservedSheet.plainText,
        contains('Ferragosto al mare (modificato)'),
      );

      final clearedSheet = await repo.getOrCreateSheet(plannerId, '2026-06-02');
      expect(clearedSheet.plainText.trim(), isEmpty);
    });
  });

  group('Phase 9.1 Widget Smoke Tests', () {
    testWidgets(
      'SettingsScreen exposes Festivita per Paese and HolidaysScreen defaults to IT',
      (tester) async {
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
            child: const MaterialApp(home: SettingsScreen()),
          ),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('Festività per Paese'),
          200,
        );
        expect(find.text('Festività per Paese'), findsOneWidget);

        await tester.tap(find.text('Festività per Paese'));
        await tester.pumpAndSettle();

        expect(find.byType(HolidaysScreen), findsOneWidget);
        expect(find.textContaining('Italia (IT)'), findsOneWidget);
      },
    );
  });
}
