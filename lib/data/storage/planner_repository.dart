import 'dart:convert';

import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../core/models/app_settings.dart';
import '../../core/models/attachment.dart';
import '../../core/models/day_sheet.dart';
import '../../core/models/handwriting.dart';
import '../../core/models/holiday.dart';
import '../../core/models/notebook.dart';
import '../../core/models/planner.dart';
import '../../core/models/reminder.dart';
import '../../core/models/repeated_text_rule.dart';

/// Persistence contract for planners, day sheets, attachments, handwriting, rules, and settings.
abstract class PlannerStorage {
  Future<List<Planner>> loadPlanners();
  Future<void> savePlanners(List<Planner> planners);
  Future<DaySheet?> loadSheet(String id);
  Future<List<DaySheet>> loadAllSheets();
  Future<void> saveSheet(DaySheet sheet);
  Future<void> deleteSheetsForPlanner(String plannerId);
  Future<AppSettings> loadSettings();
  Future<void> saveSettings(AppSettings settings);
  Future<List<Attachment>> loadAttachments();
  Future<void> saveAttachment(Attachment attachment);
  Future<void> deleteAttachment(String id);
  Future<HandwritingStrokeBlock?> loadHandwritingBlock(String id);
  Future<List<HandwritingStrokeBlock>> loadAllHandwritingBlocks();
  Future<void> saveHandwritingBlock(HandwritingStrokeBlock block);
  Future<void> deleteHandwritingBlock(String id);
  Future<List<RepeatedTextRule>> loadRepeatedRules();
  Future<void> saveRepeatedRules(List<RepeatedTextRule> rules);
  Future<List<Notebook>> loadNotebooks();
  Future<void> saveNotebooks(List<Notebook> notebooks);
  Future<List<Note>> loadNotes();
  Future<void> saveNote(Note note);
  Future<void> deleteNotes(Iterable<String> ids);
  Future<void> deleteNotesForNotebook(String notebookId);
  Future<List<Reminder>> loadReminders();
  Future<void> saveReminder(Reminder reminder);
  Future<void> deleteReminder(String id);
  // Phase 9.1 — Holidays
  Future<List<HolidayEntry>> loadHolidays();
  Future<void> saveHolidays(List<HolidayEntry> holidays);
  Future<void> clearAllDataForRestore();
}

/// Hive CE backed atomic storage implementation with parallel boot + lazy secondary boxes.
class HivePlannerStorage implements PlannerStorage {
  HivePlannerStorage._(
    this._plannersBox,
    this._sheetsBox,
    this._settingsBox,
  );

  static const String plannersBoxName = 'planners_box';
  static const String sheetsBoxName = 'sheets_box';
  static const String settingsBoxName = 'settings_box';
  static const String attachmentsBoxName = 'attachments_box';
  static const String handwritingBoxName = 'handwriting_box';
  static const String repeatedRulesBoxName = 'repeated_rules_box';
  static const String notebooksBoxName = 'notebooks_box';
  static const String notesBoxName = 'notes_box';
  static const String remindersBoxName = 'reminders_box';
  static const String holidaysBoxName = 'holidays_box';
  static const String _settingsKey = 'global_settings';
  static const String _holidaysListKey = 'holidays_list';

  final Box<String> _plannersBox;
  final Box<String> _sheetsBox;
  final Box<String> _settingsBox;
  final Map<String, Future<Box<String>>> _lazyBoxes = {};

  Future<Box<String>> _box(String name) =>
      _lazyBoxes.putIfAbsent(name, () => Hive.openBox<String>(name));

  static Future<HivePlannerStorage> init() async {
    await Hive.initFlutter('weekly_planner_storage');
    final bootBoxes = await Future.wait([
      Hive.openBox<String>(plannersBoxName),
      Hive.openBox<String>(sheetsBoxName),
      Hive.openBox<String>(settingsBoxName),
    ]);
    return HivePlannerStorage._(
      bootBoxes[0],
      bootBoxes[1],
      bootBoxes[2],
    );
  }

  @override
  Future<List<Planner>> loadPlanners() async {
    final list = <Planner>[];
    for (final raw in _plannersBox.values) {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      list.add(Planner.fromJson(decoded));
    }
    list.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return list;
  }

  @override
  Future<void> savePlanners(List<Planner> planners) async {
    await _plannersBox.clear();
    final map = <String, String>{};
    for (final p in planners) {
      map[p.id] = jsonEncode(p.toJson());
    }
    await _plannersBox.putAll(map);
    await _plannersBox.flush();
  }

  @override
  Future<DaySheet?> loadSheet(String id) async {
    final raw = _sheetsBox.get(id);
    if (raw == null) return null;
    return DaySheet.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  @override
  Future<List<DaySheet>> loadAllSheets() async {
    final list = <DaySheet>[];
    for (final raw in _sheetsBox.values) {
      list.add(DaySheet.fromJson(jsonDecode(raw) as Map<String, dynamic>));
    }
    return list;
  }

  @override
  Future<void> saveSheet(DaySheet sheet) async {
    await _sheetsBox.put(sheet.id, jsonEncode(sheet.toJson()));
    await _sheetsBox.flush();
  }

  @override
  Future<void> deleteSheetsForPlanner(String plannerId) async {
    final prefix = '$plannerId::';
    final keysToRemove =
        _sheetsBox.keys.where((k) => k.toString().startsWith(prefix)).toList();
    if (keysToRemove.isNotEmpty) {
      await _sheetsBox.deleteAll(keysToRemove);
      await _sheetsBox.flush();
    }
  }

  @override
  Future<AppSettings> loadSettings() async {
    final raw = _settingsBox.get(_settingsKey);
    if (raw == null) return const AppSettings();
    return AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  @override
  Future<void> saveSettings(AppSettings settings) async {
    await _settingsBox.put(_settingsKey, jsonEncode(settings.toJson()));
    await _settingsBox.flush();
  }

  @override
  Future<List<Attachment>> loadAttachments() async {
    final box = await _box(attachmentsBoxName);
    final list = <Attachment>[];
    for (final raw in box.values) {
      list.add(Attachment.fromJson(jsonDecode(raw) as Map<String, dynamic>));
    }
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Future<void> saveAttachment(Attachment attachment) async {
    final box = await _box(attachmentsBoxName);
    await box.put(attachment.id, jsonEncode(attachment.toJson()));
    await box.flush();
  }

  @override
  Future<void> deleteAttachment(String id) async {
    final box = await _box(attachmentsBoxName);
    await box.delete(id);
    await box.flush();
  }

  @override
  Future<HandwritingStrokeBlock?> loadHandwritingBlock(String id) async {
    final box = await _box(handwritingBoxName);
    final raw = box.get(id);
    if (raw == null) return null;
    return HandwritingStrokeBlock.fromJson(
      jsonDecode(raw) as Map<String, dynamic>,
    );
  }

  @override
  Future<void> saveHandwritingBlock(HandwritingStrokeBlock block) async {
    final box = await _box(handwritingBoxName);
    await box.put(block.id, jsonEncode(block.toJson()));
    await box.flush();
  }

  @override
  Future<void> deleteHandwritingBlock(String id) async {
    final box = await _box(handwritingBoxName);
    await box.delete(id);
    await box.flush();
  }

  @override
  Future<List<HandwritingStrokeBlock>> loadAllHandwritingBlocks() async {
    final box = await _box(handwritingBoxName);
    final list = <HandwritingStrokeBlock>[];
    for (final raw in box.values) {
      list.add(
        HandwritingStrokeBlock.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        ),
      );
    }
    return list;
  }

  @override
  Future<List<RepeatedTextRule>> loadRepeatedRules() async {
    final box = await _box(repeatedRulesBoxName);
    final list = <RepeatedTextRule>[];
    for (final raw in box.values) {
      list.add(
        RepeatedTextRule.fromJson(jsonDecode(raw) as Map<String, dynamic>),
      );
    }
    list.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return list;
  }

  @override
  Future<void> saveRepeatedRules(List<RepeatedTextRule> rules) async {
    final box = await _box(repeatedRulesBoxName);
    await box.clear();
    final map = <String, String>{};
    for (final r in rules) {
      map[r.id] = jsonEncode(r.toJson());
    }
    await box.putAll(map);
    await box.flush();
  }

  @override
  Future<List<Notebook>> loadNotebooks() async {
    final box = await _box(notebooksBoxName);
    final list = <Notebook>[];
    for (final raw in box.values) {
      list.add(Notebook.fromJson(jsonDecode(raw) as Map<String, dynamic>));
    }
    list.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return list;
  }

  @override
  Future<void> saveNotebooks(List<Notebook> notebooks) async {
    final box = await _box(notebooksBoxName);
    await box.clear();
    final map = <String, String>{};
    for (final nb in notebooks) {
      map[nb.id] = jsonEncode(nb.toJson());
    }
    await box.putAll(map);
    await box.flush();
  }

  @override
  Future<List<Note>> loadNotes() async {
    final box = await _box(notesBoxName);
    final list = <Note>[];
    for (final raw in box.values) {
      list.add(Note.fromJson(jsonDecode(raw) as Map<String, dynamic>));
    }
    return list;
  }

  @override
  Future<void> saveNote(Note note) async {
    final box = await _box(notesBoxName);
    await box.put(note.id, jsonEncode(note.toJson()));
    await box.flush();
  }

  @override
  Future<void> deleteNotes(Iterable<String> ids) async {
    final keys = ids.toList();
    if (keys.isEmpty) return;
    final box = await _box(notesBoxName);
    await box.deleteAll(keys);
    await box.flush();
  }

  @override
  Future<void> deleteNotesForNotebook(String notebookId) async {
    final box = await _box(notesBoxName);
    final keys = <String>[];
    for (final raw in box.values) {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      if (decoded['notebookId'] == notebookId && decoded['id'] is String) {
        keys.add(decoded['id'] as String);
      }
    }
    if (keys.isNotEmpty) {
      await box.deleteAll(keys);
      await box.flush();
    }
  }

  @override
  Future<List<Reminder>> loadReminders() async {
    final box = await _box(remindersBoxName);
    final list = <Reminder>[];
    for (final raw in box.values) {
      list.add(Reminder.fromJson(jsonDecode(raw) as Map<String, dynamic>));
    }
    list.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    return list;
  }

  @override
  Future<void> saveReminder(Reminder reminder) async {
    final box = await _box(remindersBoxName);
    await box.put(reminder.id, jsonEncode(reminder.toJson()));
    await box.flush();
  }

  @override
  Future<void> deleteReminder(String id) async {
    final box = await _box(remindersBoxName);
    await box.delete(id);
    await box.flush();
  }

  @override
  Future<List<HolidayEntry>> loadHolidays() async {
    final box = await _box(holidaysBoxName);
    final raw = box.get(_holidaysListKey);
    if (raw == null) return const [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map((e) => HolidayEntry.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  @override
  Future<void> saveHolidays(List<HolidayEntry> holidays) async {
    final box = await _box(holidaysBoxName);
    await box.put(
      _holidaysListKey,
      jsonEncode(holidays.map((h) => h.toJson()).toList()),
    );
    await box.flush();
  }

  @override
  Future<void> clearAllDataForRestore() async {
    final secondary = await Future.wait([
      _box(attachmentsBoxName),
      _box(handwritingBoxName),
      _box(repeatedRulesBoxName),
      _box(notebooksBoxName),
      _box(notesBoxName),
      _box(remindersBoxName),
      _box(holidaysBoxName),
    ]);
    final all = [_plannersBox, _sheetsBox, ...secondary];
    await Future.wait([for (final b in all) b.clear()]);
    await Future.wait([for (final b in all) b.flush()]);
  }
}

/// In-memory storage for deterministic unit & widget tests.
class InMemoryPlannerStorage implements PlannerStorage {
  final Map<String, Planner> _planners = {};
  final Map<String, DaySheet> _sheets = {};
  final Map<String, Attachment> _attachments = {};
  final Map<String, HandwritingStrokeBlock> _handwriting = {};
  final Map<String, Notebook> _notebooks = {};
  final Map<String, Note> _notes = {};
  final Map<String, Reminder> _reminders = {};
  List<RepeatedTextRule> _repeatedRules = [];
  List<HolidayEntry> _holidays = [];
  AppSettings _settings = const AppSettings();

  @override
  Future<List<Planner>> loadPlanners() async {
    final list = _planners.values.toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return list;
  }

  @override
  Future<void> savePlanners(List<Planner> planners) async {
    _planners
      ..clear()
      ..addEntries(planners.map((p) => MapEntry(p.id, p)));
  }

  @override
  Future<DaySheet?> loadSheet(String id) async => _sheets[id];

  @override
  Future<List<DaySheet>> loadAllSheets() async => _sheets.values.toList();

  @override
  Future<void> saveSheet(DaySheet sheet) async {
    _sheets[sheet.id] = sheet;
  }

  @override
  Future<void> deleteSheetsForPlanner(String plannerId) async {
    _sheets.removeWhere((k, _) => k.startsWith('$plannerId::'));
  }

  @override
  Future<AppSettings> loadSettings() async => _settings;

  @override
  Future<void> saveSettings(AppSettings settings) async {
    _settings = settings;
  }

  @override
  Future<List<Attachment>> loadAttachments() async {
    final list = _attachments.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Future<void> saveAttachment(Attachment attachment) async {
    _attachments[attachment.id] = attachment;
  }

  @override
  Future<void> deleteAttachment(String id) async {
    _attachments.remove(id);
  }

  @override
  Future<HandwritingStrokeBlock?> loadHandwritingBlock(String id) async =>
      _handwriting[id];

  @override
  Future<void> saveHandwritingBlock(HandwritingStrokeBlock block) async {
    _handwriting[block.id] = block;
  }

  @override
  Future<void> deleteHandwritingBlock(String id) async {
    _handwriting.remove(id);
  }

  @override
  Future<List<HandwritingStrokeBlock>> loadAllHandwritingBlocks() async =>
      _handwriting.values.toList();

  @override
  Future<List<RepeatedTextRule>> loadRepeatedRules() async =>
      List<RepeatedTextRule>.from(_repeatedRules)
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

  @override
  Future<void> saveRepeatedRules(List<RepeatedTextRule> rules) async {
    _repeatedRules = List<RepeatedTextRule>.from(rules);
  }

  @override
  Future<List<Notebook>> loadNotebooks() async {
    final list = _notebooks.values.toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return list;
  }

  @override
  Future<void> saveNotebooks(List<Notebook> notebooks) async {
    _notebooks
      ..clear()
      ..addEntries(notebooks.map((nb) => MapEntry(nb.id, nb)));
  }

  @override
  Future<List<Note>> loadNotes() async => _notes.values.toList();

  @override
  Future<void> saveNote(Note note) async {
    _notes[note.id] = note;
  }

  @override
  Future<void> deleteNotes(Iterable<String> ids) async {
    for (final id in ids) {
      _notes.remove(id);
    }
  }

  @override
  Future<void> deleteNotesForNotebook(String notebookId) async {
    _notes.removeWhere((_, n) => n.notebookId == notebookId);
  }

  @override
  Future<List<Reminder>> loadReminders() async {
    final list = _reminders.values.toList()
      ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    return list;
  }

  @override
  Future<void> saveReminder(Reminder reminder) async {
    _reminders[reminder.id] = reminder;
  }

  @override
  Future<void> deleteReminder(String id) async {
    _reminders.remove(id);
  }

  @override
  Future<List<HolidayEntry>> loadHolidays() async =>
      List<HolidayEntry>.from(_holidays);

  @override
  Future<void> saveHolidays(List<HolidayEntry> holidays) async {
    _holidays = List<HolidayEntry>.from(holidays);
  }

  @override
  Future<void> clearAllDataForRestore() async {
    _planners.clear();
    _sheets.clear();
    _attachments.clear();
    _handwriting.clear();
    _notebooks.clear();
    _notes.clear();
    _reminders.clear();
    _repeatedRules = [];
    _holidays = [];
  }
}

/// Coordinates repository reads/writes and ensures a default planner exists.
class PlannerRepository {
  PlannerRepository(this._storage);

  final PlannerStorage _storage;
  static const Uuid _uuid = Uuid();

  Future<({List<Planner> planners, AppSettings settings})> bootstrap() async {
    var planners = await _storage.loadPlanners();
    var settings = await _storage.loadSettings();

    if (planners.isEmpty) {
      final now = DateTime.now();
      final defaultPlanner = Planner(
        id: _uuid.v4(),
        name: 'Principale',
        type: PlannerType.weekly,
        sortOrder: 0,
        createdAt: now,
        updatedAt: now,
      );
      planners = [defaultPlanner];
      await _storage.savePlanners(planners);
      settings = settings.copyWith(activePlannerId: defaultPlanner.id);
      await _storage.saveSettings(settings);
    } else if (settings.activePlannerId == null ||
        !planners.any((p) => p.id == settings.activePlannerId)) {
      settings = settings.copyWith(activePlannerId: planners.first.id);
      await _storage.saveSettings(settings);
    }

    return (planners: planners, settings: settings);
  }

  Future<List<Planner>> loadPlanners() => _storage.loadPlanners();

  Future<void> savePlanners(List<Planner> planners) =>
      _storage.savePlanners(planners);

  Future<DaySheet> getOrCreateSheet(String plannerId, String dateKey) async {
    final id = DaySheet.composeId(plannerId, dateKey);
    final existing = await _storage.loadSheet(id);
    if (existing != null) return existing;
    return DaySheet(
      id: id,
      plannerId: plannerId,
      dateKey: dateKey,
      updatedAt: DateTime.now(),
    );
  }

  Future<void> saveSheet(DaySheet sheet) => _storage.saveSheet(sheet);

  Future<void> deleteSheetsForPlanner(String plannerId) =>
      _storage.deleteSheetsForPlanner(plannerId);

  Future<AppSettings> loadSettings() => _storage.loadSettings();

  Future<void> saveSettings(AppSettings settings) =>
      _storage.saveSettings(settings);

  Future<List<Attachment>> loadAttachments() => _storage.loadAttachments();

  Future<void> saveAttachment(Attachment attachment) =>
      _storage.saveAttachment(attachment);

  Future<void> deleteAttachment(String id) => _storage.deleteAttachment(id);

  Future<HandwritingStrokeBlock?> loadHandwritingBlock(String id) =>
      _storage.loadHandwritingBlock(id);

  Future<void> saveHandwritingBlock(HandwritingStrokeBlock block) =>
      _storage.saveHandwritingBlock(block);

  Future<void> deleteHandwritingBlock(String id) =>
      _storage.deleteHandwritingBlock(id);

  Future<List<DaySheet>> loadAllSheets() => _storage.loadAllSheets();

  Future<List<HandwritingStrokeBlock>> loadAllHandwritingBlocks() =>
      _storage.loadAllHandwritingBlocks();

  Future<List<RepeatedTextRule>> loadRepeatedRules() =>
      _storage.loadRepeatedRules();

  Future<void> saveRepeatedRules(List<RepeatedTextRule> rules) =>
      _storage.saveRepeatedRules(rules);

  Future<List<Notebook>> loadNotebooks() => _storage.loadNotebooks();

  Future<void> saveNotebooks(List<Notebook> notebooks) =>
      _storage.saveNotebooks(notebooks);

  Future<List<Note>> loadNotes() => _storage.loadNotes();

  Future<void> saveNote(Note note) => _storage.saveNote(note);

  Future<void> deleteNotes(Iterable<String> ids) => _storage.deleteNotes(ids);

  Future<void> deleteNotesForNotebook(String notebookId) =>
      _storage.deleteNotesForNotebook(notebookId);

  Future<List<Reminder>> loadReminders() => _storage.loadReminders();

  Future<void> saveReminder(Reminder reminder) =>
      _storage.saveReminder(reminder);

  Future<void> deleteReminder(String id) => _storage.deleteReminder(id);

  Future<List<HolidayEntry>> loadHolidays() => _storage.loadHolidays();

  Future<void> saveHolidays(List<HolidayEntry> holidays) =>
      _storage.saveHolidays(holidays);

  Future<void> clearAllDataForRestore() => _storage.clearAllDataForRestore();
}
