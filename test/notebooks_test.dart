import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weekly_planner/core/models/notebook.dart';
import 'package:weekly_planner/core/models/rich_document.dart';
import 'package:weekly_planner/data/storage/planner_repository.dart';
import 'package:weekly_planner/features/notebooks/state/notebooks_providers.dart';
import 'package:weekly_planner/features/planner/state/planner_providers.dart';
import 'package:weekly_planner/features/productivity/services/productivity_service.dart';

void main() {
  group('Notebook & Note models', () {
    test('validateName and validateTitle reject empty and duplicates', () {
      final now = DateTime(2026, 12, 16);
      final existingNb = [
        Notebook(
          id: 'nb1',
          name: 'Lavoro',
          sortOrder: 0,
          createdAt: now,
          updatedAt: now,
        ),
      ];
      expect(Notebook.validateName('   ', existingNb), isNotNull);
      expect(Notebook.validateName('lavoro', existingNb), isNotNull);
      expect(
        Notebook.validateName('Lavoro', existingNb, ignoreId: 'nb1'),
        isNull,
      );
      expect(Notebook.validateName('Personale', existingNb), isNull);

      final existingNotes = [
        Note(
          id: 'n1',
          notebookId: 'nb1',
          title: 'Idee App',
          createdAt: now,
          updatedAt: now,
        ),
      ];
      expect(Note.validateTitle('', existingNotes), isNotNull);
      expect(Note.validateTitle('idee app', existingNotes), isNotNull);
      expect(
        Note.validateTitle('Idee App', existingNotes, ignoreId: 'n1'),
        isNull,
      );
      expect(Note.validateTitle('Spesa', existingNotes), isNull);
    });

    test('Notebook and Note roundtrip through JSON', () {
      final created = DateTime(2026, 12, 16, 10, 30);
      final updated = DateTime(2026, 12, 16, 11, 45);
      final nb = Notebook(
        id: 'nb_1',
        name: 'Progetti',
        sortOrder: 2,
        createdAt: created,
        updatedAt: updated,
      );
      final nbRestored = Notebook.fromJson(nb.toJson());
      expect(nbRestored.id, 'nb_1');
      expect(nbRestored.name, 'Progetti');
      expect(nbRestored.sortOrder, 2);

      final noteColored = Note(
        id: 'n_1',
        notebookId: 'nb_1',
        title: 'Note A',
        plainText: 'Ciao mondo',
        deltaJson: SheetDocument.fromDeltaJson(
          null,
          fallbackPlainText: 'Ciao mondo',
        ).toDeltaJson(),
        colorValue: 0xFFFFF59D,
        isPinned: true,
        createdAt: created,
        updatedAt: updated,
      );
      final restoredColored = Note.fromJson(noteColored.toJson());
      expect(restoredColored.colorValue, 0xFFFFF59D);
      expect(restoredColored.isPinned, isTrue);
      expect(restoredColored.plainText, 'Ciao mondo');

      final clearedColor = restoredColored.copyWith(clearColor: true);
      expect(clearedColor.colorValue, isNull);
      final restoredPlain = Note.fromJson(clearedColor.toJson());
      expect(restoredPlain.colorValue, isNull);
    });

    test('sortNotes keeps pinned notes first across all sort orders', () {
      final t1 = DateTime(2026, 12, 10);
      final t2 = DateTime(2026, 12, 12);
      final t3 = DateTime(2026, 12, 14);
      final nA = Note(
        id: 'a',
        notebookId: 'nb',
        title: 'Zeta',
        colorValue: 0xFF90CAF9,
        isPinned: true,
        createdAt: t1,
        updatedAt: t1,
      );
      final nB = Note(
        id: 'b',
        notebookId: 'nb',
        title: 'Alfa',
        colorValue: null,
        isPinned: false,
        createdAt: t3,
        updatedAt: t3,
      );
      final nC = Note(
        id: 'c',
        notebookId: 'nb',
        title: 'Beta',
        colorValue: 0xFFFFAB91,
        isPinned: false,
        createdAt: t2,
        updatedAt: t2,
      );

      final newest = sortNotes([nA, nB, nC], NoteSortOrder.newestFirst);
      expect(newest.map((n) => n.id).toList(), ['a', 'b', 'c']);

      final oldest = sortNotes([nA, nB, nC], NoteSortOrder.oldestFirst);
      expect(oldest.map((n) => n.id).toList(), ['a', 'c', 'b']);

      final asc = sortNotes([nA, nB, nC], NoteSortOrder.titleAsc);
      expect(asc.map((n) => n.id).toList(), ['a', 'b', 'c']);

      final desc = sortNotes([nA, nB, nC], NoteSortOrder.titleDesc);
      expect(desc.map((n) => n.id).toList(), ['a', 'c', 'b']);

      final byColor = sortNotes([nA, nB, nC], NoteSortOrder.byColor);
      expect(byColor.map((n) => n.id).toList(), ['a', 'c', 'b']);
    });
  });

  group('NotebooksNotifier & NotesNotifier + searchAll integration', () {
    test(
        'seeds default notebook, enforces min-1 guard, edits rich doc, pins, deletes, and searches',
        () async {
      final repo = PlannerRepository(InMemoryPlannerStorage());
      final boot = await repo.bootstrap();
      final container = ProviderContainer(
        overrides: [
          repositoryProvider.overrideWithValue(repo),
          bootstrapDataProvider.overrideWithValue(
            BootstrapData(planners: boot.planners, settings: boot.settings),
          ),
        ],
      );
      addTearDown(container.dispose);

      final nbNotifier = container.read(notebooksProvider.notifier);
      final notesNotifier = container.read(notesProvider.notifier);
      await nbNotifier.ensureLoaded();
      await notesNotifier.ensureLoaded();

      expect(container.read(notebooksProvider).length, 1);
      expect(container.read(notebooksProvider).first.name, 'Blocco note');

      // Cannot delete last remaining notebook
      final onlyId = container.read(notebooksProvider).first.id;
      expect(await nbNotifier.deleteNotebook(onlyId), isNotNull);

      // Create second notebook
      expect(await nbNotifier.createNotebook('Ricette'), isNull);
      final nbs = container.read(notebooksProvider);
      expect(nbs.length, 2);
      final recipesId = nbs.last.id;

      // Create notes, edit Delta body, toggle pin
      final r1 = await notesNotifier.createNote(
        notebookId: recipesId,
        title: 'Carbonara',
        colorValue: 0xFFFFF59D,
      );
      expect(r1.error, isNull);
      final n1 = r1.note!;

      final richDoc = SheetDocument(
        lines: [
          SheetLine(
            text: 'Guanciale e pecorino',
            listType: LineListType.unchecked,
            attrs: const TextStyleAttrs(bold: true),
          ),
        ],
      );
      await notesNotifier.updateNoteDocument(n1.id, richDoc);
      await notesNotifier.togglePin(n1.id);

      final sorted = container.read(activeNotebookNotesProvider);
      expect(sorted.length, 1);
      expect(sorted.first.isPinned, isTrue);
      expect(sorted.first.plainText, 'Guanciale e pecorino');
      expect(
        SheetDocument.fromDeltaJson(sorted.first.deltaJson).lines.first.attrs.bold,
        isTrue,
      );

      // Full-text search across notes
      final searchRes = await container
          .read(productivityServiceProvider)
          .searchAll(query: 'guanciale');
      expect(
        searchRes.any(
          (r) =>
              r.matchSource == SearchMatchSource.note &&
              r.noteId == n1.id &&
              r.plannerName == 'Ricette',
        ),
        isTrue,
      );

      // Multi-delete note
      final r2 = await notesNotifier.createNote(
        notebookId: recipesId,
        title: 'Tiramisù',
      );
      await notesNotifier.deleteNotes({n1.id, r2.note!.id});
      expect(container.read(activeNotebookNotesProvider), isEmpty);

      // Deleting non-last notebook removes it cleanly
      expect(await nbNotifier.deleteNotebook(recipesId), isNull);
      expect(container.read(notebooksProvider).length, 1);
    });
  });
}
