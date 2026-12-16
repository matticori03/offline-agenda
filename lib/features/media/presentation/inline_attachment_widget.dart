import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_filex/open_filex.dart';

import '../../../core/models/attachment.dart';
import '../../../data/storage/attachment_file_manager.dart';
import '../../planner/state/planner_providers.dart';
import 'image_viewer_screen.dart';
import 'video_player_screen.dart';

/// Renders an inline photo, video, voice note/audio, or document inside a day sheet.
class InlineAttachmentWidget extends ConsumerStatefulWidget {
  const InlineAttachmentWidget({
    super.key,
    required this.attachmentId,
    required this.sheetId,
    required this.readOnly,
    this.onRemove,
  });

  final String attachmentId;
  final String sheetId;
  final bool readOnly;
  final VoidCallback? onRemove;

  @override
  ConsumerState<InlineAttachmentWidget> createState() =>
      _InlineAttachmentWidgetState();
}

class _InlineAttachmentWidgetState
    extends ConsumerState<InlineAttachmentWidget> {
  AudioPlayer? _audioPlayer;
  bool _isPlayingAudio = false;
  Duration _audioPos = Duration.zero;
  Duration _audioDur = Duration.zero;

  @override
  void dispose() {
    _audioPlayer?.dispose();
    super.dispose();
  }

  Future<void> _toggleAudio(Attachment item) async {
    try {
      final player = _audioPlayer ??= AudioPlayer()
        ..onPlayerStateChanged.listen((s) {
          if (mounted) {
            setState(() => _isPlayingAudio = s == PlayerState.playing);
          }
        })
        ..onPositionChanged.listen((pos) {
          if (mounted) setState(() => _audioPos = pos);
        })
        ..onDurationChanged.listen((dur) {
          if (mounted) setState(() => _audioDur = dur);
        });

      if (_isPlayingAudio) {
        await player.pause();
      } else {
        await player.play(DeviceFileSource(item.localPath));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Questo dispositivo non può riprodurre questo formato audio.'),
          ),
        );
      }
    }
  }

  Future<void> _rename(Attachment item) async {
    final ctrl = TextEditingController(text: item.displayName);
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rinomina'),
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

  Future<void> _showOptionsMenu(Attachment item) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                item.displayName,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            if (item.type == AttachmentType.image) ...[
              ListTile(
                leading: const Icon(Icons.open_in_full),
                title: const Text('Apri immagine'),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ImageViewerScreen(attachmentId: item.id),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.aspect_ratio),
                title: const Text('Dimensione immagine'),
                subtitle: Wrap(
                  spacing: 6,
                  children: [
                    for (final mode in ImageDisplayMode.values)
                      ChoiceChip(
                        label: Text(mode.labelIt),
                        selected: item.displayMode == mode,
                        onSelected: (_) {
                          ref
                              .read(attachmentsProvider.notifier)
                              .updateDisplayMode(item.id, mode);
                          Navigator.pop(ctx);
                        },
                      ),
                  ],
                ),
              ),
              ListTile(
                leading: const Icon(Icons.download_outlined),
                title: const Text('Salva nella galleria'),
                onTap: () async {
                  Navigator.pop(ctx);
                  await AttachmentFileManager.saveImageToGallery(
                    item.localPath,
                  );
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Foto salvata nella galleria'),
                      ),
                    );
                  }
                },
              ),
            ],
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Rinomina'),
              onTap: () {
                Navigator.pop(ctx);
                _rename(item);
              },
            ),
            ListTile(
              leading: const Icon(Icons.share_outlined),
              title: const Text('Condividi'),
              onTap: () {
                Navigator.pop(ctx);
                AttachmentFileManager.shareAttachment(
                  localPath: item.localPath,
                  displayName: item.displayName,
                  mimeType: item.mimeType,
                );
              },
            ),
            if (!widget.readOnly)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.red),
                title: const Text('Rimuovi allegato'),
                onTap: () {
                  Navigator.pop(ctx);
                  widget.onRemove?.call();
                  ref
                      .read(attachmentsProvider.notifier)
                      .unlinkFromSheet(item.id, widget.sheetId);
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = ref
        .watch(attachmentsProvider)
        .where((a) => a.id == widget.attachmentId)
        .firstOrNull;
    if (item == null) return const SizedBox.shrink();

    switch (item.type) {
      case AttachmentType.image:
        return _buildImage(context, item);
      case AttachmentType.audio:
        return _buildAudio(context, item);
      case AttachmentType.video:
        return _buildVideoChip(context, item);
      case AttachmentType.file:
        return _buildFileChip(context, item);
    }
  }

  Widget _buildImage(BuildContext context, Attachment item) {
    final file = File(item.localPath);
    if (item.displayMode == ImageDisplayMode.chip || !file.existsSync()) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: ActionChip(
          avatar: const Icon(Icons.image_outlined, size: 16),
          label: Text(item.displayName, overflow: TextOverflow.ellipsis),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ImageViewerScreen(attachmentId: item.id),
            ),
          ),
        ),
      );
    }

    final height = switch (item.displayMode) {
      ImageDisplayMode.chip => 40.0,
      ImageDisplayMode.small => 76.0,
      ImageDisplayMode.medium => 140.0,
      ImageDisplayMode.large => 220.0,
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: GestureDetector(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ImageViewerScreen(attachmentId: item.id),
          ),
        ),
        onLongPress: () => _showOptionsMenu(item),
        onSecondaryTap: () => _showOptionsMenu(item),
        child: Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.file(
                file,
                height: height,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
            Positioned(
              right: 4,
              top: 4,
              child: Material(
                color: Colors.black54,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => _showOptionsMenu(item),
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(Icons.more_horiz, color: Colors.white, size: 16),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAudio(BuildContext context, Attachment item) {
    final durStr = _audioDur.inSeconds > 0
        ? '${_audioPos.inMinutes}:${(_audioPos.inSeconds % 60).toString().padLeft(2, '0')} / ${_audioDur.inMinutes}:${(_audioDur.inSeconds % 60).toString().padLeft(2, '0')}'
        : item.displayName;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 3),
      child: InkWell(
        onLongPress: () => _showOptionsMenu(item),
        onSecondaryTap: () => _showOptionsMenu(item),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  _isPlayingAudio ? Icons.pause_circle : Icons.play_circle,
                ),
                onPressed: () => _toggleAudio(item),
              ),
              Expanded(
                child: Text(
                  durStr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.more_vert, size: 18),
                onPressed: () => _showOptionsMenu(item),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVideoChip(BuildContext context, Attachment item) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 3),
      child: ListTile(
        dense: true,
        visualDensity: VisualDensity.compact,
        leading: const Icon(Icons.videocam_outlined),
        title: Text(item.displayName, overflow: TextOverflow.ellipsis),
        trailing: IconButton(
          icon: const Icon(Icons.more_vert, size: 18),
          onPressed: () => _showOptionsMenu(item),
        ),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => VideoPlayerScreen(attachmentId: item.id),
          ),
        ),
        onLongPress: () => _showOptionsMenu(item),
      ),
    );
  }

  Widget _buildFileChip(BuildContext context, Attachment item) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 3),
      child: ListTile(
        dense: true,
        visualDensity: VisualDensity.compact,
        leading: const Icon(Icons.insert_drive_file_outlined),
        title: Text(item.displayName, overflow: TextOverflow.ellipsis),
        trailing: IconButton(
          icon: const Icon(Icons.more_vert, size: 18),
          onPressed: () => _showOptionsMenu(item),
        ),
        onTap: () async {
          final res = await AttachmentFileManager.openAttachment(
            localPath: item.localPath,
            displayName: item.displayName,
            mimeType: item.mimeType,
          );
          if (res.type != ResultType.done && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Nessuna app trovata per aprire questo file.'),
              ),
            );
          }
        },
        onLongPress: () => _showOptionsMenu(item),
      ),
    );
  }
}
