import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/home_widget_config.dart';
import '../../../core/models/rich_document.dart';
import '../../../data/storage/planner_repository.dart';
import '../../planner/state/planner_providers.dart';

/// Platform contract bridging Flutter state to Android AppWidgetProviders.
abstract class HomeWidgetPlatformBridge {
  Future<void> syncSnapshot(String snapshotJson);
  Future<List<InstalledHomeWidget>> getInstalledWidgets();
  Future<void> refreshAll();
}

/// Real Android `MethodChannel` bridge (`it.matticori.weekly_planner/widgets`).
class MethodChannelHomeWidgetBridge implements HomeWidgetPlatformBridge {
  static const MethodChannel _channel =
      MethodChannel('it.matticori.weekly_planner/widgets');

  @override
  Future<void> syncSnapshot(String snapshotJson) async {
    try {
      await _channel.invokeMethod<void>('syncWidgetSnapshot', {
        'snapshotJson': snapshotJson,
      });
    } on MissingPluginException {
      // Ignored in tests or desktop platforms.
    } on PlatformException {
      // Best-effort sync.
    }
  }

  @override
  Future<List<InstalledHomeWidget>> getInstalledWidgets() async {
    try {
      final raw = await _channel.invokeListMethod<dynamic>('getInstalledWidgets');
      if (raw == null) return const [];
      final out = <InstalledHomeWidget>[];
      for (final item in raw) {
        if (item is Map) {
          final id = item['appWidgetId'] as int?;
          final fmtName = item['format'] as String? ?? 'dayLarge';
          if (id != null) {
            final fmt = HomeWidgetFormat.values.firstWhere(
              (f) => f.name == fmtName,
              orElse: () => HomeWidgetFormat.dayLarge,
            );
            out.add(InstalledHomeWidget(appWidgetId: id, format: fmt));
          }
        }
      }
      return out;
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  @override
  Future<void> refreshAll() async {
    try {
      await _channel.invokeMethod<void>('refreshAllWidgets');
    } on MissingPluginException {
      // No-op in tests.
    }
  }
}

/// Deterministic test double capturing widget snapshots & installed widget list.
class InMemoryHomeWidgetBridge implements HomeWidgetPlatformBridge {
  InMemoryHomeWidgetBridge({this.installed = const []});

  final List<InstalledHomeWidget> installed;
  String? lastSnapshotJson;
  int syncCount = 0;
  int refreshCount = 0;

  @override
  Future<void> syncSnapshot(String snapshotJson) async {
    lastSnapshotJson = snapshotJson;
    syncCount++;
  }

  @override
  Future<List<InstalledHomeWidget>> getInstalledWidgets() async => installed;

  @override
  Future<void> refreshAll() async {
    refreshCount++;
  }
}

final homeWidgetBridgeProvider = Provider<HomeWidgetPlatformBridge>((ref) {
  return MethodChannelHomeWidgetBridge();
});

/// Serializes planner sheets, notes & widget preferences and pushes them to native Home Widgets.
class HomeWidgetSyncService {
  HomeWidgetSyncService(this._repository, this._bridge);

  final PlannerRepository _repository;
  final HomeWidgetPlatformBridge _bridge;

  String _formatDocumentForWidget(SheetDocument doc) {
    final buffer = <String>[];
    var numIndex = 0;
    for (final line in doc.lines) {
      if (line.text.trim().isEmpty &&
          !line.isEmbed &&
          line.timeText.trim().isEmpty) {
        numIndex = 0;
        continue;
      }
      final body = line.attachmentId != null
          ? '[Allegato]'
          : line.handwritingBlockId != null
              ? '[Nota a mano]'
              : line.text.trim();
      final timePrefix = line.timeText.trim().isNotEmpty
          ? '${line.timeText.trim()} '
          : '';
      String marker = '';
      switch (line.listType) {
        case LineListType.unchecked:
          numIndex = 0;
          marker = '☐ ';
        case LineListType.checked:
          numIndex = 0;
          marker = '☑ ';
        case LineListType.bullet:
          numIndex = 0;
          marker = '• ';
        case LineListType.numbered:
          numIndex++;
          marker = '$numIndex. ';
        case LineListType.none:
          numIndex = 0;
      }
      buffer.add('$timePrefix$marker$body');
    }
    return buffer.join('\n');
  }

  Future<String> buildSnapshotJson() async {
    final planners = await _repository.loadPlanners();
    final sheets = await _repository.loadAllSheets();
    final notebooks = await _repository.loadNotebooks();
    final notes = await _repository.loadNotes()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final settings = await _repository.loadSettings();

    final sheetTexts = <String, String>{};
    for (final s in sheets) {
      final doc = SheetDocument.fromDeltaJson(
        s.deltaJson,
        fallbackPlainText: s.plainText,
        fallbackTimes: s.timeColumnLines,
      );
      final formatted = _formatDocumentForWidget(doc);
      if (formatted.isNotEmpty) {
        sheetTexts[s.id] = formatted;
      }
    }

    final payload = {
      'activePlannerId': settings.activePlannerId,
      'firstDayOfWeek': settings.firstDayOfWeek,
      'appColorValue': settings.appColorValue,
      'sheetColorValue': settings.sheetColorValue,
      'planners': [
        for (final p in planners)
          {
            'id': p.id,
            'name': p.name,
            'type': p.type.name,
          },
      ],
      'sheets': sheetTexts,
      'notebooks': [
        for (final nb in notebooks)
          {
            'id': nb.id,
            'name': nb.name,
          },
      ],
      'notes': [
        for (final n in notes)
          {
            'id': n.id,
            'notebookId': n.notebookId,
            'title': n.title,
            'text': _formatDocumentForWidget(
              SheetDocument.fromDeltaJson(
                n.deltaJson,
                fallbackPlainText: n.plainText,
              ),
            ),
          },
      ],
      'widgetConfigs': settings.widgetConfigs.map(
        (k, v) => MapEntry(k.toString(), v.toJson()),
      ),
    };

    return jsonEncode(payload);
  }

  Future<void> syncNow() async {
    final json = await buildSnapshotJson();
    await _bridge.syncSnapshot(json);
  }

  Future<List<InstalledHomeWidget>> getInstalledWidgets() =>
      _bridge.getInstalledWidgets();
}

final homeWidgetSyncServiceProvider = Provider<HomeWidgetSyncService>((ref) {
  final repo = ref.watch(repositoryProvider);
  final bridge = ref.watch(homeWidgetBridgeProvider);
  return HomeWidgetSyncService(repo, bridge);
});
