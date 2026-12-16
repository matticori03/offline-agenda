import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/calendar/calendar_systems.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/models/app_settings.dart';
import '../../../../core/models/day_sheet.dart';
import '../../../../core/models/planner.dart';
import '../../../../core/models/rich_document.dart';
import '../../../handwriting/presentation/direct_ink_overlay.dart';
import '../../../handwriting/presentation/handwriting_inline_widget.dart';
import '../../../holidays/state/holidays_provider.dart';
import '../../../media/presentation/inline_attachment_widget.dart';
import '../../../reminders/presentation/reminder_editor_sheet.dart';
import '../../state/planner_providers.dart';

/// Payload carried when dragging a checkbox task within or across sheets.
@immutable
class DraggedTaskPayload {
  const DraggedTaskPayload({
    required this.sourceKey,
    required this.lineIndex,
    required this.previewText,
  });

  final SheetKey sourceKey;
  final int lineIndex;
  final String previewText;
}

/// Single day paper sheet card with rich lines, drag-drop checklists, and aligned time column.
class DaySheetCard extends ConsumerStatefulWidget {
  const DaySheetCard({
    super.key,
    required this.planner,
    required this.dateKey,
    required this.weekday,
    this.date,
    this.onHeaderTap,
    this.compact = false,
  });

  final Planner planner;
  final String dateKey;
  final int weekday;
  final DateTime? date;
  final VoidCallback? onHeaderTap;
  final bool compact;

  @override
  ConsumerState<DaySheetCard> createState() => _DaySheetCardState();
}

class _DaySheetCardState extends ConsumerState<DaySheetCard> {
  final ScrollController _scrollController = ScrollController();
  final Map<String, TextEditingController> _lineControllers = {};
  final Map<String, TextEditingController> _timeControllers = {};
  final Map<String, FocusNode> _lineFocusNodes = {};
  bool _hasScrollOverflow = false;
  bool _isDragOver = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_checkOverflow);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_checkOverflow);
    _scrollController.dispose();
    for (final c in _lineControllers.values) {
      c.dispose();
    }
    for (final c in _timeControllers.values) {
      c.dispose();
    }
    for (final f in _lineFocusNodes.values) {
      f.dispose();
    }
    super.dispose();
  }

  void _checkOverflow() {
    if (!_scrollController.hasClients) return;
    final max = _scrollController.position.maxScrollExtent;
    final offset = _scrollController.offset;
    final shouldShow = max > 4 && offset < max - 4;
    if (shouldShow != _hasScrollOverflow && mounted) {
      setState(() => _hasScrollOverflow = shouldShow);
    }
  }

  TextEditingController _controllerFor(SheetLine line) {
    final existing = _lineControllers[line.id];
    if (existing != null) {
      if (existing.text != line.text) {
        existing.value = TextEditingValue(
          text: line.text,
          selection: TextSelection.collapsed(offset: line.text.length),
        );
      }
      return existing;
    }
    final created = TextEditingController(text: line.text);
    _lineControllers[line.id] = created;
    return created;
  }

  TextEditingController _timeControllerFor(SheetLine line) {
    final existing = _timeControllers[line.id];
    if (existing != null) {
      if (existing.text != line.timeText) {
        existing.text = line.timeText;
      }
      return existing;
    }
    final created = TextEditingController(text: line.timeText);
    _timeControllers[line.id] = created;
    return created;
  }

  FocusNode _focusNodeFor(SheetKey key, SheetLine line, int lineIndex) {
    final existing = _lineFocusNodes[line.id];
    if (existing != null) return existing;
    final node = FocusNode();
    node.addListener(() {
      if (node.hasFocus && mounted) {
        ref
            .read(activeEditorProvider.notifier)
            .focusLine(key, lineIndex);
      }
    });
    _lineFocusNodes[line.id] = node;
    return node;
  }

  void _pruneUnusedControllers(SheetDocument doc) {
    final activeIds = doc.lines.map((l) => l.id).toSet();
    final staleIds =
        _lineControllers.keys.where((id) => !activeIds.contains(id)).toList();
    for (final id in staleIds) {
      _lineControllers.remove(id)?.dispose();
      _timeControllers.remove(id)?.dispose();
      _lineFocusNodes.remove(id)?.dispose();
    }
  }

  FontWeight _mapBoldWeight(int weight) {
    if (weight >= 800) return FontWeight.w800;
    if (weight >= 700) return FontWeight.w700;
    if (weight >= 600) return FontWeight.w600;
    return FontWeight.w500;
  }

  TextAlign _mapAlign(LineAlignment alignment) {
    switch (alignment) {
      case LineAlignment.left:
        return TextAlign.left;
      case LineAlignment.center:
        return TextAlign.center;
      case LineAlignment.right:
        return TextAlign.right;
      case LineAlignment.justify:
        return TextAlign.justify;
    }
  }

  Future<void> _handleLineTextChanged({
    required SheetKey sheetKey,
    required DaySheetNotifier notifier,
    required SheetDocument doc,
    required int lineIndex,
    required String value,
    required AppSettings settings,
  }) async {
    ref.read(activeEditorProvider.notifier).notifyTyping();

    if (!value.contains('\n')) {
      await notifier.updateDocument(
        doc.updateLine(lineIndex, (l) => l.copyWith(text: value)),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) => _checkOverflow());
      return;
    }

    // Enter pressed: split line at newline.
    final parts = value.split('\n');
    final before = parts.first;
    final after = parts.sublist(1).join(' ');
    final currentLine = doc.lines[lineIndex];

    // If pressing Enter on an empty list item, exit list mode instead of adding another item.
    if (before.trim().isEmpty &&
        after.isEmpty &&
        currentLine.listType != LineListType.none) {
      await notifier.updateDocument(
        doc.updateLine(
          lineIndex,
          (l) => l.copyWith(text: '', listType: LineListType.none),
        ),
      );
      return;
    }

    final nextListType = currentLine.listType == LineListType.checked
        ? LineListType.unchecked
        : currentLine.listType;
    final newLine = SheetLine(
      text: after,
      attrs: settings.stickyFormatting
          ? currentLine.attrs
          : const TextStyleAttrs(),
      listType: nextListType,
      alignment: settings.stickyFormatting
          ? currentLine.alignment
          : LineAlignment.left,
    );

    final updated = doc
        .updateLine(lineIndex, (l) => l.copyWith(text: before))
        .insertLine(lineIndex + 1, newLine);
    await notifier.updateDocument(updated);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _lineFocusNodes[newLine.id]?.requestFocus();
      ref
          .read(activeEditorProvider.notifier)
          .focusLine(sheetKey, lineIndex + 1);
      _checkOverflow();
    });
  }

  Future<void> _handleEmptyLineBackspace({
    required SheetKey sheetKey,
    required DaySheetNotifier notifier,
    required SheetDocument doc,
    required int lineIndex,
  }) async {
    final line = doc.lines[lineIndex];
    if (line.listType != LineListType.none) {
      await notifier.updateDocument(
        doc.updateLine(lineIndex, (l) => l.copyWith(listType: LineListType.none)),
      );
      return;
    }
    if (doc.lines.length <= 1 || lineIndex == 0) return;
    final prevLine = doc.lines[lineIndex - 1];
    await notifier.updateDocument(doc.removeLine(lineIndex));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _lineFocusNodes[prevLine.id]?.requestFocus();
      ref
          .read(activeEditorProvider.notifier)
          .focusLine(sheetKey, lineIndex - 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final effective = ref.watch(effectiveSettingsProvider(widget.planner.id));
    final key = SheetKey(plannerId: widget.planner.id, dateKey: widget.dateKey);
    ref.watch(daySheetProvider(key));
    final notifier = ref.read(daySheetProvider(key).notifier);
    final doc = notifier.currentDocument;
    _pruneUnusedControllers(doc);

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sheetBg =
        isDark ? const Color(0xFF1E1F22) : Color(effective.sheetColorValue);
    final textColor =
        isDark ? const Color(0xFFECEEF1) : const Color(0xFF1E2022);
    final lineColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.08);

    final today = CalendarUtils.dateOnly(DateTime.now());
    final isToday =
        widget.date != null && CalendarUtils.dateOnly(widget.date!) == today;

    final holidays = ref.watch(
      holidaysForSheetProvider(
        (plannerId: widget.planner.id, dateKey: widget.dateKey),
      ),
    );
    final isHoliday = holidays.isNotEmpty;
    final effectiveReadOnly = settings.readOnlyLocked;

    Color headerBg;
    if (isHoliday && (!isDark || settings.holidayApplyHeaderInDarkMode)) {
      headerBg = Color(settings.holidayHeaderColorValue)
          .withValues(alpha: isDark ? 0.38 : 0.26);
    } else if (isDark) {
      headerBg = isToday
          ? Color(settings.todayHeaderColorValue).withValues(alpha: 0.35)
          : const Color(0xFF282A2F);
    } else if (isToday) {
      headerBg = Color(settings.todayHeaderColorValue).withValues(alpha: 0.22);
    } else if (settings.weekdayHeaderColors.containsKey(widget.weekday)) {
      headerBg = Color(settings.weekdayHeaderColors[widget.weekday]!)
          .withValues(alpha: 0.22);
    } else {
      headerBg = Color(effective.appColorValue).withValues(alpha: 0.14);
    }

    final weekdayLabel = CalendarUtils.weekdayName(
      widget.weekday,
      abbreviated: settings.abbreviatedDate && widget.compact,
    );

    String? dateLabel;
    String? gregorianLabel;
    if (widget.date != null) {
      dateLabel = CalendarUtils.formatSheetDate(
        widget.date!,
        calendarSystem: settings.calendarSystem,
        hijriOffsetDays: settings.hijriOffsetDays,
        abbreviated: settings.abbreviatedDate,
      );
      if (settings.calendarSystem != CalendarSystem.gregorian &&
          settings.showGregorianDate) {
        gregorianLabel = CalendarUtils.formatSheetDate(
          widget.date!,
          calendarSystem: CalendarSystem.gregorian,
          abbreviated: true,
        );
      }
    }

    final headerWeight = _mapBoldWeight(settings.headerBoldWeight);
    final lineHeightPx = settings.fontSize * 1.45;
    final visibleIndices = doc.visibleLineIndices();

    return RepaintBoundary(
      child: DragTarget<DraggedTaskPayload>(
      onWillAcceptWithDetails: (details) => !effectiveReadOnly,
      onMove: (_) {
        if (!_isDragOver) setState(() => _isDragOver = true);
      },
      onLeave: (_) {
        if (_isDragOver) setState(() => _isDragOver = false);
      },
      onAcceptWithDetails: (details) async {
        setState(() => _isDragOver = false);
        await ref.read(sheetOperationsProvider).moveTaskBetweenSheets(
              fromKey: details.data.sourceKey,
              fromLineIndex: details.data.lineIndex,
              toKey: key,
            );
      },
      builder: (context, candidateData, rejectedData) => Card(
        margin: const EdgeInsets.all(2.5),
        elevation: _isDragOver ? 4 : 1,
        clipBehavior: Clip.antiAlias,
        color: sheetBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(
            color: _isDragOver
                ? Color(effective.appColorValue)
                : (isHoliday && (!isDark || settings.holidayApplyHeaderInDarkMode)
                    ? Color(settings.holidayHeaderColorValue)
                    : (isToday
                        ? Color(settings.todayHeaderColorValue)
                        : Theme.of(context).dividerColor.withValues(alpha: 0.25))),
            width: _isDragOver || isToday || isHoliday ? 1.8 : 0.8,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: widget.onHeaderTap,
              child: Container(
                color: headerBg,
                padding: EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: widget.compact ? 4 : 6,
                ),
                child: Row(
                  children: [
                    if (isToday && settings.todayIndicatorIcon.iconData != null)
                      Padding(
                        padding: const EdgeInsets.only(right: 5),
                        child: Icon(
                          settings.todayIndicatorIcon.iconData,
                          size: settings.headerFontSize + 1,
                          color: Color(settings.todayHeaderColorValue),
                        ),
                      ),
                    Expanded(
                      child: Text(
                        dateLabel == null
                            ? weekdayLabel
                            : '$weekdayLabel, $dateLabel',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: settings.fontFamily,
                          fontSize: settings.headerFontSize,
                          fontWeight: headerWeight,
                          color: settings.improveDateVisibility && !isDark
                              ? Colors.black87
                              : textColor,
                        ),
                      ),
                    ),
                    if (gregorianLabel != null)
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: Text(
                          gregorianLabel,
                          style: TextStyle(
                            fontSize:
                                (settings.headerFontSize - 3).clamp(10, 14),
                            color: textColor.withValues(alpha: 0.65),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Stack(
                children: [
                  if (settings.showSheetLines)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: _RuledLinesPainter(
                            lineColor: lineColor,
                            lineSpacing: lineHeightPx,
                            topOffset: 6,
                          ),
                        ),
                      ),
                    ),
                  DirectInkOverlay(
                    mode: settings.handwritingMode,
                    writeWithFinger: settings.writeWithFinger,
                    readOnly: effectiveReadOnly,
                    inkColorValue: settings.inkColorValue,
                    inkStrokeWidth: settings.inkStrokeWidth,
                    onCommitText: (text) async {
                      final latest = notifier.currentDocument;
                      final isSingleEmpty = latest.lines.length == 1 &&
                          latest.lines.first.text.trim().isEmpty &&
                          !latest.lines.first.isEmbed;
                      final next = isSingleEmpty
                          ? latest.updateLine(0, (l) => l.copyWith(text: text))
                          : latest.insertLine(
                              latest.lines.length,
                              SheetLine(text: text),
                            );
                      await notifier.updateDocument(next);
                    },
                    onCommitInkBlock: (block) async {
                      await ref
                          .read(handwritingBlockProvider(block.id).notifier)
                          .save(block);
                      final latest = notifier.currentDocument;
                      final isSingleEmpty = latest.lines.length == 1 &&
                          latest.lines.first.text.trim().isEmpty &&
                          !latest.lines.first.isEmbed;
                      final inkLine = SheetLine(handwritingBlockId: block.id);
                      final next = isSingleEmpty
                          ? SheetDocument(lines: [inkLine])
                          : latest.insertLine(latest.lines.length, inkLine);
                      await notifier.updateDocument(next);
                    },
                    onBackgroundRecognized: (blockId, rec) => ref
                        .read(handwritingBlockProvider(blockId).notifier)
                        .updateRecognizedText(rec),
                    builder: (context, isDrawing) => GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onTap: () {
                        if (visibleIndices.isNotEmpty) {
                          final lastIdx = visibleIndices.last;
                          final lastLine = doc.lines[lastIdx];
                          _lineFocusNodes[lastLine.id]?.requestFocus();
                          ref
                              .read(activeEditorProvider.notifier)
                              .focusLine(key, lastIdx);
                        }
                      },
                      child: ListView.builder(
                        controller: _scrollController,
                        physics: isDrawing
                            ? const NeverScrollableScrollPhysics()
                            : null,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        itemCount: visibleIndices.length,
                        itemBuilder: (context, visPos) {
                          final lineIndex = visibleIndices[visPos];
                          final line = doc.lines[lineIndex];
                          return _buildLineRow(
                            context: context,
                            sheetKey: key,
                            notifier: notifier,
                            doc: doc,
                            lineIndex: lineIndex,
                            line: line,
                            settings: settings,
                            effective: effective,
                            textColor: textColor,
                            lineColor: lineColor,
                            readOnly: effectiveReadOnly,
                          );
                        },
                      ),
                    ),
                  ),
                  if (settings.showScrollOverflowArrow && _hasScrollOverflow)
                    Positioned(
                      right: 6,
                      bottom: 6,
                      child: GestureDetector(
                        onTap: () {
                          _scrollController.animateTo(
                            (_scrollController.offset + 80).clamp(
                              0.0,
                              _scrollController.position.maxScrollExtent,
                            ),
                            duration: const Duration(milliseconds: 200),
                            curve: Curves.easeOut,
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: Color(effective.appColorValue)
                                .withValues(alpha: 0.85),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.keyboard_arrow_down,
                            size: 16,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildLineRow({
    required BuildContext context,
    required SheetKey sheetKey,
    required DaySheetNotifier notifier,
    required SheetDocument doc,
    required int lineIndex,
    required SheetLine line,
    required AppSettings settings,
    required EffectivePlannerSettings effective,
    required Color textColor,
    required Color lineColor,
    required bool readOnly,
  }) {
    if (line.attachmentId != null) {
      return InlineAttachmentWidget(
        attachmentId: line.attachmentId!,
        sheetId: DaySheet.composeId(sheetKey.plannerId, sheetKey.dateKey),
        readOnly: readOnly,
      );
    }
    if (line.handwritingBlockId != null) {
      return HandwritingInlineWidget(
        blockId: line.handwritingBlockId!,
        readOnly: readOnly,
        onRemove: () => notifier.updateDocument(doc.removeLine(lineIndex)),
        onConvertToText: (text) => notifier.updateDocument(
          doc.updateLine(
            lineIndex,
            (l) => l.copyWith(text: text, clearHandwritingBlockId: true),
          ),
        ),
      );
    }

    final isChecked = line.listType == LineListType.checked;
    final isCollapsible = settings.enableCollapsibleChecklists &&
        doc.isCollapsibleHeading(lineIndex);
    final hiddenChildCount =
        isCollapsible && line.collapsed ? doc.checklistChildCount(lineIndex) : 0;

    final decorations = <TextDecoration>[];
    if (line.attrs.underline) decorations.add(TextDecoration.underline);
    if (line.attrs.strikethrough ||
        (isChecked && settings.strikethroughCompletedTasks)) {
      decorations.add(TextDecoration.lineThrough);
    }

    final resolvedTextColor = isChecked
        ? Color(settings.completedTaskColorValue)
        : (line.attrs.colorValue != null
            ? Color(line.attrs.colorValue!)
            : textColor);

    final textStyle = TextStyle(
      fontFamily: settings.fontFamily,
      fontSize: settings.fontSize,
      height: 1.35,
      fontWeight: line.attrs.bold ? FontWeight.bold : FontWeight.normal,
      fontStyle: line.attrs.italic ? FontStyle.italic : FontStyle.normal,
      decoration: decorations.isEmpty
          ? TextDecoration.none
          : TextDecoration.combine(decorations),
      color: resolvedTextColor,
      backgroundColor:
          line.attrs.bgColorValue != null ? Color(line.attrs.bgColorValue!) : null,
    );

    final controller = _controllerFor(line);
    final focusNode = _focusNodeFor(sheetKey, line, lineIndex);

    Widget? leadingPrefix;
    if (line.listType.isCheckbox) {
      final checkboxWidget = SizedBox(
        width: 24 * settings.checkboxScale,
        height: 24 * settings.checkboxScale,
        child: Transform.scale(
          scale: settings.checkboxScale,
          child: Checkbox(
            value: isChecked,
            activeColor: Color(settings.checkboxColorValue),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: VisualDensity.compact,
            onChanged: readOnly
                ? null
                : (_) {
                    notifier.updateDocument(
                      doc.toggleCheckbox(
                        lineIndex,
                        moveCompletedToBottom: settings.moveCompletedToBottom,
                      ),
                    );
                  },
          ),
        ),
      );

      if (settings.enableDragReorderCheckboxes && !readOnly) {
        leadingPrefix = LongPressDraggable<DraggedTaskPayload>(
          data: DraggedTaskPayload(
            sourceKey: sheetKey,
            lineIndex: lineIndex,
            previewText: line.text.isEmpty ? 'Attività'.tr : line.text,
          ),
          feedback: Material(
            elevation: 6,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Color(effective.appColorValue),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                line.text.isEmpty ? 'Attività'.tr : line.text,
                style: const TextStyle(color: Colors.white, fontSize: 13),
              ),
            ),
          ),
          childWhenDragging: Opacity(opacity: 0.3, child: checkboxWidget),
          child: Padding(
            padding: const EdgeInsets.only(right: 4),
            child: checkboxWidget,
          ),
        );
      } else {
        leadingPrefix = Padding(
          padding: const EdgeInsets.only(right: 4),
          child: checkboxWidget,
        );
      }
    } else if (line.listType == LineListType.bullet) {
      leadingPrefix = Padding(
        padding: const EdgeInsets.only(right: 6, top: 2),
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
      leadingPrefix = Padding(
        padding: const EdgeInsets.only(right: 6, top: 2),
        child: Text(
          '${doc.numberedIndexFor(lineIndex)}.',
          style: TextStyle(
            fontSize: settings.fontSize - 1,
            fontWeight: FontWeight.w600,
            color: textColor.withValues(alpha: 0.8),
          ),
        ),
      );
    }

    final rowContent = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (effective.showTimeColumn)
          Container(
            width: widget.compact ? 44 : 58,
            margin: const EdgeInsets.only(right: 6),
            padding: const EdgeInsets.only(right: 4),
            decoration: BoxDecoration(
              border: Border(
                right: BorderSide(color: lineColor, width: 1),
              ),
            ),
            child: TextField(
              controller: _timeControllerFor(line),
              readOnly: readOnly,
              maxLines: settings.syncSheetWithTimeColumn ? null : 1,
              style: TextStyle(
                fontFamily: settings.fontFamily,
                fontSize: (settings.fontSize - 2).clamp(10, 18),
                height: 1.35,
                color: textColor.withValues(alpha: 0.65),
              ),
              decoration: const InputDecoration(
                border: InputBorder.none,
                isCollapsed: true,
                contentPadding: EdgeInsets.symmetric(vertical: 3),
                hintText: '--:--',
              ),
              onChanged: (val) {
                notifier.updateDocument(
                  doc.updateLine(lineIndex, (l) => l.copyWith(timeText: val)),
                );
              },
            ),
          ),
        if (leadingPrefix != null) leadingPrefix,
        Expanded(
          child: Focus(
            onKeyEvent: (_, event) {
              if (event is KeyDownEvent &&
                  event.logicalKey == LogicalKeyboardKey.backspace &&
                  controller.text.isEmpty &&
                  !readOnly) {
                _handleEmptyLineBackspace(
                  sheetKey: sheetKey,
                  notifier: notifier,
                  doc: doc,
                  lineIndex: lineIndex,
                );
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
                contentPadding: const EdgeInsets.symmetric(vertical: 3),
                hintText: (!readOnly &&
                        lineIndex == 0 &&
                        doc.lines.length == 1 &&
                        line.text.isEmpty)
                    ? '...'
                    : null,
                hintStyle: TextStyle(
                  color: textColor.withValues(alpha: 0.25),
                ),
              ),
              onChanged: (value) => _handleLineTextChanged(
                sheetKey: sheetKey,
                notifier: notifier,
                doc: doc,
                lineIndex: lineIndex,
                value: value,
                settings: settings,
              ),
              contextMenuBuilder: readOnly
                  ? null
                  : (ctx, editableTextState) {
                      final items = editableTextState.contextMenuButtonItems;
                      items.add(
                        ContextMenuButtonItem(
                          label: 'Promemoria'.tr,
                          onPressed: () async {
                            final sel = controller.selection;
                            final selectedText = (sel.isValid && !sel.isCollapsed)
                                ? sel.textInside(controller.text).trim()
                                : controller.text.trim();
                            editableTextState.hideToolbar();
                            final parsedDate = DateTime.tryParse(sheetKey.dateKey);
                            final now = DateTime.now();
                            final initDate = parsedDate != null
                                ? DateTime(
                                    parsedDate.year,
                                    parsedDate.month,
                                    parsedDate.day,
                                    now.hour,
                                    now.minute,
                                  ).add(const Duration(minutes: 15))
                                : null;
                            final created = await showReminderEditorSheet(
                              context: context,
                              ref: ref,
                              initialTitle: selectedText.isEmpty
                                  ? null
                                  : selectedText,
                              initialDate: initDate,
                              linkedPlannerId: sheetKey.plannerId,
                              linkedDateKey: sheetKey.dateKey,
                            );
                            if (created != null) {
                              await notifier.updateDocument(
                                doc.updateLine(
                                  lineIndex,
                                  (l) => l.copyWith(reminderId: created.id),
                                ),
                                recordHistory: false,
                              );
                            }
                          },
                        ),
                      );
                      return AdaptiveTextSelectionToolbar.buttonItems(
                        anchors: editableTextState.contextMenuAnchors,
                        buttonItems: items,
                      );
                    },
            ),
          ),
        ),
        if (isCollapsible)
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              notifier.updateDocument(
                doc.updateLine(
                  lineIndex,
                  (l) => l.copyWith(collapsed: !l.collapsed),
                ),
                recordHistory: false,
              );
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hiddenChildCount > 0)
                    Text(
                      '+$hiddenChildCount',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(effective.appColorValue),
                      ),
                    ),
                  Icon(
                    line.collapsed
                        ? Icons.keyboard_arrow_right
                        : Icons.keyboard_arrow_down,
                    size: 18,
                    color: textColor.withValues(alpha: 0.65),
                  ),
                ],
              ),
            ),
          ),
      ],
    );

    if (!settings.enableDragReorderCheckboxes || readOnly) {
      return rowContent;
    }

    return DragTarget<DraggedTaskPayload>(
      onWillAcceptWithDetails: (details) =>
          details.data.sourceKey == sheetKey &&
          details.data.lineIndex != lineIndex,
      onAcceptWithDetails: (details) {
        ref.read(sheetOperationsProvider).moveTaskBetweenSheets(
              fromKey: details.data.sourceKey,
              fromLineIndex: details.data.lineIndex,
              toKey: sheetKey,
              toLineIndex: lineIndex,
            );
      },
      builder: (context, candidates, _) => Container(
        decoration: candidates.isNotEmpty
            ? BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: Color(effective.appColorValue),
                    width: 2,
                  ),
                ),
              )
            : null,
        child: rowContent,
      ),
    );
  }
}

class _RuledLinesPainter extends CustomPainter {
  _RuledLinesPainter({
    required this.lineColor,
    required this.lineSpacing,
    required this.topOffset,
  });

  final Color lineColor;
  final double lineSpacing;
  final double topOffset;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 0.8;
    var y = topOffset + lineSpacing;
    while (y < size.height) {
      canvas.drawLine(Offset(6, y), Offset(size.width - 6, y), paint);
      y += lineSpacing;
    }
  }

  @override
  bool shouldRepaint(covariant _RuledLinesPainter oldDelegate) {
    return oldDelegate.lineColor != lineColor ||
        oldDelegate.lineSpacing != lineSpacing ||
        oldDelegate.topOffset != topOffset;
  }
}
