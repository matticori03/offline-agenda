import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/calendar/calendar_systems.dart';
import '../../../core/models/attachment.dart';
import '../../../data/storage/attachment_file_manager.dart';
import '../../planner/state/planner_providers.dart';
import 'image_viewer_screen.dart';
import 'video_player_screen.dart';

/// Centralized "Foto e file" screen with filters, search, multi-select, and jump-to-day.
class PhotosAndFilesScreen extends ConsumerStatefulWidget {
  const PhotosAndFilesScreen({super.key});

  @override
  ConsumerState<PhotosAndFilesScreen> createState() =>
      _PhotosAndFilesScreenState();
}

class _PhotosAndFilesScreenState extends ConsumerState<PhotosAndFilesScreen> {
  AttachmentType? _typeFilter;
  String? _plannerFilterId;
  String _searchQuery = '';
  DateTimeRange? _dateRange;
  final Set<String> _selectedIds = {};

  void _toggleSelection(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  Future<void> _rename(Attachment item) async {
    final ctrl = TextEditingController(text: item.displayName);
    final val = await showDialog<String>(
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
    if (val != null && val.trim().isNotEmpty) {
      await ref
          .read(attachmentsProvider.notifier)
          .renameAttachment(item.id, val);
    }
  }

  Future<void> _deleteSelected() async {
    final count = _selectedIds.length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(count == 1 ? 'Eliminare 1 elemento?' : 'Eliminare $count elementi?'),
        content: const Text('Verranno rimossi dai giorni in cui compaiono.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Elimina'),
          ),
        ],
      ),
    );
    if (ok == true) {
      for (final id in _selectedIds.toList()) {
        await ref
            .read(attachmentsProvider.notifier)
            .deleteAttachmentEverywhere(id);
      }
      setState(() => _selectedIds.clear());
    }
  }

  void _jumpToDay(Attachment item) {
    if (item.linkedSheetIds.isEmpty) return;
    final first = item.linkedSheetIds.first;
    final parts = first.split('::');
    if (parts.length != 2) return;
    final plannerId = parts[0];
    final dateKey = parts[1];
    ref.read(plannersProvider.notifier).selectPlanner(plannerId);
    final parsed = DateTime.tryParse(dateKey);
    if (parsed != null) {
      ref.read(navigationProvider.notifier).jumpToDate(parsed);
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(attachmentsProvider);
    final planners = ref.watch(plannersProvider);

    final filtered = all.where((a) {
      if (_typeFilter != null && a.type != _typeFilter) return false;
      if (_searchQuery.isNotEmpty &&
          !a.displayName.toLowerCase().contains(_searchQuery.toLowerCase())) {
        return false;
      }
      if (_plannerFilterId != null &&
          !a.linkedSheetIds.any((s) => s.startsWith('$_plannerFilterId::'))) {
        return false;
      }
      if (_dateRange != null) {
        final d = CalendarUtils.dateOnly(a.createdAt);
        if (d.isBefore(CalendarUtils.dateOnly(_dateRange!.start)) ||
            d.isAfter(CalendarUtils.dateOnly(_dateRange!.end))) {
          return false;
        }
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _selectedIds.isEmpty
              ? 'Foto e file'
              : '${_selectedIds.length} selezionati',
        ),
        actions: [
          if (_selectedIds.isNotEmpty) ...[
            IconButton(
              tooltip: 'Elimina selezionati',
              icon: const Icon(Icons.delete_outline),
              onPressed: _deleteSelected,
            ),
            IconButton(
              tooltip: 'Deseleziona',
              icon: const Icon(Icons.close),
              onPressed: () => setState(() => _selectedIds.clear()),
            ),
          ] else ...[
            IconButton(
              tooltip: 'Scegli le date',
              icon: Icon(
                Icons.date_range,
                color: _dateRange != null
                    ? Theme.of(context).colorScheme.primary
                    : null,
              ),
              onPressed: () async {
                if (_dateRange != null) {
                  setState(() => _dateRange = null);
                  return;
                }
                final picked = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100),
                );
                if (picked != null) setState(() => _dateRange = picked);
              },
            ),
          ],
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Cerca per nome',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (v) => setState(() => _searchQuery = v.trim()),
                  ),
                ),
                const SizedBox(width: 8),
                DropdownButton<String?>(
                  value: _plannerFilterId,
                  hint: const Text('Tutti'),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Tutti i planner'),
                    ),
                    for (final p in planners)
                      DropdownMenuItem<String?>(
                        value: p.id,
                        child: Text(p.name),
                      ),
                  ],
                  onChanged: (v) => setState(() => _plannerFilterId = v),
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: [
                FilterChip(
                  label: const Text('Tutti'),
                  selected: _typeFilter == null,
                  onSelected: (_) => setState(() => _typeFilter = null),
                ),
                const SizedBox(width: 6),
                for (final t in AttachmentType.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: Text(t.labelIt),
                      selected: _typeFilter == t,
                      onSelected: (_) => setState(() => _typeFilter = t),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? const Center(
                    child: Text('Ancora nessuna foto o file nei tuoi planner'),
                  )
                : ListView.builder(
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final item = filtered[index];
                      final isSelected = _selectedIds.contains(item.id);
                      return ListTile(
                        selected: isSelected,
                        leading: _leadingPreview(item),
                        title: Text(item.displayName),
                        subtitle: Text(
                          '${item.type.labelIt} • ${(item.sizeBytes / 1024).toStringAsFixed(1)} KB',
                        ),
                        onLongPress: () => _toggleSelection(item.id),
                        onTap: () {
                          if (_selectedIds.isNotEmpty) {
                            _toggleSelection(item.id);
                            return;
                          }
                          if (item.type == AttachmentType.image) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    ImageViewerScreen(attachmentId: item.id),
                              ),
                            );
                          } else if (item.type == AttachmentType.video) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    VideoPlayerScreen(attachmentId: item.id),
                              ),
                            );
                          } else {
                            AttachmentFileManager.openAttachment(
                              localPath: item.localPath,
                              displayName: item.displayName,
                              mimeType: item.mimeType,
                            );
                          }
                        },
                        trailing: PopupMenuButton<String>(
                          onSelected: (action) async {
                            switch (action) {
                              case 'day':
                                _jumpToDay(item);
                              case 'rename':
                                await _rename(item);
                              case 'share':
                                await AttachmentFileManager.shareAttachment(
                                  localPath: item.localPath,
                                  displayName: item.displayName,
                                  mimeType: item.mimeType,
                                );
                              case 'delete':
                                await ref
                                    .read(attachmentsProvider.notifier)
                                    .deleteAttachmentEverywhere(item.id);
                            }
                          },
                          itemBuilder: (_) => [
                            if (item.linkedSheetIds.isNotEmpty)
                              const PopupMenuItem(
                                value: 'day',
                                child: Text('Vai al giorno'),
                              ),
                            const PopupMenuItem(
                              value: 'rename',
                              child: Text('Rinomina'),
                            ),
                            const PopupMenuItem(
                              value: 'share',
                              child: Text('Condividi'),
                            ),
                            const PopupMenuItem(
                              value: 'delete',
                              child: Text('Elimina'),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _leadingPreview(Attachment item) {
    if (item.type == AttachmentType.image && File(item.localPath).existsSync()) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: Image.file(
          File(item.localPath),
          width: 44,
          height: 44,
          fit: BoxFit.cover,
        ),
      );
    }
    return CircleAvatar(
      child: Icon(switch (item.type) {
        AttachmentType.image => Icons.image_outlined,
        AttachmentType.video => Icons.videocam_outlined,
        AttachmentType.audio => Icons.audiotrack_outlined,
        AttachmentType.file => Icons.insert_drive_file_outlined,
      }),
    );
  }
}
