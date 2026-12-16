import 'package:flex_color_picker/flex_color_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../planner/state/planner_providers.dart';

/// Customize checklist appearance, size, auto-sort, drag-reorder, and collapsing.
class CheckboxSettingsScreen extends ConsumerWidget {
  const CheckboxSettingsScreen({super.key});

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
      appBar: AppBar(title: const Text('Personalizza le caselle di controllo')),
      body: ListView(
        children: [
          ListTile(
            leading: CircleAvatar(
              backgroundColor: Color(settings.checkboxColorValue),
              radius: 14,
            ),
            title: const Text('Colore delle caselle di controllo'),
            onTap: () async {
              final c = await _pickColor(
                context,
                'Colore delle caselle di controllo',
                Color(settings.checkboxColorValue),
              );
              if (c != null) {
                await notifier.update(
                  (s) => s.copyWith(checkboxColorValue: c.toARGB32()),
                );
              }
            },
          ),
          ListTile(
            leading: CircleAvatar(
              backgroundColor: Color(settings.completedTaskColorValue),
              radius: 14,
            ),
            title: const Text("Colore dell'attività completata"),
            subtitle: const Text(
              'Colore applicato al testo e alla linea barrata delle attività completate',
            ),
            onTap: () async {
              final c = await _pickColor(
                context,
                "Colore dell'attività completata",
                Color(settings.completedTaskColorValue),
              );
              if (c != null) {
                await notifier.update(
                  (s) => s.copyWith(completedTaskColorValue: c.toARGB32()),
                );
              }
            },
          ),
          SwitchListTile(
            title: const Text('Barra il testo delle attività completate'),
            value: settings.strikethroughCompletedTasks,
            onChanged: (v) => notifier.update(
              (s) => s.copyWith(strikethroughCompletedTasks: v),
            ),
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              'Dimensione delle caselle di controllo (${(settings.checkboxScale * 100).round()}%)',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Rendi più piccole le caselle di controllo senza cambiare la dimensione del testo.',
              style: TextStyle(fontSize: 12),
            ),
          ),
          Slider(
            min: 0.7,
            max: 1.2,
            divisions: 10,
            value: settings.checkboxScale,
            onChanged: (v) =>
                notifier.update((s) => s.copyWith(checkboxScale: v)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                Transform.scale(
                  scale: settings.checkboxScale,
                  child: Checkbox(
                    value: true,
                    activeColor: Color(settings.checkboxColorValue),
                    onChanged: (_) {},
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'Attività di esempio completata',
                  style: TextStyle(
                    fontSize: settings.fontSize,
                    color: Color(settings.completedTaskColorValue),
                    decoration: settings.strikethroughCompletedTasks
                        ? TextDecoration.lineThrough
                        : TextDecoration.none,
                  ),
                ),
              ],
            ),
          ),
          const Divider(),
          SwitchListTile(
            title: const Text('Sposta le attività completate alla fine'),
            subtitle: const Text(
              "Quando completi un'attività, viene spostata alla fine dell'elenco",
            ),
            value: settings.moveCompletedToBottom,
            onChanged: (v) =>
                notifier.update((s) => s.copyWith(moveCompletedToBottom: v)),
          ),
          SwitchListTile(
            title: const Text('Trascina le caselle di controllo per riordinare'),
            subtitle: const Text(
              "Tieni premute le caselle di controllo e trascina l'attività in un'altra posizione o in un altro giorno sullo schermo",
            ),
            value: settings.enableDragReorderCheckboxes,
            onChanged: (v) => notifier.update(
              (s) => s.copyWith(enableDragReorderCheckboxes: v),
            ),
          ),
          SwitchListTile(
            title: const Text('Elenchi di caselle di controllo comprimibili'),
            subtitle: const Text(
              'Scrivi un titolo nella riga sopra le caselle di controllo per poterlo nascondere e mostrare',
            ),
            value: settings.enableCollapsibleChecklists,
            onChanged: (v) => notifier.update(
              (s) => s.copyWith(enableCollapsibleChecklists: v),
            ),
          ),
        ],
      ),
    );
  }
}
