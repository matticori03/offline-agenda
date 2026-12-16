import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/attachment.dart';
import '../../../data/storage/attachment_file_manager.dart';
import '../../planner/state/planner_providers.dart';

/// Fullscreen zoomable image viewer with tall-screenshot scroll support, rename, save, and share.
class ImageViewerScreen extends ConsumerWidget {
  const ImageViewerScreen({super.key, required this.attachmentId});

  final String attachmentId;

  Future<void> _rename(
    BuildContext context,
    WidgetRef ref,
    Attachment item,
  ) async {
    final ctrl = TextEditingController(text: item.displayName);
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Dai un nome alla foto'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: const Text('Salva'),
          ),
        ],
      ),
    );
    if (newName != null && newName.trim().isNotEmpty) {
      await ref
          .read(attachmentsProvider.notifier)
          .renameAttachment(item.id, newName);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = ref
        .watch(attachmentsProvider)
        .where((a) => a.id == attachmentId)
        .firstOrNull;

    if (item == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Foto non disponibile')),
      );
    }

    final file = File(item.localPath);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black87,
        foregroundColor: Colors.white,
        title: Text(item.displayName),
        actions: [
          IconButton(
            tooltip: 'Dai un nome alla foto',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _rename(context, ref, item),
          ),
          IconButton(
            tooltip: 'Salva nella galleria',
            icon: const Icon(Icons.download_outlined),
            onPressed: () async {
              try {
                await AttachmentFileManager.saveImageToGallery(item.localPath);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Foto salvata nella galleria')),
                  );
                }
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Impossibile salvare la foto nella galleria'),
                    ),
                  );
                }
              }
            },
          ),
          IconButton(
            tooltip: 'Condividi',
            icon: const Icon(Icons.share_outlined),
            onPressed: () => AttachmentFileManager.shareAttachment(
              localPath: item.localPath,
              displayName: item.displayName,
              mimeType: item.mimeType,
            ),
          ),
        ],
      ),
      body: file.existsSync()
          ? LayoutBuilder(
              builder: (context, constraints) => InteractiveViewer(
                minScale: 0.8,
                maxScale: 5.0,
                child: SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: constraints.maxHeight),
                    child: Center(
                      child: Image.file(
                        file,
                        width: constraints.maxWidth,
                        fit: BoxFit.fitWidth,
                      ),
                    ),
                  ),
                ),
              ),
            )
          : const Center(
              child: Text(
                'Foto non disponibile',
                style: TextStyle(color: Colors.white),
              ),
            ),
    );
  }
}
