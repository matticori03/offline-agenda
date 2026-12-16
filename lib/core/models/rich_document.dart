import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

/// Inline character formatting attributes compatible with Quill Delta.
@immutable
class TextStyleAttrs {
  const TextStyleAttrs({
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.strikethrough = false,
    this.colorValue,
    this.bgColorValue,
  });

  final bool bold;
  final bool italic;
  final bool underline;
  final bool strikethrough;
  final int? colorValue;
  final int? bgColorValue;

  bool get isEmpty =>
      !bold &&
      !italic &&
      !underline &&
      !strikethrough &&
      colorValue == null &&
      bgColorValue == null;

  TextStyleAttrs copyWith({
    bool? bold,
    bool? italic,
    bool? underline,
    bool? strikethrough,
    int? colorValue,
    bool clearColor = false,
    int? bgColorValue,
    bool clearBgColor = false,
  }) {
    return TextStyleAttrs(
      bold: bold ?? this.bold,
      italic: italic ?? this.italic,
      underline: underline ?? this.underline,
      strikethrough: strikethrough ?? this.strikethrough,
      colorValue: clearColor ? null : (colorValue ?? this.colorValue),
      bgColorValue: clearBgColor ? null : (bgColorValue ?? this.bgColorValue),
    );
  }

  Map<String, dynamic> toDeltaAttributes() {
    final map = <String, dynamic>{};
    if (bold) map['bold'] = true;
    if (italic) map['italic'] = true;
    if (underline) map['underline'] = true;
    if (strikethrough) map['strike'] = true;
    if (colorValue != null) {
      map['color'] = '#${colorValue!.toRadixString(16).padLeft(8, '0')}';
    }
    if (bgColorValue != null) {
      map['background'] = '#${bgColorValue!.toRadixString(16).padLeft(8, '0')}';
    }
    return map;
  }

  factory TextStyleAttrs.fromDeltaAttributes(Map<String, dynamic>? map) {
    if (map == null || map.isEmpty) return const TextStyleAttrs();
    return TextStyleAttrs(
      bold: map['bold'] == true,
      italic: map['italic'] == true,
      underline: map['underline'] == true,
      strikethrough: map['strike'] == true,
      colorValue: _parseHexColor(map['color']),
      bgColorValue: _parseHexColor(map['background']),
    );
  }

  static int? _parseHexColor(dynamic raw) {
    if (raw is int) return raw;
    if (raw is String && raw.startsWith('#')) {
      final hex = raw.substring(1);
      if (hex.length == 6) {
        return int.tryParse('FF$hex', radix: 16);
      }
      if (hex.length == 8) {
        return int.tryParse(hex, radix: 16);
      }
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is TextStyleAttrs &&
      other.bold == bold &&
      other.italic == italic &&
      other.underline == underline &&
      other.strikethrough == strikethrough &&
      other.colorValue == colorValue &&
      other.bgColorValue == bgColorValue;

  @override
  int get hashCode => Object.hash(
        bold,
        italic,
        underline,
        strikethrough,
        colorValue,
        bgColorValue,
      );
}

/// Block-level list semantics compatible with Quill Delta `list` attribute.
enum LineListType {
  none,
  bullet,
  numbered,
  unchecked,
  checked;

  bool get isCheckbox =>
      this == LineListType.unchecked || this == LineListType.checked;

  String? toDeltaListValue() {
    switch (this) {
      case LineListType.none:
        return null;
      case LineListType.bullet:
        return 'bullet';
      case LineListType.numbered:
        return 'ordered';
      case LineListType.unchecked:
        return 'unchecked';
      case LineListType.checked:
        return 'checked';
    }
  }

  static LineListType fromDeltaListValue(dynamic val) {
    switch (val) {
      case 'bullet':
        return LineListType.bullet;
      case 'ordered':
        return LineListType.numbered;
      case 'unchecked':
        return LineListType.unchecked;
      case 'checked':
        return LineListType.checked;
      default:
        return LineListType.none;
    }
  }
}

/// Paragraph alignment compatible with Quill Delta `align` attribute.
enum LineAlignment {
  left('Sinistra'),
  center('Centro'),
  right('Destra'),
  justify('Giustificato');

  const LineAlignment(this.labelIt);
  final String labelIt;

  String? toDeltaAlignValue() {
    switch (this) {
      case LineAlignment.left:
        return null;
      case LineAlignment.center:
        return 'center';
      case LineAlignment.right:
        return 'right';
      case LineAlignment.justify:
        return 'justify';
    }
  }

  static LineAlignment fromDeltaAlignValue(dynamic val) {
    switch (val) {
      case 'center':
        return LineAlignment.center;
      case 'right':
        return LineAlignment.right;
      case 'justify':
        return LineAlignment.justify;
      default:
        return LineAlignment.left;
    }
  }
}

/// Single structured line inside a day sheet.
@immutable
class SheetLine {
  SheetLine({
    String? id,
    this.text = '',
    this.attrs = const TextStyleAttrs(),
    this.listType = LineListType.none,
    this.alignment = LineAlignment.left,
    this.timeText = '',
    this.collapsed = false,
    this.attachmentId,
    this.handwritingBlockId,
    this.repeatedRuleId,
    this.reminderId,
  }) : id = id ?? _uuid.v4();

  static const Uuid _uuid = Uuid();

  final String id;
  final String text;
  final TextStyleAttrs attrs;
  final LineListType listType;
  final LineAlignment alignment;
  final String timeText;

  /// Only meaningful on non-list heading lines directly above a checklist block.
  final bool collapsed;

  /// Optional embedded media attachment ID (`Attachment.id`).
  final String? attachmentId;

  /// Optional embedded handwriting block ID (`HandwritingStrokeBlock.id`).
  final String? handwritingBlockId;

  /// Optional repeated text rule ID (`RepeatedTextRule.id`).
  final String? repeatedRuleId;

  /// Optional reminder ID (`Reminder.id`) linked to this sheet line.
  final String? reminderId;

  bool get isEmbed => attachmentId != null || handwritingBlockId != null;

  SheetLine copyWith({
    String? id,
    String? text,
    TextStyleAttrs? attrs,
    LineListType? listType,
    LineAlignment? alignment,
    String? timeText,
    bool? collapsed,
    String? attachmentId,
    bool clearAttachmentId = false,
    String? handwritingBlockId,
    bool clearHandwritingBlockId = false,
    String? repeatedRuleId,
    bool clearRepeatedRuleId = false,
    String? reminderId,
    bool clearReminderId = false,
  }) {
    return SheetLine(
      id: id ?? this.id,
      text: text ?? this.text,
      attrs: attrs ?? this.attrs,
      listType: listType ?? this.listType,
      alignment: alignment ?? this.alignment,
      timeText: timeText ?? this.timeText,
      collapsed: collapsed ?? this.collapsed,
      attachmentId:
          clearAttachmentId ? null : (attachmentId ?? this.attachmentId),
      handwritingBlockId: clearHandwritingBlockId
          ? null
          : (handwritingBlockId ?? this.handwritingBlockId),
      repeatedRuleId:
          clearRepeatedRuleId ? null : (repeatedRuleId ?? this.repeatedRuleId),
      reminderId: clearReminderId ? null : (reminderId ?? this.reminderId),
    );
  }
}

/// Quill-Delta-compatible document model for a day sheet.
@immutable
class SheetDocument {
  const SheetDocument({required this.lines});

  final List<SheetLine> lines;

  factory SheetDocument.empty() => SheetDocument(lines: [SheetLine()]);

  /// Parses Quill Delta JSON (`{"ops": [...]}`) or falls back to plainText + times.
  factory SheetDocument.fromDeltaJson(
    String? deltaJson, {
    String fallbackPlainText = '',
    List<String> fallbackTimes = const [],
  }) {
    if (deltaJson != null && deltaJson.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(deltaJson);
        final ops = decoded is Map
            ? (decoded['ops'] as List<dynamic>?)
            : (decoded is List ? decoded : null);
        if (ops != null && ops.isNotEmpty) {
          return _parseDeltaOps(ops, fallbackTimes);
        }
      } catch (_) {
        // Fallback cleanly to plainText below if delta JSON is malformed.
      }
    }

    final rawLines = fallbackPlainText.isEmpty
        ? ['']
        : fallbackPlainText.split('\n');
    final count = rawLines.length > fallbackTimes.length
        ? rawLines.length
        : fallbackTimes.length;
    final built = <SheetLine>[
      for (var i = 0; i < count; i++)
        SheetLine(
          text: i < rawLines.length ? rawLines[i] : '',
          timeText: i < fallbackTimes.length ? fallbackTimes[i] : '',
        ),
    ];
    return SheetDocument(lines: built.isEmpty ? [SheetLine()] : built);
  }

  static SheetDocument _parseDeltaOps(
    List<dynamic> ops,
    List<String> fallbackTimes,
  ) {
    final result = <SheetLine>[];
    var currentText = StringBuffer();
    var currentAttrs = const TextStyleAttrs();
    var lineIndex = 0;

    for (final rawOp in ops) {
      if (rawOp is! Map) continue;
      final insert = rawOp['insert'];
      if (insert is! String) continue;
      final rawAttr = rawOp['attributes'] is Map
          ? Map<String, dynamic>.from(rawOp['attributes'] as Map)
          : null;

      if (!insert.contains('\n')) {
        currentText.write(insert);
        if (rawAttr != null) {
          currentAttrs = TextStyleAttrs.fromDeltaAttributes(rawAttr);
        }
        continue;
      }

      final parts = insert.split('\n');
      for (var i = 0; i < parts.length; i++) {
        final segment = parts[i];
        if (segment.isNotEmpty) {
          currentText.write(segment);
          if (i == 0 && rawAttr != null && !_hasOnlyBlockAttrs(rawAttr)) {
            currentAttrs = TextStyleAttrs.fromDeltaAttributes(rawAttr);
          }
        }
        if (i < parts.length - 1) {
          final isTrailingLineAttr = i == parts.length - 2 && segment.isEmpty;
          final blockAttr = (isTrailingLineAttr || insert == '\n') ? rawAttr : null;
          final time = (blockAttr?['time'] as String?) ??
              (lineIndex < fallbackTimes.length ? fallbackTimes[lineIndex] : '');
          result.add(
            SheetLine(
              text: currentText.toString(),
              attrs: currentAttrs,
              listType: LineListType.fromDeltaListValue(blockAttr?['list']),
              alignment:
                  LineAlignment.fromDeltaAlignValue(blockAttr?['align']),
              timeText: time,
              collapsed: blockAttr?['collapsed'] == true,
              attachmentId: blockAttr?['attachmentId'] as String?,
              handwritingBlockId: blockAttr?['handwritingId'] as String?,
              repeatedRuleId: blockAttr?['repeatedRuleId'] as String?,
              reminderId: blockAttr?['reminderId'] as String?,
            ),
          );
          lineIndex++;
          currentText = StringBuffer();
          currentAttrs = const TextStyleAttrs();
        }
      }
    }

    if (currentText.isNotEmpty || result.isEmpty) {
      final time =
          lineIndex < fallbackTimes.length ? fallbackTimes[lineIndex] : '';
      result.add(
        SheetLine(
          text: currentText.toString(),
          attrs: currentAttrs,
          timeText: time,
        ),
      );
    }
    return SheetDocument(lines: result);
  }

  static bool _hasOnlyBlockAttrs(Map<String, dynamic> attr) {
    const blockKeys = {
      'list',
      'align',
      'time',
      'collapsed',
      'attachmentId',
      'handwritingId',
      'repeatedRuleId',
      'reminderId',
    };
    return attr.keys.every(blockKeys.contains);
  }

  /// Exports standard Quill Delta JSON `{"ops": [...]}`.
  String toDeltaJson() {
    final ops = <Map<String, dynamic>>[];
    for (final line in lines) {
      if (line.text.isNotEmpty) {
        final inlineAttrs = line.attrs.toDeltaAttributes();
        ops.add({
          'insert': line.text,
          if (inlineAttrs.isNotEmpty) 'attributes': inlineAttrs,
        });
      }
      final blockAttrs = <String, dynamic>{};
      final listVal = line.listType.toDeltaListValue();
      if (listVal != null) blockAttrs['list'] = listVal;
      final alignVal = line.alignment.toDeltaAlignValue();
      if (alignVal != null) blockAttrs['align'] = alignVal;
      if (line.timeText.isNotEmpty) blockAttrs['time'] = line.timeText;
      if (line.collapsed) blockAttrs['collapsed'] = true;
      if (line.attachmentId != null) {
        blockAttrs['attachmentId'] = line.attachmentId;
      }
      if (line.handwritingBlockId != null) {
        blockAttrs['handwritingId'] = line.handwritingBlockId;
      }
      if (line.repeatedRuleId != null) {
        blockAttrs['repeatedRuleId'] = line.repeatedRuleId;
      }
      if (line.reminderId != null) {
        blockAttrs['reminderId'] = line.reminderId;
      }

      ops.add({
        'insert': '\n',
        if (blockAttrs.isNotEmpty) 'attributes': blockAttrs,
      });
    }
    return jsonEncode({'ops': ops});
  }

  String toPlainText() => lines.map((l) => l.text).join('\n');

  List<String> toTimeColumnLines() => lines.map((l) => l.timeText).toList();

  /// Returns true when line [index] is a non-empty plain heading above >=1 checkbox.
  bool isCollapsibleHeading(int index) {
    if (index < 0 || index >= lines.length - 1) return false;
    final line = lines[index];
    if (line.listType != LineListType.none || line.text.trim().isEmpty) {
      return false;
    }
    return lines[index + 1].listType.isCheckbox;
  }

  /// Number of contiguous checkbox lines immediately following heading [index].
  int checklistChildCount(int index) {
    if (!isCollapsibleHeading(index)) return 0;
    var count = 0;
    for (var i = index + 1; i < lines.length; i++) {
      if (!lines[i].listType.isCheckbox) break;
      count++;
    }
    return count;
  }

  /// Indices of lines currently visible (skipping collapsed checklist children).
  List<int> visibleLineIndices() {
    final visible = <int>[];
    var i = 0;
    while (i < lines.length) {
      visible.add(i);
      if (isCollapsibleHeading(i) && lines[i].collapsed) {
        i++;
        while (i < lines.length && lines[i].listType.isCheckbox) {
          i++;
        }
        continue;
      }
      i++;
    }
    return visible;
  }

  /// 1-based list index for contiguous numbered list items.
  int numberedIndexFor(int index) {
    if (index < 0 ||
        index >= lines.length ||
        lines[index].listType != LineListType.numbered) {
      return 1;
    }
    var count = 1;
    for (var i = index - 1; i >= 0; i--) {
      if (lines[i].listType == LineListType.numbered) {
        count++;
      } else {
        break;
      }
    }
    return count;
  }

  SheetDocument updateLine(int index, SheetLine Function(SheetLine) transform) {
    final next = List<SheetLine>.from(lines);
    next[index] = transform(next[index]);
    return SheetDocument(lines: next);
  }

  SheetDocument insertLine(int index, SheetLine line) {
    final next = List<SheetLine>.from(lines);
    final safeIndex = index.clamp(0, next.length);
    next.insert(safeIndex, line);
    return SheetDocument(lines: next);
  }

  SheetDocument removeLine(int index) {
    if (lines.length <= 1) {
      return SheetDocument(
        lines: [lines.first.copyWith(text: '', listType: LineListType.none)],
      );
    }
    final next = List<SheetLine>.from(lines)..removeAt(index);
    return SheetDocument(lines: next);
  }

  SheetDocument reorderLine(int oldIndex, int newIndex) {
    if (oldIndex < 0 ||
        oldIndex >= lines.length ||
        newIndex < 0 ||
        newIndex >= lines.length ||
        oldIndex == newIndex) {
      return this;
    }
    final next = List<SheetLine>.from(lines);
    final moved = next.removeAt(oldIndex);
    next.insert(newIndex, moved);
    return SheetDocument(lines: next);
  }

  /// Toggles a checkbox at [index], optionally moving completed items to the
  /// end of their contiguous checklist block.
  SheetDocument toggleCheckbox(
    int index, {
    required bool moveCompletedToBottom,
  }) {
    if (index < 0 || index >= lines.length) return this;
    final current = lines[index];
    if (!current.listType.isCheckbox) return this;

    final nextChecked = current.listType == LineListType.unchecked;
    final toggled = current.copyWith(
      listType: nextChecked ? LineListType.checked : LineListType.unchecked,
    );

    final next = List<SheetLine>.from(lines);
    next[index] = toggled;

    if (!moveCompletedToBottom || !nextChecked) {
      return SheetDocument(lines: next);
    }

    // Find end of contiguous checkbox block.
    var blockEnd = index;
    while (blockEnd + 1 < next.length && next[blockEnd + 1].listType.isCheckbox) {
      blockEnd++;
    }
    if (blockEnd > index) {
      final item = next.removeAt(index);
      next.insert(blockEnd, item);
    }
    return SheetDocument(lines: next);
  }

  /// Applies auto-filled time slots onto lines, preserving existing text.
  SheetDocument applyTimeSlots(List<String> slots) {
    final maxCount = slots.length > lines.length ? slots.length : lines.length;
    final next = <SheetLine>[];
    for (var i = 0; i < maxCount; i++) {
      final base = i < lines.length ? lines[i] : SheetLine();
      next.add(base.copyWith(timeText: i < slots.length ? slots[i] : ''));
    }
    return SheetDocument(lines: next.isEmpty ? [SheetLine()] : next);
  }

  @override
  bool operator ==(Object other) =>
      other is SheetDocument && toDeltaJson() == other.toDeltaJson();

  @override
  int get hashCode => toDeltaJson().hashCode;
}
