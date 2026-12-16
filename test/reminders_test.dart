import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weekly_planner/core/models/reminder.dart';
import 'package:weekly_planner/core/models/rich_document.dart';
import 'package:weekly_planner/data/storage/planner_repository.dart';
import 'package:weekly_planner/features/planner/state/planner_providers.dart';
import 'package:weekly_planner/features/reminders/services/reminder_scheduler.dart';
import 'package:weekly_planner/features/reminders/state/reminders_providers.dart';

void main() {
  group('RecurrenceOption & Reminder models', () {
    test('computeNextOccurrence supports daily, weekly, monthly clamping, and custom intervals', () {
      final base = DateTime(2026, 1, 31, 9, 15);
      expect(RecurrenceOption.once.computeNextOccurrence(base), isNull);

      expect(
        RecurrenceOption.daily.computeNextOccurrence(base),
        DateTime(2026, 2, 1, 9, 15),
      );
      expect(
        RecurrenceOption.weekly.computeNextOccurrence(base),
        DateTime(2026, 2, 7, 9, 15),
      );
      // Jan 31 + 1 month -> Feb 28 (2026 is non-leap)
      expect(
        RecurrenceOption.monthly.computeNextOccurrence(base),
        DateTime(2026, 2, 28, 9, 15),
      );

      const every3Days = RecurrenceOption(
        id: 'c3d',
        unit: RecurrenceUnit.days,
        interval: 3,
      );
      expect(every3Days.labelIt, 'Ogni 3 giorni');
      expect(
        every3Days.computeNextOccurrence(base),
        DateTime(2026, 2, 3, 9, 15),
      );

      const every2Months = RecurrenceOption(
        id: 'c2m',
        unit: RecurrenceUnit.months,
        interval: 2,
      );
      expect(every2Months.labelIt, 'Ogni 2 mesi');
      expect(
        every2Months.computeNextOccurrence(base),
        DateTime(2026, 3, 31, 9, 15),
      );
    });

    test('Reminder serializes and deserializes cleanly through JSON', () {
      final now = DateTime(2026, 12, 16, 12, 0);
      final target = DateTime(2026, 12, 17, 7, 30);
      final reminder = Reminder(
        id: 'rem_1',
        notificationId: 4242,
        title: 'Sveglia palestra',
        body: 'Portare scarpe',
        scheduledAt: target,
        mode: ReminderMode.alarm,
        recurrence: const RecurrenceOption(
          id: 'c3d',
          unit: RecurrenceUnit.days,
          interval: 3,
        ),
        soundEnabled: true,
        vibrationEnabled: true,
        isEnabled: true,
        linkedPlannerId: 'p1',
        linkedDateKey: '2026-12-17',
        createdAt: now,
        updatedAt: now,
      );

      final restored = Reminder.fromJson(reminder.toJson());
      expect(restored.id, 'rem_1');
      expect(restored.notificationId, 4242);
      expect(restored.mode, ReminderMode.alarm);
      expect(restored.recurrence.labelIt, 'Ogni 3 giorni');
      expect(restored.linkedPlannerId, 'p1');
      expect(restored.linkedDateKey, '2026-12-17');
    });
  });

  group('RemindersNotifier & planner sheet linking', () {
    test('creates reminder in planner, skips next occurrence, and handles granular deletion', () async {
      final repo = PlannerRepository(InMemoryPlannerStorage());
      final boot = await repo.bootstrap();
      final scheduler = InMemoryReminderScheduler();
      final plannerId = boot.planners.first.id;

      final container = ProviderContainer(
        overrides: [
          repositoryProvider.overrideWithValue(repo),
          bootstrapDataProvider.overrideWithValue(
            BootstrapData(planners: boot.planners, settings: boot.settings),
          ),
          reminderSchedulerProvider.overrideWithValue(scheduler),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(remindersProvider.notifier);
      await notifier.ensureLoaded();

      final targetTime = DateTime(2026, 12, 18, 8, 30);
      final created = await notifier.createReminder(
        title: 'Dentista',
        body: 'Controllo annuale',
        scheduledAt: targetTime,
        mode: ReminderMode.alarm,
        recurrence: RecurrenceOption.daily,
        insertInPlanner: true,
        plannerId: plannerId,
      );

      expect(scheduler.scheduled[created.notificationId]?.title, 'Dentista');
      final sheetBefore = await repo.getOrCreateSheet(plannerId, '2026-12-18');
      final docBefore = SheetDocument.fromDeltaJson(
        sheetBefore.deltaJson,
        fallbackPlainText: sheetBefore.plainText,
      );
      expect(docBefore.lines.any((l) => l.text == 'Dentista' && l.timeText == '08:30' && l.reminderId == created.id), isTrue);

      // Skip next occurrence -> scheduledAt advances by 1 day and reschedules
      await notifier.deleteReminder(
        created.id,
        scope: ReminderDeleteScope.onlyNextOccurrence,
      );
      final afterSkip = container.read(remindersProvider).first;
      expect(afterSkip.scheduledAt, DateTime(2026, 12, 19, 8, 30));
      expect(
        scheduler.scheduled[created.notificationId]?.scheduledAt,
        DateTime(2026, 12, 19, 8, 30),
      );

      // Delete text and all alerts -> cancels OS alarm AND removes linked line from DaySheet
      await notifier.deleteReminder(
        created.id,
        scope: ReminderDeleteScope.textAndAllAlerts,
      );
      expect(container.read(remindersProvider), isEmpty);
      expect(scheduler.scheduled.containsKey(created.notificationId), isFalse);
      final sheetAfter = await repo.getOrCreateSheet(plannerId, '2026-12-18');
      expect(sheetAfter.plainText.contains('Dentista'), isFalse);

      // Separate reminder deleted with onlyThisAlert keeps planner text intact
      final second = await notifier.createReminder(
        title: 'Riunione',
        scheduledAt: DateTime(2026, 12, 20, 10, 0),
        mode: ReminderMode.notification,
        recurrence: RecurrenceOption.once,
        insertInPlanner: true,
        plannerId: plannerId,
      );
      await notifier.deleteReminder(
        second.id,
        scope: ReminderDeleteScope.onlyThisAlert,
      );
      expect(container.read(remindersProvider), isEmpty);
      final sheetKept = await repo.getOrCreateSheet(plannerId, '2026-12-20');
      expect(sheetKept.plainText.contains('Riunione'), isTrue);
    });
  });
}
