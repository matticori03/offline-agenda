import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/models/reminder.dart';
import '../../planner/state/planner_providers.dart';
import '../state/reminders_providers.dart';
import 'recurrence_options_screen.dart';

/// Opens the modal sheet to create or edit a [Reminder].
/// Returns the saved [Reminder] or `null` if cancelled.
Future<Reminder?> showReminderEditorSheet({
  required BuildContext context,
  required WidgetRef ref,
  Reminder? existing,
  String? initialTitle,
  DateTime? initialDate,
  String? linkedPlannerId,
  String? linkedDateKey,
}) {
  return showModalBottomSheet<Reminder>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _ReminderEditorSheet(
      existing: existing,
      initialTitle: initialTitle,
      initialDate: initialDate,
      linkedPlannerId: linkedPlannerId,
      linkedDateKey: linkedDateKey,
    ),
  );
}

class _ReminderEditorSheet extends ConsumerStatefulWidget {
  const _ReminderEditorSheet({
    this.existing,
    this.initialTitle,
    this.initialDate,
    this.linkedPlannerId,
    this.linkedDateKey,
  });

  final Reminder? existing;
  final String? initialTitle;
  final DateTime? initialDate;
  final String? linkedPlannerId;
  final String? linkedDateKey;

  @override
  ConsumerState<_ReminderEditorSheet> createState() =>
      _ReminderEditorSheetState();
}

class _ReminderEditorSheetState extends ConsumerState<_ReminderEditorSheet> {
  late final TextEditingController _titleController;
  late final TextEditingController _bodyController;
  late DateTime _scheduledAt;
  late ReminderMode _mode;
  late RecurrenceOption _recurrence;
  late bool _soundEnabled;
  late bool _vibrationEnabled;
  late bool _insertInPlanner;
  String? _targetPlannerId;
  String? _titleError;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final defaultDate = widget.initialDate ??
        DateTime.now().add(const Duration(minutes: 15));
    _titleController = TextEditingController(
      text: e?.title ?? widget.initialTitle ?? '',
    );
    _bodyController = TextEditingController(text: e?.body ?? '');
    _scheduledAt = e?.scheduledAt ??
        DateTime(
          defaultDate.year,
          defaultDate.month,
          defaultDate.day,
          defaultDate.hour,
          defaultDate.minute,
        );
    _mode = e?.mode ?? ReminderMode.notification;
    _recurrence = e?.recurrence ?? RecurrenceOption.once;
    _soundEnabled = e?.soundEnabled ?? true;
    _vibrationEnabled = e?.vibrationEnabled ?? true;
    _insertInPlanner = false;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _scheduledAt,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      locale: const Locale('it', 'IT'),
    );
    if (picked != null && mounted) {
      setState(() {
        _scheduledAt = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _scheduledAt.hour,
          _scheduledAt.minute,
        );
      });
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_scheduledAt),
    );
    if (picked != null && mounted) {
      setState(() {
        _scheduledAt = DateTime(
          _scheduledAt.year,
          _scheduledAt.month,
          _scheduledAt.day,
          picked.hour,
          picked.minute,
        );
      });
    }
  }

  Future<void> _save() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _titleError = 'Inserisci un titolo per il promemoria');
      return;
    }

    final notifier = ref.read(remindersProvider.notifier);
    await ref.read(reminderSchedulerProvider).requestNotificationPermission();

    Reminder result;
    if (widget.existing != null) {
      result = widget.existing!.copyWith(
        title: title,
        body: _bodyController.text.trim(),
        scheduledAt: _scheduledAt,
        mode: _mode,
        recurrence: _recurrence,
        soundEnabled: _soundEnabled,
        vibrationEnabled: _vibrationEnabled,
      );
      await notifier.updateReminder(result);
    } else {
      final activePlanner = ref.read(activePlannerProvider);
      final targetPlanner = widget.linkedPlannerId ??
          _targetPlannerId ??
          activePlanner.id;

      result = await notifier.createReminder(
        title: title,
        body: _bodyController.text.trim(),
        scheduledAt: _scheduledAt,
        mode: _mode,
        recurrence: _recurrence,
        soundEnabled: _soundEnabled,
        vibrationEnabled: _vibrationEnabled,
        insertInPlanner: _insertInPlanner,
        plannerId: widget.linkedPlannerId ?? (_insertInPlanner ? targetPlanner : null),
        dateKey: widget.linkedDateKey,
      );
    }

    if (mounted) {
      Navigator.pop(context, result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final planners = ref.watch(plannersProvider);
    final activePlanner = ref.watch(activePlannerProvider);
    final options = ref.watch(allRecurrenceOptionsProvider);
    final effectiveRecurrence = options.contains(_recurrence)
        ? _recurrence
        : options.first;
    final dateLabel = DateFormat('EEE d MMM yyyy', 'it_IT').format(_scheduledAt);
    final timeLabel = DateFormat('HH:mm', 'it_IT').format(_scheduledAt);
    final selectedTargetPlanner = _targetPlannerId != null &&
            planners.any((p) => p.id == _targetPlannerId)
        ? _targetPlannerId!
        : activePlanner.id;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.existing != null
                    ? 'Modifica promemoria'
                    : 'Nuovo promemoria',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _titleController,
                autofocus: widget.initialTitle == null,
                decoration: InputDecoration(
                  labelText: 'Titolo',
                  errorText: _titleError,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _bodyController,
                decoration: const InputDecoration(
                  labelText: 'Dettagli (opzionale)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.calendar_today, size: 18),
                      label: Text(dateLabel),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickTime,
                      icon: const Icon(Icons.access_time, size: 18),
                      label: Text(timeLabel),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SegmentedButton<ReminderMode>(
                segments: const [
                  ButtonSegment(
                    value: ReminderMode.notification,
                    icon: Icon(Icons.notifications_outlined),
                    label: Text('Notifica'),
                  ),
                  ButtonSegment(
                    value: ReminderMode.alarm,
                    icon: Icon(Icons.alarm),
                    label: Text('Sveglia'),
                  ),
                ],
                selected: {_mode},
                onSelectionChanged: (s) => setState(() => _mode = s.first),
              ),
              const SizedBox(height: 8),
              if (_mode == ReminderMode.alarm)
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Theme.of(context)
                        .colorScheme
                        .primaryContainer
                        .withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.volume_up_outlined, size: 18),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Suona con la suoneria sveglia e vibra anche in modalità silenziosa.',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                )
              else ...[
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Suono notifica'),
                  value: _soundEnabled,
                  onChanged: (v) => setState(() => _soundEnabled = v),
                ),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Vibrazione'),
                  value: _vibrationEnabled,
                  onChanged: (v) => setState(() => _vibrationEnabled = v),
                ),
              ],
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<RecurrenceOption>(
                      initialValue: effectiveRecurrence,
                      decoration: const InputDecoration(
                        labelText: 'Ripetizione',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        for (final opt in options)
                          DropdownMenuItem(
                            value: opt,
                            child: Text(opt.labelIt),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _recurrence = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Opzioni di ripetizione',
                    icon: const Icon(Icons.tune),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const RecurrenceOptionsScreen(),
                      ),
                    ),
                  ),
                ],
              ),
              if (widget.existing == null && widget.linkedPlannerId == null) ...[
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Inserisci anche nel planner'),
                  value: _insertInPlanner,
                  onChanged: (v) => setState(() => _insertInPlanner = v),
                ),
                if (_insertInPlanner)
                  DropdownButtonFormField<String>(
                    initialValue: selectedTargetPlanner,
                    decoration: const InputDecoration(
                      labelText: 'Planner di destinazione',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final p in planners)
                        DropdownMenuItem(value: p.id, child: Text(p.name)),
                    ],
                    onChanged: (v) => setState(() => _targetPlannerId = v),
                  ),
              ],
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Annulla'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _save,
                    child: const Text('Salva'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
