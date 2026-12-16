import 'package:flex_color_picker/flex_color_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/calendar/calendar_systems.dart';
import '../../../core/models/app_settings.dart';
import '../../planner/state/planner_providers.dart';

/// Interface, colors, typography, and sheet layout customization.
class InterfaceSettingsScreen extends ConsumerWidget {
  const InterfaceSettingsScreen({super.key});

  Future<Color?> _pickColor(
    BuildContext context,
    String title,
    Color initial,
  ) async {
    var selected = initial;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: ColorPicker(
            color: selected,
            onColorChanged: (c) => selected = c,
            pickersEnabled: const {
              ColorPickerType.both: false,
              ColorPickerType.primary: true,
              ColorPickerType.accent: true,
              ColorPickerType.wheel: true,
            },
            enableShadesSelection: true,
            heading: const Text('Seleziona colore'),
            subheading: const Text('Scegli la tonalità'),
            wheelSubheading: const Text('Ruota dei colori'),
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
    return confirmed == true ? selected : null;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Personalizza fogli e layout')),
      body: ListView(
        children: [
          ListTile(
            leading: CircleAvatar(
              backgroundColor: Color(settings.appColorValue),
              radius: 14,
            ),
            title: const Text("Cambia il colore dell'app"),
            onTap: () async {
              final c = await _pickColor(
                context,
                "Cambia il colore dell'app",
                Color(settings.appColorValue),
              );
              if (c != null) {
                await notifier.update(
                  (s) => s.copyWith(appColorValue: c.toARGB32()),
                );
              }
            },
          ),
          ListTile(
            leading: CircleAvatar(
              backgroundColor: Color(settings.sheetColorValue),
              radius: 14,
            ),
            title: const Text('Scegli il colore del foglio'),
            subtitle: const Text('In modalità scura le pagine restano scure'),
            onTap: () async {
              final c = await _pickColor(
                context,
                'Scegli il colore del foglio',
                Color(settings.sheetColorValue),
              );
              if (c != null) {
                await notifier.update(
                  (s) => s.copyWith(sheetColorValue: c.toARGB32()),
                );
              }
            },
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              'Dimensione carattere (${settings.fontSize.round()} pt)',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Slider(
            min: 11,
            max: 24,
            divisions: 13,
            value: settings.fontSize,
            label: '${settings.fontSize.round()}',
            onChanged: (v) => notifier.update((s) => s.copyWith(fontSize: v)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Color(settings.sheetColorValue),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Theme.of(context).dividerColor),
              ),
              child: Text(
                'Ecco come appare il tuo testo sui fogli. Trascina il cursore qui sopra per cambiare la dimensione.',
                style: TextStyle(
                  fontFamily: settings.fontFamily,
                  fontSize: settings.fontSize,
                  color: Colors.black87,
                ),
              ),
            ),
          ),
          ListTile(
            title: const Text('Tipo di carattere'),
            subtitle: Text(settings.fontFamily),
            trailing: DropdownButton<String>(
              value: AppSettings.availableFonts.contains(settings.fontFamily)
                  ? settings.fontFamily
                  : AppSettings.availableFonts.first,
              items: [
                for (final f in AppSettings.availableFonts)
                  DropdownMenuItem(value: f, child: Text(f)),
              ],
              onChanged: (v) {
                if (v != null) {
                  notifier.update((s) => s.copyWith(fontFamily: v));
                }
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(
              "Dimensione dell'intestazione (${settings.headerFontSize.round()} pt)",
            ),
          ),
          Slider(
            min: 11,
            max: 22,
            divisions: 11,
            value: settings.headerFontSize,
            onChanged: (v) =>
                notifier.update((s) => s.copyWith(headerFontSize: v)),
          ),
          const Divider(),
          ListTile(
            title: const Text('Organizzazione dei fogli'),
            subtitle: Text(settings.layoutMode.labelIt),
            trailing: DropdownButton<SheetLayoutMode>(
              value: settings.layoutMode,
              items: [
                for (final m in SheetLayoutMode.values)
                  DropdownMenuItem(value: m, child: Text(m.labelIt)),
              ],
              onChanged: (v) {
                if (v != null) {
                  notifier.update((s) => s.copyWith(layoutMode: v));
                }
              },
            ),
          ),
          ListTile(
            title: const Text("Scegli l'ordine dei giorni"),
            subtitle: Text(settings.dayFlowDirection.labelIt),
            trailing: DropdownButton<DayFlowDirection>(
              value: settings.dayFlowDirection,
              items: [
                for (final d in DayFlowDirection.values)
                  DropdownMenuItem(value: d, child: Text(d.labelIt)),
              ],
              onChanged: (v) {
                if (v != null) {
                  notifier.update((s) => s.copyWith(dayFlowDirection: v));
                }
              },
            ),
          ),
          ListTile(
            title: const Text('Primo giorno della settimana'),
            subtitle: Text(CalendarUtils.weekdayName(settings.firstDayOfWeek)),
            trailing: DropdownButton<int>(
              value: settings.firstDayOfWeek,
              items: [
                for (var w = 1; w <= 7; w++)
                  DropdownMenuItem(
                    value: w,
                    child: Text(CalendarUtils.weekdayName(w)),
                  ),
              ],
              onChanged: (v) {
                if (v != null) {
                  notifier.update((s) => s.copyWith(firstDayOfWeek: v));
                }
              },
            ),
          ),
          SwitchListTile(
            title: const Text('Settimana su 2 righe in orizzontale'),
            subtitle: const Text(
              'Layout a 7 fogli: da lun a mer in alto e da gio a dom in basso',
            ),
            value: settings.twoRowsInLandscape,
            onChanged: (v) =>
                notifier.update((s) => s.copyWith(twoRowsInLandscape: v)),
          ),
          SwitchListTile(
            title: const Text('Mostra le righe dei fogli'),
            value: settings.showSheetLines,
            onChanged: (v) =>
                notifier.update((s) => s.copyWith(showSheetLines: v)),
          ),
          SwitchListTile(
            title: const Text('Animazione per girare il foglio'),
            subtitle: const Text(
              'Attiva in 7 fogli e 2 giorni affiancati',
            ),
            value: settings.pageFlipAnimation,
            onChanged: (v) =>
                notifier.update((s) => s.copyWith(pageFlipAnimation: v)),
          ),
          SwitchListTile(
            title: const Text(
              'Mostra freccia per contenuto nascosto nei fogli',
            ),
            value: settings.showScrollOverflowArrow,
            onChanged: (v) =>
                notifier.update((s) => s.copyWith(showScrollOverflowArrow: v)),
          ),
          SwitchListTile(
            title: const Text('Mostra numero settimana'),
            value: settings.showWeekNumber,
            onChanged: (v) =>
                notifier.update((s) => s.copyWith(showWeekNumber: v)),
          ),
          SwitchListTile(
            title: const Text('Data abbreviata nella parte superiore dei fogli'),
            value: settings.abbreviatedDate,
            onChanged: (v) =>
                notifier.update((s) => s.copyWith(abbreviatedDate: v)),
          ),
          SwitchListTile(
            title: const Text('Migliorare la visibilità delle date nei fogli'),
            value: settings.improveDateVisibility,
            onChanged: (v) =>
                notifier.update((s) => s.copyWith(improveDateVisibility: v)),
          ),
          SwitchListTile(
            title: const Text("Apri la nota accanto all'elenco"),
            subtitle: const Text(
              'Su tablet e schermi grandi mostra elenco note e nota aperta affiancati',
            ),
            value: settings.openNoteBesideList,
            onChanged: (v) =>
                notifier.update((s) => s.copyWith(openNoteBesideList: v)),
          ),
          const Divider(),
          SwitchListTile(
            title: const Text(
              'Fine settimana di un altro colore nel calendario mensile',
            ),
            value: settings.colorMonthlyWeekends,
            onChanged: (v) =>
                notifier.update((s) => s.copyWith(colorMonthlyWeekends: v)),
          ),
          if (settings.colorMonthlyWeekends)
            ListTile(
              leading: CircleAvatar(
                backgroundColor: Color(settings.monthlyWeekendColorValue),
                radius: 14,
              ),
              title: const Text('Colore dei fine settimana'),
              onTap: () async {
                final c = await _pickColor(
                  context,
                  'Colore dei fine settimana',
                  Color(settings.monthlyWeekendColorValue),
                );
                if (c != null) {
                  await notifier.update(
                    (s) => s.copyWith(monthlyWeekendColorValue: c.toARGB32()),
                  );
                }
              },
            ),
        ],
      ),
    );
  }
}
