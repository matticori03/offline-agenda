import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/calendar/calendar_systems.dart';
import '../../../core/models/planner.dart';
import '../../planner/state/planner_providers.dart';
import '../services/productivity_service.dart';

/// Shows the Copy options bottom sheet and handles Undo within 60 seconds.
Future<void> showCopySheetsDialog({
  required BuildContext context,
  required WidgetRef ref,
  required Planner planner,
  required DateTime anchorDate,
}) async {
  final settings = ref.read(settingsProvider);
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
              'Copia',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
            ),
          ),
          if (planner.type == PlannerType.weekly) ...[
            ListTile(
              leading: const Icon(Icons.next_week_outlined),
              title: const Text('Copia settimana nella settimana successiva'),
              onTap: () => Navigator.pop(ctx, 'next_week'),
            ),
            ListTile(
              leading: const Icon(Icons.calendar_view_month),
              title: const Text('Copia nei mesi'),
              onTap: () => Navigator.pop(ctx, 'week_months'),
            ),
            ListTile(
              leading: const Icon(Icons.today_outlined),
              title: const Text('Copia un giorno (settimana o mesi)'),
              onTap: () => Navigator.pop(ctx, 'day_multi'),
            ),
            ListTile(
              leading: const Icon(Icons.date_range_outlined),
              title: const Text('Copia flessibile (scegli date specifiche)'),
              onTap: () => Navigator.pop(ctx, 'flexible'),
            ),
          ],
          ListTile(
            leading: const Icon(Icons.swap_horiz),
            title: const Text('Copia in un altro planner'),
            onTap: () => Navigator.pop(ctx, 'other_planner'),
          ),
        ],
      ),
    ),
  );

  if (mode == null || !context.mounted) return;

  final service = ref.read(productivityServiceProvider);

  void showUndoSnackBar(String message, UndoBatchSnapshot undo) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 10),
        content: Text(message),
        action: SnackBarAction(
          label: 'Annulla azione',
          onPressed: () async {
            final ok = await service.restoreBatch(undo);
            if (!ok && context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Tempo di annullamento (60s) scaduto.'),
                ),
              );
            }
          },
        ),
      ),
    );
  }

  switch (mode) {
    case 'next_week':
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Copia settimana nella settimana successiva'),
          content: const Text(
            'Questa azione sostituirà tutti i dati della settimana successiva con i dati della settimana corrente. Vuoi continuare?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Conferma'),
            ),
          ],
        ),
      );
      if (confirmed == true) {
        final res = await service.copyWeekToNextWeek(planner.id, weekStart);
        showUndoSnackBar('Copiato nella prossima settimana', res.undo);
      }

    case 'week_months':
      final months = await _pickMonths(context);
      if (months == null || months.isEmpty || !context.mounted) return;
      final res =
          await service.copyWeekToMonths(planner.id, weekStart, months);
      showUndoSnackBar(
        'Settimana copiata nei mesi selezionati (${res.affectedSheets} fogli)',
        res.undo,
      );

    case 'day_multi':
      final pickedDay = await _pickWeekDay(context, weekStart);
      if (pickedDay == null || !context.mounted) return;
      final targetScope = await showDialog<String>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: const Text('Tipo di copia'),
          children: [
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, 'same_week'),
              child: const Text('Copia nella settimana corrente'),
            ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, 'months'),
              child: const Text('Copia negli stessi giorni nei mesi'),
            ),
          ],
        ),
      );
      if (targetScope == 'same_week' && context.mounted) {
        final targets = await _pickMultipleDaysInWeek(context, weekStart);
        if (targets != null && targets.isNotEmpty) {
          final res = await service.copyDayToSpecificDates(
            planner.id,
            pickedDay,
            targets,
          );
          showUndoSnackBar('Giorno copiato nella settimana corrente', res.undo);
        }
      } else if (targetScope == 'months' && context.mounted) {
        final months = await _pickMonths(context);
        if (months != null && months.isNotEmpty) {
          final res = await service.copyDayToSameWeekdayInMonths(
            planner.id,
            pickedDay,
            months,
          );
          showUndoSnackBar('Giorno copiato nei mesi selezionati', res.undo);
        }
      }

    case 'flexible':
      final pickedDay = await _pickWeekDay(context, weekStart);
      if (pickedDay == null || !context.mounted) return;
      final dates = await _pickArbitraryDates(context, pickedDay);
      if (dates != null && dates.isNotEmpty) {
        final res =
            await service.copyDayToSpecificDates(planner.id, pickedDay, dates);
        showUndoSnackBar(
          'Copiato nei giorni selezionati (${res.affectedSheets})',
          res.undo,
        );
      }

    case 'other_planner':
      final planners = ref.read(plannersProvider);
      if (planners.length < 2) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Non hai un altro planner in cui copiare. Crea prima un nuovo planner.',
            ),
          ),
        );
        return;
      }
      final res = await showDialog<({int affectedSheets, UndoBatchSnapshot undo})>(
        context: context,
        builder: (_) => _CopyToAnotherPlannerDialog(
          sourcePlanner: planner,
          sourceWeekStart: weekStart,
          planners: planners,
          firstDayOfWeek: settings.firstDayOfWeek,
          service: service,
        ),
      );
      if (res != null) {
        showUndoSnackBar(
          'Copiato nel planner (${res.affectedSheets} giorni)',
          res.undo,
        );
      }
  }
}

Future<DateTime?> _pickWeekDay(BuildContext context, DateTime weekStart) async {
  return showDialog<DateTime>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: const Text('Seleziona il giorno che desideri copiare'),
      children: [
        for (var i = 0; i < 7; i++)
          SimpleDialogOption(
            onPressed: () =>
                Navigator.pop(ctx, weekStart.add(Duration(days: i))),
            child: Text(
              '${CalendarUtils.weekdayName(weekStart.add(Duration(days: i)).weekday)}, ${CalendarUtils.dateKey(weekStart.add(Duration(days: i)))}',
            ),
          ),
      ],
    ),
  );
}

Future<List<DateTime>?> _pickMultipleDaysInWeek(
  BuildContext context,
  DateTime weekStart,
) async {
  final selected = <DateTime>{};
  return showDialog<List<DateTime>>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('Scegli giorni nella settimana'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 7; i++)
                CheckboxListTile(
                  value: selected.contains(weekStart.add(Duration(days: i))),
                  title: Text(
                    CalendarUtils.weekdayName(
                      weekStart.add(Duration(days: i)).weekday,
                    ),
                  ),
                  onChanged: (v) => setState(() {
                    final d = weekStart.add(Duration(days: i));
                    if (v == true) {
                      selected.add(d);
                    } else {
                      selected.remove(d);
                    }
                  }),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: selected.isEmpty
                ? null
                : () => Navigator.pop(ctx, selected.toList()),
            child: const Text('Conferma'),
          ),
        ],
      ),
    ),
  );
}

Future<List<DateTime>?> _pickMonths(BuildContext context) async {
  final now = DateTime.now();
  final choices =
      List.generate(12, (i) => DateTime(now.year, now.month + i, 1));
  final selected = <int>{};
  return showDialog<List<DateTime>>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('Seleziona mesi'),
        content: SizedBox(
          width: 300,
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < choices.length; i++)
                FilterChip(
                  label: Text(
                    '${CalendarUtils.gregorianMonthsShortIt[choices[i].month - 1]} ${choices[i].year}',
                  ),
                  selected: selected.contains(i),
                  onSelected: (v) => setState(() {
                    if (v) {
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
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: selected.isEmpty
                ? null
                : () => Navigator.pop(
                      ctx,
                      [for (final i in selected) choices[i]],
                    ),
            child: const Text('Conferma'),
          ),
        ],
      ),
    ),
  );
}

Future<List<DateTime>?> _pickArbitraryDates(
  BuildContext context,
  DateTime initial,
) async {
  final dates = <DateTime>[];
  return showDialog<List<DateTime>>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('Copia flessibile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Scegli giorni specifici in qualsiasi mese:'),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Aggiungi data'),
              onPressed: () async {
                final picked = await showDatePicker(
                  context: ctx,
                  initialDate: initial,
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100),
                  locale: const Locale('it', 'IT'),
                );
                if (picked != null) {
                  final d = CalendarUtils.dateOnly(picked);
                  if (!dates.contains(d)) {
                    setState(() => dates.add(d));
                  }
                }
              },
            ),
            const SizedBox(height: 8),
            if (dates.isEmpty)
              const Text('Nessun giorno selezionato', style: TextStyle(fontSize: 12))
            else
              Wrap(
                spacing: 6,
                children: [
                  for (final d in dates)
                    InputChip(
                      label: Text(CalendarUtils.dateKey(d)),
                      onDeleted: () => setState(() => dates.remove(d)),
                    ),
                ],
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: dates.isEmpty ? null : () => Navigator.pop(ctx, dates),
            child: const Text('Copia'),
          ),
        ],
      ),
    ),
  );
}

class _CopyToAnotherPlannerDialog extends StatefulWidget {
  const _CopyToAnotherPlannerDialog({
    required this.sourcePlanner,
    required this.sourceWeekStart,
    required this.planners,
    required this.firstDayOfWeek,
    required this.service,
  });

  final Planner sourcePlanner;
  final DateTime sourceWeekStart;
  final List<Planner> planners;
  final int firstDayOfWeek;
  final ProductivityService service;

  @override
  State<_CopyToAnotherPlannerDialog> createState() =>
      _CopyToAnotherPlannerDialogState();
}

class _CopyToAnotherPlannerDialogState
    extends State<_CopyToAnotherPlannerDialog> {
  late Planner _targetPlanner;
  late DateTime _targetWeekStart;
  final Set<int> _selectedIndices = {0, 1, 2, 3, 4, 5, 6};
  bool _appendMode = true;
  bool _includeTimes = true;

  @override
  void initState() {
    super.initState();
    _targetPlanner = widget.planners.firstWhere(
      (p) => p.id != widget.sourcePlanner.id,
      orElse: () => widget.planners.first,
    );
    _targetWeekStart = widget.sourceWeekStart;
  }

  @override
  Widget build(BuildContext context) {
    final others =
        widget.planners.where((p) => p.id != widget.sourcePlanner.id).toList();

    return AlertDialog(
      title: const Text('Copia in un altro planner'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'I giorni di origine vuoti vengono saltati e non cancellano mai la destinazione.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<Planner>(
              initialValue: _targetPlanner,
              decoration: const InputDecoration(
                labelText: 'Planner di destinazione',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final p in others)
                  DropdownMenuItem(value: p, child: Text(p.name)),
              ],
              onChanged: (p) {
                if (p != null) setState(() => _targetPlanner = p);
              },
            ),
            if (_targetPlanner.type == PlannerType.weekly) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.date_range),
                label: Text(
                  'Settimana destinazione: ${CalendarUtils.dateKey(_targetWeekStart)}',
                ),
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _targetWeekStart,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                    locale: const Locale('it', 'IT'),
                  );
                  if (picked != null) {
                    setState(() {
                      _targetWeekStart = CalendarUtils.weekStartFor(
                        picked,
                        widget.firstDayOfWeek,
                      );
                    });
                  }
                },
              ),
            ],
            const SizedBox(height: 8),
            const Text('Giorni da copiare:', style: TextStyle(fontWeight: FontWeight.w600)),
            Wrap(
              spacing: 4,
              children: [
                for (var i = 0; i < 7; i++)
                  FilterChip(
                    label: Text(
                      CalendarUtils.weekdayName(
                        widget.sourceWeekStart.add(Duration(days: i)).weekday,
                        abbreviated: true,
                      ),
                    ),
                    selected: _selectedIndices.contains(i),
                    onSelected: (v) => setState(() {
                      if (v) {
                        _selectedIndices.add(i);
                      } else {
                        _selectedIndices.remove(i);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, label: Text('Aggiungi alla fine')),
                ButtonSegment(value: false, label: Text('Sostituisci')),
              ],
              selected: {_appendMode},
              onSelectionChanged: (v) => setState(() => _appendMode = v.first),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Includi orari'),
              value: _includeTimes,
              onChanged: (v) => setState(() => _includeTimes = v ?? true),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annulla'),
        ),
        FilledButton(
          onPressed: _selectedIndices.isEmpty
              ? null
              : () async {
                  final sorted = _selectedIndices.toList()..sort();
                  final srcKeys = [
                    for (final i in sorted)
                      widget.sourcePlanner.type == PlannerType.fixed
                          ? CalendarUtils.fixedWeekdayKey(
                              widget.sourceWeekStart
                                  .add(Duration(days: i))
                                  .weekday,
                            )
                          : CalendarUtils.dateKey(
                              widget.sourceWeekStart.add(Duration(days: i)),
                            ),
                  ];
                  final dstKeys = [
                    for (final i in sorted)
                      _targetPlanner.type == PlannerType.fixed
                          ? CalendarUtils.fixedWeekdayKey(
                              _targetWeekStart.add(Duration(days: i)).weekday,
                            )
                          : CalendarUtils.dateKey(
                              _targetWeekStart.add(Duration(days: i)),
                            ),
                  ];
                  final res = await widget.service.copyDaysToAnotherPlanner(
                    sourcePlannerId: widget.sourcePlanner.id,
                    sourceDateKeys: srcKeys,
                    targetPlannerId: _targetPlanner.id,
                    targetDateKeys: dstKeys,
                    appendMode: _appendMode,
                    includeTimes: _includeTimes,
                  );
                  if (context.mounted) Navigator.pop(context, res);
                },
          child: const Text('Copia'),
        ),
      ],
    );
  }
}
