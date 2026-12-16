import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/calendar/calendar_systems.dart';
import '../../../core/models/planner.dart';
import '../../../core/time/time_slot_generator.dart';
import '../../planner/state/planner_providers.dart';

/// Configure time column format, line sync, and auto-fill time slots across days/months.
class TimeColumnSettingsScreen extends ConsumerStatefulWidget {
  const TimeColumnSettingsScreen({super.key});

  @override
  ConsumerState<TimeColumnSettingsScreen> createState() =>
      _TimeColumnSettingsScreenState();
}

class _TimeColumnSettingsScreenState
    extends ConsumerState<TimeColumnSettingsScreen> {
  TimeOfDay _start = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay _end = const TimeOfDay(hour: 20, minute: 0);
  int _intervalMinutes = 60;
  final Set<int> _selectedWeekdays = {1, 2, 3, 4, 5, 6, 7};
  final Set<int> _selectedMonthIndices = {0};

  late final List<DateTime> _monthChoices = List.generate(6, (i) {
    final now = DateTime.now();
    return DateTime(now.year, now.month + i, 1);
  });

  Future<void> _pickCustomInterval() async {
    final ctrl = TextEditingController(text: '$_intervalMinutes');
    final val = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Intervallo tra gli orari'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Inserisci il nuovo valore in minuti',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () {
              final parsed = int.tryParse(ctrl.text.trim());
              if (parsed != null && parsed >= 1) {
                Navigator.pop(ctx, parsed);
              }
            },
            child: const Text('Conferma'),
          ),
        ],
      ),
    );
    if (val != null) {
      setState(() => _intervalMinutes = val);
      await ref
          .read(settingsProvider.notifier)
          .update((s) => s.copyWith(defaultTimeIntervalMinutes: val));
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final activePlanner = ref.watch(activePlannerProvider);
    final notifier = ref.read(settingsProvider.notifier);

    final config = TimeSlotConfig(
      startHour: _start.hour,
      startMinute: _start.minute,
      endHour: _end.hour,
      endMinute: _end.minute,
      intervalMinutes: _intervalMinutes,
      use24HourFormat: settings.use24HourFormat,
    );
    final validationError = config.validate();
    final previewSlots = TimeSlotGenerator.generateSlots(config);

    return Scaffold(
      appBar: AppBar(title: const Text("Configura il campo dell'ora")),
      body: ListView(
        children: [
          SwitchListTile(
            title: const Text('Attiva campo ora'),
            subtitle: const Text(
              'Attiva un campo nei fogli per inserire le ore',
            ),
            value: settings.showTimeColumn,
            onChanged: (v) =>
                notifier.update((s) => s.copyWith(showTimeColumn: v)),
          ),
          ListTile(
            title: const Text("Formato dell'ora"),
            trailing: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, label: Text('24 ore')),
                ButtonSegment(value: false, label: Text('12h AM/PM')),
              ],
              selected: {settings.use24HourFormat},
              onSelectionChanged: (v) =>
                  notifier.update((s) => s.copyWith(use24HourFormat: v.first)),
            ),
          ),
          SwitchListTile(
            title: const Text('Sincronizza foglio con il campo ora'),
            subtitle: const Text(
              'Quando vai a capo in una riga nel foglio, anche il campo ora resta allineato verticalmente.',
            ),
            value: settings.syncSheetWithTimeColumn,
            onChanged: (v) =>
                notifier.update((s) => s.copyWith(syncSheetWithTimeColumn: v)),
          ),
          const Divider(),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              'Compilazione automatica orari',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
          ),
          ListTile(
            title: const Text('Inizio'),
            trailing: Text(
              TimeSlotGenerator.formatTime(
                _start.hour * 60 + _start.minute,
                use24HourFormat: settings.use24HourFormat,
              ),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            onTap: () async {
              final picked = await showTimePicker(
                context: context,
                initialTime: _start,
              );
              if (picked != null) setState(() => _start = picked);
            },
          ),
          ListTile(
            title: const Text('Fine'),
            trailing: Text(
              TimeSlotGenerator.formatTime(
                _end.hour * 60 + _end.minute,
                use24HourFormat: settings.use24HourFormat,
              ),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            onTap: () async {
              final picked = await showTimePicker(
                context: context,
                initialTime: _end,
              );
              if (picked != null) setState(() => _end = picked);
            },
          ),
          ListTile(
            title: const Text('Intervallo tra gli orari'),
            subtitle: Text('Ogni $_intervalMinutes minuti'),
            trailing: Wrap(
              spacing: 6,
              children: [
                for (final preset in const [15, 30, 60])
                  ChoiceChip(
                    label: Text('$preset m'),
                    selected: _intervalMinutes == preset,
                    onSelected: (_) => setState(() => _intervalMinutes = preset),
                  ),
                ActionChip(
                  label: const Text('Altro'),
                  onPressed: _pickCustomInterval,
                ),
              ],
            ),
          ),
          if (validationError != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Text(
                validationError,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Text(
                'Anteprima (${previewSlots.length} righe): ${previewSlots.take(5).join(', ')}${previewSlots.length > 5 ? ' … ${previewSlots.last}' : ''}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: Text(
              'Giorni in cui inserire l’orario',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 6,
              children: [
                for (var w = 1; w <= 7; w++)
                  FilterChip(
                    label: Text(
                      CalendarUtils.weekdayName(w, abbreviated: true),
                    ),
                    selected: _selectedWeekdays.contains(w),
                    onSelected: (sel) => setState(() {
                      if (sel) {
                        _selectedWeekdays.add(w);
                      } else {
                        _selectedWeekdays.remove(w);
                      }
                    }),
                  ),
              ],
            ),
          ),
          if (activePlanner.type == PlannerType.weekly) ...[
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Text(
                'Seleziona i mesi per scrivere gli orari',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 6,
                children: [
                  for (var i = 0; i < _monthChoices.length; i++)
                    FilterChip(
                      label: Text(
                        '${CalendarUtils.gregorianMonthsShortIt[_monthChoices[i].month - 1]} ${_monthChoices[i].year}',
                      ),
                      selected: _selectedMonthIndices.contains(i),
                      onSelected: (sel) => setState(() {
                        if (sel) {
                          _selectedMonthIndices.add(i);
                        } else {
                          _selectedMonthIndices.remove(i);
                        }
                      }),
                    ),
                ],
              ),
            ),
          ],
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton.icon(
              onPressed: validationError != null ||
                      _selectedWeekdays.isEmpty ||
                      (activePlanner.type == PlannerType.weekly &&
                          _selectedMonthIndices.isEmpty)
                  ? null
                  : () async {
                      final months = [
                        for (final idx in _selectedMonthIndices)
                          _monthChoices[idx],
                      ];
                      if (!settings.showTimeColumn) {
                        await notifier.update(
                          (s) => s.copyWith(showTimeColumn: true),
                        );
                      }
                      final count = await ref
                          .read(sheetOperationsProvider)
                          .applyAutoTimeSlots(
                            plannerId: activePlanner.id,
                            plannerType: activePlanner.type,
                            slots: previewSlots,
                            weekdays: _selectedWeekdays,
                            months: months,
                          );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Orari inseriti con successo in $count fogli',
                            ),
                          ),
                        );
                      }
                    },
              icon: const Icon(Icons.schedule),
              label: const Text('Scrivi orari nei fogli'),
            ),
          ),
        ],
      ),
    );
  }
}
