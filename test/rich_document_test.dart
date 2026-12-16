import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:weekly_planner/core/models/rich_document.dart';
import 'package:weekly_planner/core/time/time_slot_generator.dart';

void main() {
  group('SheetDocument & Quill Delta', () {
    test('roundtrips formatted lines, lists, alignment, collapsed, and time via Delta JSON', () {
      final original = SheetDocument(
        lines: [
          SheetLine(
            text: 'Spesa',
            attrs: const TextStyleAttrs(bold: true, colorValue: 0xFFD32F2F),
            alignment: LineAlignment.center,
            timeText: '09:00',
            collapsed: true,
          ),
          SheetLine(
            text: 'Latte',
            listType: LineListType.unchecked,
            timeText: '09:30',
          ),
          SheetLine(
            text: 'Pane',
            listType: LineListType.checked,
            attrs: const TextStyleAttrs(italic: true, bgColorValue: 0xFFFFF59D),
          ),
          SheetLine(
            text: 'Nota puntata',
            listType: LineListType.bullet,
          ),
          SheetLine(
            text: 'Passo 1',
            listType: LineListType.numbered,
          ),
        ],
      );

      final jsonStr = original.toDeltaJson();
      final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
      expect(decoded['ops'], isList);

      final restored = SheetDocument.fromDeltaJson(jsonStr);
      expect(restored.lines.length, 5);
      expect(restored.lines[0].text, 'Spesa');
      expect(restored.lines[0].attrs.bold, isTrue);
      expect(restored.lines[0].attrs.colorValue, 0xFFD32F2F);
      expect(restored.lines[0].alignment, LineAlignment.center);
      expect(restored.lines[0].timeText, '09:00');
      expect(restored.lines[0].collapsed, isTrue);

      expect(restored.lines[1].listType, LineListType.unchecked);
      expect(restored.lines[1].timeText, '09:30');
      expect(restored.lines[2].listType, LineListType.checked);
      expect(restored.lines[2].attrs.italic, isTrue);
      expect(restored.lines[2].attrs.bgColorValue, 0xFFFFF59D);
      expect(restored.lines[3].listType, LineListType.bullet);
      expect(restored.lines[4].listType, LineListType.numbered);
    });

    test('toggleCheckbox moves completed item to bottom of contiguous block when enabled', () {
      final doc = SheetDocument(
        lines: [
          SheetLine(text: 'Titolo'),
          SheetLine(text: 'Task A', listType: LineListType.unchecked),
          SheetLine(text: 'Task B', listType: LineListType.unchecked),
          SheetLine(text: 'Task C', listType: LineListType.unchecked),
          SheetLine(text: 'Nota finale'),
        ],
      );

      final stayed = doc.toggleCheckbox(1, moveCompletedToBottom: false);
      expect(stayed.lines[1].text, 'Task A');
      expect(stayed.lines[1].listType, LineListType.checked);

      final moved = doc.toggleCheckbox(1, moveCompletedToBottom: true);
      expect(moved.lines[1].text, 'Task B');
      expect(moved.lines[2].text, 'Task C');
      expect(moved.lines[3].text, 'Task A');
      expect(moved.lines[3].listType, LineListType.checked);
      expect(moved.lines[4].text, 'Nota finale');
    });

    test('collapsible checklist hides contiguous children when collapsed', () {
      final doc = SheetDocument(
        lines: [
          SheetLine(text: 'Mattina', collapsed: false),
          SheetLine(text: 'Caffè', listType: LineListType.unchecked),
          SheetLine(text: 'Mail', listType: LineListType.checked),
          SheetLine(text: 'Pomeriggio'),
        ],
      );

      expect(doc.isCollapsibleHeading(0), isTrue);
      expect(doc.isCollapsibleHeading(3), isFalse);
      expect(doc.checklistChildCount(0), 2);
      expect(doc.visibleLineIndices(), [0, 1, 2, 3]);

      final collapsed = doc.updateLine(0, (l) => l.copyWith(collapsed: true));
      expect(collapsed.visibleLineIndices(), [0, 3]);
    });

    test('reorderLine moves line with its aligned time', () {
      final doc = SheetDocument(
        lines: [
          SheetLine(text: 'Prima', timeText: '08:00'),
          SheetLine(text: 'Seconda', timeText: '09:00'),
        ],
      );
      final reordered = doc.reorderLine(0, 1);
      expect(reordered.lines[0].text, 'Seconda');
      expect(reordered.lines[0].timeText, '09:00');
      expect(reordered.lines[1].text, 'Prima');
      expect(reordered.lines[1].timeText, '08:00');
    });
  });

  group('TimeSlotGenerator', () {
    test('formats 24h and 12h slots and validates range', () {
      const cfg24 = TimeSlotConfig(
        startHour: 8,
        startMinute: 0,
        endHour: 10,
        endMinute: 0,
        intervalMinutes: 60,
        use24HourFormat: true,
      );
      expect(cfg24.validate(), isNull);
      expect(TimeSlotGenerator.generateSlots(cfg24), ['08:00', '09:00', '10:00']);

      const cfg12 = TimeSlotConfig(
        startHour: 11,
        startMinute: 30,
        endHour: 13,
        endMinute: 0,
        intervalMinutes: 45,
        use24HourFormat: false,
      );
      expect(
        TimeSlotGenerator.generateSlots(cfg12),
        ['11:30 AM', '12:15 PM', '1:00 PM'],
      );

      const invalid = TimeSlotConfig(startHour: 15, endHour: 9);
      expect(invalid.validate(), isNotNull);
    });
  });
}
