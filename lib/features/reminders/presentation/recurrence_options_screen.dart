import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/models/reminder.dart';
import '../../planner/state/planner_providers.dart';
import '../state/reminders_providers.dart';

/// Manage built-in and custom reminder recurrence options ("Ogni X giorni / mesi").
class RecurrenceOptionsScreen extends ConsumerStatefulWidget {
  const RecurrenceOptionsScreen({super.key});

  @override
  ConsumerState<RecurrenceOptionsScreen> createState() =>
      _RecurrenceOptionsScreenState();
}

class _RecurrenceOptionsScreenState
    extends ConsumerState<RecurrenceOptionsScreen> {
  static const Uuid _uuid = Uuid();
  final TextEditingController _intervalController =
      TextEditingController(text: '3');
  RecurrenceUnit _unit = RecurrenceUnit.days;
  String? _errorText;

  @override
  void dispose() {
    _intervalController.dispose();
    super.dispose();
  }

  Future<void> _addCustomOption() async {
    final parsed = int.tryParse(_intervalController.text.trim());
    if (parsed == null || parsed < 1 || parsed > 999) {
      setState(() => _errorText = 'Inserisci un numero tra 1 e 999');
      return;
    }

    final existing = ref.read(allRecurrenceOptionsProvider);
    final duplicate = existing.any(
      (o) => o.unit == _unit && o.interval == parsed,
    );
    if (duplicate) {
      setState(() => _errorText = 'Questa opzione di ripetizione esiste già');
      return;
    }

    final created = RecurrenceOption(
      id: _uuid.v4(),
      unit: _unit,
      interval: parsed,
      isBuiltIn: false,
    );

    await ref.read(settingsProvider.notifier).update(
          (s) => s.copyWith(
            customRecurrenceOptions: [...s.customRecurrenceOptions, created],
          ),
        );

    if (mounted) {
      setState(() {
        _errorText = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Aggiunta opzione "${created.labelIt}"')),
      );
    }
  }

  Future<void> _removeCustomOption(RecurrenceOption option) async {
    await ref.read(settingsProvider.notifier).update(
          (s) => s.copyWith(
            customRecurrenceOptions: s.customRecurrenceOptions
                .where((o) => o.id != option.id)
                .toList(),
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final customOptions = ref.watch(
      settingsProvider.select((s) => s.customRecurrenceOptions),
    );
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Opzioni di ripetizione')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Nuova cadenza personalizzata',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 110,
                        child: TextField(
                          controller: _intervalController,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'Ogni',
                            errorText: _errorText,
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<RecurrenceUnit>(
                          initialValue: _unit,
                          decoration: const InputDecoration(
                            labelText: 'Unità',
                            border: OutlineInputBorder(),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: RecurrenceUnit.days,
                              child: Text('Giorni'),
                            ),
                            DropdownMenuItem(
                              value: RecurrenceUnit.months,
                              child: Text('Mesi'),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _unit = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.icon(
                      onPressed: _addCustomOption,
                      icon: const Icon(Icons.add),
                      label: const Text('Aggiungi'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Cadenze personalizzate',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 6),
          if (customOptions.isEmpty)
            const Card(
              child: ListTile(
                title: Text('Nessuna opzione personalizzata'),
                subtitle: Text(
                  'Puoi creare intervalli come "Ogni 3 giorni" o "Ogni 2 mesi".',
                ),
              ),
            )
          else
            Card(
              child: Column(
                children: [
                  for (final opt in customOptions)
                    ListTile(
                      leading: const Icon(Icons.repeat),
                      title: Text(opt.labelIt),
                      trailing: IconButton(
                        tooltip: 'Rimuovi opzione',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _removeCustomOption(opt),
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 16),
          Text(
            'Cadenze predefinite',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 6),
          Card(
            child: Column(
              children: [
                for (final opt in RecurrenceOption.builtInDefaults)
                  ListTile(
                    leading: const Icon(Icons.event_repeat_outlined),
                    title: Text(opt.labelIt),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
