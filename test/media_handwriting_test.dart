import 'package:flutter_test/flutter_test.dart';
import 'package:weekly_planner/core/models/app_settings.dart';
import 'package:weekly_planner/core/models/attachment.dart';
import 'package:weekly_planner/core/models/handwriting.dart';
import 'package:weekly_planner/core/models/rich_document.dart';
import 'package:weekly_planner/data/storage/planner_repository.dart';

void main() {
  group('Phase 3 models & storage', () {
    test('Attachment roundtrips through JSON', () {
      final now = DateTime(2026, 12, 16, 11, 30);
      final original = Attachment(
        id: 'att-1',
        type: AttachmentType.image,
        displayName: 'Lavagna.jpg',
        localPath: '/data/local/lavagna.jpg',
        mimeType: 'image/jpeg',
        sizeBytes: 204800,
        displayMode: ImageDisplayMode.large,
        linkedSheetIds: const ['p1::2026-12-16'],
        createdAt: now,
      );
      final restored = Attachment.fromJson(original.toJson());
      expect(restored.id, 'att-1');
      expect(restored.type, AttachmentType.image);
      expect(restored.displayName, 'Lavagna.jpg');
      expect(restored.displayMode, ImageDisplayMode.large);
      expect(restored.linkedSheetIds, ['p1::2026-12-16']);
    });

    test('HandwritingStrokeBlock roundtrips strokes and recognizedText', () {
      final block = HandwritingStrokeBlock(
        id: 'hw-1',
        strokes: const [
          InkStroke(
            points: [
              InkPoint(x: 10, y: 20, pressure: 0.7, timestampMs: 100),
              InkPoint(x: 40, y: 25, pressure: 0.8, timestampMs: 120),
            ],
            colorValue: 0xFF1976D2,
            strokeWidth: 3.2,
          ),
        ],
        recognizedText: 'Appuntamento',
        createdAt: DateTime(2026, 12, 16),
      );

      final restored = HandwritingStrokeBlock.fromJson(block.toJson());
      expect(restored.id, 'hw-1');
      expect(restored.recognizedText, 'Appuntamento');
      expect(restored.strokes.length, 1);
      expect(restored.strokes.first.points.length, 2);
      expect(restored.strokes.first.points.last.pressure, 0.8);
    });

    test('SheetDocument preserves attachmentId and handwritingBlockId in Delta JSON', () {
      final doc = SheetDocument(
        lines: [
          SheetLine(text: 'Note giorno'),
          SheetLine(attachmentId: 'att-1'),
          SheetLine(handwritingBlockId: 'hw-1'),
        ],
      );
      final restored = SheetDocument.fromDeltaJson(doc.toDeltaJson());
      expect(restored.lines.length, 3);
      expect(restored.lines[1].attachmentId, 'att-1');
      expect(restored.lines[2].handwritingBlockId, 'hw-1');
    });

    test('AppSettings roundtrips Phase 3 handwriting and media defaults', () {
      const settings = AppSettings(
        handwritingMode: HandwritingMode.convertToText,
        writeWithFinger: true,
        inkColorValue: 0xFFD32F2F,
        inkStrokeWidth: 4.5,
        insertImagesMinimized: true,
        defaultImageDisplayMode: ImageDisplayMode.small,
      );
      final restored = AppSettings.fromJson(settings.toJson());
      expect(restored.handwritingMode, HandwritingMode.convertToText);
      expect(restored.writeWithFinger, isTrue);
      expect(restored.inkColorValue, 0xFFD32F2F);
      expect(restored.inkStrokeWidth, 4.5);
      expect(restored.insertImagesMinimized, isTrue);
      expect(restored.defaultImageDisplayMode, ImageDisplayMode.small);
    });

    test('Repository persists attachments and handwriting blocks in memory', () async {
      final repo = PlannerRepository(InMemoryPlannerStorage());
      final att = Attachment(
        id: 'att-99',
        type: AttachmentType.audio,
        displayName: 'Vocale.m4a',
        localPath: '/tmp/vocale.m4a',
        mimeType: 'audio/mp4',
        sizeBytes: 1024,
        createdAt: DateTime(2026, 12, 16),
      );
      await repo.saveAttachment(att);
      final loaded = await repo.loadAttachments();
      expect(loaded.map((a) => a.id), contains('att-99'));

      final hw = HandwritingStrokeBlock(
        id: 'hw-99',
        strokes: const [],
        recognizedText: 'Test',
        createdAt: DateTime(2026, 12, 16),
      );
      await repo.saveHandwritingBlock(hw);
      final loadedHw = await repo.loadHandwritingBlock('hw-99');
      expect(loadedHw?.recognizedText, 'Test');
    });
  });
}
