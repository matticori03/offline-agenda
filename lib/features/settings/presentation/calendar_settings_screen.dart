import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/calendar/calendar_systems.dart';
import '../../planner/state/planner_providers.dart';

/// Configure primary display calendar system and optional Gregorian secondary date.
class CalendarSettingsScreen extends ConsumerWidget {
  const CalendarSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Calendario')),
      body: ListView(
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Cambia la data mostrata in cima ai fogli; settimane e navigazione restano allineate.',
            ),
          ),
          for (final system in CalendarSystem.values)
            RadioListTile<CalendarSystem>(
              title: Text(system.labelIt),
              value: system,
              groupValue: settings.calendarSystem,
              onChanged: (v) {
                if (v != null) {
                  notifier.update((s) => s.copyWith(calendarSystem: v));
                }
              },
            ),
          if (settings.calendarSystem == CalendarSystem.hijri) ...[
            const Divider(),
            ListTile(
              title: const Text("Regolazione della data dell'Egira"),
              subtitle: const Text(
                "Regola di ±1 o ±2 giorni in base all'avvistamento della luna",
              ),
              trailing: DropdownButton<int>(
                value: settings.hijriOffsetDays,
                items: const [
                  DropdownMenuItem(value: -2, child: Text('-2 giorni')),
                  DropdownMenuItem(value: -1, child: Text('-1 giorno')),
                  DropdownMenuItem(value: 0, child: Text('0 (Predefinito)')),
                  DropdownMenuItem(value: 1, child: Text('+1 giorno')),
                  DropdownMenuItem(value: 2, child: Text('+2 giorni')),
                ],
                onChanged: (v) {
                  if (v != null) {
                    notifier.update((s) => s.copyWith(hijriOffsetDays: v));
                  }
                },
              ),
            ),
          ],
          if (settings.calendarSystem != CalendarSystem.gregorian) ...[
            const Divider(),
            SwitchListTile(
              title: const Text('Mostra anche la data gregoriana'),
              subtitle: const Text(
                'In cima alle pagine accanto alla data del calendario scelto',
              ),
              value: settings.showGregorianDate,
              onChanged: (v) =>
                  notifier.update((s) => s.copyWith(showGregorianDate: v)),
            ),
          ],
        ],
      ),
    );
  }
}
