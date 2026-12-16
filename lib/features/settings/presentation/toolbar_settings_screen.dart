import 'package:flex_color_picker/flex_color_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/app_settings.dart';
import '../../planner/state/planner_providers.dart';

/// Configure formatting toolbar visibility, sticky mode, quick colors, palettes, and order.
class ToolbarSettingsScreen extends ConsumerWidget {
  const ToolbarSettingsScreen({super.key});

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
      appBar: AppBar(title: const Text('Impostazioni barra degli strumenti')),
      body: ListView(
        children: [
          SwitchListTile(
            title: const Text('Mostra la barra di formattazione'),
            subtitle: const Text(
              'Quando è disattivata, la barra di formattazione non compare mai durante la modifica',
            ),
            value: settings.showFormattingToolbar,
            onChanged: (v) =>
                notifier.update((s) => s.copyWith(showFormattingToolbar: v)),
          ),
          SwitchListTile(
            title: const Text('Nascondi automaticamente la barra di modifica'),
            value: settings.autoHideToolbar,
            onChanged: (v) =>
                notifier.update((s) => s.copyWith(autoHideToolbar: v)),
          ),
          SwitchListTile(
            title: const Text('Mantieni formattazione fissa'),
            subtitle: const Text(
              'Quando abilitato, la formattazione rimane applicata sulle nuove righe; altrimenti si resetta.',
            ),
            value: settings.stickyFormatting,
            onChanged: (v) =>
                notifier.update((s) => s.copyWith(stickyFormatting: v)),
          ),
          const Divider(),
          SwitchListTile(
            title: const Text('Scorciatoie di colore nella barra degli strumenti'),
            subtitle: const Text(
              'Aggiunge tre scorciatoie di colore alla barra di modifica',
            ),
            value: settings.enableQuickColorShortcuts,
            onChanged: (v) => notifier.update(
              (s) => s.copyWith(enableQuickColorShortcuts: v),
            ),
          ),
          if (settings.enableQuickColorShortcuts)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Tocca i cerchietti per cambiare ciascun colore:',
                      style: TextStyle(fontSize: 13),
                    ),
                  ),
                  for (var i = 0; i < 3; i++)
                    Padding(
                      padding: const EdgeInsets.only(left: 10),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () async {
                          final c = await _pickColor(
                            context,
                            'Cambia il colore ${i + 1}',
                            Color(settings.quickColorValues[i]),
                          );
                          if (c != null) {
                            final next = List<int>.from(
                              settings.quickColorValues,
                            )..[i] = c.toARGB32();
                            await notifier.update(
                              (s) => s.copyWith(quickColorValues: next),
                            );
                          }
                        },
                        child: CircleAvatar(
                          radius: 16,
                          backgroundColor: Color(settings.quickColorValues[i]),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          const Divider(),
          _PaletteEditor(
            title: 'Colori del testo',
            colors: settings.textColorPalette,
            onAdd: () async {
              final c = await _pickColor(
                context,
                'Aggiungi colore del testo',
                Colors.teal,
              );
              if (c != null) {
                await notifier.update(
                  (s) => s.copyWith(
                    textColorPalette: [...s.textColorPalette, c.toARGB32()],
                  ),
                );
              }
            },
            onRemove: (idx) {
              if (settings.textColorPalette.length <= 1) return;
              final next = List<int>.from(settings.textColorPalette)
                ..removeAt(idx);
              notifier.update((s) => s.copyWith(textColorPalette: next));
            },
          ),
          _PaletteEditor(
            title: 'Colori di sfondo del testo',
            colors: settings.highlightColorPalette,
            onAdd: () async {
              final c = await _pickColor(
                context,
                'Aggiungi colore di sfondo del testo',
                Colors.amberAccent,
              );
              if (c != null) {
                await notifier.update(
                  (s) => s.copyWith(
                    highlightColorPalette: [
                      ...s.highlightColorPalette,
                      c.toARGB32(),
                    ],
                  ),
                );
              }
            },
            onRemove: (idx) {
              if (settings.highlightColorPalette.length <= 1) return;
              final next = List<int>.from(settings.highlightColorPalette)
                ..removeAt(idx);
              notifier.update((s) => s.copyWith(highlightColorPalette: next));
            },
          ),
          const Divider(),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              'Ordine della barra degli strumenti',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Trascina per riordinare; usa gli interruttori per mostrare o nascondere le icone.',
              style: TextStyle(fontSize: 12),
            ),
          ),
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: settings.toolbarOrder.length,
            onReorder: (oldIndex, newIndex) {
              final next = List<EditorToolbarItem>.from(settings.toolbarOrder);
              if (newIndex > oldIndex) newIndex -= 1;
              final item = next.removeAt(oldIndex);
              next.insert(newIndex, item);
              notifier.update((s) => s.copyWith(toolbarOrder: next));
            },
            itemBuilder: (context, index) {
              final item = settings.toolbarOrder[index];
              final visible = !settings.hiddenToolbarItems.contains(item);
              return SwitchListTile(
                key: ValueKey(item),
                secondary: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.drag_handle),
                    const SizedBox(width: 8),
                    Icon(item.icon),
                  ],
                ),
                title: Text(item.labelIt),
                value: visible,
                onChanged: (v) {
                  final nextHidden = Set<EditorToolbarItem>.from(
                    settings.hiddenToolbarItems,
                  );
                  if (v) {
                    nextHidden.remove(item);
                  } else {
                    nextHidden.add(item);
                  }
                  notifier.update(
                    (s) => s.copyWith(hiddenToolbarItems: nextHidden),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}

class _PaletteEditor extends StatelessWidget {
  const _PaletteEditor({
    required this.title,
    required this.colors,
    required this.onAdd,
    required this.onRemove,
  });

  final String title;
  final List<int> colors;
  final VoidCallback onAdd;
  final ValueChanged<int> onRemove;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              TextButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Aggiungi'),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < colors.length; i++)
                InputChip(
                  avatar: CircleAvatar(backgroundColor: Color(colors[i])),
                  label: Text('#${(colors[i] & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}'),
                  onDeleted: colors.length > 1 ? () => onRemove(i) : null,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
