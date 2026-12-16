import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/app_settings.dart';
import '../../planner/state/planner_providers.dart';

/// Configure top-bar shortcuts, icon size, alignment, and spacing.
class ShortcutsSettingsScreen extends ConsumerWidget {
  const ShortcutsSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Scorciatoie barra in alto')),
      body: ListView(
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Ogni interruttore attiva una scorciatoia in cima alla schermata iniziale.',
            ),
          ),
          for (final shortcut in TopBarShortcut.values)
            SwitchListTile(
              secondary: Icon(shortcut.icon),
              title: Text(shortcut.labelIt),
              value: settings.enabledShortcuts.contains(shortcut),
              onChanged: (_) => notifier.toggleShortcut(shortcut),
            ),
          const Divider(),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              'Icone della barra in alto',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text('Dimensione delle icone (${settings.topBarIconSize.round()} px)'),
          ),
          Slider(
            min: 18,
            max: 28,
            divisions: 10,
            value: settings.topBarIconSize,
            onChanged: (v) =>
                notifier.update((s) => s.copyWith(topBarIconSize: v)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text('Spazio tra le icone (${settings.topBarIconSpacing.round()} px)'),
          ),
          Slider(
            min: 0,
            max: 16,
            divisions: 8,
            value: settings.topBarIconSpacing,
            onChanged: (v) =>
                notifier.update((s) => s.copyWith(topBarIconSpacing: v)),
          ),
          ListTile(
            title: const Text('Allineamento'),
            subtitle: Text(settings.topBarAlignment.labelIt),
            trailing: DropdownButton<TopBarAlignment>(
              value: settings.topBarAlignment,
              items: [
                for (final a in TopBarAlignment.values)
                  DropdownMenuItem(value: a, child: Text(a.labelIt)),
              ],
              onChanged: (v) {
                if (v != null) {
                  notifier.update((s) => s.copyWith(topBarAlignment: v));
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}
