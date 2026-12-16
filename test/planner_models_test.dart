import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weekly_planner/core/models/app_settings.dart';
import 'package:weekly_planner/core/models/day_sheet.dart';
import 'package:weekly_planner/core/models/planner.dart';
import 'package:weekly_planner/data/storage/planner_repository.dart';

void main() {
  group('Planner validation & serialization', () {
    test('validateName enforces non-empty, no slash, no leading digit, unique', () {
      expect(Planner.validateName('', []), isNotNull);
      expect(Planner.validateName('Work/Home', []), isNotNull);
      expect(Planner.validateName('1Settimana', []), isNotNull);
      expect(Planner.validateName('principale', ['Principale']), isNotNull);
      expect(
        Planner.validateName('Principale', ['Principale'], currentName: 'Principale'),
        isNull,
      );
      expect(Planner.validateName('Lavoro', ['Principale']), isNull);
    });

    test('AppSettings roundtrips through JSON', () {
      const original = AppSettings(
        themeMode: ThemeMode.dark,
        appColorValue: 0xFF112233,
        layoutMode: SheetLayoutMode.twoSheetsSideBySide,
        twoRowsInLandscape: false,
        firstDayOfWeek: DateTime.sunday,
        separatedPerPlannerFields: {
          PerPlannerOverrideField.appColor,
          PerPlannerOverrideField.layoutMode,
        },
        weekdayHeaderColors: {1: 0xFFAA0000, 7: 0xFF00AA00},
      );
      final restored = AppSettings.fromJson(original.toJson());
      expect(restored.themeMode, ThemeMode.dark);
      expect(restored.appColorValue, 0xFF112233);
      expect(restored.layoutMode, SheetLayoutMode.twoSheetsSideBySide);
      expect(restored.twoRowsInLandscape, isFalse);
      expect(restored.firstDayOfWeek, DateTime.sunday);
      expect(restored.separatedPerPlannerFields, original.separatedPerPlannerFields);
      expect(restored.weekdayHeaderColors[1], 0xFFAA0000);
      expect(restored.weekdayHeaderColors[7], 0xFF00AA00);
    });

    test('PlannerRepository bootstraps default Principale planner and saves sheets', () async {
      final repo = PlannerRepository(InMemoryPlannerStorage());
      final boot = await repo.bootstrap();
      expect(boot.planners.length, 1);
      expect(boot.planners.first.name, 'Principale');
      expect(boot.settings.activePlannerId, boot.planners.first.id);

      final sheet = await repo.getOrCreateSheet(boot.planners.first.id, '2026-12-16');
      await repo.saveSheet(sheet.copyWith(plainText: 'Riunione ore 10'));
      final reloaded = await repo.getOrCreateSheet(boot.planners.first.id, '2026-12-16');
      expect(reloaded.plainText, 'Riunione ore 10');
      expect(reloaded.id, DaySheet.composeId(boot.planners.first.id, '2026-12-16'));
    });
  });
}
