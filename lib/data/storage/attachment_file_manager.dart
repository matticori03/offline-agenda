import 'dart:io';

import 'package:gal/gal.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

/// Manages local storage, readable sharing/opening copies, and gallery export for attachments.
class AttachmentFileManager {
  AttachmentFileManager._();

  static const Uuid _uuid = Uuid();

  static Future<Directory> _attachmentsDir() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'attachments'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Imports a source file into `<appDocDir>/attachments/` and returns stored path & size.
  static Future<({String localPath, int sizeBytes})> importFile(
    String sourcePath, {
    String? preferredExtension,
  }) async {
    final dir = await _attachmentsDir();
    final source = File(sourcePath);
    final ext = preferredExtension ?? p.extension(sourcePath);
    final targetPath = p.join(dir.path, '${_uuid.v4()}$ext');
    final copied = await source.copy(targetPath);
    final size = await copied.length();
    return (localPath: copied.path, sizeBytes: size);
  }

  /// Creates a readable-filename copy in temp cache so shared/opened files keep `displayName`.
  static Future<String> _prepareReadableCopy(
    String localPath,
    String displayName,
  ) async {
    final src = File(localPath);
    if (!await src.exists()) {
      throw const FileSystemException('File allegato non trovato');
    }
    final tempDir = await getTemporaryDirectory();
    final shareDir = Directory(p.join(tempDir.path, 'readable_attachments'));
    if (!await shareDir.exists()) {
      await shareDir.create(recursive: true);
    }
    final safeName = displayName
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
        .trim();
    final ext = p.extension(localPath);
    final hasExt = safeName.toLowerCase().endsWith(ext.toLowerCase());
    final finalName = (safeName.isEmpty ? 'allegato' : safeName) +
        (hasExt || ext.isEmpty ? '' : ext);
    final outFile = File(p.join(shareDir.path, finalName));
    await src.copy(outFile.path);
    return outFile.path;
  }

  static Future<void> shareAttachment({
    required String localPath,
    required String displayName,
    String? mimeType,
  }) async {
    final readablePath = await _prepareReadableCopy(localPath, displayName);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(readablePath, mimeType: mimeType, name: displayName)],
      ),
    );
  }

  static Future<OpenResult> openAttachment({
    required String localPath,
    required String displayName,
    String? mimeType,
  }) async {
    final readablePath = await _prepareReadableCopy(localPath, displayName);
    return OpenFilex.open(readablePath, type: mimeType);
  }

  static Future<void> saveImageToGallery(String localPath) async {
    await Gal.putImage(localPath);
  }

  static Future<void> deleteLocalFile(String localPath) async {
    if (localPath.isEmpty) return;
    final file = File(localPath);
    if (await file.exists()) {
      await file.delete();
    }
  }
}
