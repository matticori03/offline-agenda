import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/handwriting.dart';
import '../../planner/state/planner_providers.dart';
import '../services/digital_ink_service.dart';
import 'handwriting_pad_dialog.dart';

/// Displays an embedded [HandwritingStrokeBlock] inline inside a day sheet.
class HandwritingInlineWidget extends ConsumerWidget {
  const HandwritingInlineWidget({
    super.key,
    required this.blockId,
    required this.readOnly,
    required this.onRemove,
    this.onConvertToText,
  });

  final String blockId;
  final bool readOnly;
  final VoidCallback onRemove;
  final Future<void> Function(String text)? onConvertToText;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final blockAsync = ref.watch(handwritingBlockProvider(blockId));
    final settings = ref.watch(settingsProvider);

    return blockAsync.when(
      loading: () => const SizedBox(
        height: 40,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      error: (_, _) => const SizedBox.shrink(),
      data: (block) {
        if (block == null) return const SizedBox.shrink();
        return Container(
          height: 76,
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: Theme.of(context).dividerColor.withValues(alpha: 0.35),
            ),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final sx = constraints.maxWidth / block.canvasWidth;
                    final sy = constraints.maxHeight / block.canvasHeight;
                    return CustomPaint(
                      painter: InkStrokesPainter(
                        strokes: block.strokes,
                        scaleX: sx,
                        scaleY: sy,
                      ),
                    );
                  },
                ),
              ),
              if (!readOnly)
                Positioned(
                  right: 0,
                  top: 0,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (onConvertToText != null)
                        Tooltip(
                          message: 'Converti in testo',
                          child: InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: () async {
                              var text = block.recognizedText.trim();
                              if (text.isEmpty) {
                                final res =
                                    await DigitalInkService.recognizeStrokes(
                                  block.strokes,
                                  writingWidth: block.canvasWidth,
                                  writingHeight: block.canvasHeight,
                                );
                                text = res.text.trim();
                              }
                              if (text.isEmpty) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Nessun testo riconosciuto dalla calligrafia.',
                                      ),
                                    ),
                                  );
                                }
                                return;
                              }
                              await onConvertToText!(text);
                              await ref
                                  .read(
                                    handwritingBlockProvider(blockId).notifier,
                                  )
                                  .delete();
                            },
                            child: const Padding(
                              padding: EdgeInsets.all(3),
                              child: Icon(Icons.text_fields, size: 15),
                            ),
                          ),
                        ),
                      if (onConvertToText != null) const SizedBox(width: 2),
                      Tooltip(
                        message: 'Modifica calligrafia',
                        child: InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () async {
                            final res = await showDialog<HandwritingPadResult>(
                              context: context,
                              builder: (_) => HandwritingPadDialog(
                                mode: HandwritingMode.keepInk,
                                writeWithFinger: settings.writeWithFinger,
                                initialColorValue: settings.inkColorValue,
                                initialStrokeWidth: settings.inkStrokeWidth,
                                existingBlock: block,
                              ),
                            );
                            if (res?.block != null) {
                              await ref
                                  .read(
                                    handwritingBlockProvider(blockId).notifier,
                                  )
                                  .save(res!.block!);
                            }
                          },
                          child: const Padding(
                            padding: EdgeInsets.all(3),
                            child: Icon(Icons.edit_outlined, size: 15),
                          ),
                        ),
                      ),
                      const SizedBox(width: 2),
                      Tooltip(
                        message: 'Rimuovi calligrafia',
                        child: InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () async {
                            await ref
                                .read(
                                  handwritingBlockProvider(blockId).notifier,
                                )
                                .delete();
                            onRemove();
                          },
                          child: const Padding(
                            padding: EdgeInsets.all(3),
                            child: Icon(Icons.close, size: 15),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
