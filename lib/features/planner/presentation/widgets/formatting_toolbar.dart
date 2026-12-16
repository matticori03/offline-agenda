import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/app_strings.dart';
import '../../../../core/models/app_settings.dart';
import '../../../../core/models/handwriting.dart';
import '../../../../core/models/rich_document.dart';
import '../../../handwriting/presentation/handwriting_pad_dialog.dart';
import '../../../media/presentation/media_attachment_picker.dart';
import '../../state/planner_providers.dart';

enum _PaletteMode { none, textColor, bgColor }

/// Configurable bottom rich-text formatting toolbar with quick colors and auto-hide.
class FormattingToolbar extends ConsumerStatefulWidget {
  const FormattingToolbar({super.key});

  @override
  ConsumerState<FormattingToolbar> createState() => _FormattingToolbarState();
}

class _FormattingToolbarState extends ConsumerState<FormattingToolbar> {
  _PaletteMode _paletteMode = _PaletteMode.none;
  int _lastTypingSequence = 0;

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final session = ref.watch(activeEditorProvider);

    if (session.typingSequence != _lastTypingSequence) {
      _lastTypingSequence = session.typingSequence;
      if (_paletteMode != _PaletteMode.none) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() => _paletteMode = _PaletteMode.none);
        });
      }
    }

    if (!settings.showFormattingToolbar || settings.readOnlyLocked) {
      return const SizedBox.shrink();
    }

    final sheetKey = session.sheetKey;
    if (settings.autoHideToolbar && sheetKey == null) {
      return const SizedBox.shrink();
    }

    if (sheetKey == null) {
      return Material(
        elevation: 4,
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        child: SizedBox(
          height: 44,
          child: Center(
            child: Text(
              'Tocca un foglio per formattare il testo'.tr,
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ),
      );
    }

    ref.watch(daySheetProvider(sheetKey));
    final notifier = ref.read(daySheetProvider(sheetKey).notifier);
    final doc = notifier.currentDocument;
    final lineIdx = session.lineIndex.clamp(0, doc.lines.length - 1);
    final line = doc.lines[lineIdx];

    void updateLine(SheetLine Function(SheetLine l) fn) {
      final latest = notifier.currentDocument;
      final idx = session.lineIndex.clamp(0, latest.lines.length - 1);
      notifier.updateDocument(latest.updateLine(idx, fn));
    }

    final items = settings.toolbarOrder.where((item) {
      if (settings.hiddenToolbarItems.contains(item)) return false;
      if (!settings.enableQuickColorShortcuts &&
          (item == EditorToolbarItem.quickColor1 ||
              item == EditorToolbarItem.quickColor2 ||
              item == EditorToolbarItem.quickColor3)) {
        return false;
      }
      return true;
    }).toList();

    return Material(
      elevation: 6,
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_paletteMode != _PaletteMode.none)
              _buildPaletteStrip(
                context,
                settings,
                _paletteMode == _PaletteMode.textColor,
                onPick: (colorVal) {
                  updateLine(
                    (l) => l.copyWith(
                      attrs: _paletteMode == _PaletteMode.textColor
                          ? (colorVal == null
                              ? l.attrs.copyWith(clearColor: true)
                              : l.attrs.copyWith(colorValue: colorVal))
                          : (colorVal == null
                              ? l.attrs.copyWith(clearBgColor: true)
                              : l.attrs.copyWith(bgColorValue: colorVal)),
                    ),
                  );
                  setState(() => _paletteMode = _PaletteMode.none);
                },
              ),
            SizedBox(
              height: 46,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(width: 2),
                itemBuilder: (context, i) {
                  final item = items[i];
                  return _buildButton(
                    context,
                    item,
                    settings,
                    sheetKey,
                    lineIdx,
                    notifier,
                    line,
                    updateLine,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaletteStrip(
    BuildContext context,
    AppSettings settings,
    bool isTextColor,
    {required ValueChanged<int?> onPick}
  ) {
    final colors = isTextColor
        ? settings.textColorPalette
        : settings.highlightColorPalette;
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.3),
          ),
        ),
      ),
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          Center(
            child: ActionChip(
              label: const Text('Elimina colore', style: TextStyle(fontSize: 11)),
              visualDensity: VisualDensity.compact,
              onPressed: () => onPick(null),
            ),
          ),
          const SizedBox(width: 6),
          for (final c in colors)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => onPick(c),
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: Color(c),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Theme.of(context).dividerColor,
                        width: 1.2,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildButton(
    BuildContext context,
    EditorToolbarItem item,
    AppSettings settings,
    SheetKey sheetKey,
    int lineIdx,
    DaySheetNotifier notifier,
    SheetLine line,
    void Function(SheetLine Function(SheetLine l) fn) updateLine,
  ) {
    final primary = Theme.of(context).colorScheme.primary;
    switch (item) {
      case EditorToolbarItem.undo:
        return IconButton(
          tooltip: 'Annulla',
          icon: const Icon(Icons.undo, size: 20),
          onPressed: notifier.canUndo ? () => notifier.undo() : null,
        );
      case EditorToolbarItem.redo:
        return IconButton(
          tooltip: 'Ripeti',
          icon: const Icon(Icons.redo, size: 20),
          onPressed: notifier.canRedo ? () => notifier.redo() : null,
        );
      case EditorToolbarItem.bold:
        return IconButton(
          tooltip: item.labelIt,
          color: line.attrs.bold ? primary : null,
          icon: const Icon(Icons.format_bold, size: 20),
          onPressed: () => updateLine(
            (l) => l.copyWith(attrs: l.attrs.copyWith(bold: !l.attrs.bold)),
          ),
        );
      case EditorToolbarItem.italic:
        return IconButton(
          tooltip: item.labelIt,
          color: line.attrs.italic ? primary : null,
          icon: const Icon(Icons.format_italic, size: 20),
          onPressed: () => updateLine(
            (l) =>
                l.copyWith(attrs: l.attrs.copyWith(italic: !l.attrs.italic)),
          ),
        );
      case EditorToolbarItem.underline:
        return IconButton(
          tooltip: item.labelIt,
          color: line.attrs.underline ? primary : null,
          icon: const Icon(Icons.format_underlined, size: 20),
          onPressed: () => updateLine(
            (l) => l.copyWith(
              attrs: l.attrs.copyWith(underline: !l.attrs.underline),
            ),
          ),
        );
      case EditorToolbarItem.strikethrough:
        return IconButton(
          tooltip: item.labelIt,
          color: line.attrs.strikethrough ? primary : null,
          icon: const Icon(Icons.format_strikethrough, size: 20),
          onPressed: () => updateLine(
            (l) => l.copyWith(
              attrs: l.attrs.copyWith(strikethrough: !l.attrs.strikethrough),
            ),
          ),
        );
      case EditorToolbarItem.textColor:
        return IconButton(
          tooltip: item.labelIt,
          color: _paletteMode == _PaletteMode.textColor
              ? primary
              : (line.attrs.colorValue != null
                  ? Color(line.attrs.colorValue!)
                  : null),
          icon: const Icon(Icons.format_color_text, size: 20),
          onPressed: () => setState(() {
            _paletteMode = _paletteMode == _PaletteMode.textColor
                ? _PaletteMode.none
                : _PaletteMode.textColor;
          }),
        );
      case EditorToolbarItem.bgColor:
        return IconButton(
          tooltip: item.labelIt,
          color: _paletteMode == _PaletteMode.bgColor ? primary : null,
          icon: const Icon(Icons.format_color_fill, size: 20),
          onPressed: () => setState(() {
            _paletteMode = _paletteMode == _PaletteMode.bgColor
                ? _PaletteMode.none
                : _PaletteMode.bgColor;
          }),
        );
      case EditorToolbarItem.quickColor1:
      case EditorToolbarItem.quickColor2:
      case EditorToolbarItem.quickColor3:
        final colorIdx = item == EditorToolbarItem.quickColor1
            ? 0
            : (item == EditorToolbarItem.quickColor2 ? 1 : 2);
        final cVal = settings.quickColorValues[colorIdx];
        final isActive = line.attrs.colorValue == cVal;
        return IconButton(
          tooltip: 'Applica colore ${colorIdx + 1}',
          onPressed: () => updateLine(
            (l) => l.copyWith(
              attrs: isActive
                  ? l.attrs.copyWith(clearColor: true)
                  : l.attrs.copyWith(colorValue: cVal),
            ),
          ),
          icon: Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: Color(cVal),
              shape: BoxShape.circle,
              border: Border.all(
                color: isActive ? primary : Colors.white,
                width: isActive ? 2.5 : 1.2,
              ),
            ),
          ),
        );
      case EditorToolbarItem.align:
        final icon = switch (line.alignment) {
          LineAlignment.left => Icons.format_align_left,
          LineAlignment.center => Icons.format_align_center,
          LineAlignment.right => Icons.format_align_right,
          LineAlignment.justify => Icons.format_align_justify,
        };
        return IconButton(
          tooltip: '${item.labelIt}: ${line.alignment.labelIt}',
          icon: Icon(icon, size: 20),
          onPressed: () {
            final nextIdx =
                (line.alignment.index + 1) % LineAlignment.values.length;
            updateLine(
              (l) => l.copyWith(alignment: LineAlignment.values[nextIdx]),
            );
          },
        );
      case EditorToolbarItem.bulletList:
        return IconButton(
          tooltip: item.labelIt,
          color: line.listType == LineListType.bullet ? primary : null,
          icon: const Icon(Icons.format_list_bulleted, size: 20),
          onPressed: () => updateLine(
            (l) => l.copyWith(
              listType: l.listType == LineListType.bullet
                  ? LineListType.none
                  : LineListType.bullet,
            ),
          ),
        );
      case EditorToolbarItem.numberedList:
        return IconButton(
          tooltip: item.labelIt,
          color: line.listType == LineListType.numbered ? primary : null,
          icon: const Icon(Icons.format_list_numbered, size: 20),
          onPressed: () => updateLine(
            (l) => l.copyWith(
              listType: l.listType == LineListType.numbered
                  ? LineListType.none
                  : LineListType.numbered,
            ),
          ),
        );
      case EditorToolbarItem.checkboxList:
        return IconButton(
          tooltip: item.labelIt,
          color: line.listType.isCheckbox ? primary : null,
          icon: const Icon(Icons.check_box_outlined, size: 20),
          onPressed: () => updateLine(
            (l) => l.copyWith(
              listType: l.listType.isCheckbox
                  ? LineListType.none
                  : LineListType.unchecked,
            ),
          ),
        );
      case EditorToolbarItem.attachMedia:
        return IconButton(
          tooltip: item.labelIt,
          icon: const Icon(Icons.attach_file, size: 20),
          onPressed: () => showAttachmentPickerSheet(
            context: context,
            ref: ref,
            sheetKey: sheetKey,
            insertAfterLineIndex: lineIdx,
          ),
        );
      case EditorToolbarItem.handwriting:
        return IconButton(
          tooltip: item.labelIt,
          icon: const Icon(Icons.draw_outlined, size: 20),
          onPressed: () async {
            if (settings.handwritingMode == HandwritingMode.disabled) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Attiva la scrittura a mano in Impostazioni → Scrittura a mano e allegati.',
                  ),
                ),
              );
              return;
            }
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
            final latest = notifier.currentDocument;
            if (res.convertedText != null && res.convertedText!.isNotEmpty) {
              await notifier.updateDocument(
                latest.insertLine(
                  lineIdx + 1,
                  SheetLine(text: res.convertedText!),
                ),
              );
            } else if (res.block != null) {
              await ref
                  .read(handwritingBlockProvider(res.block!.id).notifier)
                  .save(res.block!);
              await notifier.updateDocument(
                latest.insertLine(
                  lineIdx + 1,
                  SheetLine(handwritingBlockId: res.block!.id),
                ),
              );
            }
          },
        );
      case EditorToolbarItem.clearFormatting:
        return IconButton(
          tooltip: item.labelIt,
          icon: const Icon(Icons.format_clear, size: 20),
          onPressed: () => updateLine(
            (l) => l.copyWith(
              attrs: const TextStyleAttrs(),
              alignment: LineAlignment.left,
            ),
          ),
        );
    }
  }
}
