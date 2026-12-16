import 'package:flex_color_picker/flex_color_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/models/app_settings.dart';
import '../../../core/models/notebook.dart';
import '../../../core/models/rich_document.dart';
import '../../export/services/pdf_export_service.dart';
import '../../handwriting/presentation/direct_ink_overlay.dart';
import '../../handwriting/presentation/handwriting_inline_widget.dart';
import '../../handwriting/presentation/handwriting_pad_dialog.dart';
import '../../media/presentation/inline_attachment_widget.dart';
import '../../media/presentation/media_attachment_picker.dart';
import '../../planner/state/planner_providers.dart';
import '../state/notebooks_providers.dart';

/// Reusable rich-text, checklist, media and handwriting editor for a [Note].
class NoteEditorPane extends ConsumerStatefulWidget {
  const NoteEditorPane({
    super.key,
    required this.noteId,
    this.onDeleted,
    this.embedded = false,
  });

  final String noteId;
  final VoidCallback? onDeleted;
  final bool embedded;

  @override
  ConsumerState<NoteEditorPane> createState() => _NoteEditorPaneState();
}

class _NoteEditorPaneState extends ConsumerState<NoteEditorPane> {
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, FocusNode> _focusNodes = {};
  final List<SheetDocument> _undoStack = [];
  final List<SheetDocument> _redoStack = [];

  late SheetDocument _doc;
  String? _loadedDeltaJson;
  int _activeLineIndex = 0;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    _doc = SheetDocument.empty();
  }

  @override
  void didUpdateWidget(covariant NoteEditorPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.noteId != widget.noteId) {
      _clearEditors();
      _undoStack.clear();
      _redoStack.clear();
      _loadedDeltaJson = null;
      _activeLineIndex = 0;
    }
  }

  @override
  void dispose() {
    _clearEditors();
    super.dispose();
  }

  void _clearEditors() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    for (final f in _focusNodes.values) {
      f.dispose();
    }
    _controllers.clear();
    _focusNodes.clear();
  }

  void _syncFromNote(Note note) {
    if (_loadedDeltaJson == note.deltaJson && note.deltaJson != null) {
      return;
    }
    _syncing = true;
    _doc = SheetDocument.fromDeltaJson(
      note.deltaJson,
      fallbackPlainText: note.plainText,
    );
    _loadedDeltaJson = note.deltaJson;

    final liveIds = _doc.lines.map((l) => l.id).toSet();
    final staleIds =
        _controllers.keys.where((id) => !liveIds.contains(id)).toList();
    for (final id in staleIds) {
      _controllers.remove(id)?.dispose();
      _focusNodes.remove(id)?.dispose();
    }

    for (final line in _doc.lines) {
      final ctrl = _controllers[line.id];
      if (ctrl != null && ctrl.text != line.text) {
        ctrl.text = line.text;
      }
    }
    if (_activeLineIndex >= _doc.lines.length) {
      _activeLineIndex = _doc.lines.isEmpty ? 0 : _doc.lines.length - 1;
    }
    _syncing = false;
  }

  TextEditingController _controllerFor(SheetLine line) {
    return _controllers.putIfAbsent(
      line.id,
      () => TextEditingController(text: line.text),
    );
  }

  FocusNode _focusNodeFor(SheetLine line, int index) {
    return _focusNodes.putIfAbsent(line.id, () {
      final fn = FocusNode();
      fn.addListener(() {
        if (fn.hasFocus && mounted) {
          final currentIdx = _doc.lines.indexWhere((l) => l.id == line.id);
          if (currentIdx != -1) {
            setState(() => _activeLineIndex = currentIdx);
          }
        }
      });
      return fn;
    });
  }

  Future<void> _commitDoc(
    SheetDocument next, {
    bool recordUndo = true,
  }) async {
    if (recordUndo && next != _doc) {
      _undoStack.add(_doc);
      if (_undoStack.length > 50) _undoStack.removeAt(0);
      _redoStack.clear();
    }
    setState(() {
      _doc = next;
      _loadedDeltaJson = next.toDeltaJson();
    });
    await ref
        .read(notesProvider.notifier)
        .updateNoteDocument(widget.noteId, next);
  }

  Future<void> _undo() async {
    if (_undoStack.isEmpty) return;
    _redoStack.add(_doc);
    final prev = _undoStack.removeLast();
    _syncing = true;
    setState(() {
      _doc = prev;
      _loadedDeltaJson = prev.toDeltaJson();
      for (final line in _doc.lines) {
        _controllers[line.id]?.text = line.text;
      }
    });
    _syncing = false;
    await ref
        .read(notesProvider.notifier)
        .updateNoteDocument(widget.noteId, prev);
  }

  Future<void> _redo() async {
    if (_redoStack.isEmpty) return;
    _undoStack.add(_doc);
    final next = _redoStack.removeLast();
    _syncing = true;
    setState(() {
      _doc = next;
      _loadedDeltaJson = next.toDeltaJson();
      for (final line in _doc.lines) {
        _controllers[line.id]?.text = line.text;
      }
    });
    _syncing = false;
    await ref
        .read(notesProvider.notifier)
        .updateNoteDocument(widget.noteId, next);
  }

  void _handleLineChanged(int lineIndex, String value) {
    if (_syncing) return;
    if (value.contains('\n')) {
      final parts = value.split('\n');
      final first = parts.first;
      final rest = parts.sublist(1);
      final current = _doc.lines[lineIndex];
      final carryType = current.listType == LineListType.checked
          ? LineListType.unchecked
          : current.listType;

      // Exiting an empty list line turns it into plain text instead of spawning another bullet.
      if (first.isEmpty &&
          rest.length == 1 &&
          rest.first.isEmpty &&
          current.listType != LineListType.none) {
        _controllers[current.id]?.text = '';
        _commitDoc(
          _doc.updateLine(
            lineIndex,
            (l) => l.copyWith(text: '', listType: LineListType.none),
          ),
        );
        return;
      }

      _controllers[current.id]?.text = first;
      _controllers[current.id]?.selection =
          TextSelection.collapsed(offset: first.length);

      var nextDoc = _doc.updateLine(lineIndex, (l) => l.copyWith(text: first));
      SheetLine? insertedTarget;
      var insertIdx = lineIndex + 1;
      for (final seg in rest) {
        final newLine = SheetLine(
          text: seg,
          listType: carryType,
          attrs: current.attrs,
          alignment: current.alignment,
        );
        nextDoc = nextDoc.insertLine(insertIdx, newLine);
        insertedTarget = newLine;
        insertIdx++;
      }
      _commitDoc(nextDoc);
      if (insertedTarget != null) {
        final target = insertedTarget;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _focusNodes[target.id]?.requestFocus();
          }
        });
      }
      return;
    }

    _commitDoc(
      _doc.updateLine(lineIndex, (l) => l.copyWith(text: value)),
      recordUndo: false,
    );
  }

  void _handleEmptyBackspace(int lineIndex) {
    if (_doc.lines.length <= 1) {
      if (_doc.lines.first.listType != LineListType.none) {
        _commitDoc(
          _doc.updateLine(
            0,
            (l) => l.copyWith(listType: LineListType.none),
          ),
        );
      }
      return;
    }
    final prevLine = lineIndex > 0 ? _doc.lines[lineIndex - 1] : null;
    final nextDoc = _doc.removeLine(lineIndex);
    _commitDoc(nextDoc);
    if (prevLine != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _focusNodes[prevLine.id]?.requestFocus();
        }
      });
    }
  }

  void _transformActiveLine(SheetLine Function(SheetLine) transform) {
    if (_doc.lines.isEmpty) return;
    final idx = _activeLineIndex.clamp(0, _doc.lines.length - 1);
    _commitDoc(_doc.updateLine(idx, transform));
  }

  Future<void> _renameNoteDialog(Note note) async {
    final ctrl = TextEditingController(text: note.title);
    String? errorText;
    final saved = await showDialog<bool>(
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
            onSubmitted: (_) async {
              final err = await ref
                  .read(notesProvider.notifier)
                  .renameNote(note.id, ctrl.text);
              if (!ctx.mounted) return;
              if (err != null) {
                setDialogState(() => errorText = err);
              } else {
                Navigator.pop(ctx, true);
              }
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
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
                  Navigator.pop(ctx, true);
                }
              },
              child: const Text('Salva'),
            ),
          ],
        ),
      ),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Titolo aggiornato')),
      );
    }
  }

  Future<void> _pickNoteColor(Note note) async {
    var selectedColor =
        note.colorValue != null ? Color(note.colorValue!) : Colors.amber.shade100;
    final result = await showDialog<({bool clear, int? color})>(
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
                        width: 32,
                        height: 32,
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

    if (result != null) {
      await ref
          .read(notesProvider.notifier)
          .setNoteColor(note.id, result.clear ? null : result.color);
    }
  }

  Future<void> _attachMedia(Note note) async {
    final att = await pickAndImportAttachment(
      context: context,
      ref: ref,
      sheetId: 'note::${note.id}',
    );
    if (att == null) return;
    final idx = (_activeLineIndex + 1).clamp(0, _doc.lines.length);
    await _commitDoc(_doc.insertLine(idx, SheetLine(attachmentId: att.id)));
  }

  Future<void> _insertHandwriting(AppSettings settings) async {
    final res = await showDialog<HandwritingPadResult>(
      context: context,
      builder: (_) => HandwritingPadDialog(
        mode: settings.handwritingMode,
        writeWithFinger: settings.writeWithFinger,
        initialColorValue: settings.inkColorValue,
        initialStrokeWidth: settings.inkStrokeWidth,
      ),
    );
    if (res == null) return;
    final idx = (_activeLineIndex + 1).clamp(0, _doc.lines.length);
    if (res.block != null) {
      final block = res.block!;
      await ref.read(handwritingBlockProvider(block.id).notifier).save(block);
      await _commitDoc(
        _doc.insertLine(idx, SheetLine(handwritingBlockId: block.id)),
      );
    } else if (res.convertedText != null &&
        res.convertedText!.trim().isNotEmpty) {
      await _commitDoc(
        _doc.insertLine(idx, SheetLine(text: res.convertedText!.trim())),
      );
    }
  }

  Future<void> _confirmDeleteNote(Note note) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Elimina nota'),
        content: Text('Vuoi eliminare la nota "${note.title}"?'),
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
      await ref.read(notesProvider.notifier).deleteNotes({note.id});
      widget.onDeleted?.call();
    }
  }

  Future<void> _pickLineTextOrBgColor({
    required bool isBg,
    required List<int> palette,
  }) async {
    final chosen = await showDialog<({bool clear, int? color})>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isBg ? 'Evidenziazione testo' : 'Colore del testo'),
        content: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ActionChip(
              avatar: const Icon(Icons.format_color_reset, size: 16),
              label: const Text('Predefinito'),
              onPressed: () => Navigator.pop(ctx, (clear: true, color: null)),
            ),
            for (final c in palette)
              InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => Navigator.pop(ctx, (clear: false, color: c)),
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: Color(c),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.black26),
                  ),
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annulla'),
          ),
        ],
      ),
    );
    if (chosen == null) return;
    _transformActiveLine(
      (l) => l.copyWith(
        attrs: isBg
            ? l.attrs.copyWith(
                bgColorValue: chosen.color,
                clearBgColor: chosen.clear,
              )
            : l.attrs.copyWith(
                colorValue: chosen.color,
                clearColor: chosen.clear,
              ),
      ),
    );
  }

  Future<void> _shareText(Note note) async {
    final body = _doc.toPlainText().trim();
    final text = body.isEmpty ? note.title : '${note.title}\n\n$body';
    await SharePlus.instance.share(ShareParams(text: text, subject: note.title));
  }

  Future<void> _exportNotePdf(Note note) async {
    const pdfService = PdfExportService();
    final bytes = await pdfService.buildNotePdf(note);
    final safeName = note.title.replaceAll(RegExp(r'\s+'), '_');
    await pdfService.shareBytes(
      bytes,
      fileName: '${safeName.isEmpty ? "nota" : safeName}.pdf',
      mimeType: 'application/pdf',
    );
  }

  TextAlign _mapAlign(LineAlignment align) => switch (align) {
        LineAlignment.left => TextAlign.left,
        LineAlignment.center => TextAlign.center,
        LineAlignment.right => TextAlign.right,
        LineAlignment.justify => TextAlign.justify,
      };

  @override
  Widget build(BuildContext context) {
    final note =
        ref.watch(notesProvider).where((n) => n.id == widget.noteId).firstOrNull;
    if (note == null) {
      return const Center(
        child: Text('Nota non trovata o eliminata'),
      );
    }

    _syncFromNote(note);

    final settings = ref.watch(settingsProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final readOnly = settings.readOnlyLocked;

    final baseSurface = isDark
        ? theme.colorScheme.surface
        : Color(settings.sheetColorValue);
    final surfaceBg = note.colorValue != null
        ? Color.lerp(baseSurface, Color(note.colorValue!), isDark ? 0.22 : 0.38)!
        : baseSurface;
    final textColor =
        theme.colorScheme.onSurface;

    final activeLine = _doc.lines.isNotEmpty
        ? _doc.lines[_activeLineIndex.clamp(0, _doc.lines.length - 1)]
        : SheetLine();
    final visibleIndices = _doc.visibleLineIndices();

    return Container(
      color: surfaceBg,
      child: Column(
        children: [
          // Note header bar
          Material(
            color: Colors.transparent,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: readOnly ? null : () => _renameNoteDialog(note),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 4,
                        ),
                        child: Text(
                          note.title,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            fontFamily: settings.fontFamily,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: note.isPinned ? 'Sblocca nota' : 'Fissa nota',
                    icon: Icon(
                      note.isPinned ? Icons.push_pin : Icons.push_pin_outlined,
                      color: note.isPinned ? theme.colorScheme.primary : null,
                    ),
                    onPressed: () =>
                        ref.read(notesProvider.notifier).togglePin(note.id),
                  ),
                  IconButton(
                    tooltip: 'Colore nota',
                    icon: Icon(
                      Icons.palette_outlined,
                      color: note.colorValue != null
                          ? Color(note.colorValue!)
                          : null,
                    ),
                    onPressed: readOnly ? null : () => _pickNoteColor(note),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Azioni nota',
                    onSelected: (val) {
                      switch (val) {
                        case 'rename':
                          _renameNoteDialog(note);
                        case 'share':
                          _shareText(note);
                        case 'export_pdf':
                          _exportNotePdf(note);
                        case 'delete':
                          _confirmDeleteNote(note);
                      }
                    },
                    itemBuilder: (_) => [
                      if (!readOnly)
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
                        value: 'share',
                        child: Row(
                          children: [
                            Icon(Icons.share_outlined, size: 18),
                            SizedBox(width: 8),
                            Text('Condividi testo'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'export_pdf',
                        child: Row(
                          children: [
                            Icon(Icons.picture_as_pdf_outlined, size: 18),
                            SizedBox(width: 8),
                            Text('Esporta PDF'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete_outline, color: Colors.red, size: 18),
                            SizedBox(width: 8),
                            Text('Elimina nota'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          // Formatting toolbar
          if (!readOnly)
            Container(
              height: 44,
              decoration: BoxDecoration(
                border: Border.symmetric(
                  horizontal: BorderSide(
                    color: theme.dividerColor.withValues(alpha: 0.25),
                  ),
                ),
              ),
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                children: [
                  IconButton(
                    tooltip: 'Annulla',
                    icon: const Icon(Icons.undo, size: 20),
                    onPressed: _undoStack.isEmpty ? null : _undo,
                  ),
                  IconButton(
                    tooltip: 'Ripeti',
                    icon: const Icon(Icons.redo, size: 20),
                    onPressed: _redoStack.isEmpty ? null : _redo,
                  ),
                  IconButton(
                    tooltip: 'Grassetto',
                    icon: const Icon(Icons.format_bold, size: 20),
                    color: activeLine.attrs.bold ? theme.colorScheme.primary : null,
                    onPressed: () => _transformActiveLine(
                      (l) => l.copyWith(
                        attrs: l.attrs.copyWith(bold: !l.attrs.bold),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Corsivo',
                    icon: const Icon(Icons.format_italic, size: 20),
                    color: activeLine.attrs.italic ? theme.colorScheme.primary : null,
                    onPressed: () => _transformActiveLine(
                      (l) => l.copyWith(
                        attrs: l.attrs.copyWith(italic: !l.attrs.italic),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Sottolineato',
                    icon: const Icon(Icons.format_underlined, size: 20),
                    color: activeLine.attrs.underline
                        ? theme.colorScheme.primary
                        : null,
                    onPressed: () => _transformActiveLine(
                      (l) => l.copyWith(
                        attrs: l.attrs.copyWith(underline: !l.attrs.underline),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Barrato',
                    icon: const Icon(Icons.format_strikethrough, size: 20),
                    color: activeLine.attrs.strikethrough
                        ? theme.colorScheme.primary
                        : null,
                    onPressed: () => _transformActiveLine(
                      (l) => l.copyWith(
                        attrs: l.attrs
                            .copyWith(strikethrough: !l.attrs.strikethrough),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Colore del testo',
                    icon: Icon(
                      Icons.format_color_text,
                      size: 20,
                      color: activeLine.attrs.colorValue != null
                          ? Color(activeLine.attrs.colorValue!)
                          : null,
                    ),
                    onPressed: () => _pickLineTextOrBgColor(
                      isBg: false,
                      palette: settings.textColorPalette,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Colore di sfondo del testo',
                    icon: Icon(
                      Icons.format_color_fill,
                      size: 20,
                      color: activeLine.attrs.bgColorValue != null
                          ? Color(activeLine.attrs.bgColorValue!)
                          : null,
                    ),
                    onPressed: () => _pickLineTextOrBgColor(
                      isBg: true,
                      palette: settings.highlightColorPalette,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Elenco caselle di controllo',
                    icon: const Icon(Icons.check_box_outlined, size: 20),
                    color: activeLine.listType.isCheckbox
                        ? theme.colorScheme.primary
                        : null,
                    onPressed: () => _transformActiveLine(
                      (l) => l.copyWith(
                        listType: l.listType.isCheckbox
                            ? LineListType.none
                            : LineListType.unchecked,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Elenco puntato',
                    icon: const Icon(Icons.format_list_bulleted, size: 20),
                    color: activeLine.listType == LineListType.bullet
                        ? theme.colorScheme.primary
                        : null,
                    onPressed: () => _transformActiveLine(
                      (l) => l.copyWith(
                        listType: l.listType == LineListType.bullet
                            ? LineListType.none
                            : LineListType.bullet,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Elenco numerato',
                    icon: const Icon(Icons.format_list_numbered, size: 20),
                    color: activeLine.listType == LineListType.numbered
                        ? theme.colorScheme.primary
                        : null,
                    onPressed: () => _transformActiveLine(
                      (l) => l.copyWith(
                        listType: l.listType == LineListType.numbered
                            ? LineListType.none
                            : LineListType.numbered,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Allineamento',
                    icon: const Icon(Icons.format_align_left, size: 20),
                    onPressed: () => _transformActiveLine((l) {
                      const values = LineAlignment.values;
                      final next =
                          values[(l.alignment.index + 1) % values.length];
                      return l.copyWith(alignment: next);
                    }),
                  ),
                  IconButton(
                    tooltip: 'Allega file',
                    icon: const Icon(Icons.attach_file, size: 20),
                    onPressed: () => _attachMedia(note),
                  ),
                  IconButton(
                    tooltip: 'Scrittura a mano',
                    icon: const Icon(Icons.draw_outlined, size: 20),
                    onPressed: () => _insertHandwriting(settings),
                  ),
                  IconButton(
                    tooltip: 'Cancella formattazione riga',
                    icon: const Icon(Icons.format_clear, size: 20),
                    onPressed: () => _transformActiveLine(
                      (l) => l.copyWith(
                        attrs: const TextStyleAttrs(),
                        alignment: LineAlignment.left,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          // Editor body
          Expanded(
            child: DirectInkOverlay(
              mode: settings.handwritingMode,
              writeWithFinger: settings.writeWithFinger,
              readOnly: readOnly,
              inkColorValue: settings.inkColorValue,
              inkStrokeWidth: settings.inkStrokeWidth,
              onCommitText: (text) async {
                final isSingleEmpty = _doc.lines.length == 1 &&
                    _doc.lines.first.text.trim().isEmpty &&
                    !_doc.lines.first.isEmbed;
                final next = isSingleEmpty
                    ? _doc.updateLine(0, (l) => l.copyWith(text: text))
                    : _doc.insertLine(_doc.lines.length, SheetLine(text: text));
                await _commitDoc(next);
              },
              onCommitInkBlock: (block) async {
                await ref
                    .read(handwritingBlockProvider(block.id).notifier)
                    .save(block);
                final isSingleEmpty = _doc.lines.length == 1 &&
                    _doc.lines.first.text.trim().isEmpty &&
                    !_doc.lines.first.isEmbed;
                final inkLine = SheetLine(handwritingBlockId: block.id);
                final next = isSingleEmpty
                    ? SheetDocument(lines: [inkLine])
                    : _doc.insertLine(_doc.lines.length, inkLine);
                await _commitDoc(next);
              },
              onBackgroundRecognized: (blockId, rec) => ref
                  .read(handwritingBlockProvider(blockId).notifier)
                  .updateRecognizedText(rec),
              builder: (context, isDrawing) => GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () {
                  if (_doc.lines.isNotEmpty) {
                    _focusNodes[_doc.lines.last.id]?.requestFocus();
                  }
                },
                child: ListView.builder(
                  physics:
                      isDrawing ? const NeverScrollableScrollPhysics() : null,
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 48),
                  itemCount: visibleIndices.length,
                  itemBuilder: (context, idxPos) {
                    final lineIndex = visibleIndices[idxPos];
                    final line = _doc.lines[lineIndex];

                    if (line.attachmentId != null) {
                      return InlineAttachmentWidget(
                        key: ValueKey('att_${line.id}'),
                        attachmentId: line.attachmentId!,
                        sheetId: 'note::${note.id}',
                        readOnly: readOnly,
                        onRemove: () => _commitDoc(_doc.removeLine(lineIndex)),
                      );
                    }

                    if (line.handwritingBlockId != null) {
                      return HandwritingInlineWidget(
                        key: ValueKey('hw_${line.id}'),
                        blockId: line.handwritingBlockId!,
                        readOnly: readOnly,
                        onRemove: () => _commitDoc(_doc.removeLine(lineIndex)),
                        onConvertToText: (text) => _commitDoc(
                          _doc.updateLine(
                            lineIndex,
                            (l) => l.copyWith(
                              text: text,
                              clearHandwritingBlockId: true,
                            ),
                          ),
                        ),
                      );
                    }

                  final isChecked = line.listType == LineListType.checked;
                  final decorations = <TextDecoration>[];
                  if (line.attrs.underline) {
                    decorations.add(TextDecoration.underline);
                  }
                  if (line.attrs.strikethrough ||
                      (isChecked && settings.strikethroughCompletedTasks)) {
                    decorations.add(TextDecoration.lineThrough);
                  }

                  final resolvedColor = isChecked
                      ? Color(settings.completedTaskColorValue)
                      : (line.attrs.colorValue != null
                          ? Color(line.attrs.colorValue!)
                          : textColor);

                  final textStyle = TextStyle(
                    fontFamily: settings.fontFamily,
                    fontSize: settings.fontSize,
                    height: 1.4,
                    fontWeight:
                        line.attrs.bold ? FontWeight.bold : FontWeight.normal,
                    fontStyle:
                        line.attrs.italic ? FontStyle.italic : FontStyle.normal,
                    decoration: decorations.isEmpty
                        ? TextDecoration.none
                        : TextDecoration.combine(decorations),
                    color: resolvedColor,
                    backgroundColor: line.attrs.bgColorValue != null
                        ? Color(line.attrs.bgColorValue!)
                        : null,
                  );

                  final controller = _controllerFor(line);
                  final focusNode = _focusNodeFor(line, lineIndex);
                  final isCollapsible = settings.enableCollapsibleChecklists &&
                      _doc.isCollapsibleHeading(lineIndex);

                  Widget? leading;
                  if (line.listType.isCheckbox) {
                    leading = Padding(
                      padding: const EdgeInsets.only(right: 6, top: 2),
                      child: SizedBox(
                        width: 24 * settings.checkboxScale,
                        height: 24 * settings.checkboxScale,
                        child: Transform.scale(
                          scale: settings.checkboxScale,
                          child: Checkbox(
                            value: isChecked,
                            activeColor: Color(settings.checkboxColorValue),
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            visualDensity: VisualDensity.compact,
                            onChanged: readOnly
                                ? null
                                : (_) => _commitDoc(
                                      _doc.toggleCheckbox(
                                        lineIndex,
                                        moveCompletedToBottom:
                                            settings.moveCompletedToBottom,
                                      ),
                                    ),
                          ),
                        ),
                      ),
                    );
                  } else if (line.listType == LineListType.bullet) {
                    leading = Padding(
                      padding: const EdgeInsets.only(right: 8, top: 2),
                      child: Text(
                        '•',
                        style: TextStyle(
                          fontSize: settings.fontSize + 2,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                    );
                  } else if (line.listType == LineListType.numbered) {
                    leading = Padding(
                      padding: const EdgeInsets.only(right: 8, top: 2),
                      child: Text(
                        '${_doc.numberedIndexFor(lineIndex)}.',
                        style: TextStyle(
                          fontSize: settings.fontSize - 1,
                          fontWeight: FontWeight.w600,
                          color: textColor.withValues(alpha: 0.8),
                        ),
                      ),
                    );
                  }

                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (leading != null) leading,
                        Expanded(
                          child: Focus(
                            onKeyEvent: (_, event) {
                              if (event is KeyDownEvent &&
                                  event.logicalKey ==
                                      LogicalKeyboardKey.backspace &&
                                  controller.text.isEmpty &&
                                  !readOnly) {
                                _handleEmptyBackspace(lineIndex);
                                return KeyEventResult.handled;
                              }
                              return KeyEventResult.ignored;
                            },
                            child: TextField(
                              controller: controller,
                              focusNode: focusNode,
                              readOnly: readOnly,
                              maxLines: null,
                              keyboardType: TextInputType.multiline,
                              textAlign: _mapAlign(line.alignment),
                              style: textStyle,
                              decoration: InputDecoration(
                                border: InputBorder.none,
                                isCollapsed: true,
                                contentPadding:
                                    const EdgeInsets.symmetric(vertical: 3),
                                hintText: lineIndex == 0 && _doc.lines.length == 1
                                    ? 'Scrivi qui la tua nota...'
                                    : null,
                              ),
                              onChanged: (val) =>
                                  _handleLineChanged(lineIndex, val),
                            ),
                          ),
                        ),
                        if (isCollapsible)
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            iconSize: 18,
                            tooltip: line.collapsed
                                ? 'Espandi elenco'
                                : 'Comprimi elenco',
                            icon: Icon(
                              line.collapsed
                                  ? Icons.expand_more
                                  : Icons.expand_less,
                            ),
                            onPressed: () => _commitDoc(
                              _doc.updateLine(
                                lineIndex,
                                (l) => l.copyWith(collapsed: !l.collapsed),
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
            ),
          ),
        ],
      ),
    );
  }
}
