import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/calendar/calendar_systems.dart';
import '../../../core/models/planner.dart';
import '../../../core/models/repeated_text_rule.dart';
import '../../../core/models/rich_document.dart';
import '../../planner/state/planner_providers.dart';
import '../services/productivity_service.dart';

/// Manage recurring texts across days (create, edit text, edit dates, reorder, delete).
class RepeatedTextScreen extends ConsumerWidget {
  const RepeatedTextScreen({super.key});

  Future<void> _openRuleEditor(
    BuildContext context,
    WidgetRef ref,
    Planner planner, {
    RepeatedTextRule? existing,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _RepeatedRuleEditorDialog(
        plannerId: planner.id,
        existing: existing,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final planner = ref.watch(activePlannerProvider);
    final allRules = ref.watch(repeatedRulesProvider);
    final rules = allRules.where((r) => r.plannerId == planner.id).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ripeti testo'),
        actions: [
          if (planner.type == PlannerType.weekly)
            IconButton(
              tooltip: 'Inserisci nuovo testo',
              icon: const Icon(Icons.add),
              onPressed: () => _openRuleEditor(context, ref, planner),
            ),
        ],
      ),
      body: planner.type == PlannerType.fixed
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Ripeti testo funziona nei planner settimanali. Passa a un planner settimanale per usarlo.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : rules.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Scrivi un testo una volta e viene inserito in ogni giorno che scegli. I giorni modificati manualmente vengono preservati.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : ReorderableListView.builder(
                  itemCount: rules.length,
                  onReorder: (oldIdx, newIdx) => ref
                      .read(repeatedRulesProvider.notifier)
                      .reorderRules(oldIdx, newIdx),
                  itemBuilder: (context, index) {
                    final rule = rules[index];
                    return ListTile(
                      key: ValueKey(rule.id),
                      leading: const Icon(Icons.drag_handle),
                      title: Text(
                        rule.timeText.isEmpty
                            ? rule.text
                            : '${rule.timeText} • ${rule.text}',
                      ),
                      subtitle: Text(
                        '${rule.scheduleType.labelIt} • ${rule.appliedDateKeys.length} giorni',
                      ),
                      trailing: PopupMenuButton<String>(
                        onSelected: (action) async {
                          if (action == 'edit_text') {
                            await _editRuleText(context, ref, rule);
                          } else if (action == 'edit_dates') {
                            await _openRuleEditor(
                              context,
                              ref,
                              planner,
                              existing: rule,
                            );
                          } else if (action == 'delete') {
                            await ref
                                .read(repeatedRulesProvider.notifier)
                                .deleteRule(rule.id);
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: 'edit_text',
                            child: Text('Modifica testo'),
                          ),
                          PopupMenuItem(
                            value: 'edit_dates',
                            child: Text('Modifica le date'),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text('Elimina da tutti i giorni'),
                          ),
                        ],
                      ),
                    );
                  },
                ),
      floatingActionButton: planner.type == PlannerType.weekly
          ? FloatingActionButton.extended(
              onPressed: () => _openRuleEditor(context, ref, planner),
              icon: const Icon(Icons.add),
              label: const Text('Inserisci nuovo testo'),
            )
          : null,
    );
  }

  Future<void> _editRuleText(
    BuildContext context,
    WidgetRef ref,
    RepeatedTextRule rule,
  ) async {
    final textCtrl = TextEditingController(text: rule.text);
    final timeCtrl = TextEditingController(text: rule.timeText);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Modifica testo ripetuto'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'La modifica verrà applicata a tutti i giorni in cui questo testo è stato inserito, mantenendo eventuali giorni modificati manualmente.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: textCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Testo',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: timeCtrl,
              decoration: const InputDecoration(
                labelText: 'Orario (opzionale)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Salva'),
          ),
        ],
      ),
    );
    if (ok == true && textCtrl.text.trim().isNotEmpty) {
      await ref.read(repeatedRulesProvider.notifier).updateRuleText(
            ruleId: rule.id,
            newText: textCtrl.text.trim(),
            newTimeText: timeCtrl.text.trim(),
          );
    }
  }
}

class _RepeatedRuleEditorDialog extends ConsumerStatefulWidget {
  const _RepeatedRuleEditorDialog({
    required this.plannerId,
    this.existing,
  });

  final String plannerId;
  final RepeatedTextRule? existing;

  @override
  ConsumerState<_RepeatedRuleEditorDialog> createState() =>
      _RepeatedRuleEditorDialogState();
}

class _RepeatedRuleEditorDialogState
    extends ConsumerState<_RepeatedRuleEditorDialog> {
  late final TextEditingController _textCtrl;
  late final TextEditingController _timeCtrl;
  late RepeatScheduleType _scheduleType;
  late LineListType _listType;
  late int _weekInterval;
  late Set<int> _weekdays;
  late Set<int> _daysOfMonth;
  late int _yearlyMonth;
  late int _yearlyDay;
  late DateTime _startDate;
  late DateTime _endDate;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final today = CalendarUtils.dateOnly(DateTime.now());
    _textCtrl = TextEditingController(text: e?.text ?? '');
    _timeCtrl = TextEditingController(text: e?.timeText ?? '');
    _scheduleType = e?.scheduleType ?? RepeatScheduleType.weekdaysEveryNWeeks;
    _listType = e?.listType ?? LineListType.unchecked;
    _weekInterval = e?.weekInterval ?? 1;
    _weekdays = Set<int>.from(e?.weekdays ?? {today.weekday});
    _daysOfMonth = Set<int>.from(e?.daysOfMonth ?? {today.day});
    _yearlyMonth = e?.yearlyMonth ?? today.month;
    _yearlyDay = e?.yearlyDay ?? today.day;
    _startDate = e?.startDate ?? today;
    _endDate = e?.endDate ?? today.add(const Duration(days: 90));
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    _timeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEditDates = widget.existing != null;
    return AlertDialog(
      title: Text(isEditDates ? 'Modifica le date' : 'Inserisci il testo da ripetere'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!isEditDates) ...[
              TextField(
                controller: _textCtrl,
                decoration: const InputDecoration(
                  labelText: 'Testo',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _timeCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Orario (opz.)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  DropdownButton<LineListType>(
                    value: _listType,
                    items: const [
                      DropdownMenuItem(
                        value: LineListType.unchecked,
                        child: Text('Casella'),
                      ),
                      DropdownMenuItem(
                        value: LineListType.none,
                        child: Text('Testo'),
                      ),
                      DropdownMenuItem(
                        value: LineListType.bullet,
                        child: Text('Elenco'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _listType = v);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 10),
            ],
            DropdownButtonFormField<RepeatScheduleType>(
              initialValue: _scheduleType,
              decoration: const InputDecoration(
                labelText: 'Frequenza',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final t in RepeatScheduleType.values)
                  DropdownMenuItem(value: t, child: Text(t.labelIt)),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _scheduleType = v);
              },
            ),
            const SizedBox(height: 10),
            if (_scheduleType == RepeatScheduleType.weekdaysEveryNWeeks) ...[
              Wrap(
                spacing: 4,
                children: [
                  for (var w = 1; w <= 7; w++)
                    FilterChip(
                      label: Text(
                        CalendarUtils.weekdayName(w, abbreviated: true),
                      ),
                      selected: _weekdays.contains(w),
                      onSelected: (sel) => setState(() {
                        if (sel) {
                          _weekdays.add(w);
                        } else {
                          _weekdays.remove(w);
                        }
                      }),
                    ),
                ],
              ),
              Row(
                children: [
                  const Text('Ripeti ogni'),
                  const SizedBox(width: 8),
                  DropdownButton<int>(
                    value: _weekInterval,
                    items: const [
                      DropdownMenuItem(value: 1, child: Text('Ogni settimana')),
                      DropdownMenuItem(value: 2, child: Text('Ogni 2 settimane')),
                      DropdownMenuItem(value: 3, child: Text('Ogni 3 settimane')),
                      DropdownMenuItem(value: 4, child: Text('Ogni 4 settimane')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _weekInterval = v);
                    },
                  ),
                ],
              ),
            ] else if (_scheduleType == RepeatScheduleType.daysOfMonth) ...[
              const Text(
                '31 = ultimo giorno del mese per i mesi più corti.',
                style: TextStyle(fontSize: 11.5),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (var d = 1; d <= 31; d++)
                    ChoiceChip(
                      label: Text('$d', style: const TextStyle(fontSize: 11)),
                      visualDensity: VisualDensity.compact,
                      selected: _daysOfMonth.contains(d),
                      onSelected: (sel) => setState(() {
                        if (sel) {
                          _daysOfMonth.add(d);
                        } else {
                          _daysOfMonth.remove(d);
                        }
                      }),
                    ),
                ],
              ),
            ] else if (_scheduleType == RepeatScheduleType.yearly) ...[
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _yearlyDay,
                      decoration: const InputDecoration(labelText: 'Giorno'),
                      items: [
                        for (var d = 1; d <= 31; d++)
                          DropdownMenuItem(value: d, child: Text('$d')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _yearlyDay = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _yearlyMonth,
                      decoration: const InputDecoration(labelText: 'Mese'),
                      items: [
                        for (var m = 1; m <= 12; m++)
                          DropdownMenuItem(
                            value: m,
                            child: Text(CalendarUtils.gregorianMonthsShortIt[m - 1]),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _yearlyMonth = v);
                      },
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: _startDate,
                        firstDate: DateTime(2000),
                        lastDate: DateTime(2100),
                        locale: const Locale('it', 'IT'),
                      );
                      if (d != null) setState(() => _startDate = d);
                    },
                    child: Text('Da: ${CalendarUtils.dateKey(_startDate)}'),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: _endDate,
                        firstDate: DateTime(2000),
                        lastDate: DateTime(2100),
                        locale: const Locale('it', 'IT'),
                      );
                      if (d != null) setState(() => _endDate = d);
                    },
                    child: Text('A: ${CalendarUtils.dateKey(_endDate)}'),
                  ),
                ),
              ],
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
          onPressed: () async {
            if (!isEditDates && _textCtrl.text.trim().isEmpty) return;
            final notifier = ref.read(repeatedRulesProvider.notifier);
            if (isEditDates) {
              await notifier.updateRuleDates(
                widget.existing!.copyWith(
                  scheduleType: _scheduleType,
                  weekInterval: _weekInterval,
                  weekdays: _weekdays,
                  daysOfMonth: _daysOfMonth,
                  yearlyMonth: _yearlyMonth,
                  yearlyDay: _yearlyDay,
                  startDate: _startDate,
                  endDate: _endDate,
                ),
              );
            } else {
              await notifier.createRule(
                RepeatedTextRule(
                  id: const Uuid().v4(),
                  plannerId: widget.plannerId,
                  text: _textCtrl.text.trim(),
                  timeText: _timeCtrl.text.trim(),
                  listType: _listType,
                  scheduleType: _scheduleType,
                  weekInterval: _weekInterval,
                  weekdays: _weekdays,
                  daysOfMonth: _daysOfMonth,
                  yearlyMonth: _yearlyMonth,
                  yearlyDay: _yearlyDay,
                  startDate: _startDate,
                  endDate: _endDate,
                  sortOrder: 0,
                  createdAt: DateTime.now(),
                ),
              );
            }
            if (context.mounted) Navigator.pop(context);
          },
          child: const Text('Conferma'),
        ),
      ],
    );
  }
}
