import 'package:flex_color_picker/flex_color_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/app_settings.dart';
import '../../planner/state/planner_providers.dart';

/// Choose which settings are separated per planner vs shared globally.
class PerPlannerSettingsScreen extends ConsumerWidget {
  const PerPlannerSettingsScreen({super.key});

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
    final planners = ref.watch(plannersProvider);
    final settingsNotifier = ref.read(settingsProvider.notifier);
    final plannersNotifier = ref.read(plannersProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Impostazioni di ogni planner')),
      body: ListView(
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Seleziona quali elementi possono essere personalizzati separatamente per ogni planner.',
            ),
          ),
          for (final field in PerPlannerOverrideField.values)
            SwitchListTile(
              title: Text(field.labelIt),
              value: settings.separatedPerPlannerFields.contains(field),
              onChanged: (_) => settingsNotifier.togglePerPlannerField(field),
            ),
          if (settings.separatedPerPlannerFields.isNotEmpty) ...[
            const Divider(),
            for (final p in planners)
              ExpansionTile(
                title: Text(p.name),
                subtitle: Text(p.type.labelIt),
                children: [
                  if (settings.separatedPerPlannerFields
                      .contains(PerPlannerOverrideField.appColor))
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Color(
                          p.overrides.appColorValue ?? settings.appColorValue,
                        ),
                        radius: 14,
                      ),
                      title: const Text("Colore dell'app"),
                      onTap: () async {
                        final c = await _pickColor(
                          context,
                          "${p.name} — Colore app",
                          Color(
                            p.overrides.appColorValue ?? settings.appColorValue,
                          ),
                        );
                        if (c != null) {
                          await plannersNotifier.updateOverrides(
                            p.id,
                            (o) => o.copyWith(appColorValue: c.toARGB32()),
                          );
                        }
                      },
                    ),
                  if (settings.separatedPerPlannerFields
                      .contains(PerPlannerOverrideField.sheetColor))
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Color(
                          p.overrides.sheetColorValue ??
                              settings.sheetColorValue,
                        ),
                        radius: 14,
                      ),
                      title: const Text('Colore del foglio'),
                      onTap: () async {
                        final c = await _pickColor(
                          context,
                          '${p.name} — Colore foglio',
                          Color(
                            p.overrides.sheetColorValue ??
                                settings.sheetColorValue,
                          ),
                        );
                        if (c != null) {
                          await plannersNotifier.updateOverrides(
                            p.id,
                            (o) => o.copyWith(sheetColorValue: c.toARGB32()),
                          );
                        }
                      },
                    ),
                  if (settings.separatedPerPlannerFields
                      .contains(PerPlannerOverrideField.layoutMode))
                    ListTile(
                      title: const Text('Organizzazione dei fogli'),
                      trailing: DropdownButton<SheetLayoutMode>(
                        value: p.overrides.layoutMode ?? settings.layoutMode,
                        items: [
                          for (final m in SheetLayoutMode.values)
                            DropdownMenuItem(value: m, child: Text(m.labelIt)),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            plannersNotifier.updateOverrides(
                              p.id,
                              (o) => o.copyWith(layoutMode: v),
                            );
                          }
                        },
                      ),
                    ),
                  if (settings.separatedPerPlannerFields
                      .contains(PerPlannerOverrideField.timeColumn))
                    SwitchListTile(
                      title: const Text('Campo ora'),
                      value:
                          p.overrides.showTimeColumn ?? settings.showTimeColumn,
                      onChanged: (v) => plannersNotifier.updateOverrides(
                        p.id,
                        (o) => o.copyWith(showTimeColumn: v),
                      ),
                    ),
                ],
              ),
          ],
        ],
      ),
    );
  }
}
