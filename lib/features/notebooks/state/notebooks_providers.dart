import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/models/notebook.dart';
import '../../../core/models/rich_document.dart';
import '../../../data/storage/planner_repository.dart';
import '../../planner/state/planner_providers.dart';

/// Fallback placeholder while async notebook load completes.
Notebook _fallbackNotebook() {
  final now = DateTime.fromMillisecondsSinceEpoch(0);
  return Notebook(
    id: 'nb_default',
    name: 'Blocco note',
    sortOrder: 0,
    createdAt: now,
    updatedAt: now,
  );
}

/// Manages the ordered list of independent [Notebook] containers.
class NotebooksNotifier extends StateNotifier<List<Notebook>> {
  NotebooksNotifier(this._repository, this._ref) : super(const []) {
    _loadFuture = _load();
  }

  final PlannerRepository _repository;
  final Ref _ref;
  static const Uuid _uuid = Uuid();
  bool _hasLocalMutation = false;
  late final Future<void> _loadFuture;

  Future<void> ensureLoaded() => _loadFuture;

  Future<void> _load() async {
    final loaded = await _repository.loadNotebooks();
    if (_hasLocalMutation || !mounted) return;
    if (loaded.isEmpty) {
      final now = DateTime.now();
      final def = Notebook(
        id: 'nb_default',
        name: 'Blocco note',
        sortOrder: 0,
        createdAt: now,
        updatedAt: now,
      );
      state = [def];
      await _repository.saveNotebooks(state);
    } else {
      state = loaded;
    }
  }

  Future<String?> createNotebook(String name) async {
    await ensureLoaded();
    final err = Notebook.validateName(name, state);
    if (err != null) return err;

    _hasLocalMutation = true;
    final now = DateTime.now();
    final created = Notebook(
      id: _uuid.v4(),
      name: name.trim(),
      sortOrder: state.length,
      createdAt: now,
      updatedAt: now,
    );
    final next = [...state, created];
    state = next;
    await _repository.saveNotebooks(next);
    await selectNotebook(created.id);
    return null;
  }

  Future<String?> renameNotebook(String id, String newName) async {
    await ensureLoaded();
    final err = Notebook.validateName(newName, state, ignoreId: id);
    if (err != null) return err;

    _hasLocalMutation = true;
    final now = DateTime.now();
    final next = [
      for (final nb in state)
        if (nb.id == id)
          nb.copyWith(name: newName.trim(), updatedAt: now)
        else
          nb,
    ];
    state = next;
    await _repository.saveNotebooks(next);
    return null;
  }

  Future<void> reorderNotebooks(int oldIndex, int newIndex) async {
    await ensureLoaded();
    _hasLocalMutation = true;
    final list = List<Notebook>.from(state);
    if (newIndex > oldIndex) newIndex -= 1;
    final item = list.removeAt(oldIndex);
    list.insert(newIndex, item);
    final reindexed = [
      for (var i = 0; i < list.length; i++) list[i].copyWith(sortOrder: i),
    ];
    state = reindexed;
    await _repository.saveNotebooks(reindexed);
  }

  Future<String?> deleteNotebook(String id) async {
    await ensureLoaded();
    if (state.length <= 1) {
      return 'Deve esserci almeno 1 blocco note';
    }
    _hasLocalMutation = true;
    final filtered = state.where((nb) => nb.id != id).toList();
    final reindexed = [
      for (var i = 0; i < filtered.length; i++)
        filtered[i].copyWith(sortOrder: i),
    ];
    state = reindexed;
    await _repository.saveNotebooks(reindexed);
    await _ref.read(notesProvider.notifier).deleteNotesForNotebook(id);

    final activeId = _ref.read(settingsProvider).activeNotebookId;
    if (activeId == id || !reindexed.any((nb) => nb.id == activeId)) {
      await selectNotebook(reindexed.first.id);
    }
    return null;
  }

  Future<void> selectNotebook(String id) async {
    await _ref
        .read(settingsProvider.notifier)
        .update((s) => s.copyWith(activeNotebookId: id));
  }
}

final notebooksProvider =
    StateNotifierProvider<NotebooksNotifier, List<Notebook>>((ref) {
  final repo = ref.watch(repositoryProvider);
  return NotebooksNotifier(repo, ref);
});

/// Currently selected notebook (falls back safely during bootstrap).
final activeNotebookProvider = Provider<Notebook>((ref) {
  final notebooks = ref.watch(notebooksProvider);
  final activeId = ref.watch(settingsProvider.select((s) => s.activeNotebookId));
  if (notebooks.isEmpty) {
    return _fallbackNotebook();
  }
  return notebooks.firstWhere(
    (n) => n.id == activeId,
    orElse: () => notebooks.first,
  );
});

/// Manages all [Note] entities across notebooks.
class NotesNotifier extends StateNotifier<List<Note>> {
  NotesNotifier(this._repository) : super(const []) {
    _loadFuture = _load();
  }

  final PlannerRepository _repository;
  static const Uuid _uuid = Uuid();
  bool _hasLocalMutation = false;
  late final Future<void> _loadFuture;

  Future<void> ensureLoaded() => _loadFuture;

  Future<void> _load() async {
    final loaded = await _repository.loadNotes();
    if (!_hasLocalMutation && mounted) {
      state = loaded;
    }
  }

  Future<({Note? note, String? error})> createNote({
    required String notebookId,
    required String title,
    int? colorValue,
  }) async {
    await ensureLoaded();
    final existingInNotebook = state.where((n) => n.notebookId == notebookId);
    final err = Note.validateTitle(title, existingInNotebook);
    if (err != null) return (note: null, error: err);

    _hasLocalMutation = true;
    final now = DateTime.now();
    final created = Note(
      id: _uuid.v4(),
      notebookId: notebookId,
      title: title.trim(),
      plainText: '',
      deltaJson: SheetDocument.empty().toDeltaJson(),
      colorValue: colorValue,
      isPinned: false,
      createdAt: now,
      updatedAt: now,
    );
    state = [created, ...state];
    await _repository.saveNote(created);
    return (note: created, error: null);
  }

  Future<void> updateNote(Note updated) async {
    await ensureLoaded();
    _hasLocalMutation = true;
    final stamped = updated.copyWith(updatedAt: DateTime.now());
    state = [
      for (final n in state)
        if (n.id == stamped.id) stamped else n,
    ];
    await _repository.saveNote(stamped);
  }

  Future<void> updateNoteDocument(String noteId, SheetDocument doc) async {
    await ensureLoaded();
    final current = state.where((n) => n.id == noteId).firstOrNull;
    if (current == null) return;
    _hasLocalMutation = true;
    final updated = current.copyWith(
      deltaJson: doc.toDeltaJson(),
      plainText: doc.toPlainText(),
      updatedAt: DateTime.now(),
    );
    state = [
      for (final n in state)
        if (n.id == noteId) updated else n,
    ];
    await _repository.saveNote(updated);
  }

  Future<String?> renameNote(String noteId, String newTitle) async {
    await ensureLoaded();
    final current = state.where((n) => n.id == noteId).firstOrNull;
    if (current == null) return 'Nota non trovata';
    final err = Note.validateTitle(
      newTitle,
      state.where((n) => n.notebookId == current.notebookId),
      ignoreId: noteId,
    );
    if (err != null) return err;

    _hasLocalMutation = true;
    final updated = current.copyWith(
      title: newTitle.trim(),
      updatedAt: DateTime.now(),
    );
    state = [
      for (final n in state)
        if (n.id == noteId) updated else n,
    ];
    await _repository.saveNote(updated);
    return null;
  }

  Future<void> togglePin(String noteId) async {
    await ensureLoaded();
    final current = state.where((n) => n.id == noteId).firstOrNull;
    if (current == null) return;
    _hasLocalMutation = true;
    final updated = current.copyWith(
      isPinned: !current.isPinned,
      updatedAt: DateTime.now(),
    );
    state = [
      for (final n in state)
        if (n.id == noteId) updated else n,
    ];
    await _repository.saveNote(updated);
  }

  Future<void> setNoteColor(String noteId, int? colorValue) async {
    await ensureLoaded();
    final current = state.where((n) => n.id == noteId).firstOrNull;
    if (current == null) return;
    _hasLocalMutation = true;
    final updated = current.copyWith(
      colorValue: colorValue,
      clearColor: colorValue == null,
      updatedAt: DateTime.now(),
    );
    state = [
      for (final n in state)
        if (n.id == noteId) updated else n,
    ];
    await _repository.saveNote(updated);
  }

  Future<void> deleteNotes(Set<String> ids) async {
    if (ids.isEmpty) return;
    await ensureLoaded();
    _hasLocalMutation = true;
    state = state.where((n) => !ids.contains(n.id)).toList();
    await _repository.deleteNotes(ids);
  }

  Future<void> deleteNotesForNotebook(String notebookId) async {
    await ensureLoaded();
    _hasLocalMutation = true;
    state = state.where((n) => n.notebookId != notebookId).toList();
    await _repository.deleteNotesForNotebook(notebookId);
  }
}

final notesProvider =
    StateNotifierProvider<NotesNotifier, List<Note>>((ref) {
  final repo = ref.watch(repositoryProvider);
  return NotesNotifier(repo);
});

/// Sorted notes for the currently selected [Notebook], keeping pinned notes first.
final activeNotebookNotesProvider = Provider<List<Note>>((ref) {
  final activeNotebook = ref.watch(activeNotebookProvider);
  final notes = ref.watch(notesProvider);
  final sortOrder = ref.watch(settingsProvider.select((s) => s.noteSortOrder));
  return sortNotes(
    notes.where((n) => n.notebookId == activeNotebook.id),
    sortOrder,
  );
});
