import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/calendar/calendar_systems.dart';
import '../../../core/models/planner.dart';
import '../../planner/state/planner_providers.dart';
import '../services/productivity_service.dart';

/// Dialog for moving unchecked tasks (and their times) from one day to another.
Future<void> showMoveUnfinishedDialog({
  required BuildContext context,
  required WidgetRef ref,
  required Planner planner,
  required DateTime anchorDate,
}) async {
  final settings = ref.read(settingsProvider);
  final service = ref.read(productivityServiceProvider);
  final weekStart =
      CalendarUtils.weekStartFor(anchorDate, settings.firstDayOfWeek);

  final days = List.generate(7, (i) {
    final d = weekStart.add(Duration(days: i));
    final key = planner.type == PlannerType.fixed
        ? CalendarUtils.fixedWeekdayKey(d.weekday)
        : CalendarUtils.dateKey(d);
    return (date: d, dateKey: key);
  });

  final counts = <String, int>{};
  for (final item in days) {
    counts[item.dateKey] = await service.countUnfinishedTasks(
      SheetKey(plannerId: planner.id, dateKey: item.dateKey),
    );
  }

  if (!context.mounted) return;

  final source = await showDialog<({DateTime date, String dateKey})>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: const Text('Sposta le attività non completate'),
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 24, vertical: 4),
          child: Text(
            'Scegli il giorno da cui spostare le attività non completate:',
            style: TextStyle(fontSize: 12.5),
          ),
        ),
        for (final item in days)
          SimpleDialogOption(
            onPressed: (counts[item.dateKey] ?? 0) == 0
                ? null
                : () => Navigator.pop(ctx, item),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    planner.type == PlannerType.fixed
                        ? CalendarUtils.weekdayName(item.date.weekday)
                        : '${CalendarUtils.weekdayName(item.date.weekday)}, ${item.dateKey}',
                  ),
                ),
                Text(
                  (counts[item.dateKey] ?? 0) == 0
                      ? '0'
                      : '${counts[item.dateKey]} da completare',
                  style: TextStyle(
                    fontSize: 12,
                    color: (counts[item.dateKey] ?? 0) == 0
                        ? Theme.of(ctx).disabledColor
                        : Theme.of(ctx).colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );

  if (source == null || !context.mounted) return;

  final nextDay = source.date.add(const Duration(days: 1));
  final choice = await showDialog<DateTime>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(
        'Scegli il giorno che riceverà le attività di ${CalendarUtils.weekdayName(source.date.weekday)}',
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.arrow_forward),
            title: const Text('Giorno successivo'),
            subtitle: Text(
              planner.type == PlannerType.fixed
                  ? CalendarUtils.weekdayName(nextDay.weekday)
                  : CalendarUtils.dateKey(nextDay),
            ),
            onTap: () => Navigator.pop(ctx, nextDay),
          ),
          if (planner.type == PlannerType.weekly)
            ListTile(
              leading: const Icon(Icons.calendar_today),
              title: const Text('Scegli la data'),
              onTap: () async {
                final picked = await showDatePicker(
                  context: ctx,
                  initialDate: nextDay,
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100),
                  locale: const Locale('it', 'IT'),
                );
                if (picked != null && ctx.mounted) Navigator.pop(ctx, picked);
              },
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Annulla'),
        ),
      ],
    ),
  );

  if (choice == null || !context.mounted) return;

  final destKeyStr = planner.type == PlannerType.fixed
      ? CalendarUtils.fixedWeekdayKey(choice.weekday)
      : CalendarUtils.dateKey(choice);

  final res = await service.moveUnfinishedTasks(
    fromKey: SheetKey(plannerId: planner.id, dateKey: source.dateKey),
    toKey: SheetKey(plannerId: planner.id, dateKey: destKeyStr),
  );

  if (context.mounted) {
    final destLabel = planner.type == PlannerType.fixed
        ? CalendarUtils.weekdayName(choice.weekday)
        : CalendarUtils.dateKey(choice);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 10),
        content: Text('${res.movedCount} attività spostate a $destLabel'),
        action: res.movedCount > 0
            ? SnackBarAction(
                label: 'Annulla azione',
                onPressed: () => service.restoreBatch(res.undo),
              )
            : null,
      ),
    );
  }
}
