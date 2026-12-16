import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/attachment.dart';
import '../../../core/models/handwriting.dart';
import '../../media/presentation/photos_and_files_screen.dart';
import '../../planner/state/planner_providers.dart';

/// Settings for S Pen / finger handwriting and inline media attachments.
class HandwritingMediaSettingsScreen extends ConsumerWidget {
  const HandwritingMediaSettingsScreen({super.key});

  static const List<int> _inkColors = [
    0xFF1E2022,
    0xFF1976D2,
    0xFFD32F2F,
    0xFF388E3C,
    0xFF7B1FA2,
    0xFFF57C00,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Scrittura a mano e allegati')),
      body: ListView(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Text(
              'Scrittura a mano (S Pen / stilo)',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          for (final mode in HandwritingMode.values)
            RadioListTile<HandwritingMode>(
              title: Text(mode.labelIt),
              subtitle: Text(switch (mode) {
                HandwritingMode.keepInk =>
                  'Quello che scrivi resta nella tua calligrafia; la ricerca lo trova comunque.',
                HandwritingMode.convertToText =>
                  'La scrittura viene convertita in testo digitato (richiede download modello lingua alla prima esecuzione).',
                HandwritingMode.disabled =>
                  'La penna scorre e tocca come il dito.',
              }),
              value: mode,
              groupValue: settings.handwritingMode,
              onChanged: (v) {
                if (v != null) {
                  notifier.update((s) => s.copyWith(handwritingMode: v));
                }
              },
            ),
          SwitchListTile(
            title: const Text('Scrivi con il dito'),
            subtitle: const Text(
              'Un dito scrive sulla pagina, come la penna. Usa due dita per scorrere.',
            ),
            value: settings.writeWithFinger,
            onChanged: (v) =>
                notifier.update((s) => s.copyWith(writeWithFinger: v)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                const Text('Colore inchiostro'),
                const Spacer(),
                for (final c in _inkColors)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () =>
                          notifier.update((s) => s.copyWith(inkColorValue: c)),
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: Color(c),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: settings.inkColorValue == c
                                ? Theme.of(context).colorScheme.primary
                                : Colors.grey.shade400,
                            width: settings.inkColorValue == c ? 2.5 : 1,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Text(
              'Spessore tratto (${settings.inkStrokeWidth.toStringAsFixed(1)})',
            ),
          ),
          Slider(
            min: 1.5,
            max: 7.0,
            divisions: 11,
            value: settings.inkStrokeWidth,
            onChanged: (v) =>
                notifier.update((s) => s.copyWith(inkStrokeWidth: v)),
          ),
          const Divider(),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              'Foto e allegati',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          SwitchListTile(
            title: const Text('Inserisci immagini minimizzate'),
            subtitle: const Text(
              'Le nuove immagini appaiono come un chip su una riga. Tocca per visualizzare.',
            ),
            value: settings.insertImagesMinimized,
            onChanged: (v) =>
                notifier.update((s) => s.copyWith(insertImagesMinimized: v)),
          ),
          ListTile(
            title: const Text('Dimensione delle nuove immagini'),
            subtitle: Text(settings.defaultImageDisplayMode.labelIt),
            trailing: DropdownButton<ImageDisplayMode>(
              value: settings.defaultImageDisplayMode,
              items: [
                for (final m in [
                  ImageDisplayMode.small,
                  ImageDisplayMode.medium,
                  ImageDisplayMode.large,
                ])
                  DropdownMenuItem(value: m, child: Text(m.labelIt)),
              ],
              onChanged: (v) {
                if (v != null) {
                  notifier.update(
                    (s) => s.copyWith(defaultImageDisplayMode: v),
                  );
                }
              },
            ),
          ),
          ListTile(
            leading: const Icon(Icons.perm_media_outlined),
            title: const Text('Foto e file'),
            subtitle: const Text(
              'Trova qualsiasi foto, documento, audio o video aggiunto ai giorni',
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PhotosAndFilesScreen()),
            ),
          ),
        ],
      ),
    );
  }
}
