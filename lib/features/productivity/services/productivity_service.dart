import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/calendar/calendar_systems.dart';
import '../../../core/models/day_sheet.dart';
import '../../../core/models/planner.dart';
import '../../../core/models/repeated_text_rule.dart';
import '../../../core/models/rich_document.dart';
import '../../../data/storage/planner_repository.dart';
import '../../planner/state/planner_providers.dart';

/// Snapshot of sheets before a bulk operation, supporting 60-second undo.
@immutable
class UndoBatchSnapshot {
  const UndoBatchSnapshot({
    required this.previousStates,
    required this.createdAt,
    required this.description,
  });

  final Map<SheetKey, DaySheet> previousStates;
  final DateTime createdAt;
  final String description;

  bool get isWithinWindow =>
      DateTime.now().difference(createdAt).inSeconds <= 60;
}

enum SearchMatchSource {
  text('Testo'),
  handwriting('Calligrafia'),
  attachment('Allegato'),
  note('Nota');

  const SearchMatchSource(this.labelIt);
  final String labelIt;
}

@immutable
class SearchResultItem {
  const SearchResultItem({
    required this.plannerId,
    required this.plannerName,
    required this.dateKey,
    required this.matchSource,
    required this.snippet,
    this.noteId,
    this.notebookId,
  });

  final String plannerId;
  final String plannerName;
  final String dateKey;
  final SearchMatchSource matchSource;
  final String snippet;
  final String? noteId;
  final String? notebookId;
}

/// Productivity operations: flexible copy, move unfinished, bulk clear, search, undo.
class ProductivityService {
  ProductivityService(this._ref, this._repository);

  final Ref _ref;
  final PlannerRepository _repository;

  Future<SheetDocument> _loadDoc(SheetKey key) async {
    final sheet = await _repository.getOrCreateSheet(key.plannerId, key.dateKey);
    return SheetDocument.fromDeltaJson(
      sheet.deltaJson,
      fallbackPlainText: sheet.plainText,
      fallbackTimes: sheet.timeColumnLines,
    );
  }

  Future<void> _writeDoc(SheetKey key, SheetDocument doc) async {
    final existing =
        await _repository.getOrCreateSheet(key.plannerId, key.dateKey);
    final updated = existing.copyWith(
      plainText: doc.toPlainText(),
      deltaJson: doc.toDeltaJson(),
      timeColumnLines: doc.toTimeColumnLines(),
      updatedAt: DateTime.now(),
    );
    await _repository.saveSheet(updated);
    if (_ref.exists(daySheetProvider(key))) {
      await _ref
          .read(daySheetProvider(key).notifier)
          .updateDocument(doc, recordHistory: true);
    }
  }

  bool _isDocEmpty(SheetDocument doc) {
    return doc.lines.every(
      (l) => l.text.trim().isEmpty && !l.isEmbed && l.timeText.trim().isEmpty,
    );
  }

  /// Restores sheets captured in [undo] if within the 60-second window.
  Future<bool> restoreBatch(UndoBatchSnapshot undo) async {
    if (!undo.isWithinWindow) return false;
    for (final entry in undo.previousStates.entries) {
      final doc = SheetDocument.fromDeltaJson(
        entry.value.deltaJson,
        fallbackPlainText: entry.value.plainText,
        fallbackTimes: entry.value.timeColumnLines,
      );
      await _writeDoc(entry.key, doc);
    }
    return true;
  }

  /// Copies the 7 days starting at [weekStart] into the following week.
  Future<({int affectedSheets, UndoBatchSnapshot undo})> copyWeekToNextWeek(
    String plannerId,
    DateTime weekStart,
  ) async {
    final prev = <SheetKey, DaySheet>{};
    var count = 0;
    for (var i = 0; i < 7; i++) {
      final srcDate = weekStart.add(Duration(days: i));
      final dstDate = srcDate.add(const Duration(days: 7));
      final srcKey =
          SheetKey(plannerId: plannerId, dateKey: CalendarUtils.dateKey(srcDate));
      final dstKey =
          SheetKey(plannerId: plannerId, dateKey: CalendarUtils.dateKey(dstDate));
      final srcDoc = await _loadDoc(srcKey);
      prev[dstKey] =
          await _repository.getOrCreateSheet(dstKey.plannerId, dstKey.dateKey);
      await _writeDoc(dstKey, srcDoc);
      count++;
    }
    return (
      affectedSheets: count,
      undo: UndoBatchSnapshot(
        previousStates: prev,
        createdAt: DateTime.now(),
        description: 'Copia settimana nella successiva',
      ),
    );
  }

  /// Copies the 7 days starting at [weekStart] to every matching weekday in [targetMonths].
  Future<({int affectedSheets, UndoBatchSnapshot undo})> copyWeekToMonths(
    String plannerId,
    DateTime weekStart,
    List<DateTime> targetMonths,
  ) async {
    final prev = <SheetKey, DaySheet>{};
    final byWeekday = <int, SheetDocument>{};
    for (var i = 0; i < 7; i++) {
      final d = weekStart.add(Duration(days: i));
      byWeekday[d.weekday] = await _loadDoc(
        SheetKey(plannerId: plannerId, dateKey: CalendarUtils.dateKey(d)),
      );
    }

    var count = 0;
    for (final m in targetMonths) {
      final daysInMonth = DateTime(m.year, m.month + 1, 0).day;
      for (var day = 1; day <= daysInMonth; day++) {
        final target = DateTime(m.year, m.month, day);
        final doc = byWeekday[target.weekday];
        if (doc == null) continue;
        final dstKey = SheetKey(
          plannerId: plannerId,
          dateKey: CalendarUtils.dateKey(target),
        );
        prev[dstKey] = await _repository.getOrCreateSheet(
          dstKey.plannerId,
          dstKey.dateKey,
        );
        await _writeDoc(dstKey, doc);
        count++;
      }
    }

    return (
      affectedSheets: count,
      undo: UndoBatchSnapshot(
        previousStates: prev,
        createdAt: DateTime.now(),
        description: 'Copia settimana nei mesi',
      ),
    );
  }

  /// Copies [sourceDate] to selected [targetDates] (flexible copy).
  Future<({int affectedSheets, UndoBatchSnapshot undo})> copyDayToSpecificDates(
    String plannerId,
    DateTime sourceDate,
    List<DateTime> targetDates,
  ) async {
    final srcKey = SheetKey(
      plannerId: plannerId,
      dateKey: CalendarUtils.dateKey(sourceDate),
    );
    final srcDoc = await _loadDoc(srcKey);
    final prev = <SheetKey, DaySheet>{};
    var count = 0;
    for (final d in targetDates) {
      final dstKey = SheetKey(
        plannerId: plannerId,
        dateKey: CalendarUtils.dateKey(d),
      );
      if (dstKey == srcKey) continue;
      prev[dstKey] =
          await _repository.getOrCreateSheet(dstKey.plannerId, dstKey.dateKey);
      await _writeDoc(dstKey, srcDoc);
      count++;
    }
    return (
      affectedSheets: count,
      undo: UndoBatchSnapshot(
        previousStates: prev,
        createdAt: DateTime.now(),
        description: 'Copia giorno',
      ),
    );
  }

  /// Copies [sourceDate] to the same weekday across [targetMonths].
  Future<({int affectedSheets, UndoBatchSnapshot undo})>
      copyDayToSameWeekdayInMonths(
    String plannerId,
    DateTime sourceDate,
    List<DateTime> targetMonths,
  ) async {
    final targets = <DateTime>[];
    for (final m in targetMonths) {
      final daysInMonth = DateTime(m.year, m.month + 1, 0).day;
      for (var day = 1; day <= daysInMonth; day++) {
        final d = DateTime(m.year, m.month, day);
        if (d.weekday == sourceDate.weekday) {
          targets.add(d);
        }
      }
    }
    return copyDayToSpecificDates(plannerId, sourceDate, targets);
  }

  /// Copies paired days from one planner to another (skipping empty source days).
  Future<({int affectedSheets, UndoBatchSnapshot undo})>
      copyDaysToAnotherPlanner({
    required String sourcePlannerId,
    required List<String> sourceDateKeys,
    required String targetPlannerId,
    required List<String> targetDateKeys,
    required bool appendMode,
    required bool includeTimes,
  }) async {
    final prev = <SheetKey, DaySheet>{};
    var count = 0;
    final len = sourceDateKeys.length < targetDateKeys.length
        ? sourceDateKeys.length
        : targetDateKeys.length;

    for (var i = 0; i < len; i++) {
      final srcKey =
          SheetKey(plannerId: sourcePlannerId, dateKey: sourceDateKeys[i]);
      final srcDoc = await _loadDoc(srcKey);
      // Empty source days are skipped and never erase target content.
      if (_isDocEmpty(srcDoc)) continue;

      final dstKey =
          SheetKey(plannerId: targetPlannerId, dateKey: targetDateKeys[i]);
      prev[dstKey] =
          await _repository.getOrCreateSheet(dstKey.plannerId, dstKey.dateKey);
      final dstDoc = await _loadDoc(dstKey);

      final normalizedSrcLines = srcDoc.lines
          .map(
            (l) => SheetLine(
              text: l.text,
              attrs: l.attrs,
              listType: l.listType,
              alignment: l.alignment,
              timeText: includeTimes ? l.timeText : '',
              collapsed: l.collapsed,
              attachmentId: l.attachmentId,
              handwritingBlockId: l.handwritingBlockId,
            ),
          )
          .toList();

      SheetDocument nextDoc;
      if (!appendMode || _isDocEmpty(dstDoc)) {
        nextDoc = SheetDocument(lines: normalizedSrcLines);
      } else {
        nextDoc = SheetDocument(lines: [...dstDoc.lines, ...normalizedSrcLines]);
      }
      await _writeDoc(dstKey, nextDoc);
      count++;
    }

    return (
      affectedSheets: count,
      undo: UndoBatchSnapshot(
        previousStates: prev,
        createdAt: DateTime.now(),
        description: 'Copia in un altro planner',
      ),
    );
  }

  Future<int> countUnfinishedTasks(SheetKey key) async {
    final doc = await _loadDoc(key);
    return doc.lines.where((l) => l.listType == LineListType.unchecked).length;
  }

  /// Moves all unchecked tasks (with formatting & time) from [fromKey] to [toKey].
  Future<({int movedCount, UndoBatchSnapshot undo})> moveUnfinishedTasks({
    required SheetKey fromKey,
    required SheetKey toKey,
  }) async {
    if (fromKey == toKey) {
      return (
        movedCount: 0,
        undo: UndoBatchSnapshot(
          previousStates: const {},
          createdAt: DateTime.now(),
          description: 'Sposta attività non completate',
        ),
      );
    }

    final fromPrev =
        await _repository.getOrCreateSheet(fromKey.plannerId, fromKey.dateKey);
    final toPrev =
        await _repository.getOrCreateSheet(toKey.plannerId, toKey.dateKey);
    final fromDoc = await _loadDoc(fromKey);
    final toDoc = await _loadDoc(toKey);

    final unfinished = fromDoc.lines
        .where((l) => l.listType == LineListType.unchecked)
        .toList();
    if (unfinished.isEmpty) {
      return (
        movedCount: 0,
        undo: UndoBatchSnapshot(
          previousStates: const {},
          createdAt: DateTime.now(),
          description: 'Sposta attività non completate',
        ),
      );
    }

    final remainingSource = fromDoc.lines
        .where((l) => l.listType != LineListType.unchecked)
        .toList();
    final nextFromDoc = SheetDocument(
      lines: remainingSource.isEmpty ? [SheetLine()] : remainingSource,
    );

    final nextToDoc = _isDocEmpty(toDoc)
        ? SheetDocument(lines: unfinished)
        : SheetDocument(lines: [...toDoc.lines, ...unfinished]);

    await _writeDoc(fromKey, nextFromDoc);
    await _writeDoc(toKey, nextToDoc);

    return (
      movedCount: unfinished.length,
      undo: UndoBatchSnapshot(
        previousStates: {fromKey: fromPrev, toKey: toPrev},
        createdAt: DateTime.now(),
        description: 'Sposta attività non completate',
      ),
    );
  }

  /// Clears all content and times from the specified [dateKeys].
  Future<({int clearedCount, UndoBatchSnapshot undo})> clearSheets(
    String plannerId,
    List<String> dateKeys,
  ) async {
    final prev = <SheetKey, DaySheet>{};
    var count = 0;
    for (final dk in dateKeys) {
      final key = SheetKey(plannerId: plannerId, dateKey: dk);
      final sheet = await _repository.getOrCreateSheet(plannerId, dk);
      final doc = await _loadDoc(key);
      if (_isDocEmpty(doc)) continue;
      prev[key] = sheet;
      await _writeDoc(key, SheetDocument.empty());
      count++;
    }
    return (
      clearedCount: count,
      undo: UndoBatchSnapshot(
        previousStates: prev,
        createdAt: DateTime.now(),
        description: 'Cancella fogli',
      ),
    );
  }

  /// Full-text search across sheet text, recognized handwriting, and attachment names.
  Future<List<SearchResultItem>> searchAll({
    required String query,
    String? plannerIdFilter,
  }) async {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];

    final planners = _ref.read(plannersProvider);
    final plannerMap = {for (final p in planners) p.id: p.name};
    final sheets = await _repository.loadAllSheets();
    final hwBlocks = await _repository.loadAllHandwritingBlocks();
    final hwById = {for (final h in hwBlocks) h.id: h};
    final attachments = await _repository.loadAttachments();
    final attById = {for (final a in attachments) a.id: a};

    final results = <SearchResultItem>[];
    for (final sheet in sheets) {
      if (plannerIdFilter != null && sheet.plannerId != plannerIdFilter) {
        continue;
      }
      final plannerName = plannerMap[sheet.plannerId] ?? 'Planner';

      // 1. Plain text match
      if (sheet.plainText.toLowerCase().contains(q)) {
        final matchingLine = sheet.plainText
            .split('\n')
            .firstWhere(
              (l) => l.toLowerCase().contains(q),
              orElse: () => sheet.plainText,
            )
            .trim();
        results.add(
          SearchResultItem(
            plannerId: sheet.plannerId,
            plannerName: plannerName,
            dateKey: sheet.dateKey,
            matchSource: SearchMatchSource.text,
            snippet: matchingLine,
          ),
        );
      }

      // 2. Embedded handwriting recognized text & attachment names
      final doc = SheetDocument.fromDeltaJson(
        sheet.deltaJson,
        fallbackPlainText: sheet.plainText,
        fallbackTimes: sheet.timeColumnLines,
      );
      for (final line in doc.lines) {
        if (line.handwritingBlockId != null) {
          final hw = hwById[line.handwritingBlockId!];
          if (hw != null &&
              hw.recognizedText.isNotEmpty &&
              hw.recognizedText.toLowerCase().contains(q)) {
            results.add(
              SearchResultItem(
                plannerId: sheet.plannerId,
                plannerName: plannerName,
                dateKey: sheet.dateKey,
                matchSource: SearchMatchSource.handwriting,
                snippet: hw.recognizedText,
              ),
            );
          }
        }
        if (line.attachmentId != null) {
          final att = attById[line.attachmentId!];
          if (att != null && att.displayName.toLowerCase().contains(q)) {
            results.add(
              SearchResultItem(
                plannerId: sheet.plannerId,
                plannerName: plannerName,
                dateKey: sheet.dateKey,
                matchSource: SearchMatchSource.attachment,
                snippet: att.displayName,
              ),
            );
          }
        }
      }
    }

    // 3. Notebooks & notes match (when not filtering to a specific planner)
    if (plannerIdFilter == null) {
      final notebooks = await _repository.loadNotebooks();
      final notebookMap = {for (final nb in notebooks) nb.id: nb.name};
      final notes = await _repository.loadNotes();
      for (final note in notes) {
        final titleMatch = note.title.toLowerCase().contains(q);
        final bodyMatch = note.plainText.toLowerCase().contains(q);
        if (titleMatch || bodyMatch) {
          final snippet = bodyMatch
              ? note.plainText
                  .split('\n')
                  .firstWhere(
                    (l) => l.toLowerCase().contains(q),
                    orElse: () => note.title,
                  )
                  .trim()
              : note.title;
          results.add(
            SearchResultItem(
              plannerId: '',
              plannerName: notebookMap[note.notebookId] ?? 'Blocco note',
              dateKey: note.title,
              matchSource: SearchMatchSource.note,
              snippet: snippet.isEmpty ? note.title : snippet,
              noteId: note.id,
              notebookId: note.notebookId,
            ),
          );
        }
      }
    }

    results.sort((a, b) => b.dateKey.compareTo(a.dateKey));
    return results;
  }
}

final productivityServiceProvider = Provider<ProductivityService>((ref) {
  final repo = ref.watch(repositoryProvider);
  return ProductivityService(ref, repo);
});

/// Manages `RepeatedTextRule`s with smart manual-edit preservation across days.
class RepeatedRulesNotifier extends StateNotifier<List<RepeatedTextRule>> {
  RepeatedRulesNotifier(this._repository, this._ref) : super(const []) {
    _load();
  }

  final PlannerRepository _repository;
  final Ref _ref;

  Future<void> _load() async {
    final rules = await _repository.loadRepeatedRules();
    if (mounted) state = rules;
  }

  Future<SheetDocument> _loadDoc(SheetKey key) async {
    final sheet = await _repository.getOrCreateSheet(key.plannerId, key.dateKey);
    return SheetDocument.fromDeltaJson(
      sheet.deltaJson,
      fallbackPlainText: sheet.plainText,
      fallbackTimes: sheet.timeColumnLines,
    );
  }

  Future<void> _writeDoc(SheetKey key, SheetDocument doc) async {
    final sheet = await _repository.getOrCreateSheet(key.plannerId, key.dateKey);
    final updated = sheet.copyWith(
      plainText: doc.toPlainText(),
      deltaJson: doc.toDeltaJson(),
      timeColumnLines: doc.toTimeColumnLines(),
      updatedAt: DateTime.now(),
    );
    await _repository.saveSheet(updated);
    if (_ref.exists(daySheetProvider(key))) {
      await _ref
          .read(daySheetProvider(key).notifier)
          .updateDocument(doc, recordHistory: true);
    }
  }

  Future<void> createRule(RepeatedTextRule rule) async {
    final dateKeys = rule.computeTargetDateKeys();
    for (final dk in dateKeys) {
      final key = SheetKey(plannerId: rule.plannerId, dateKey: dk);
      final doc = await _loadDoc(key);
      final newLine = SheetLine(
        text: rule.text,
        timeText: rule.timeText,
        listType: rule.listType,
        repeatedRuleId: rule.id,
      );
      final isPlaceholder = doc.lines.length == 1 &&
          doc.lines.first.text.isEmpty &&
          !doc.lines.first.isEmbed &&
          doc.lines.first.listType == LineListType.none &&
          doc.lines.first.timeText.isEmpty;
      final nextDoc = isPlaceholder
          ? SheetDocument(lines: [newLine])
          : doc.insertLine(doc.lines.length, newLine);
      await _writeDoc(key, nextDoc);
    }

    final saved = rule.copyWith(
      appliedDateKeys: dateKeys,
      sortOrder: state.length,
    );
    state = [...state, saved];
    await _repository.saveRepeatedRules(state);
  }

  /// Updates rule text on all applied days EXCEPT days where the user edited manually.
  Future<void> updateRuleText({
    required String ruleId,
    required String newText,
    String? newTimeText,
  }) async {
    final rule = state.where((r) => r.id == ruleId).firstOrNull;
    if (rule == null) return;

    final detached = Set<String>.from(rule.detachedDateKeys);
    for (final dk in rule.appliedDateKeys) {
      if (detached.contains(dk)) continue;
      final key = SheetKey(plannerId: rule.plannerId, dateKey: dk);
      final doc = await _loadDoc(key);
      var changed = false;
      final nextLines = <SheetLine>[];
      for (final line in doc.lines) {
        if (line.repeatedRuleId == rule.id) {
          if (line.text.trim() == rule.text.trim()) {
            nextLines.add(
              line.copyWith(
                text: newText,
                timeText: newTimeText ?? line.timeText,
              ),
            );
            changed = true;
          } else {
            // User manually customized this day's entry -> detach & preserve it!
            detached.add(dk);
            nextLines.add(line.copyWith(clearRepeatedRuleId: true));
            changed = true;
          }
        } else {
          nextLines.add(line);
        }
      }
      if (changed) {
        await _writeDoc(key, SheetDocument(lines: nextLines));
      }
    }

    final updated = rule.copyWith(
      text: newText,
      timeText: newTimeText ?? rule.timeText,
      detachedDateKeys: detached,
    );
    state = [
      for (final r in state)
        if (r.id == ruleId) updated else r,
    ];
    await _repository.saveRepeatedRules(state);
  }

  /// Recomputes target dates, removing non-manually-edited lines from removed dates
  /// and adding lines to newly included dates.
  Future<void> updateRuleDates(RepeatedTextRule updatedRule) async {
    final existing = state.where((r) => r.id == updatedRule.id).firstOrNull;
    if (existing == null) return;

    final nextKeys = updatedRule.computeTargetDateKeys();
    final nextSet = nextKeys.toSet();
    final oldSet = existing.appliedDateKeys.toSet();
    final detached = Set<String>.from(existing.detachedDateKeys);

    final toRemove = oldSet.difference(nextSet);
    final toAdd = nextSet.difference(oldSet);

    for (final dk in toRemove) {
      if (detached.contains(dk)) continue;
      final key = SheetKey(plannerId: existing.plannerId, dateKey: dk);
      final doc = await _loadDoc(key);
      final filtered = doc.lines.where((l) {
        if (l.repeatedRuleId == existing.id) {
          if (l.text.trim() != existing.text.trim()) {
            detached.add(dk);
            return true;
          }
          return false;
        }
        return true;
      }).toList();
      await _writeDoc(
        key,
        SheetDocument(lines: filtered.isEmpty ? [SheetLine()] : filtered),
      );
    }

    for (final dk in toAdd) {
      final key = SheetKey(plannerId: existing.plannerId, dateKey: dk);
      final doc = await _loadDoc(key);
      final newLine = SheetLine(
        text: updatedRule.text,
        timeText: updatedRule.timeText,
        listType: updatedRule.listType,
        repeatedRuleId: updatedRule.id,
      );
      final isPlaceholder = doc.lines.length == 1 &&
          doc.lines.first.text.isEmpty &&
          !doc.lines.first.isEmbed &&
          doc.lines.first.listType == LineListType.none &&
          doc.lines.first.timeText.isEmpty;
      final nextDoc = isPlaceholder
          ? SheetDocument(lines: [newLine])
          : doc.insertLine(doc.lines.length, newLine);
      await _writeDoc(key, nextDoc);
    }

    final saved = updatedRule.copyWith(
      appliedDateKeys: nextKeys,
      detachedDateKeys: detached,
    );
    state = [
      for (final r in state)
        if (r.id == saved.id) saved else r,
    ];
    await _repository.saveRepeatedRules(state);
  }

  /// Removes non-manually-edited occurrences from all days and deletes the rule.
  Future<void> deleteRule(String ruleId) async {
    final rule = state.where((r) => r.id == ruleId).firstOrNull;
    if (rule == null) return;

    for (final dk in rule.appliedDateKeys) {
      if (rule.detachedDateKeys.contains(dk)) continue;
      final key = SheetKey(plannerId: rule.plannerId, dateKey: dk);
      final doc = await _loadDoc(key);
      final filtered = doc.lines.where((l) {
        if (l.repeatedRuleId == rule.id &&
            l.text.trim() == rule.text.trim()) {
          return false;
        }
        return true;
      }).toList();
      await _writeDoc(
        key,
        SheetDocument(lines: filtered.isEmpty ? [SheetLine()] : filtered),
      );
    }

    state = state.where((r) => r.id != ruleId).toList();
    await _repository.saveRepeatedRules(state);
  }

  Future<void> reorderRules(int oldIndex, int newIndex) async {
    final next = List<RepeatedTextRule>.from(state);
    if (newIndex > oldIndex) newIndex -= 1;
    final moved = next.removeAt(oldIndex);
    next.insert(newIndex, moved);
    state = [
      for (var i = 0; i < next.length; i++) next[i].copyWith(sortOrder: i),
    ];
    await _repository.saveRepeatedRules(state);
  }
}

final repeatedRulesProvider =
    StateNotifierProvider<RepeatedRulesNotifier, List<RepeatedTextRule>>((ref) {
  final repo = ref.watch(repositoryProvider);
  return RepeatedRulesNotifier(repo, ref);
});
