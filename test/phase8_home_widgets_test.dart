import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:weekly_planner/core/models/day_sheet.dart';
import 'package:weekly_planner/core/models/home_widget_config.dart';
import 'package:weekly_planner/core/models/notebook.dart';
import 'package:weekly_planner/core/models/rich_document.dart';
import 'package:weekly_planner/data/storage/planner_repository.dart';
import 'package:weekly_planner/features/widgets_config/services/home_widget_sync_service.dart';

void main() {
  group('HomeWidgetConfig & AppSettings widgetConfigs', () {
    test('roundtrips HomeWidgetConfig through AppSettings JSON', () async {
      final repo = PlannerRepository(InMemoryPlannerStorage());
      final boot = await repo.bootstrap();

      const cfg = HomeWidgetConfig(
        appWidgetId: 42,
        sourceType: HomeWidgetSourceType.specificNote,
        noteId: 'note_99',
        useCustomColors: true,
        headerColorValue: 0xFF1976D2,
        sheetColorValue: 0xFFFFF8E1,
        backgroundColorValue: 0xFFE0E0E0,
        fontSizeSp: 15.0,
        showNavArrows: false,
      );

      final updated = boot.settings.copyWith(widgetConfigs: {42: cfg});
      await repo.saveSettings(updated);

      final reloaded = await repo.loadSettings();
      final restored = reloaded.widgetConfigs[42]!;
      expect(restored.sourceType, HomeWidgetSourceType.specificNote);
      expect(restored.noteId, 'note_99');
      expect(restored.useCustomColors, isTrue);
      expect(restored.headerColorValue, 0xFF1976D2);
      expect(restored.fontSizeSp, 15.0);
      expect(restored.showNavArrows, isFalse);
    });
  });

  group('HomeWidgetSyncService', () {
    test('serializes planners, formatted sheets, notes, and per-widget configs cleanly', () async {
      final repo = PlannerRepository(InMemoryPlannerStorage());
      final boot = await repo.bootstrap();
      final plannerId = boot.planners.first.id;
      final now = DateTime(2026, 12, 16, 12, 0);

      final doc = SheetDocument(
        lines: [
          SheetLine(
            text: 'Chiamare cliente',
            listType: LineListType.unchecked,
            timeText: '09:30',
          ),
          SheetLine(
            text: 'Inviare fattura',
            listType: LineListType.checked,
          ),
        ],
      );
      await repo.saveSheet(
        DaySheet(
          id: '$plannerId::2026-12-16',
          plannerId: plannerId,
          dateKey: '2026-12-16',
          plainText: doc.toPlainText(),
          deltaJson: doc.toDeltaJson(),
          timeColumnLines: doc.toTimeColumnLines(),
          updatedAt: now,
        ),
      );
      await repo.saveNote(
        Note(
          id: 'n1',
          notebookId: 'nb_default',
          title: 'Promemoria rapido',
          plainText: 'Latte e caffè',
          createdAt: now,
          updatedAt: now,
        ),
      );
      await repo.saveSettings(
        boot.settings.copyWith(
          widgetConfigs: {
            0: const HomeWidgetConfig(
              appWidgetId: 0,
              sourceType: HomeWidgetSourceType.activePlanner,
              fontSizeSp: 14,
            ),
          },
        ),
      );

      final bridge = InMemoryHomeWidgetBridge(
        installed: const [
          InstalledHomeWidget(appWidgetId: 101, format: HomeWidgetFormat.week),
        ],
      );
      final service = HomeWidgetSyncService(repo, bridge);
      await service.syncNow();

      expect(bridge.syncCount, 1);
      expect(bridge.lastSnapshotJson, isNotNull);

      final parsed =
          jsonDecode(bridge.lastSnapshotJson!) as Map<String, dynamic>;
      final sheets = parsed['sheets'] as Map<String, dynamic>;
      expect(
        sheets['$plannerId::2026-12-16'],
        '09:30 ☐ Chiamare cliente\n☑ Inviare fattura',
      );
      final notes = parsed['notes'] as List<dynamic>;
      expect(notes.length, 1);
      expect((notes.first as Map)['title'], 'Promemoria rapido');
      final configs = parsed['widgetConfigs'] as Map<String, dynamic>;
      expect((configs['0'] as Map)['fontSizeSp'], 14.0);
    });
  });
}
