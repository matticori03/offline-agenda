import 'package:flex_color_picker/flex_color_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/models/notebook.dart';
import '../../planner/state/planner_providers.dart';
import '../state/notebooks_providers.dart';
import 'note_editor_pane.dart';
import 'note_editor_screen.dart';

/// Notebook manager, sorted/pinned notes list, multi-select, and adaptive 2-column editor.
class NotebooksScreen extends ConsumerStatefulWidget {
  const NotebooksScreen({super.key});

  @override
  ConsumerState<NotebooksScreen> createState() => _NotebooksScreenState();
}

class _NotebooksScreenState extends ConsumerState<NotebooksScreen> {
  final Set<String> _selectedNoteIds = {};
  final TextEditingController _searchController = TextEditingController();
  bool _isSearching = false;
  String _searchQuery = '';
  String? _selectedNoteId;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _toggleSelection(String noteId) {
    setState(() {
      if (_selectedNoteIds.contains(noteId)) {
        _selectedNoteIds.remove(noteId);
      } else {
        _selectedNoteIds.add(noteId);
      }
    });
  }

  Future<void> _createNoteDialog({
    required String notebookId,
    required bool isTwoColumn,
  }) async {
    final ctrl = TextEditingController();
    int? chosenColor;
    String? errorText;

    final created = await showDialog<Note>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Nuova nota'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: ctrl,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: 'Titolo della nota',
                    errorText: errorText,
                    border: const OutlineInputBorder(),
                  ),
                  onSubmitted: (_) async {
                    final res = await ref
                        .read(notesProvider.notifier)
                        .createNote(
                          notebookId: notebookId,
                          title: ctrl.text,
                          colorValue: chosenColor,
                        );
                    if (!ctx.mounted) return;
                    if (res.error != null) {
                      setDialogState(() => errorText = res.error);
                    } else if (res.note != null) {
                      Navigator.pop(ctx, res.note);
                    }
                  },
                ),
                const SizedBox(height: 12),
                const Text(
                  'Colore (opzionale)',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Nessuno'),
                      selected: chosenColor == null,
                      onSelected: (_) => setDialogState(() => chosenColor = null),
                    ),
                    for (final c in Note.presetColors)
                      InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => setDialogState(() => chosenColor = c),
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: Color(c),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: chosenColor == c
                                  ? Theme.of(context).colorScheme.primary
                                  : Colors.black26,
                              width: chosenColor == c ? 2.5 : 1,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed: () async {
                final res = await ref.read(notesProvider.notifier).createNote(
                      notebookId: notebookId,
                      title: ctrl.text,
                      colorValue: chosenColor,
                    );
                if (!ctx.mounted) return;
                if (res.error != null) {
                  setDialogState(() => errorText = res.error);
                } else if (res.note != null) {
                  Navigator.pop(ctx, res.note);
                }
              },
              child: const Text('Crea'),
            ),
          ],
        ),
      ),
    );

    if (created != null && mounted) {
      if (isTwoColumn) {
        setState(() => _selectedNoteId = created.id);
      } else {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => NoteEditorScreen(noteId: created.id),
          ),
        );
      }
    }
  }

  Future<void> _renameNoteDialog(Note note) async {
    final ctrl = TextEditingController(text: note.title);
    String? errorText;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Rinomina nota'),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            decoration: InputDecoration(
              labelText: 'Titolo',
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
                    .read(notesProvider.notifier)
                    .renameNote(note.id, ctrl.text);
                if (!ctx.mounted) return;
                if (err != null) {
                  setDialogState(() => errorText = err);
                } else {
                  Navigator.pop(ctx);
                }
              },
              child: const Text('Salva'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickNoteColor(Note note) async {
    var selectedColor =
        note.colorValue != null ? Color(note.colorValue!) : Colors.amber.shade100;
    final res = await showDialog<({bool clear, int? color})>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Colore della nota'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ActionChip(
                    avatar: const Icon(Icons.format_color_reset, size: 16),
                    label: const Text('Nessuno'),
                    onPressed: () =>
                        Navigator.pop(ctx, (clear: true, color: null)),
                  ),
                  for (final c in Note.presetColors)
                    InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => Navigator.pop(ctx, (clear: false, color: c)),
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: Color(c),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: note.colorValue == c
                                ? Theme.of(context).colorScheme.primary
                                : Colors.black26,
                            width: note.colorValue == c ? 2.5 : 1,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              ColorPicker(
                color: selectedColor,
                onColorChanged: (c) => selectedColor = c,
                pickersEnabled: const {
                  ColorPickerType.both: false,
                  ColorPickerType.primary: true,
                  ColorPickerType.accent: false,
                  ColorPickerType.wheel: true,
                },
                enableShadesSelection: true,
                heading: const Text('Colore personalizzato'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              ctx,
              (clear: false, color: selectedColor.toARGB32()),
            ),
            child: const Text('Applica'),
          ),
        ],
      ),
    );
    if (res != null) {
      await ref
          .read(notesProvider.notifier)
          .setNoteColor(note.id, res.clear ? null : res.color);
    }
  }

  Future<void> _confirmDeleteSelected(Set<String> ids) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Elimina note'),
        content: Text(
          ids.length == 1
              ? 'Vuoi eliminare la nota selezionata?'
              : 'Vuoi eliminare ${ids.length} note selezionate?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Elimina'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await ref.read(notesProvider.notifier).deleteNotes(ids);
      if (mounted) {
        setState(() {
          if (_selectedNoteId != null && ids.contains(_selectedNoteId)) {
            _selectedNoteId = null;
          }
          _selectedNoteIds.removeAll(ids);
        });
      }
    }
  }

  Future<void> _togglePinSelected(List<Note> visibleNotes) async {
    final selected = visibleNotes
        .where((n) => _selectedNoteIds.contains(n.id))
        .toList();
    if (selected.isEmpty) return;
    final allPinned = selected.every((n) => n.isPinned);
    for (final n in selected) {
      if (allPinned || !n.isPinned) {
        await ref.read(notesProvider.notifier).togglePin(n.id);
      }
    }
    if (mounted) setState(() => _selectedNoteIds.clear());
  }

  Future<void> _showManageNotebooksSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => const _ManageNotebooksSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final notebooks = ref.watch(notebooksProvider);
    final activeNotebook = ref.watch(activeNotebookProvider);
    final notes = ref.watch(activeNotebookNotesProvider);
    final settings = ref.watch(settingsProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final q = _searchQuery.trim().toLowerCase();
    final filteredNotes = q.isEmpty
        ? notes
        : notes
            .where(
              (n) =>
                  n.title.toLowerCase().contains(q) ||
                  n.plainText.toLowerCase().contains(q),
            )
            .toList();

    final isTwoColumn =
        MediaQuery.sizeOf(context).width >= 720 && settings.openNoteBesideList;
    final selectedNote = isTwoColumn && _selectedNoteId != null
        ? filteredNotes.where((n) => n.id == _selectedNoteId).firstOrNull
        : null;

    final inSelection = _selectedNoteIds.isNotEmpty;

    final listPane = filteredNotes.isEmpty
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                q.isNotEmpty
                    ? 'Nessuna nota corrisponde a "$_searchQuery".'
                    : 'Nessuna nota in "${activeNotebook.name}".\nTocca + per crearne una.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          )
        : ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 88),
            itemCount: filteredNotes.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, idx) {
              final note = filteredNotes[idx];
              final isSelectedMulti = _selectedNoteIds.contains(note.id);
              final isOpenInSplit = isTwoColumn && _selectedNoteId == note.id;

              final baseCard = theme.colorScheme.surfaceContainerLow;
              final cardColor = isSelectedMulti
                  ? theme.colorScheme.primaryContainer.withValues(alpha: 0.6)
                  : note.colorValue != null
                      ? Color.lerp(
                          baseCard,
                          Color(note.colorValue!),
                          isDark ? 0.25 : 0.42,
                        )!
                      : baseCard;

              final dateStr =
                  DateFormat('dd MMM, HH:mm', 'it_IT').format(note.updatedAt);

              return Material(
                color: cardColor,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onLongPress: () => _toggleSelection(note.id),
                  onTap: () {
                    if (inSelection) {
                      _toggleSelection(note.id);
                      return;
                    }
                    if (isTwoColumn) {
                      setState(() => _selectedNoteId = note.id);
                    } else {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => NoteEditorScreen(noteId: note.id),
                        ),
                      );
                    }
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isOpenInSplit || isSelectedMulti
                            ? theme.colorScheme.primary
                            : theme.dividerColor.withValues(alpha: 0.25),
                        width: isOpenInSplit || isSelectedMulti ? 1.8 : 1,
                      ),
                    ),
                    padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (note.colorValue != null)
                          Container(
                            width: 4,
                            height: 44,
                            margin: const EdgeInsets.only(right: 10, top: 2),
                            decoration: BoxDecoration(
                              color: Color(note.colorValue!),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        if (inSelection)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: Checkbox(
                              value: isSelectedMulti,
                              onChanged: (_) => _toggleSelection(note.id),
                            ),
                          ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  if (note.isPinned)
                                    Padding(
                                      padding: const EdgeInsets.only(right: 6),
                                      child: Icon(
                                        Icons.push_pin,
                                        size: 16,
                                        color: theme.colorScheme.primary,
                                      ),
                                    ),
                                  Expanded(
                                    child: Text(
                                      note.title,
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                              if (note.plainText.trim().isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  note.plainText.trim(),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 6),
                              Text(
                                dateStr,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant
                                      .withValues(alpha: 0.75),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!inSelection)
                          PopupMenuButton<String>(
                            tooltip: 'Opzioni nota',
                            onSelected: (val) async {
                              switch (val) {
                                case 'pin':
                                  await ref
                                      .read(notesProvider.notifier)
                                      .togglePin(note.id);
                                case 'color':
                                  await _pickNoteColor(note);
                                case 'rename':
                                  await _renameNoteDialog(note);
                                case 'delete':
                                  await _confirmDeleteSelected({note.id});
                              }
                            },
                            itemBuilder: (_) => [
                              PopupMenuItem(
                                value: 'pin',
                                child: Row(
                                  children: [
                                    Icon(
                                      note.isPinned
                                          ? Icons.push_pin_outlined
                                          : Icons.push_pin,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      note.isPinned
                                          ? 'Sblocca nota'
                                          : 'Fissa nota',
                                    ),
                                  ],
                                ),
                              ),
                              const PopupMenuItem(
                                value: 'color',
                                child: Row(
                                  children: [
                                    Icon(Icons.palette_outlined, size: 18),
                                    SizedBox(width: 8),
                                    Text('Colore'),
                                  ],
                                ),
                              ),
                              const PopupMenuItem(
                                value: 'rename',
                                child: Row(
                                  children: [
                                    Icon(Icons.edit_outlined, size: 18),
                                    SizedBox(width: 8),
                                    Text('Rinomina'),
                                  ],
                                ),
                              ),
                              const PopupMenuItem(
                                value: 'delete',
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.delete_outline,
                                      color: Colors.red,
                                      size: 18,
                                    ),
                                    SizedBox(width: 8),
                                    Text('Elimina'),
                                  ],
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );

    return Scaffold(
      appBar: inSelection
          ? AppBar(
              leading: IconButton(
                tooltip: 'Annulla selezione',
                icon: const Icon(Icons.close),
                onPressed: () => setState(() => _selectedNoteIds.clear()),
              ),
              title: Text('${_selectedNoteIds.length} selezionate'),
              actions: [
                IconButton(
                  tooltip: 'Seleziona tutto',
                  icon: const Icon(Icons.select_all),
                  onPressed: () => setState(() {
                    if (_selectedNoteIds.length == filteredNotes.length) {
                      _selectedNoteIds.clear();
                    } else {
                      _selectedNoteIds
                        ..clear()
                        ..addAll(filteredNotes.map((n) => n.id));
                    }
                  }),
                ),
                IconButton(
                  tooltip: 'Fissa / Sblocca',
                  icon: const Icon(Icons.push_pin_outlined),
                  onPressed: () => _togglePinSelected(filteredNotes),
                ),
                IconButton(
                  tooltip: 'Elimina selezionate',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () =>
                      _confirmDeleteSelected(Set.of(_selectedNoteIds)),
                ),
              ],
            )
          : AppBar(
              title: _isSearching
                  ? TextField(
                      controller: _searchController,
                      autofocus: true,
                      decoration: const InputDecoration(
                        hintText: 'Cerca nel blocco note...',
                        border: InputBorder.none,
                      ),
                      onChanged: (val) => setState(() => _searchQuery = val),
                    )
                  : PopupMenuButton<String>(
                      tooltip: 'Cambia blocco note',
                      onSelected: (value) async {
                        if (value == '__manage__') {
                          await _showManageNotebooksSheet();
                        } else {
                          setState(() => _selectedNoteId = null);
                          await ref
                              .read(notebooksProvider.notifier)
                              .selectNotebook(value);
                        }
                      },
                      itemBuilder: (_) => [
                        for (final nb in notebooks)
                          PopupMenuItem(
                            value: nb.id,
                            child: Row(
                              children: [
                                Icon(
                                  Icons.sticky_note_2_outlined,
                                  size: 18,
                                  color: nb.id == activeNotebook.id
                                      ? theme.colorScheme.primary
                                      : null,
                                ),
                                const SizedBox(width: 8),
                                Expanded(child: Text(nb.name)),
                                if (nb.id == activeNotebook.id)
                                  const Icon(Icons.check, size: 18),
                              ],
                            ),
                          ),
                        const PopupMenuDivider(),
                        const PopupMenuItem(
                          value: '__manage__',
                          child: Row(
                            children: [
                              Icon(Icons.folder_open_outlined, size: 18),
                              SizedBox(width: 8),
                              Text('Gestisci blocchi note'),
                            ],
                          ),
                        ),
                      ],
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              activeNotebook.name,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const Icon(Icons.arrow_drop_down),
                        ],
                      ),
                    ),
              actions: [
                IconButton(
                  tooltip: _isSearching ? 'Chiudi ricerca' : 'Cerca note',
                  icon: Icon(_isSearching ? Icons.close : Icons.search),
                  onPressed: () {
                    setState(() {
                      _isSearching = !_isSearching;
                      if (!_isSearching) {
                        _searchController.clear();
                        _searchQuery = '';
                      }
                    });
                  },
                ),
                PopupMenuButton<NoteSortOrder>(
                  tooltip: 'Ordina note',
                  icon: const Icon(Icons.sort),
                  onSelected: (order) => ref
                      .read(settingsProvider.notifier)
                      .update((s) => s.copyWith(noteSortOrder: order)),
                  itemBuilder: (_) => [
                    for (final order in NoteSortOrder.values)
                      PopupMenuItem(
                        value: order,
                        child: Row(
                          children: [
                            Expanded(child: Text(order.labelIt)),
                            if (settings.noteSortOrder == order)
                              const Icon(Icons.check, size: 18),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
      body: isTwoColumn
          ? Row(
              children: [
                SizedBox(width: 340, child: listPane),
                const VerticalDivider(width: 1),
                Expanded(
                  child: selectedNote != null
                      ? NoteEditorPane(
                          key: ValueKey(selectedNote.id),
                          noteId: selectedNote.id,
                          embedded: true,
                          onDeleted: () =>
                              setState(() => _selectedNoteId = null),
                        )
                      : Center(
                          child: Text(
                            "Scegli una nota dall'elenco per aprirla qui",
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                ),
              ],
            )
          : listPane,
      floatingActionButton: inSelection
          ? null
          : FloatingActionButton(
              tooltip: 'Nuova nota',
              onPressed: () => _createNoteDialog(
                notebookId: activeNotebook.id,
                isTwoColumn: isTwoColumn,
              ),
              child: const Icon(Icons.add),
            ),
    );
  }
}

class _ManageNotebooksSheet extends ConsumerStatefulWidget {
  const _ManageNotebooksSheet();

  @override
  ConsumerState<_ManageNotebooksSheet> createState() =>
      _ManageNotebooksSheetState();
}

class _ManageNotebooksSheetState extends ConsumerState<_ManageNotebooksSheet> {
  Future<void> _createNotebook() async {
    final ctrl = TextEditingController();
    String? errText;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Nuovo blocco note'),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            decoration: InputDecoration(
              labelText: 'Nome blocco note',
              errorText: errText,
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
                    .read(notebooksProvider.notifier)
                    .createNotebook(ctrl.text);
                if (!ctx.mounted) return;
                if (err != null) {
                  setDialogState(() => errText = err);
                } else {
                  Navigator.pop(ctx);
                }
              },
              child: const Text('Crea'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _renameNotebook(Notebook nb) async {
    final ctrl = TextEditingController(text: nb.name);
    String? errText;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Rinomina blocco note'),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            decoration: InputDecoration(
              labelText: 'Nome blocco note',
              errorText: errText,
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
                    .read(notebooksProvider.notifier)
                    .renameNotebook(nb.id, ctrl.text);
                if (!ctx.mounted) return;
                if (err != null) {
                  setDialogState(() => errText = err);
                } else {
                  Navigator.pop(ctx);
                }
              },
              child: const Text('Salva'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteNotebook(Notebook nb) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Elimina blocco note'),
        content: Text(
          'Vuoi eliminare "${nb.name}" e tutte le note contenute al suo interno?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Elimina'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      final err =
          await ref.read(notebooksProvider.notifier).deleteNotebook(nb.id);
      if (err != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final notebooks = ref.watch(notebooksProvider);
    final active = ref.watch(activeNotebookProvider);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Gestisci blocchi note',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                ),
                FilledButton.icon(
                  onPressed: _createNotebook,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Nuovo'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 360),
              child: ReorderableListView.builder(
                shrinkWrap: true,
                itemCount: notebooks.length,
                onReorder: (oldIndex, newIndex) => ref
                    .read(notebooksProvider.notifier)
                    .reorderNotebooks(oldIndex, newIndex),
                itemBuilder: (context, idx) {
                  final nb = notebooks[idx];
                  return ListTile(
                    key: ValueKey(nb.id),
                    leading: Icon(
                      Icons.sticky_note_2_outlined,
                      color: nb.id == active.id
                          ? Theme.of(context).colorScheme.primary
                          : null,
                    ),
                    title: Text(nb.name),
                    onTap: () {
                      ref
                          .read(notebooksProvider.notifier)
                          .selectNotebook(nb.id);
                      Navigator.pop(context);
                    },
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Rinomina',
                          icon: const Icon(Icons.edit_outlined, size: 20),
                          onPressed: () => _renameNotebook(nb),
                        ),
                        IconButton(
                          tooltip: 'Elimina',
                          icon: const Icon(Icons.delete_outline, size: 20),
                          onPressed: notebooks.length <= 1
                              ? null
                              : () => _deleteNotebook(nb),
                        ),
                        const Icon(Icons.drag_handle),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
