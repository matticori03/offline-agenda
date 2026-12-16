import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/calendar/calendar_systems.dart';
import '../../../core/models/app_settings.dart';
import '../../../core/models/attachment.dart';
import '../../../core/models/day_sheet.dart';
import '../../../core/models/handwriting.dart';
import '../../../core/models/planner.dart';
import '../../../core/models/rich_document.dart';
import '../../../data/storage/attachment_file_manager.dart';
import '../../../data/storage/planner_repository.dart';

/// Must be overridden in `ProviderScope` at startup (or in tests).
final repositoryProvider = Provider<PlannerRepository>((ref) {
  throw UnimplementedError('repositoryProvider must be overridden');
});

/// Initial bootstrap payload loaded before `runApp`.
class BootstrapData {
  const BootstrapData({required this.planners, required this.settings});
  final List<Planner> planners;
  final AppSettings settings;
}

final bootstrapDataProvider = Provider<BootstrapData>((ref) {
  throw UnimplementedError('bootstrapDataProvider must be overridden');
});

/// Manages global `AppSettings` and persists changes immediately.
class SettingsNotifier extends StateNotifier<AppSettings> {
  SettingsNotifier(this._repository, AppSettings initial) : super(initial);

  final PlannerRepository _repository;

  Future<void> update(AppSettings Function(AppSettings current) transform) async {
    final next = transform(state);
    state = next;
    await _repository.saveSettings(next);
  }

  Future<void> reloadFromRepository() async {
    state = await _repository.loadSettings();
  }

  Future<void> toggleShortcut(TopBarShortcut shortcut) async {
    await update((s) {
      final list = List<TopBarShortcut>.from(s.enabledShortcuts);
      if (list.contains(shortcut)) {
        list.remove(shortcut);
      } else {
        list.add(shortcut);
      }
      return s.copyWith(enabledShortcuts: list);
    });
  }

  Future<void> togglePerPlannerField(PerPlannerOverrideField field) async {
    await update((s) {
      final next = Set<PerPlannerOverrideField>.from(
        s.separatedPerPlannerFields,
      );
      if (next.contains(field)) {
        next.remove(field);
      } else {
        next.add(field);
      }
      return s.copyWith(separatedPerPlannerFields: next);
    });
  }

  Future<void> resetSheetWeights() async {
    await update(
      (s) => s.copyWith(sevenSheetWeights: AppSettings.defaultSheetWeights),
    );
  }

  Future<void> resetDayHeaders() async {
    await update(
      (s) => s.copyWith(
        headerBoldWeight: 700,
        todayIndicatorIcon: TodayIndicatorIcon.star,
        todayHeaderColorValue: s.appColorValue,
        weekdayHeaderColors: const {},
      ),
    );
  }
}

final settingsProvider =
    StateNotifierProvider<SettingsNotifier, AppSettings>((ref) {
  final repo = ref.watch(repositoryProvider);
  final boot = ref.watch(bootstrapDataProvider);
  return SettingsNotifier(repo, boot.settings);
});

/// Manages the list of planners (weekly + fixed).
class PlannersNotifier extends StateNotifier<List<Planner>> {
  PlannersNotifier(this._repository, this._ref, List<Planner> initial)
      : super(initial);

  final PlannerRepository _repository;
  final Ref _ref;
  static const Uuid _uuid = Uuid();

  Future<void> reloadFromRepository() async {
    final loaded = await _repository.loadPlanners();
    if (loaded.isNotEmpty) {
      state = loaded;
    }
  }

  Future<String?> createPlanner({
    required String name,
    required PlannerType type,
  }) async {
    final err = Planner.validateName(name, state.map((p) => p.name));
    if (err != null) return err;

    final now = DateTime.now();
    final created = Planner(
      id: _uuid.v4(),
      name: name.trim(),
      type: type,
      sortOrder: state.length,
      createdAt: now,
      updatedAt: now,
    );
    final next = [...state, created];
    state = next;
    await _repository.savePlanners(next);
    await selectPlanner(created.id);
    return null;
  }

  Future<String?> renamePlanner(String plannerId, String newName) async {
    final existing = state.firstWhere((p) => p.id == plannerId);
    final err = Planner.validateName(
      newName,
      state.map((p) => p.name),
      currentName: existing.name,
    );
    if (err != null) return err;

    final next = [
      for (final p in state)
        if (p.id == plannerId)
          p.copyWith(name: newName.trim(), updatedAt: DateTime.now())
        else
          p,
    ];
    state = next;
    await _repository.savePlanners(next);
    return null;
  }

  Future<String?> deletePlanner(String plannerId) async {
    if (state.length <= 1) {
      return 'Non è possibile eliminare tutti i planner, deve essercene almeno 1';
    }
    final next = state.where((p) => p.id != plannerId).toList();
    final reindexed = [
      for (var i = 0; i < next.length; i++) next[i].copyWith(sortOrder: i),
    ];
    state = reindexed;
    await _repository.savePlanners(reindexed);
    await _repository.deleteSheetsForPlanner(plannerId);

    final activeId = _ref.read(settingsProvider).activePlannerId;
    if (activeId == plannerId) {
      await _ref
          .read(settingsProvider.notifier)
          .update((s) => s.copyWith(activePlannerId: reindexed.first.id));
    }
    return null;
  }

  Future<void> reorderPlanners(int oldIndex, int newIndex) async {
    final list = List<Planner>.from(state);
    if (newIndex > oldIndex) newIndex -= 1;
    final item = list.removeAt(oldIndex);
    list.insert(newIndex, item);
    final reindexed = [
      for (var i = 0; i < list.length; i++) list[i].copyWith(sortOrder: i),
    ];
    state = reindexed;
    await _repository.savePlanners(reindexed);
  }

  Future<void> selectPlanner(String plannerId) async {
    await _ref
        .read(settingsProvider.notifier)
        .update((s) => s.copyWith(activePlannerId: plannerId));
  }

  Future<void> updateOverrides(
    String plannerId,
    PlannerOverrideSettings Function(PlannerOverrideSettings current) transform,
  ) async {
    final next = [
      for (final p in state)
        if (p.id == plannerId)
          p.copyWith(
            overrides: transform(p.overrides),
            updatedAt: DateTime.now(),
          )
        else
          p,
    ];
    state = next;
    await _repository.savePlanners(next);
  }
}

final plannersProvider =
    StateNotifierProvider<PlannersNotifier, List<Planner>>((ref) {
  final repo = ref.watch(repositoryProvider);
  final boot = ref.watch(bootstrapDataProvider);
  return PlannersNotifier(repo, ref, boot.planners);
});

/// Currently selected primary planner.
final activePlannerProvider = Provider<Planner>((ref) {
  final planners = ref.watch(plannersProvider);
  final activeId = ref.watch(settingsProvider.select((s) => s.activePlannerId));
  return planners.firstWhere(
    (p) => p.id == activeId,
    orElse: () => planners.first,
  );
});

/// Effective settings resolved for a specific planner (global + per-planner overrides).
@immutable
class EffectivePlannerSettings {
  const EffectivePlannerSettings({
    required this.appColorValue,
    required this.sheetColorValue,
    required this.layoutMode,
    required this.showTimeColumn,
  });

  final int appColorValue;
  final int sheetColorValue;
  final SheetLayoutMode layoutMode;
  final bool showTimeColumn;
}

final effectiveSettingsProvider =
    Provider.family<EffectivePlannerSettings, String>((ref, plannerId) {
  final global = ref.watch(settingsProvider);
  final planners = ref.watch(plannersProvider);
  final planner = planners.firstWhere(
    (p) => p.id == plannerId,
    orElse: () => planners.first,
  );
  final sep = global.separatedPerPlannerFields;

  final appColor = sep.contains(PerPlannerOverrideField.appColor)
      ? (planner.overrides.appColorValue ?? global.appColorValue)
      : global.appColorValue;
  final sheetColor = sep.contains(PerPlannerOverrideField.sheetColor)
      ? (planner.overrides.sheetColorValue ?? global.sheetColorValue)
      : global.sheetColorValue;
  final layout = sep.contains(PerPlannerOverrideField.layoutMode)
      ? (planner.overrides.layoutMode ?? global.layoutMode)
      : global.layoutMode;
  final timeCol = sep.contains(PerPlannerOverrideField.timeColumn)
      ? (planner.overrides.showTimeColumn ?? global.showTimeColumn)
      : global.showTimeColumn;

  // Fixed planners cannot use monthly layout; fall back cleanly to 7 sheets.
  final resolvedLayout = (planner.type == PlannerType.fixed &&
          layout == SheetLayoutMode.monthly)
      ? SheetLayoutMode.sevenSheets
      : layout;

  return EffectivePlannerSettings(
    appColorValue: appColor,
    sheetColorValue: sheetColor,
    layoutMode: resolvedLayout,
    showTimeColumn: timeCol,
  );
});

/// Navigation state for primary and secondary (dual-week) panes.
@immutable
class PlannerNavigationState {
  const PlannerNavigationState({
    required this.focusedDate,
    required this.secondaryDate,
    this.secondaryPlannerId,
    this.activePane = 0,
    this.isResizingSheets = false,
  });

  final DateTime focusedDate;
  final DateTime secondaryDate;
  final String? secondaryPlannerId;

  /// `0` = primary pane, `1` = secondary pane (for dual-week side-by-side).
  final int activePane;
  final bool isResizingSheets;

  PlannerNavigationState copyWith({
    DateTime? focusedDate,
    DateTime? secondaryDate,
    String? secondaryPlannerId,
    int? activePane,
    bool? isResizingSheets,
  }) {
    return PlannerNavigationState(
      focusedDate: focusedDate ?? this.focusedDate,
      secondaryDate: secondaryDate ?? this.secondaryDate,
      secondaryPlannerId: secondaryPlannerId ?? this.secondaryPlannerId,
      activePane: activePane ?? this.activePane,
      isResizingSheets: isResizingSheets ?? this.isResizingSheets,
    );
  }
}

class NavigationNotifier extends StateNotifier<PlannerNavigationState> {
  NavigationNotifier()
      : super(
          PlannerNavigationState(
            focusedDate: CalendarUtils.dateOnly(DateTime.now()),
            secondaryDate: CalendarUtils.dateOnly(
              DateTime.now().add(const Duration(days: 7)),
            ),
          ),
        );

  void goToToday() {
    final today = CalendarUtils.dateOnly(DateTime.now());
    if (state.activePane == 0) {
      state = state.copyWith(focusedDate: today);
    } else {
      state = state.copyWith(secondaryDate: today);
    }
  }

  void jumpToDate(DateTime date, {int pane = 0}) {
    final d = CalendarUtils.dateOnly(date);
    if (pane == 0) {
      state = state.copyWith(focusedDate: d);
    } else {
      state = state.copyWith(secondaryDate: d);
    }
  }

  void stepDays(int deltaDays, {int pane = 0}) {
    if (pane == 0) {
      state = state.copyWith(
        focusedDate: state.focusedDate.add(Duration(days: deltaDays)),
      );
    } else {
      state = state.copyWith(
        secondaryDate: state.secondaryDate.add(Duration(days: deltaDays)),
      );
    }
  }

  void setActivePane(int pane) => state = state.copyWith(activePane: pane);

  void setSecondaryPlanner(String plannerId) =>
      state = state.copyWith(secondaryPlannerId: plannerId);

  void setResizingSheets(bool value) =>
      state = state.copyWith(isResizingSheets: value);
}

final navigationProvider =
    StateNotifierProvider<NavigationNotifier, PlannerNavigationState>((ref) {
  return NavigationNotifier();
});

/// Key identifying a single day sheet in storage.
@immutable
class SheetKey {
  const SheetKey({required this.plannerId, required this.dateKey});
  final String plannerId;
  final String dateKey;

  @override
  bool operator ==(Object other) =>
      other is SheetKey &&
      other.plannerId == plannerId &&
      other.dateKey == dateKey;

  @override
  int get hashCode => Object.hash(plannerId, dateKey);
}

/// Manages loading, saving, and per-sheet isolated Undo/Redo for a single `DaySheet`.
class DaySheetNotifier extends StateNotifier<AsyncValue<DaySheet>> {
  DaySheetNotifier(this._repository, this._key)
      : super(const AsyncValue.loading()) {
    _loadFuture = _load();
  }

  final PlannerRepository _repository;
  final SheetKey _key;
  static const int _maxHistory = 60;

  final List<SheetDocument> _undoStack = [];
  final List<SheetDocument> _redoStack = [];
  SheetDocument? _cachedDoc;
  bool _hasLocalWrite = false;
  late final Future<void> _loadFuture;

  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;

  Future<SheetDocument> ensureLoaded() async {
    await _loadFuture;
    return currentDocument;
  }

  SheetDocument get currentDocument {
    if (_cachedDoc != null) return _cachedDoc!;
    final sheet = state.valueOrNull;
    if (sheet == null) return SheetDocument.empty();
    _cachedDoc = SheetDocument.fromDeltaJson(
      sheet.deltaJson,
      fallbackPlainText: sheet.plainText,
      fallbackTimes: sheet.timeColumnLines,
    );
    return _cachedDoc!;
  }

  Future<void> _load() async {
    final sheet =
        await _repository.getOrCreateSheet(_key.plannerId, _key.dateKey);
    if (_hasLocalWrite) return;
    _cachedDoc = SheetDocument.fromDeltaJson(
      sheet.deltaJson,
      fallbackPlainText: sheet.plainText,
      fallbackTimes: sheet.timeColumnLines,
    );
    if (mounted) {
      state = AsyncValue.data(sheet);
    }
  }

  Future<void> updateDocument(
    SheetDocument nextDoc, {
    bool recordHistory = true,
  }) async {
    final prevDoc = currentDocument;
    if (prevDoc == nextDoc) return;

    if (recordHistory) {
      _undoStack.add(prevDoc);
      if (_undoStack.length > _maxHistory) {
        _undoStack.removeAt(0);
      }
      _redoStack.clear();
    }
    await _commitDocument(nextDoc);
  }

  Future<void> undo() async {
    if (_undoStack.isEmpty) return;
    _redoStack.add(currentDocument);
    final prev = _undoStack.removeLast();
    await _commitDocument(prev);
  }

  Future<void> redo() async {
    if (_redoStack.isEmpty) return;
    _undoStack.add(currentDocument);
    final next = _redoStack.removeLast();
    await _commitDocument(next);
  }

  Future<void> _commitDocument(SheetDocument doc) async {
    _hasLocalWrite = true;
    _cachedDoc = doc;
    final current = state.valueOrNull ??
        DaySheet(
          id: DaySheet.composeId(_key.plannerId, _key.dateKey),
          plannerId: _key.plannerId,
          dateKey: _key.dateKey,
          updatedAt: DateTime.now(),
        );
    final updated = current.copyWith(
      plainText: doc.toPlainText(),
      deltaJson: doc.toDeltaJson(),
      timeColumnLines: doc.toTimeColumnLines(),
      updatedAt: DateTime.now(),
    );
    if (mounted) {
      state = AsyncValue.data(updated);
    }
    await _repository.saveSheet(updated);
  }

  Future<void> updateText(String plainText) async {
    final nextDoc = SheetDocument.fromDeltaJson(
      null,
      fallbackPlainText: plainText,
      fallbackTimes: currentDocument.toTimeColumnLines(),
    );
    await updateDocument(nextDoc);
  }

  Future<void> updateTimeLines(List<String> lines) async {
    final nextDoc = currentDocument.applyTimeSlots(lines);
    await updateDocument(nextDoc);
  }
}

final daySheetProvider = StateNotifierProvider.family<DaySheetNotifier,
    AsyncValue<DaySheet>, SheetKey>((ref, key) {
  final repo = ref.watch(repositoryProvider);
  return DaySheetNotifier(repo, key);
});

/// Tracks the currently focused sheet & line for the formatting toolbar.
@immutable
class ActiveEditorSession {
  const ActiveEditorSession({
    this.sheetKey,
    this.lineIndex = 0,
    this.typingSequence = 0,
  });

  final SheetKey? sheetKey;
  final int lineIndex;

  /// Incremented when typing begins so open color palettes auto-close.
  final int typingSequence;

  ActiveEditorSession copyWith({
    SheetKey? sheetKey,
    bool clearSheet = false,
    int? lineIndex,
    int? typingSequence,
  }) {
    return ActiveEditorSession(
      sheetKey: clearSheet ? null : (sheetKey ?? this.sheetKey),
      lineIndex: lineIndex ?? this.lineIndex,
      typingSequence: typingSequence ?? this.typingSequence,
    );
  }
}

class ActiveEditorNotifier extends StateNotifier<ActiveEditorSession> {
  ActiveEditorNotifier() : super(const ActiveEditorSession());

  void focusLine(SheetKey key, int lineIndex) {
    state = state.copyWith(sheetKey: key, lineIndex: lineIndex);
  }

  void clearFocus(SheetKey key) {
    if (state.sheetKey == key) {
      state = state.copyWith(clearSheet: true);
    }
  }

  void clearAll() {
    if (state.sheetKey != null) {
      state = state.copyWith(clearSheet: true);
    }
  }

  void notifyTyping() {
    state = state.copyWith(typingSequence: state.typingSequence + 1);
  }
}

final activeEditorProvider =
    StateNotifierProvider<ActiveEditorNotifier, ActiveEditorSession>((ref) {
  return ActiveEditorNotifier();
});

/// Service handling cross-sheet drag & drop and bulk auto-fill of time slots.
class SheetOperationsService {
  SheetOperationsService(this._ref, this._repository);

  final Ref _ref;
  final PlannerRepository _repository;

  /// Moves one task line (text, formatting, checkbox state, time) between sheets.
  Future<void> moveTaskBetweenSheets({
    required SheetKey fromKey,
    required int fromLineIndex,
    required SheetKey toKey,
    int? toLineIndex,
  }) async {
    if (fromKey == toKey) {
      final notifier = _ref.read(daySheetProvider(fromKey).notifier);
      final doc = notifier.currentDocument;
      final targetIdx =
          (toLineIndex ?? doc.lines.length - 1).clamp(0, doc.lines.length - 1);
      await notifier.updateDocument(doc.reorderLine(fromLineIndex, targetIdx));
      return;
    }

    final fromNotifier = _ref.read(daySheetProvider(fromKey).notifier);
    final toNotifier = _ref.read(daySheetProvider(toKey).notifier);
    final sourceDoc = fromNotifier.currentDocument;
    if (fromLineIndex < 0 || fromLineIndex >= sourceDoc.lines.length) return;

    final taskLine = sourceDoc.lines[fromLineIndex];
    final targetDoc = toNotifier.currentDocument;

    // If target has only a single empty placeholder line, replace it cleanly.
    SheetDocument nextTarget;
    if (targetDoc.lines.length == 1 &&
        targetDoc.lines.first.text.isEmpty &&
        targetDoc.lines.first.listType == LineListType.none &&
        targetDoc.lines.first.timeText.isEmpty) {
      nextTarget = SheetDocument(lines: [taskLine]);
    } else {
      final insertAt = (toLineIndex ?? targetDoc.lines.length)
          .clamp(0, targetDoc.lines.length);
      nextTarget = targetDoc.insertLine(insertAt, taskLine);
    }

    await fromNotifier.updateDocument(sourceDoc.removeLine(fromLineIndex));
    await toNotifier.updateDocument(nextTarget);
  }

  /// Writes [slots] into the time column for all matching weekdays in [months].
  Future<int> applyAutoTimeSlots({
    required String plannerId,
    required PlannerType plannerType,
    required List<String> slots,
    required Set<int> weekdays,
    required List<DateTime> months,
  }) async {
    if (weekdays.isEmpty) return 0;

    final targetKeys = <String>[];
    if (plannerType == PlannerType.fixed) {
      for (final w in weekdays) {
        targetKeys.add(CalendarUtils.fixedWeekdayKey(w));
      }
    } else {
      for (final m in months) {
        final daysInMonth = DateTime(m.year, m.month + 1, 0).day;
        for (var day = 1; day <= daysInMonth; day++) {
          final d = DateTime(m.year, m.month, day);
          if (weekdays.contains(d.weekday)) {
            targetKeys.add(CalendarUtils.dateKey(d));
          }
        }
      }
    }

    for (final dateKey in targetKeys) {
      final key = SheetKey(plannerId: plannerId, dateKey: dateKey);
      final sheet = await _repository.getOrCreateSheet(plannerId, dateKey);
      final doc = SheetDocument.fromDeltaJson(
        sheet.deltaJson,
        fallbackPlainText: sheet.plainText,
        fallbackTimes: sheet.timeColumnLines,
      );
      final updatedDoc = doc.applyTimeSlots(slots);
      final updatedSheet = sheet.copyWith(
        plainText: updatedDoc.toPlainText(),
        deltaJson: updatedDoc.toDeltaJson(),
        timeColumnLines: updatedDoc.toTimeColumnLines(),
        updatedAt: DateTime.now(),
      );
      await _repository.saveSheet(updatedSheet);
      if (_ref.exists(daySheetProvider(key))) {
        await _ref
            .read(daySheetProvider(key).notifier)
            .updateDocument(updatedDoc, recordHistory: true);
      }
    }
    return targetKeys.length;
  }
}

final sheetOperationsProvider = Provider<SheetOperationsService>((ref) {
  final repo = ref.watch(repositoryProvider);
  return SheetOperationsService(ref, repo);
});

/// Manages all locally stored attachments across planners and sheets.
class AttachmentsNotifier extends StateNotifier<List<Attachment>> {
  AttachmentsNotifier(this._repository, this._ref) : super(const []) {
    _load();
  }

  final PlannerRepository _repository;
  final Ref _ref;
  bool _hasLocalMutation = false;

  Future<void> _load() async {
    final loaded = await _repository.loadAttachments();
    if (!_hasLocalMutation && mounted) state = loaded;
  }

  Future<void> addAttachment(Attachment attachment) async {
    _hasLocalMutation = true;
    state = [attachment, ...state];
    await _repository.saveAttachment(attachment);
  }

  Future<void> renameAttachment(String id, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;
    Attachment? updated;
    state = [
      for (final a in state)
        if (a.id == id) (updated = a.copyWith(displayName: trimmed)) else a,
    ];
    if (updated != null) {
      await _repository.saveAttachment(updated);
    }
  }

  Future<void> updateDisplayMode(String id, ImageDisplayMode mode) async {
    Attachment? updated;
    state = [
      for (final a in state)
        if (a.id == id) (updated = a.copyWith(displayMode: mode)) else a,
    ];
    if (updated != null) {
      await _repository.saveAttachment(updated);
    }
  }

  /// Removes attachment reference from one sheet; deletes file if no sheets remain.
  Future<void> unlinkFromSheet(String attachmentId, String sheetId) async {
    final target = state.where((a) => a.id == attachmentId).firstOrNull;
    if (target == null) return;

    await _removeEmbedFromSheet(sheetId, attachmentId);

    final remaining =
        target.linkedSheetIds.where((id) => id != sheetId).toList();
    if (remaining.isEmpty) {
      state = state.where((a) => a.id != attachmentId).toList();
      await _repository.deleteAttachment(attachmentId);
      await AttachmentFileManager.deleteLocalFile(target.localPath);
    } else {
      final updated = target.copyWith(linkedSheetIds: remaining);
      state = [
        for (final a in state)
          if (a.id == attachmentId) updated else a,
      ];
      await _repository.saveAttachment(updated);
    }
  }

  /// Deletes the attachment from all linked sheets and removes its local file.
  Future<void> deleteAttachmentEverywhere(String attachmentId) async {
    final target = state.where((a) => a.id == attachmentId).firstOrNull;
    if (target == null) return;

    for (final sheetId in target.linkedSheetIds) {
      await _removeEmbedFromSheet(sheetId, attachmentId);
    }
    state = state.where((a) => a.id != attachmentId).toList();
    await _repository.deleteAttachment(attachmentId);
    await AttachmentFileManager.deleteLocalFile(target.localPath);
  }

  Future<void> _removeEmbedFromSheet(String sheetId, String attachmentId) async {
    if (sheetId.startsWith('note::')) {
      final noteId = sheetId.substring('note::'.length);
      final notes = await _repository.loadNotes();
      final note = notes.where((n) => n.id == noteId).firstOrNull;
      if (note == null) return;
      final doc = SheetDocument.fromDeltaJson(
        note.deltaJson,
        fallbackPlainText: note.plainText,
      );
      final filtered =
          doc.lines.where((l) => l.attachmentId != attachmentId).toList();
      final nextDoc = SheetDocument(
        lines: filtered.isEmpty ? [SheetLine()] : filtered,
      );
      await _repository.saveNote(
        note.copyWith(
          plainText: nextDoc.toPlainText(),
          deltaJson: nextDoc.toDeltaJson(),
          updatedAt: DateTime.now(),
        ),
      );
      return;
    }

    final parts = sheetId.split('::');
    if (parts.length != 2) return;
    final key = SheetKey(plannerId: parts[0], dateKey: parts[1]);
    final sheet = await _repository.getOrCreateSheet(key.plannerId, key.dateKey);
    final doc = SheetDocument.fromDeltaJson(
      sheet.deltaJson,
      fallbackPlainText: sheet.plainText,
      fallbackTimes: sheet.timeColumnLines,
    );
    final filtered = doc.lines
        .where((l) => l.attachmentId != attachmentId)
        .toList();
    final nextDoc = SheetDocument(
      lines: filtered.isEmpty ? [SheetLine()] : filtered,
    );
    if (_ref.exists(daySheetProvider(key))) {
      await _ref.read(daySheetProvider(key).notifier).updateDocument(nextDoc);
    } else {
      await _repository.saveSheet(
        sheet.copyWith(
          plainText: nextDoc.toPlainText(),
          deltaJson: nextDoc.toDeltaJson(),
          timeColumnLines: nextDoc.toTimeColumnLines(),
          updatedAt: DateTime.now(),
        ),
      );
    }
  }
}

final attachmentsProvider =
    StateNotifierProvider<AttachmentsNotifier, List<Attachment>>((ref) {
  final repo = ref.watch(repositoryProvider);
  return AttachmentsNotifier(repo, ref);
});

/// Loads and caches a single `HandwritingStrokeBlock` by ID.
class HandwritingBlockNotifier
    extends StateNotifier<AsyncValue<HandwritingStrokeBlock?>> {
  HandwritingBlockNotifier(this._repository, this._blockId)
      : super(const AsyncValue.loading()) {
    _load();
  }

  final PlannerRepository _repository;
  final String _blockId;

  Future<void> _load() async {
    final block = await _repository.loadHandwritingBlock(_blockId);
    if (mounted) state = AsyncValue.data(block);
  }

  Future<void> save(HandwritingStrokeBlock block) async {
    state = AsyncValue.data(block);
    await _repository.saveHandwritingBlock(block);
  }

  Future<void> updateRecognizedText(String recognizedText) async {
    final current = state.valueOrNull ?? await _repository.loadHandwritingBlock(_blockId);
    if (current == null || current.recognizedText == recognizedText) return;
    final updated = current.copyWith(recognizedText: recognizedText);
    if (mounted) state = AsyncValue.data(updated);
    await _repository.saveHandwritingBlock(updated);
  }

  Future<void> delete() async {
    state = const AsyncValue.data(null);
    await _repository.deleteHandwritingBlock(_blockId);
  }
}

final handwritingBlockProvider = StateNotifierProvider.family<
    HandwritingBlockNotifier, AsyncValue<HandwritingStrokeBlock?>, String>(
  (ref, blockId) {
    final repo = ref.watch(repositoryProvider);
    return HandwritingBlockNotifier(repo, blockId);
  },
);
