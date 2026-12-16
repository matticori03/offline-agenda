import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/planner.dart';
import '../../planner/state/planner_providers.dart';

/// Manage weekly and fixed planners: create, rename, reorder, delete, switch.
class ManagePlannersScreen extends ConsumerWidget {
  const ManagePlannersScreen({super.key});

  Future<void> _showCreateDialog(BuildContext context, WidgetRef ref) async {
    final nameController = TextEditingController();
    var selectedType = PlannerType.weekly;
    String? errorText;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Aggiungi planner'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<PlannerType>(
                segments: const [
                  ButtonSegment(
                    value: PlannerType.weekly,
                    label: Text('Settimanale'),
                    icon: Icon(Icons.date_range),
                  ),
                  ButtonSegment(
                    value: PlannerType.fixed,
                    label: Text('Fisso'),
                    icon: Icon(Icons.repeat),
                  ),
                ],
                selected: {selectedType},
                onSelectionChanged: (v) =>
                    setState(() => selectedType = v.first),
              ),
              const SizedBox(height: 8),
              Text(
                selectedType == PlannerType.weekly
                    ? 'Una nuova pagina ogni settimana con date del calendario.'
                    : 'Una sola settimana che resta uguale, ideale per una routine.',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameController,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Nome del nuovo planner',
                  errorText: errorText,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed: () async {
                final err = await ref
                    .read(plannersProvider.notifier)
                    .createPlanner(
                      name: nameController.text,
                      type: selectedType,
                    );
                if (err != null) {
                  setState(() => errorText = err);
                } else if (ctx.mounted) {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Planner creato con successo'),
                    ),
                  );
                }
              },
              child: const Text('Conferma'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showRenameDialog(
    BuildContext context,
    WidgetRef ref,
    Planner planner,
  ) async {
    final controller = TextEditingController(text: planner.name);
    String? errorText;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Modifica nome'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: InputDecoration(
              labelText: 'Nome del planner',
              errorText: errorText,
              border: const OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed: () async {
                final err = await ref
                    .read(plannersProvider.notifier)
                    .renamePlanner(planner.id, controller.text);
                if (err != null) {
                  setState(() => errorText = err);
                } else if (ctx.mounted) {
                  Navigator.pop(ctx);
                }
              },
              child: const Text('Conferma'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Planner planner,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Avviso'),
        content: Text(
          'Questa azione eliminerà tutti i dati dal planner “${planner.name}”, vuoi continuare?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Elimina'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      final err =
          await ref.read(plannersProvider.notifier).deletePlanner(planner.id);
      if (err != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final planners = ref.watch(plannersProvider);
    final active = ref.watch(activePlannerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Gestisci planner'),
        actions: [
          IconButton(
            tooltip: 'Aggiungi planner',
            icon: const Icon(Icons.add),
            onPressed: () => _showCreateDialog(context, ref),
          ),
        ],
      ),
      body: ReorderableListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: planners.length,
        onReorder: (oldIndex, newIndex) => ref
            .read(plannersProvider.notifier)
            .reorderPlanners(oldIndex, newIndex),
        itemBuilder: (context, index) {
          final p = planners[index];
          final isSelected = p.id == active.id;
          return ListTile(
            key: ValueKey(p.id),
            leading: Icon(
              p.type == PlannerType.weekly ? Icons.date_range : Icons.repeat,
              color: isSelected
                  ? Theme.of(context).colorScheme.primary
                  : null,
            ),
            title: Text(
              p.name,
              style: TextStyle(
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
            subtitle: Text(
              p.type == PlannerType.weekly
                  ? 'Planner settimanale'
                  : 'Planner fisso',
            ),
            selected: isSelected,
            onTap: () async {
              await ref.read(plannersProvider.notifier).selectPlanner(p.id);
              if (context.mounted) Navigator.pop(context);
            },
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Rinomina',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => _showRenameDialog(context, ref, p),
                ),
                IconButton(
                  tooltip: 'Elimina',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _confirmDelete(context, ref, p),
                ),
                const Icon(Icons.drag_handle),
              ],
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCreateDialog(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Nuovo planner'),
      ),
    );
  }
}
