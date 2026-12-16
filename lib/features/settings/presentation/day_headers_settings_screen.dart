import 'package:flex_color_picker/flex_color_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/calendar/calendar_systems.dart';
import '../../../core/models/app_settings.dart';
import '../../planner/state/planner_providers.dart';

/// Day header styling: bold intensity, today icon, weekday & today colors.
class DayHeadersSettingsScreen extends ConsumerWidget {
  const DayHeadersSettingsScreen({super.key});

  Future<Color?> _pickColor(
    BuildContext context,
    String title,
    Color initial,
  ) async {
    var selected = initial;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: ColorPicker(
            color: selected,
            onColorChanged: (c) => selected = c,
            pickersEnabled: const {
              ColorPickerType.primary: true,
              ColorPickerType.accent: true,
              ColorPickerType.wheel: true,
            },
          ),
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
    return ok == true ? selected : null;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Personalizza le intestazioni'),
        actions: [
          TextButton(
            onPressed: () => notifier.resetDayHeaders(),
            child: const Text('Ripristina'),
          ),
        ],
      ),
      body: ListView(
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'In modalità scura i colori personalizzati non vengono applicati ai fogli per mantenere il tema scuro; grassetto e icona restano attivi.',
              style: TextStyle(fontSize: 12),
            ),
          ),
          ListTile(
            title: const Text('Intensità del grassetto'),
            trailing: DropdownButton<int>(
              value: settings.headerBoldWeight,
              items: const [
                DropdownMenuItem(value: 500, child: Text('Medio (500)')),
                DropdownMenuItem(value: 600, child: Text('Semigrassetto (600)')),
                DropdownMenuItem(value: 700, child: Text('Grassetto (700)')),
                DropdownMenuItem(value: 800, child: Text('Extra (800)')),
              ],
              onChanged: (v) {
                if (v != null) {
                  notifier.update((s) => s.copyWith(headerBoldWeight: v));
                }
              },
            ),
          ),
          ListTile(
            title: const Text("Icona dell'indicatore (oggi)"),
            trailing: DropdownButton<TodayIndicatorIcon>(
              value: settings.todayIndicatorIcon,
              items: [
                for (final icon in TodayIndicatorIcon.values)
                  DropdownMenuItem(
                    value: icon,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (icon.iconData != null) ...[
                          Icon(icon.iconData, size: 18),
                          const SizedBox(width: 6),
                        ],
                        Text(icon.labelIt),
                      ],
                    ),
                  ),
              ],
              onChanged: (v) {
                if (v != null) {
                  notifier.update((s) => s.copyWith(todayIndicatorIcon: v));
                }
              },
            ),
          ),
          ListTile(
            leading: CircleAvatar(
              backgroundColor: Color(settings.todayHeaderColorValue),
              radius: 14,
            ),
            title: const Text("Colore di sfondo dell'intestazione per oggi"),
            onTap: () async {
              final c = await _pickColor(
                context,
                'Evidenziazione giorno corrente',
                Color(settings.todayHeaderColorValue),
              );
              if (c != null) {
                await notifier.update(
                  (s) => s.copyWith(todayHeaderColorValue: c.toARGB32()),
                );
              }
            },
          ),
          const Divider(),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text(
              "Colore dell'intestazione per ogni giorno della settimana",
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          for (var w = 1; w <= 7; w++)
            ListTile(
              leading: CircleAvatar(
                backgroundColor: Color(
                  settings.weekdayHeaderColors[w] ?? settings.appColorValue,
                ),
                radius: 14,
              ),
              title: Text(CalendarUtils.weekdayName(w)),
              trailing: settings.weekdayHeaderColors.containsKey(w)
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        final map =
                            Map<int, int>.from(settings.weekdayHeaderColors)
                              ..remove(w);
                        notifier.update(
                          (s) => s.copyWith(weekdayHeaderColors: map),
                        );
                      },
                    )
                  : null,
              onTap: () async {
                final c = await _pickColor(
                  context,
                  CalendarUtils.weekdayName(w),
                  Color(
                    settings.weekdayHeaderColors[w] ?? settings.appColorValue,
                  ),
                );
                if (c != null) {
                  final map = Map<int, int>.from(settings.weekdayHeaderColors)
                    ..[w] = c.toARGB32();
                  await notifier.update(
                    (s) => s.copyWith(weekdayHeaderColors: map),
                  );
                }
              },
            ),
        ],
      ),
    );
  }
}
