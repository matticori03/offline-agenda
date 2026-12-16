import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../../../data/storage/attachment_file_manager.dart';
import '../../planner/state/planner_providers.dart';

/// Integrated video player screen with keyboard skip controls and sharing.
class VideoPlayerScreen extends ConsumerStatefulWidget {
  const VideoPlayerScreen({super.key, required this.attachmentId});

  final String attachmentId;

  @override
  ConsumerState<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends ConsumerState<VideoPlayerScreen> {
  VideoPlayerController? _controller;
  bool _loadError = false;

  @override
  void initState() {
    super.initState();
    _initPlayer();
  }

  Future<void> _initPlayer() async {
    final item = ref
        .read(attachmentsProvider)
        .where((a) => a.id == widget.attachmentId)
        .firstOrNull;
    if (item == null || !File(item.localPath).existsSync()) {
      setState(() => _loadError = true);
      return;
    }
    try {
      final ctrl = VideoPlayerController.file(File(item.localPath));
      await ctrl.initialize();
      ctrl.addListener(() {
        if (mounted) setState(() {});
      });
      if (mounted) {
        setState(() => _controller = ctrl);
        await ctrl.play();
      } else {
        await ctrl.dispose();
      }
    } catch (_) {
      if (mounted) setState(() => _loadError = true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _seekRelative(int seconds) {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    final next = c.value.position + Duration(seconds: seconds);
    final clamped = next < Duration.zero
        ? Duration.zero
        : (next > c.value.duration ? c.value.duration : next);
    c.seekTo(clamped);
  }

  @override
  Widget build(BuildContext context) {
    final item = ref
        .watch(attachmentsProvider)
        .where((a) => a.id == widget.attachmentId)
        .firstOrNull;

    final c = _controller;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            _seekRelative(-5),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            _seekRelative(5),
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black87,
          foregroundColor: Colors.white,
          title: Text(item?.displayName ?? 'Video'),
          actions: [
            if (item != null)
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
        body: _loadError
            ? const Center(
                child: Text(
                  'Questo dispositivo non può riprodurre questo video.',
                  style: TextStyle(color: Colors.white),
                ),
              )
            : (c == null || !c.value.isInitialized)
                ? const Center(child: CircularProgressIndicator())
                : Column(
                    children: [
                      Expanded(
                        child: Center(
                          child: AspectRatio(
                            aspectRatio: c.value.aspectRatio,
                            child: VideoPlayer(c),
                          ),
                        ),
                      ),
                      Container(
                        color: Colors.black87,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: SafeArea(
                          top: false,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              VideoProgressIndicator(
                                c,
                                allowScrubbing: true,
                              ),
                              const SizedBox(height: 6),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  IconButton(
                                    color: Colors.white,
                                    icon: const Icon(Icons.replay_5),
                                    onPressed: () => _seekRelative(-5),
                                  ),
                                  IconButton(
                                    color: Colors.white,
                                    iconSize: 34,
                                    icon: Icon(
                                      c.value.isPlaying
                                          ? Icons.pause_circle
                                          : Icons.play_circle,
                                    ),
                                    onPressed: () {
                                      if (c.value.isPlaying) {
                                        c.pause();
                                      } else {
                                        c.play();
                                      }
                                    },
                                  ),
                                  IconButton(
                                    color: Colors.white,
                                    icon: const Icon(Icons.forward_5),
                                    onPressed: () => _seekRelative(5),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }
}
