import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/calendar/calendar_systems.dart';
import '../../../core/models/planner.dart';
import '../../planner/state/planner_providers.dart';
import '../services/productivity_service.dart';

/// Bulk clear dialog: current week days, weekdays across months, or entire months.
Future<void> showBulkClearDialog({
  required BuildContext context,
  required WidgetRef ref,
  required Planner planner,
  required DateTime anchorDate,
}) async {
  final settings = ref.read(settingsProvider);
  final service = ref.read(productivityServiceProvider);
  final weekStart =
      CalendarUtils.weekStartFor(anchorDate, settings.firstDayOfWeek);

  final mode = await showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ListTile(
            title: Text(
              'Cancella',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
            ),
            subtitle: Text(
              'Cancella tutto ciò che è scritto sui fogli, orari compresi.',
            ),
          ),
          ListTile(
            leading: const Icon(Icons.view_week_outlined),
            title: const Text('Giorni della settimana visualizzata'),
            onTap: () => Navigator.pop(ctx, 'week_days'),
          ),
          if (planner.type == PlannerType.weekly) ...[
            ListTile(
              leading: const Icon(Icons.event_repeat_outlined),
              title: const Text('Elimina i giorni della settimana dai mesi'),
              onTap: () => Navigator.pop(ctx, 'weekdays_months'),
            ),
            ListTile(
              leading: const Icon(Icons.calendar_view_month),
              title: const Text('Seleziona i mesi che desideri eliminare'),
              onTap: () => Navigator.pop(ctx, 'months'),
            ),
          ],
        ],
      ),
    ),
  );

  if (mode == null || !context.mounted) return;

  final keysToClear = <String>[];

  if (mode == 'week_days') {
    final selected = <int>{};
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Cancella giorni della settimana'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 7; i++)
                  CheckboxListTile(
                    value: selected.contains(i),
                    title: Text(
                      CalendarUtils.weekdayName(
                        weekStart.add(Duration(days: i)).weekday,
                      ),
                    ),
                    onChanged: (v) => setState(() {
                      if (v == true) {
                        selected.add(i);
                      } else {
                        selected.remove(i);
                      }
                    }),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed:
                  selected.isEmpty ? null : () => Navigator.pop(ctx, true),
              child: const Text('Cancella'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      for (final i in selected) {
        final d = weekStart.add(Duration(days: i));
        keysToClear.add(
          planner.type == PlannerType.fixed
              ? CalendarUtils.fixedWeekdayKey(d.weekday)
              : CalendarUtils.dateKey(d),
        );
      }
    }
  } else if (mode == 'weekdays_months') {
    final weekdays = <int>{};
    final now = DateTime.now();
    final monthChoices =
        List.generate(12, (i) => DateTime(now.year, now.month + i, 1));
    final selectedMonths = <int>{};

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Elimina i giorni della settimana dai mesi'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Giorni della settimana:'),
                Wrap(
                  spacing: 4,
                  children: [
                    for (var w = 1; w <= 7; w++)
                      FilterChip(
                        label: Text(
                          CalendarUtils.weekdayName(w, abbreviated: true),
                        ),
                        selected: weekdays.contains(w),
                        onSelected: (v) => setState(() {
                          if (v) {
                            weekdays.add(w);
                          } else {
                            weekdays.remove(w);
                          }
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text('Mesi:'),
                Wrap(
                  spacing: 4,
                  children: [
                    for (var i = 0; i < monthChoices.length; i++)
                      FilterChip(
                        label: Text(
                          '${CalendarUtils.gregorianMonthsShortIt[monthChoices[i].month - 1]} ${monthChoices[i].year}',
                        ),
                        selected: selectedMonths.contains(i),
                        onSelected: (v) => setState(() {
                          if (v) {
                            selectedMonths.add(i);
                          } else {
                            selectedMonths.remove(i);
                          }
                        }),
                      ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed: weekdays.isEmpty || selectedMonths.isEmpty
                  ? null
                  : () => Navigator.pop(ctx, true),
              child: const Text('Cancella'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      for (final mIdx in selectedMonths) {
        final m = monthChoices[mIdx];
        final daysInMonth = DateTime(m.year, m.month + 1, 0).day;
        for (var d = 1; d <= daysInMonth; d++) {
          final dt = DateTime(m.year, m.month, d);
          if (weekdays.contains(dt.weekday)) {
            keysToClear.add(CalendarUtils.dateKey(dt));
          }
        }
      }
    }
  } else if (mode == 'months') {
    final now = DateTime.now();
    final monthChoices =
        List.generate(12, (i) => DateTime(now.year, now.month + i, 1));
    final selectedMonths = <int>{};

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Seleziona i mesi che desideri eliminare'),
          content: Wrap(
            spacing: 6,
            children: [
              for (var i = 0; i < monthChoices.length; i++)
                FilterChip(
                  label: Text(
                    '${CalendarUtils.gregorianMonthsShortIt[monthChoices[i].month - 1]} ${monthChoices[i].year}',
                  ),
                  selected: selectedMonths.contains(i),
                  onSelected: (v) => setState(() {
                    if (v) {
                      selectedMonths.add(i);
                    } else {
                      selectedMonths.remove(i);
                    }
                  }),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed:
                  selectedMonths.isEmpty ? null : () => Navigator.pop(ctx, true),
              child: const Text('Cancella'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      for (final mIdx in selectedMonths) {
        final m = monthChoices[mIdx];
        final daysInMonth = DateTime(m.year, m.month + 1, 0).day;
        for (var d = 1; d <= daysInMonth; d++) {
          keysToClear.add(CalendarUtils.dateKey(DateTime(m.year, m.month, d)));
        }
      }
    }
  }

  if (keysToClear.isEmpty || !context.mounted) return;

  final res = await service.clearSheets(planner.id, keysToClear);
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 10),
        content: Text('Cancellati ${res.clearedCount} fogli'),
        action: res.clearedCount > 0
            ? SnackBarAction(
                label: 'Annulla azione',
                onPressed: () => service.restoreBatch(res.undo),
              )
            : null,
      ),
    );
  }
}
