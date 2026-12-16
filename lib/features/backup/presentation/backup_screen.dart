import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../notebooks/state/notebooks_providers.dart';
import '../../planner/state/planner_providers.dart';
import '../../productivity/services/productivity_service.dart';
import '../../reminders/state/reminders_providers.dart';
import '../services/backup_service.dart';

/// UI for exporting local backups (ZIP with AES encryption / readable JSON) and restoring them.
class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  BackupFormat _format = BackupFormat.compact;
  bool _protectWithPassword = false;
  bool _restorePreferences = true;
  final TextEditingController _passwordController = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _exportBackup() async {
    if (_protectWithPassword && _passwordController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Inserisci una password oppure disattiva la protezione.'),
        ),
      );
      return;
    }

    setState(() => _busy = true);
    try {
      final service = BackupService(ref.read(repositoryProvider));
      final out = await service.createBackup(
        format: _format,
        password: _protectWithPassword ? _passwordController.text : null,
      );
      await service.shareBackupFile(
        bytes: out.bytes,
        fileName: out.fileName,
        mimeType: out.mimeType,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Errore esportazione backup: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _promptPassword({bool retryInvalid = false}) async {
    String typed = '';
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Backup protetto'),
        content: TextField(
          obscureText: true,
          autofocus: true,
          onChanged: (v) => typed = v,
          decoration: InputDecoration(
            labelText: 'Inserisci password',
            errorText: retryInvalid ? 'Password errata, riprova' : null,
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, typed),
            child: const Text('Sblocca'),
          ),
        ],
      ),
    );
  }

  Future<void> _importBackup() async {
    setState(() => _busy = true);
    try {
      final picked = await FilePicker.pickFiles(type: FileType.any);
      final file = picked.firstOrNull;
      if (file == null || file.path == null) return;

      final bytes = await File(file.path!).readAsBytes();

      final service = BackupService(ref.read(repositoryProvider));
      var result = service.inspectBackupBytes(bytes);

      while (result.needsPassword && mounted) {
        final pass = await _promptPassword(retryInvalid: result.invalidPassword);
        if (pass == null) return;
        result = service.inspectBackupBytes(bytes, password: pass);
      }

      if (!result.isSuccess || result.snapshot == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                result.errorMessage ?? 'File di backup non valido.',
              ),
            ),
          );
        }
        return;
      }

      final snap = result.snapshot!;
      final freeBytes = await service.getAvailableStorageBytes();
      final freeText = freeBytes != null
          ? '\nSpazio libero disponibile: ${(freeBytes / (1024 * 1024)).toStringAsFixed(1)} MB'
          : '';

      if (!mounted) return;
      final dateStr =
          DateFormat('dd/MM/yyyy HH:mm', 'it_IT').format(snap.exportedAt);
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Ripristina backup'),
          content: Text(
            'Data backup: $dateStr\n'
            '• Planner: ${snap.planners.length}\n'
            '• Fogli: ${snap.sheets.length}\n'
            '• Blocchi note: ${snap.notebooks.length} (${snap.notes.length} note)\n'
            '• Promemoria: ${snap.reminders.length}$freeText\n\n'
            'I dati correnti verranno sostituiti con quelli del backup.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Ripristina'),
            ),
          ],
        ),
      );

      if (confirmed != true) return;

      await service.restoreSnapshot(
        snap,
        restorePreferences: _restorePreferences,
        estimatedBytes: result.estimatedBytes,
      );

      // Refresh live Riverpod state across all modules.
      await ref.read(plannersProvider.notifier).reloadFromRepository();
      await ref.read(settingsProvider.notifier).reloadFromRepository();
      ref.invalidate(daySheetProvider);
      ref.invalidate(notebooksProvider);
      ref.invalidate(notesProvider);
      ref.invalidate(remindersProvider);
      ref.invalidate(attachmentsProvider);
      ref.invalidate(repeatedRulesProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Backup ripristinato con successo.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Errore importazione backup: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Backup e ripristino locale')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Esporta backup',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<BackupFormat>(
                    initialValue: _format,
                    decoration: const InputDecoration(
                      labelText: 'Formato',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final f in BackupFormat.values)
                        DropdownMenuItem(value: f, child: Text(f.labelIt)),
                    ],
                    onChanged: _busy
                        ? null
                        : (v) {
                            if (v != null) setState(() => _format = v);
                          },
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Proteggi con una password'),
                    subtitle: const Text(
                      'Crea archivio ZIP cifrato AES compatibile anche con 7-Zip su PC',
                    ),
                    value: _protectWithPassword,
                    onChanged: _busy
                        ? null
                        : (v) => setState(() => _protectWithPassword = v),
                  ),
                  if (_protectWithPassword) ...[
                    const SizedBox(height: 8),
                    TextField(
                      controller: _passwordController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Password del backup',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: _busy ? null : _exportBackup,
                    icon: const Icon(Icons.save_alt_outlined),
                    label: const Text('Esporta e condividi backup'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Importa backup',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Ripristina le preferenze utente'),
                    subtitle: const Text(
                      'Include colori, tema, carattere, layout e opzioni barra',
                    ),
                    value: _restorePreferences,
                    onChanged: _busy
                        ? null
                        : (v) => setState(() => _restorePreferences = v),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.tonalIcon(
                    onPressed: _busy ? null : _importBackup,
                    icon: const Icon(Icons.folder_open_outlined),
                    label: const Text('Seleziona file di backup (.zip / .json)'),
                  ),
                ],
              ),
            ),
          ),
          if (_busy) ...[
            const SizedBox(height: 20),
            const Center(child: CircularProgressIndicator()),
          ],
        ],
      ),
    );
  }
}
