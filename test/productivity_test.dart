import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weekly_planner/core/models/attachment.dart';
import 'package:weekly_planner/core/models/handwriting.dart';
import 'package:weekly_planner/core/models/planner.dart';
import 'package:weekly_planner/core/models/repeated_text_rule.dart';
import 'package:weekly_planner/core/models/rich_document.dart';
import 'package:weekly_planner/data/storage/planner_repository.dart';
import 'package:weekly_planner/features/planner/state/planner_providers.dart';
import 'package:weekly_planner/features/productivity/services/productivity_service.dart';

void main() {
  group('RepeatedTextRule date expansion', () {
    test('expands daily, every-2-weeks weekdays, days-of-month (31 clamped), and yearly', () {
      final daily = RepeatedTextRule(
        id: 'r1',
        plannerId: 'p1',
        text: 'Acqua',
        scheduleType: RepeatScheduleType.daily,
        startDate: DateTime(2026, 12, 1),
        endDate: DateTime(2026, 12, 3),
        sortOrder: 0,
        createdAt: DateTime(2026, 12, 1),
      );
      expect(
        daily.computeTargetDateKeys(),
        ['2026-12-01', '2026-12-02', '2026-12-03'],
      );

      final biweeklyMon = RepeatedTextRule(
        id: 'r2',
        plannerId: 'p1',
        text: 'Riunione',
        scheduleType: RepeatScheduleType.weekdaysEveryNWeeks,
        weekInterval: 2,
        weekdays: const {DateTime.monday},
        startDate: DateTime(2026, 12, 7), // Monday
        endDate: DateTime(2026, 12, 28),
        sortOrder: 0,
        createdAt: DateTime(2026, 12, 1),
      );
      expect(
        biweeklyMon.computeTargetDateKeys(),
        ['2026-12-07', '2026-12-21'],
      );

      final monthly31 = RepeatedTextRule(
        id: 'r3',
        plannerId: 'p1',
        text: 'Affitto',
        scheduleType: RepeatScheduleType.daysOfMonth,
        daysOfMonth: const {31},
        startDate: DateTime(2026, 1, 1),
        endDate: DateTime(2026, 4, 30),
        sortOrder: 0,
        createdAt: DateTime(2026, 1, 1),
      );
      expect(
        monthly31.computeTargetDateKeys(),
        ['2026-01-31', '2026-02-28', '2026-03-31', '2026-04-30'],
      );

      final yearly = RepeatedTextRule(
        id: 'r4',
        plannerId: 'p1',
        text: 'Compleanno',
        scheduleType: RepeatScheduleType.yearly,
        yearlyMonth: 2,
        yearlyDay: 29,
        startDate: DateTime(2024, 1, 1),
        endDate: DateTime(2026, 12, 31),
        sortOrder: 0,
        createdAt: DateTime(2024, 1, 1),
      );
      expect(
        yearly.computeTargetDateKeys(),
        ['2024-02-29', '2025-02-28', '2026-02-28'],
      );
    });
  });

  group('ProductivityService & RepeatedRulesNotifier', () {
    late PlannerRepository repo;
    late ProviderContainer container;
    late String plannerId;

    setUp(() async {
      repo = PlannerRepository(InMemoryPlannerStorage());
      final boot = await repo.bootstrap();
      plannerId = boot.planners.first.id;
      container = ProviderContainer(
        overrides: [
          repositoryProvider.overrideWithValue(repo),
          bootstrapDataProvider.overrideWithValue(
            BootstrapData(planners: boot.planners, settings: boot.settings),
          ),
        ],
      );
    });

    tearDown(() {
      container.dispose();
    });

    test('moveUnfinishedTasks moves unchecked tasks with times and restores on Undo', () async {
      final fromKey = SheetKey(plannerId: plannerId, dateKey: '2026-12-16');
      final toKey = SheetKey(plannerId: plannerId, dateKey: '2026-12-17');

      await container.read(daySheetProvider(fromKey).notifier).updateDocument(
            SheetDocument(
              lines: [
                SheetLine(
                  text: 'Completata',
                  listType: LineListType.checked,
                  timeText: '08:00',
                ),
                SheetLine(
                  text: 'Da fare',
                  listType: LineListType.unchecked,
                  timeText: '10:30',
                ),
              ],
            ),
          );

      final service = container.read(productivityServiceProvider);
      final res = await service.moveUnfinishedTasks(
        fromKey: fromKey,
        toKey: toKey,
      );
      expect(res.movedCount, 1);

      final fromDoc = await container
          .read(daySheetProvider(fromKey).notifier)
          .ensureLoaded();
      final toDoc = await container
          .read(daySheetProvider(toKey).notifier)
          .ensureLoaded();
      expect(fromDoc.lines.length, 1);
      expect(fromDoc.lines.first.text, 'Completata');
      expect(toDoc.lines.length, 1);
      expect(toDoc.lines.first.text, 'Da fare');
      expect(toDoc.lines.first.timeText, '10:30');

      final restored = await service.restoreBatch(res.undo);
      expect(restored, isTrue);
      expect(
        container
            .read(daySheetProvider(fromKey).notifier)
            .currentDocument
            .lines
            .length,
        2,
      );
      expect(
        container
            .read(daySheetProvider(toKey).notifier)
            .currentDocument
            .lines
            .first
            .text,
        '',
      );
    });

    test('copyDaysToAnotherPlanner skips empty source days and supports append vs replace', () async {
      await container
          .read(plannersProvider.notifier)
          .createPlanner(name: 'Lavoro', type: PlannerType.weekly);
      final planners = container.read(plannersProvider);
      final targetId = planners.firstWhere((p) => p.name == 'Lavoro').id;

      final srcDay1 = SheetKey(plannerId: plannerId, dateKey: '2026-12-14');
      final dstDay1 = SheetKey(plannerId: targetId, dateKey: '2026-12-14');
      final dstDay2 = SheetKey(plannerId: targetId, dateKey: '2026-12-15');

      await container.read(daySheetProvider(srcDay1).notifier).updateDocument(
            SheetDocument(
              lines: [SheetLine(text: 'Nota origine', timeText: '09:00')],
            ),
          );
      await container.read(daySheetProvider(dstDay1).notifier).updateDocument(
            SheetDocument(lines: [SheetLine(text: 'Esistente 1')]),
          );
      await container.read(daySheetProvider(dstDay2).notifier).updateDocument(
            SheetDocument(lines: [SheetLine(text: 'Esistente 2')]),
          );

      final service = container.read(productivityServiceProvider);
      final res = await service.copyDaysToAnotherPlanner(
        sourcePlannerId: plannerId,
        sourceDateKeys: const ['2026-12-14', '2026-12-15'], // 15 is empty!
        targetPlannerId: targetId,
        targetDateKeys: const ['2026-12-14', '2026-12-15'],
        appendMode: true,
        includeTimes: false,
      );
      expect(res.affectedSheets, 1);

      final d1 = await container
          .read(daySheetProvider(dstDay1).notifier)
          .ensureLoaded();
      final d2 = await container
          .read(daySheetProvider(dstDay2).notifier)
          .ensureLoaded();
      expect(d1.lines.map((l) => l.text).toList(), ['Esistente 1', 'Nota origine']);
      expect(d1.lines.last.timeText, ''); // includeTimes was false
      expect(d2.lines.first.text, 'Esistente 2'); // not erased by empty source
    });

    test('RepeatedRulesNotifier preserves manually edited days on text update', () async {
      final notifier = container.read(repeatedRulesProvider.notifier);
      final rule = RepeatedTextRule(
        id: 'rule-1',
        plannerId: plannerId,
        text: 'Palestra',
        scheduleType: RepeatScheduleType.daily,
        startDate: DateTime(2026, 12, 16),
        endDate: DateTime(2026, 12, 17),
        sortOrder: 0,
        createdAt: DateTime(2026, 12, 16),
      );
      await notifier.createRule(rule);

      // User manually edits Dec 17
      final dec17 = SheetKey(plannerId: plannerId, dateKey: '2026-12-17');
      final doc17 = await container
          .read(daySheetProvider(dec17).notifier)
          .ensureLoaded();
      await container.read(daySheetProvider(dec17).notifier).updateDocument(
            doc17.updateLine(
              0,
              (l) => l.copyWith(text: 'Palestra + piscina'),
            ),
          );

      await notifier.updateRuleText(ruleId: 'rule-1', newText: 'Corsa');

      final dec16 = SheetKey(plannerId: plannerId, dateKey: '2026-12-16');
      final doc16 = await container
          .read(daySheetProvider(dec16).notifier)
          .ensureLoaded();
      final updatedDoc17 = await container
          .read(daySheetProvider(dec17).notifier)
          .ensureLoaded();
      expect(doc16.lines.first.text, 'Corsa');
      expect(updatedDoc17.lines.first.text, 'Palestra + piscina');
    });

    test('searchAll matches sheet text, handwriting recognizedText, and attachment displayName', () async {
      final key = SheetKey(plannerId: plannerId, dateKey: '2026-12-16');
      await repo.saveHandwritingBlock(
        HandwritingStrokeBlock(
          id: 'hw-search',
          strokes: const [],
          recognizedText: 'Appuntamento oculista',
          createdAt: DateTime(2026, 12, 16),
        ),
      );
      await container.read(attachmentsProvider.notifier).addAttachment(
            Attachment(
              id: 'att-search',
              type: AttachmentType.image,
              displayName: 'Referto_oculista.jpg',
              localPath: '/tmp/ref.jpg',
              mimeType: 'image/jpeg',
              sizeBytes: 100,
              linkedSheetIds: ['$plannerId::2026-12-16'],
              createdAt: DateTime(2026, 12, 16),
            ),
          );
      await container.read(daySheetProvider(key).notifier).updateDocument(
            SheetDocument(
              lines: [
                SheetLine(text: 'Controllo oculista alle 15'),
                SheetLine(handwritingBlockId: 'hw-search'),
                SheetLine(attachmentId: 'att-search'),
              ],
            ),
          );

      final results = await container
          .read(productivityServiceProvider)
          .searchAll(query: 'oculista');
      expect(results.length, 3);
      expect(
        results.map((r) => r.matchSource).toSet(),
        {
          SearchMatchSource.text,
          SearchMatchSource.handwriting,
          SearchMatchSource.attachment,
        },
      );
    });
  });
}
