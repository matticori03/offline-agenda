import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../core/calendar/calendar_systems.dart';
import '../../../core/models/reminder.dart';
import '../../../core/models/rich_document.dart';
import '../../../data/storage/planner_repository.dart';
import '../../planner/state/planner_providers.dart';
import '../services/reminder_scheduler.dart';

/// Platform scheduler provider (override with [InMemoryReminderScheduler] in tests).
final reminderSchedulerProvider = Provider<ReminderPlatformScheduler>((ref) {
  return MethodChannelReminderScheduler();
});

/// Available recurrence options combining built-in presets and user custom intervals.
final allRecurrenceOptionsProvider = Provider<List<RecurrenceOption>>((ref) {
  final custom = ref.watch(
    settingsProvider.select((s) => s.customRecurrenceOptions),
  );
  return [...RecurrenceOption.builtInDefaults, ...custom];
});

/// Granular deletion options when removing a reminder.
enum ReminderDeleteScope {
  onlyThisAlert('Elimina solo questo avviso'),
  onlyNextOccurrence('Elimina solo il prossimo avviso'),
  textAndAllAlerts('Elimina testo e tutti i suoi avvisi');

  const ReminderDeleteScope(this.labelIt);
  final String labelIt;
}

/// Manages local reminders, planner-sheet linking, and OS alarm/notification schedules.
class RemindersNotifier extends StateNotifier<List<Reminder>> {
  RemindersNotifier(this._repository, this._scheduler, this._ref)
      : super(const []) {
    _loadFuture = _load();
  }

  final PlannerRepository _repository;
  final ReminderPlatformScheduler _scheduler;
  final Ref _ref;
  static const Uuid _uuid = Uuid();
  bool _hasLocalMutation = false;
  late final Future<void> _loadFuture;

  Future<void> ensureLoaded() => _loadFuture;

  Future<void> _load() async {
    final loaded = await _repository.loadReminders();
    if (!_hasLocalMutation && mounted) {
      state = loaded;
    }
  }

  int _nextNotificationId() {
    final used = state.map((r) => r.notificationId).toSet();
    var candidate = DateTime.now().millisecondsSinceEpoch & 0x3FFFFFFF;
    if (candidate <= 0) candidate = 1;
    while (used.contains(candidate)) {
      candidate++;
    }
    return candidate;
  }

  Future<Reminder> createReminder({
    required String title,
    String body = '',
    required DateTime scheduledAt,
    required ReminderMode mode,
    required RecurrenceOption recurrence,
    bool soundEnabled = true,
    bool vibrationEnabled = true,
    bool insertInPlanner = false,
    String? plannerId,
    String? dateKey,
  }) async {
    await ensureLoaded();
    _hasLocalMutation = true;

    final now = DateTime.now();
    final reminderId = _uuid.v4();
    final resolvedDateKey = (plannerId != null)
        ? (dateKey ?? CalendarUtils.dateKey(scheduledAt))
        : null;

    final created = Reminder(
      id: reminderId,
      notificationId: _nextNotificationId(),
      title: title.trim(),
      body: body.trim(),
      scheduledAt: scheduledAt,
      mode: mode,
      recurrence: recurrence,
      soundEnabled: soundEnabled,
      vibrationEnabled: vibrationEnabled,
      isEnabled: true,
      linkedPlannerId: insertInPlanner || dateKey != null ? plannerId : null,
      linkedDateKey: insertInPlanner || dateKey != null ? resolvedDateKey : null,
      createdAt: now,
      updatedAt: now,
    );

    if (insertInPlanner && plannerId != null && resolvedDateKey != null) {
      await _appendLineToSheet(
        SheetKey(plannerId: plannerId, dateKey: resolvedDateKey),
        created,
      );
    }

    final next = [...state, created]
      ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    state = next;
    await _repository.saveReminder(created);
    await _scheduler.schedule(created);
    return created;
  }

  Future<void> updateReminder(Reminder updated) async {
    await ensureLoaded();
    _hasLocalMutation = true;
    final stamped = updated.copyWith(updatedAt: DateTime.now());
    final next = [
      for (final r in state)
        if (r.id == stamped.id) stamped else r,
    ]..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    state = next;
    await _repository.saveReminder(stamped);

    if (stamped.isEnabled) {
      await _scheduler.schedule(stamped);
    } else {
      await _scheduler.cancel(stamped.notificationId);
    }
  }

  Future<void> toggleEnabled(String id) async {
    await ensureLoaded();
    final current = state.where((r) => r.id == id).firstOrNull;
    if (current == null) return;
    await updateReminder(current.copyWith(isEnabled: !current.isEnabled));
  }

  Future<void> deleteReminder(
    String id, {
    ReminderDeleteScope scope = ReminderDeleteScope.onlyThisAlert,
  }) async {
    await ensureLoaded();
    final current = state.where((r) => r.id == id).firstOrNull;
    if (current == null) return;
    _hasLocalMutation = true;

    if (scope == ReminderDeleteScope.onlyNextOccurrence &&
        current.isRecurring) {
      final nextDate = current.nextOccurrenceAfter(current.scheduledAt);
      if (nextDate != null) {
        await updateReminder(
          current.copyWith(scheduledAt: nextDate, isEnabled: true),
        );
        return;
      }
    }

    if (scope == ReminderDeleteScope.textAndAllAlerts &&
        current.linkedPlannerId != null &&
        current.linkedDateKey != null) {
      await _removeLinkedLinesFromSheet(
        SheetKey(
          plannerId: current.linkedPlannerId!,
          dateKey: current.linkedDateKey!,
        ),
        current.id,
      );
    }

    await _scheduler.cancel(current.notificationId);
    state = state.where((r) => r.id != id).toList();
    await _repository.deleteReminder(id);
  }

  Future<void> _appendLineToSheet(SheetKey key, Reminder reminder) async {
    final existingSheet =
        await _repository.getOrCreateSheet(key.plannerId, key.dateKey);
    final doc = SheetDocument.fromDeltaJson(
      existingSheet.deltaJson,
      fallbackPlainText: existingSheet.plainText,
      fallbackTimes: existingSheet.timeColumnLines,
    );

    final timeStr = DateFormat('HH:mm').format(reminder.scheduledAt);
    final newLine = SheetLine(
      text: reminder.title,
      timeText: timeStr,
      reminderId: reminder.id,
    );

    final isSingleEmpty = doc.lines.length == 1 &&
        doc.lines.first.text.trim().isEmpty &&
        !doc.lines.first.isEmbed &&
        doc.lines.first.timeText.trim().isEmpty;

    final nextDoc = isSingleEmpty
        ? SheetDocument(lines: [newLine])
        : SheetDocument(lines: [...doc.lines, newLine]);

    await _repository.saveSheet(
      existingSheet.copyWith(
        plainText: nextDoc.toPlainText(),
        deltaJson: nextDoc.toDeltaJson(),
        timeColumnLines: nextDoc.toTimeColumnLines(),
        updatedAt: DateTime.now(),
      ),
    );
    if (_ref.exists(daySheetProvider(key))) {
      await _ref
          .read(daySheetProvider(key).notifier)
          .updateDocument(nextDoc, recordHistory: true);
    }
  }

  Future<void> _removeLinkedLinesFromSheet(
    SheetKey key,
    String reminderId,
  ) async {
    final existingSheet =
        await _repository.getOrCreateSheet(key.plannerId, key.dateKey);
    final doc = SheetDocument.fromDeltaJson(
      existingSheet.deltaJson,
      fallbackPlainText: existingSheet.plainText,
      fallbackTimes: existingSheet.timeColumnLines,
    );
    final filtered =
        doc.lines.where((l) => l.reminderId != reminderId).toList();
    if (filtered.length == doc.lines.length) return;

    final nextDoc = SheetDocument(
      lines: filtered.isEmpty ? [SheetLine()] : filtered,
    );
    await _repository.saveSheet(
      existingSheet.copyWith(
        plainText: nextDoc.toPlainText(),
        deltaJson: nextDoc.toDeltaJson(),
        timeColumnLines: nextDoc.toTimeColumnLines(),
        updatedAt: DateTime.now(),
      ),
    );
    if (_ref.exists(daySheetProvider(key))) {
      await _ref
          .read(daySheetProvider(key).notifier)
          .updateDocument(nextDoc, recordHistory: true);
    }
  }
}

final remindersProvider =
    StateNotifierProvider<RemindersNotifier, List<Reminder>>((ref) {
  final repo = ref.watch(repositoryProvider);
  final scheduler = ref.watch(reminderSchedulerProvider);
  return RemindersNotifier(repo, scheduler, ref);
});
