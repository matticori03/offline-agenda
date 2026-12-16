import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/models/reminder.dart';
import '../state/reminders_providers.dart';
import 'battery_guide_screen.dart';
import 'recurrence_options_screen.dart';
import 'reminder_editor_sheet.dart';

/// Dedicated management screen for all alarms and notification reminders.
class RemindersScreen extends ConsumerWidget {
  const RemindersScreen({super.key});

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Reminder reminder,
  ) async {
    final notifier = ref.read(remindersProvider.notifier);

    if (!reminder.isRecurring && !reminder.isLinkedToPlanner) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Elimina promemoria'),
          content: Text('Vuoi eliminare "${reminder.title}"?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annulla'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Elimina'),
            ),
          ],
        ),
      );
      if (confirm == true) {
        await notifier.deleteReminder(reminder.id);
      }
      return;
    }

    final scope = await showDialog<ReminderDeleteScope>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('Elimina "${reminder.title}"'),
        children: [
          SimpleDialogOption(
            onPressed: () =>
                Navigator.pop(ctx, ReminderDeleteScope.onlyThisAlert),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.notifications_off_outlined),
              title: Text(ReminderDeleteScope.onlyThisAlert.labelIt),
              subtitle: reminder.isLinkedToPlanner
                  ? const Text('Mantiene il testo nel foglio del planner')
                  : null,
            ),
          ),
          if (reminder.isRecurring)
            SimpleDialogOption(
              onPressed: () =>
                  Navigator.pop(ctx, ReminderDeleteScope.onlyNextOccurrence),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.skip_next_outlined),
                title: Text(ReminderDeleteScope.onlyNextOccurrence.labelIt),
                subtitle: const Text(
                  'Salta alla prossima ricorrenza programmata',
                ),
              ),
            ),
          if (reminder.isLinkedToPlanner)
            SimpleDialogOption(
              onPressed: () =>
                  Navigator.pop(ctx, ReminderDeleteScope.textAndAllAlerts),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.delete_forever, color: Colors.red),
                title: Text(ReminderDeleteScope.textAndAllAlerts.labelIt),
                subtitle: const Text(
                  'Rimuove anche la riga collegata dal planner',
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Annulla'),
              ),
            ),
          ),
        ],
      ),
    );

    if (scope != null) {
      await notifier.deleteReminder(reminder.id, scope: scope);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reminders = ref.watch(remindersProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Promemoria e sveglie'),
        actions: [
          IconButton(
            tooltip: 'Opzioni di ripetizione',
            icon: const Icon(Icons.repeat),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const RecurrenceOptionsScreen(),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Permessi sveglie e batteria',
            icon: const Icon(Icons.battery_saver_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const BatteryGuideScreen(),
              ),
            ),
          ),
        ],
      ),
      body: reminders.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Nessun promemoria o sveglia impostata.\nTocca + per crearne uno o seleziona del testo su un foglio.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
              itemCount: reminders.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, idx) {
                final r = reminders[idx];
                final dtStr = DateFormat('EEE d MMM, HH:mm', 'it_IT')
                    .format(r.scheduledAt);
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: r.mode == ReminderMode.alarm
                          ? theme.colorScheme.errorContainer
                          : theme.colorScheme.primaryContainer,
                      child: Icon(
                        r.mode == ReminderMode.alarm
                            ? Icons.alarm
                            : Icons.notifications_outlined,
                      ),
                    ),
                    title: Text(
                      r.title,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        decoration:
                            r.isEnabled ? null : TextDecoration.lineThrough,
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('$dtStr • ${r.mode.labelIt}'),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            Chip(
                              visualDensity: VisualDensity.compact,
                              label: Text(
                                r.recurrence.labelIt,
                                style: const TextStyle(fontSize: 11),
                              ),
                            ),
                            if (r.isLinkedToPlanner)
                              Chip(
                                visualDensity: VisualDensity.compact,
                                avatar: const Icon(Icons.event_note, size: 14),
                                label: Text(
                                  r.linkedDateKey ?? 'Planner',
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                    onTap: () => showReminderEditorSheet(
                      context: context,
                      ref: ref,
                      existing: r,
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Switch(
                          value: r.isEnabled,
                          onChanged: (_) => ref
                              .read(remindersProvider.notifier)
                              .toggleEnabled(r.id),
                        ),
                        IconButton(
                          tooltip: 'Elimina',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _confirmDelete(context, ref, r),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Nuovo promemoria',
        onPressed: () => showReminderEditorSheet(context: context, ref: ref),
        child: const Icon(Icons.add_alarm),
      ),
    );
  }
}
