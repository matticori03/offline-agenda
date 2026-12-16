import 'package:flex_color_picker/flex_color_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/home_widget_config.dart';
import '../../notebooks/state/notebooks_providers.dart';
import '../../planner/state/planner_providers.dart';
import '../services/home_widget_sync_service.dart';

/// Manage all 4 native Home Screen widget styles, per-`appWidgetId` sources & colors.
class HomeWidgetsSettingsScreen extends ConsumerStatefulWidget {
  const HomeWidgetsSettingsScreen({super.key});

  @override
  ConsumerState<HomeWidgetsSettingsScreen> createState() =>
      _HomeWidgetsSettingsScreenState();
}

class _HomeWidgetsSettingsScreenState
    extends ConsumerState<HomeWidgetsSettingsScreen> {
  List<InstalledHomeWidget> _installed = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadInstalled();
  }

  Future<void> _loadInstalled() async {
    final list =
        await ref.read(homeWidgetSyncServiceProvider).getInstalledWidgets();
    if (mounted) {
      setState(() {
        _installed = list;
        _loading = false;
      });
    }
  }

  Future<void> _syncAndRefresh() async {
    await ref.read(homeWidgetSyncServiceProvider).syncNow();
    await _loadInstalled();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Widget Home Screen aggiornati')),
      );
    }
  }

  Future<void> _openEditor(
    int appWidgetId, {
    required String displayTitle,
  }) async {
    final settings = ref.read(settingsProvider);
    final current = settings.widgetConfigs[appWidgetId] ??
        HomeWidgetConfig(
          appWidgetId: appWidgetId,
          headerColorValue: settings.appColorValue,
          sheetColorValue: settings.sheetColorValue,
        );

    final updated = await showModalBottomSheet<HomeWidgetConfig>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _WidgetConfigEditorSheet(
        title: displayTitle,
        initial: current,
      ),
    );
    if (updated == null) return;

    await ref.read(settingsProvider.notifier).update((s) {
      final next = Map<int, HomeWidgetConfig>.from(s.widgetConfigs);
      next[appWidgetId] = updated;
      return s.copyWith(widgetConfigs: next);
    });
    await ref.read(homeWidgetSyncServiceProvider).syncNow();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final theme = Theme.of(context);

    final defaultCfg =
        settings.widgetConfigs[0] ?? const HomeWidgetConfig(appWidgetId: 0);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Widget schermata Home'),
        actions: [
          IconButton(
            tooltip: 'Aggiorna tutti i widget',
            icon: const Icon(Icons.refresh),
            onPressed: _syncAndRefresh,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.widgets_outlined)),
              title: const Text(
                'Configurazione predefinita (nuovi widget)',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                '${defaultCfg.sourceType.labelIt} • Carattere ${defaultCfg.fontSizeSp.round()}sp • Frecce ${defaultCfg.showNavArrows ? "attive" : "nascoste"}',
              ),
              trailing: const Icon(Icons.tune),
              onTap: () => _openEditor(
                0,
                displayTitle: 'Configurazione predefinita',
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            '4 Formati disponibili su schermata Home',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 6),
          Card(
            child: Column(
              children: [
                for (final fmt in HomeWidgetFormat.values)
                  ListTile(
                    dense: true,
                    leading: Icon(
                      fmt == HomeWidgetFormat.week
                          ? Icons.calendar_view_week
                          : Icons.crop_square_outlined,
                    ),
                    title: Text(fmt.labelIt),
                    trailing: Text(
                      fmt.sizeHintIt,
                      style: theme.textTheme.labelMedium,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Widget installati sulla schermata Home',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 6),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_installed.isEmpty)
            const Card(
              child: ListTile(
                title: Text('Nessun widget ancora aggiunto alla Home'),
                subtitle: Text(
                  'Tieni premuto sullo sfondo del telefono, scegli "Widget" > "Planner Settimanale" per aggiungerne uno (Settimana o Giorno piccolo/largo/grande), poi torna qui per personalizzarlo.',
                ),
              ),
            )
          else
            Card(
              child: Column(
                children: [
                  for (final w in _installed)
                    ListTile(
                      leading: const Icon(Icons.widgets),
                      title: Text('${w.format.labelIt} (#${w.appWidgetId})'),
                      subtitle: Text(
                        (settings.widgetConfigs[w.appWidgetId] ?? defaultCfg)
                            .sourceType
                            .labelIt,
                      ),
                      trailing: const Icon(Icons.edit_outlined),
                      onTap: () => _openEditor(
                        w.appWidgetId,
                        displayTitle: '${w.format.labelIt} (#${w.appWidgetId})',
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _WidgetConfigEditorSheet extends ConsumerStatefulWidget {
  const _WidgetConfigEditorSheet({
    required this.title,
    required this.initial,
  });

  final String title;
  final HomeWidgetConfig initial;

  @override
  ConsumerState<_WidgetConfigEditorSheet> createState() =>
      _WidgetConfigEditorSheetState();
}

class _WidgetConfigEditorSheetState
    extends ConsumerState<_WidgetConfigEditorSheet> {
  late HomeWidgetConfig _cfg;

  @override
  void initState() {
    super.initState();
    _cfg = widget.initial;
  }

  Future<int?> _pickColor(String title, int initialValue) async {
    var chosen = Color(initialValue);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: ColorPicker(
            color: chosen,
            onColorChanged: (c) => chosen = c,
            pickersEnabled: const {
              ColorPickerType.both: false,
              ColorPickerType.primary: true,
              ColorPickerType.accent: false,
              ColorPickerType.wheel: true,
            },
            enableShadesSelection: true,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Applica'),
          ),
        ],
      ),
    );
    return confirmed == true ? chosen.toARGB32() : null;
  }

  @override
  Widget build(BuildContext context) {
    final planners = ref.watch(plannersProvider);
    final notebooks = ref.watch(notebooksProvider);
    final notes = ref.watch(notesProvider);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.title,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<HomeWidgetSourceType>(
              initialValue: _cfg.sourceType,
              decoration: const InputDecoration(
                labelText: 'Contenuto mostrato',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final src in HomeWidgetSourceType.values)
                  DropdownMenuItem(value: src, child: Text(src.labelIt)),
              ],
              onChanged: (v) {
                if (v != null) {
                  setState(() => _cfg = _cfg.copyWith(sourceType: v));
                }
              },
            ),
            if (_cfg.sourceType == HomeWidgetSourceType.specificPlanner &&
                planners.isNotEmpty) ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: planners.any((p) => p.id == _cfg.plannerId)
                    ? _cfg.plannerId
                    : planners.first.id,
                decoration: const InputDecoration(
                  labelText: 'Planner specifico',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final p in planners)
                    DropdownMenuItem(value: p.id, child: Text(p.name)),
                ],
                onChanged: (v) => setState(() => _cfg = _cfg.copyWith(plannerId: v)),
              ),
            ],
            if (_cfg.sourceType == HomeWidgetSourceType.notebookLatestNote &&
                notebooks.isNotEmpty) ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: notebooks.any((nb) => nb.id == _cfg.notebookId)
                    ? _cfg.notebookId
                    : notebooks.first.id,
                decoration: const InputDecoration(
                  labelText: 'Blocco note',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final nb in notebooks)
                    DropdownMenuItem(value: nb.id, child: Text(nb.name)),
                ],
                onChanged: (v) =>
                    setState(() => _cfg = _cfg.copyWith(notebookId: v)),
              ),
            ],
            if (_cfg.sourceType == HomeWidgetSourceType.specificNote) ...[
              const SizedBox(height: 10),
              if (notes.isEmpty)
                const Text(
                  'Nessuna nota disponibile al momento.',
                  style: TextStyle(fontSize: 12),
                )
              else
                DropdownButtonFormField<String>(
                  initialValue: notes.any((n) => n.id == _cfg.noteId)
                      ? _cfg.noteId
                      : notes.first.id,
                  decoration: const InputDecoration(
                    labelText: 'Nota specifica',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final n in notes)
                      DropdownMenuItem(value: n.id, child: Text(n.title)),
                  ],
                  onChanged: (v) =>
                      setState(() => _cfg = _cfg.copyWith(noteId: v)),
                ),
            ],
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Usa colori personalizzati per questo widget'),
              subtitle: const Text(
                'Altrimenti eredita i colori principali dell’app',
              ),
              value: _cfg.useCustomColors,
              onChanged: (v) =>
                  setState(() => _cfg = _cfg.copyWith(useCustomColors: v)),
            ),
            if (_cfg.useCustomColors) ...[
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: Color(_cfg.headerColorValue),
                  radius: 14,
                ),
                title: const Text('Colore intestazione widget'),
                onTap: () async {
                  final c = await _pickColor(
                    'Colore intestazione',
                    _cfg.headerColorValue,
                  );
                  if (c != null) {
                    setState(() => _cfg = _cfg.copyWith(headerColorValue: c));
                  }
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: Color(_cfg.sheetColorValue),
                  radius: 14,
                ),
                title: const Text('Colore foglio widget'),
                onTap: () async {
                  final c = await _pickColor(
                    'Colore foglio',
                    _cfg.sheetColorValue,
                  );
                  if (c != null) {
                    setState(() => _cfg = _cfg.copyWith(sheetColorValue: c));
                  }
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: Color(_cfg.backgroundColorValue),
                  radius: 14,
                ),
                title: const Text('Colore sfondo / cornice'),
                onTap: () async {
                  final c = await _pickColor(
                    'Colore sfondo widget',
                    _cfg.backgroundColorValue,
                  );
                  if (c != null) {
                    setState(
                      () => _cfg = _cfg.copyWith(backgroundColorValue: c),
                    );
                  }
                },
              ),
            ],
            const SizedBox(height: 8),
            Text(
              'Dimensione carattere widget: ${_cfg.fontSizeSp.round()} sp',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            Slider(
              min: 10,
              max: 20,
              divisions: 10,
              value: _cfg.fontSizeSp.clamp(10, 20),
              onChanged: (v) =>
                  setState(() => _cfg = _cfg.copyWith(fontSizeSp: v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Mostra frecce di navigazione (prec/succ)'),
              subtitle: const Text(
                'Sfoglia giorni e settimane direttamente dalla schermata Home',
              ),
              value: _cfg.showNavArrows,
              onChanged: (v) =>
                  setState(() => _cfg = _cfg.copyWith(showNavArrows: v)),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Annulla'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () => Navigator.pop(context, _cfg),
                  child: const Text('Salva'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
