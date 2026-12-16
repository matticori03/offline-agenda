import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../../core/models/attachment.dart';
import '../../../core/models/day_sheet.dart';
import '../../../core/models/rich_document.dart';
import '../../../data/storage/attachment_file_manager.dart';
import '../../planner/state/planner_providers.dart';
import 'audio_recorder_sheet.dart';

/// Picks or records media, stores it locally and registers it in [attachmentsProvider].
/// Returns the created [Attachment], or `null` if cancelled/failed.
Future<Attachment?> pickAndImportAttachment({
  required BuildContext context,
  required WidgetRef ref,
  required String sheetId,
}) async {
  final choice = await showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ListTile(
            title: Text(
              'Allega file',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Scatta foto'),
            onTap: () => Navigator.pop(ctx, 'camera_photo'),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Scegli dalla galleria'),
            onTap: () => Navigator.pop(ctx, 'gallery_photo'),
          ),
          ListTile(
            leading: const Icon(Icons.videocam_outlined),
            title: const Text('Registra video'),
            onTap: () => Navigator.pop(ctx, 'camera_video'),
          ),
          ListTile(
            leading: const Icon(Icons.video_library_outlined),
            title: const Text('Scegli video'),
            onTap: () => Navigator.pop(ctx, 'gallery_video'),
          ),
          ListTile(
            leading: const Icon(Icons.mic_none),
            title: const Text('Registra audio'),
            onTap: () => Navigator.pop(ctx, 'record_audio'),
          ),
          ListTile(
            leading: const Icon(Icons.audio_file_outlined),
            title: const Text('File audio'),
            onTap: () => Navigator.pop(ctx, 'pick_audio'),
          ),
          ListTile(
            leading: const Icon(Icons.insert_drive_file_outlined),
            title: const Text('Documento'),
            onTap: () => Navigator.pop(ctx, 'pick_file'),
          ),
        ],
      ),
    ),
  );

  if (choice == null || !context.mounted) return null;

  final imagePicker = ImagePicker();
  String? sourcePath;
  String? displayName;
  late AttachmentType type;

  try {
    switch (choice) {
      case 'camera_photo':
        final xf = await imagePicker.pickImage(
          source: ImageSource.camera,
          imageQuality: 85,
        );
        if (xf == null) return null;
        sourcePath = xf.path;
        displayName = xf.name;
        type = AttachmentType.image;
      case 'gallery_photo':
        final xf = await imagePicker.pickImage(
          source: ImageSource.gallery,
          imageQuality: 85,
        );
        if (xf == null) return null;
        sourcePath = xf.path;
        displayName = xf.name;
        type = AttachmentType.image;
      case 'camera_video':
        final xf = await imagePicker.pickVideo(
          source: ImageSource.camera,
          maxDuration: const Duration(minutes: 10),
        );
        if (xf == null) return null;
        sourcePath = xf.path;
        displayName = xf.name;
        type = AttachmentType.video;
      case 'gallery_video':
        final xf = await imagePicker.pickVideo(
          source: ImageSource.gallery,
          maxDuration: const Duration(minutes: 10),
        );
        if (xf == null) return null;
        sourcePath = xf.path;
        displayName = xf.name;
        type = AttachmentType.video;
      case 'record_audio':
        final recorded = await showModalBottomSheet<RecordedAudioResult>(
          context: context,
          isDismissible: false,
          enableDrag: false,
          builder: (_) => const AudioRecorderSheet(),
        );
        if (recorded == null) return null;
        sourcePath = recorded.filePath;
        displayName = recorded.displayName;
        type = AttachmentType.audio;
      case 'pick_audio':
        final files = await FilePicker.pickFiles(type: FileType.audio);
        final picked = files.firstOrNull;
        if (picked == null || picked.path == null) return null;
        sourcePath = picked.path!;
        displayName = picked.name;
        type = AttachmentType.audio;
      case 'pick_file':
        final files = await FilePicker.pickFiles(type: FileType.any);
        final picked = files.firstOrNull;
        if (picked == null || picked.path == null) return null;
        sourcePath = picked.path!;
        displayName = picked.name;
        type = AttachmentType.file;
      default:
        return null;
    }

    final resolvedPath = sourcePath;
    final stored = await AttachmentFileManager.importFile(resolvedPath);
    final settings = ref.read(settingsProvider);
    final attachmentId = const Uuid().v4();
    final mime = _inferMimeType(resolvedPath, type);
    final resolvedName = displayName.isNotEmpty
        ? displayName
        : p.basename(resolvedPath);

    final attachment = Attachment(
      id: attachmentId,
      type: type,
      displayName: resolvedName,
      localPath: stored.localPath,
      mimeType: mime,
      sizeBytes: stored.sizeBytes,
      displayMode: type == AttachmentType.image
          ? (settings.insertImagesMinimized
              ? ImageDisplayMode.chip
              : settings.defaultImageDisplayMode)
          : ImageDisplayMode.medium,
      linkedSheetIds: [sheetId],
      createdAt: DateTime.now(),
    );

    await ref.read(attachmentsProvider.notifier).addAttachment(attachment);
    return attachment;
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Qualcosa è andato storto nell'allegare il file. Riprova."),
        ),
      );
    }
    return null;
  }
}

/// Shows the media attachment picker sheet and embeds the chosen file into [sheetKey].
Future<void> showAttachmentPickerSheet({
  required BuildContext context,
  required WidgetRef ref,
  required SheetKey sheetKey,
  required int insertAfterLineIndex,
}) async {
  final sheetId = DaySheet.composeId(sheetKey.plannerId, sheetKey.dateKey);
  final attachment = await pickAndImportAttachment(
    context: context,
    ref: ref,
    sheetId: sheetId,
  );
  if (attachment == null) return;

  final sheetNotifier = ref.read(daySheetProvider(sheetKey).notifier);
  final doc = sheetNotifier.currentDocument;
  final updatedDoc = doc.insertLine(
    insertAfterLineIndex + 1,
    SheetLine(attachmentId: attachment.id),
  );
  await sheetNotifier.updateDocument(updatedDoc);
}

String _inferMimeType(String path, AttachmentType type) {
  final ext = p.extension(path).toLowerCase();
  switch (ext) {
    case '.jpg':
    case '.jpeg':
      return 'image/jpeg';
    case '.png':
      return 'image/png';
    case '.webp':
      return 'image/webp';
    case '.gif':
      return 'image/gif';
    case '.mp4':
      return 'video/mp4';
    case '.m4a':
      return 'audio/mp4';
    case '.mp3':
      return 'audio/mpeg';
    case '.wav':
      return 'audio/wav';
    case '.pdf':
      return 'application/pdf';
    default:
      switch (type) {
        case AttachmentType.image:
          return 'image/*';
        case AttachmentType.video:
          return 'video/*';
        case AttachmentType.audio:
          return 'audio/*';
        case AttachmentType.file:
          return 'application/octet-stream';
      }
  }
}
