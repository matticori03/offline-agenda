import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/models/app_settings.dart';
import '../../../core/models/attachment.dart';
import '../../../core/models/day_sheet.dart';
import '../../../core/models/handwriting.dart';
import '../../../core/models/notebook.dart';
import '../../../core/models/planner.dart';
import '../../../core/models/reminder.dart';
import '../../../core/models/repeated_text_rule.dart';
import '../../../data/storage/planner_repository.dart';

/// Backup output format options.
enum BackupFormat {
  compact('Standard compatto (ZIP)'),
  readableJson('JSON leggibile');

  const BackupFormat(this.labelIt);
  final String labelIt;
}

/// Complete portable snapshot of all planner data and optional settings.
@immutable
class BackupSnapshot {
  const BackupSnapshot({
    required this.version,
    required this.exportedAt,
    required this.planners,
    required this.sheets,
    required this.notebooks,
    required this.notes,
    required this.reminders,
    required this.repeatedRules,
    required this.handwritingBlocks,
    required this.attachments,
    required this.settings,
  });

  static const int currentVersion = 1;

  final int version;
  final DateTime exportedAt;
  final List<Planner> planners;
  final List<DaySheet> sheets;
  final List<Notebook> notebooks;
  final List<Note> notes;
  final List<Reminder> reminders;
  final List<RepeatedTextRule> repeatedRules;
  final List<HandwritingStrokeBlock> handwritingBlocks;
  final List<Attachment> attachments;
  final AppSettings settings;

  Map<String, dynamic> toJson() => {
        'version': version,
        'exportedAt': exportedAt.toIso8601String(),
        'planners': planners.map((e) => e.toJson()).toList(),
        'sheets': sheets.map((e) => e.toJson()).toList(),
        'notebooks': notebooks.map((e) => e.toJson()).toList(),
        'notes': notes.map((e) => e.toJson()).toList(),
        'reminders': reminders.map((e) => e.toJson()).toList(),
        'repeatedRules': repeatedRules.map((e) => e.toJson()).toList(),
        'handwritingBlocks': handwritingBlocks.map((e) => e.toJson()).toList(),
        'attachments': attachments.map((e) => e.toJson()).toList(),
        'settings': settings.toJson(),
      };

  factory BackupSnapshot.fromJson(Map<String, dynamic> json) {
    List<T> parseList<T>(
      String key,
      T Function(Map<String, dynamic>) fromJson,
    ) {
      final raw = json[key] as List<dynamic>? ?? const [];
      return raw
          .whereType<Map>()
          .map((m) => fromJson(Map<String, dynamic>.from(m)))
          .toList();
    }

    return BackupSnapshot(
      version: json['version'] as int? ?? 1,
      exportedAt: json['exportedAt'] is String
          ? DateTime.parse(json['exportedAt'] as String)
          : DateTime.now(),
      planners: parseList('planners', Planner.fromJson),
      sheets: parseList('sheets', DaySheet.fromJson),
      notebooks: parseList('notebooks', Notebook.fromJson),
      notes: parseList('notes', Note.fromJson),
      reminders: parseList('reminders', Reminder.fromJson),
      repeatedRules: parseList('repeatedRules', RepeatedTextRule.fromJson),
      handwritingBlocks:
          parseList('handwritingBlocks', HandwritingStrokeBlock.fromJson),
      attachments: parseList('attachments', Attachment.fromJson),
      settings: json['settings'] is Map
          ? AppSettings.fromJson(
              Map<String, dynamic>.from(json['settings'] as Map),
            )
          : const AppSettings(),
    );
  }
}

/// Inspection output when reading an imported `.zip` or `.json` backup file.
@immutable
class BackupInspectResult {
  const BackupInspectResult({
    this.snapshot,
    this.needsPassword = false,
    this.invalidPassword = false,
    this.errorMessage,
    this.estimatedBytes = 0,
  });

  final BackupSnapshot? snapshot;
  final bool needsPassword;
  final bool invalidPassword;
  final String? errorMessage;
  final int estimatedBytes;

  bool get isSuccess => snapshot != null && errorMessage == null;
}

/// Handles exporting/importing local backups (ZIP with AES encryption or readable JSON).
class BackupService {
  BackupService(this._repository);

  final PlannerRepository _repository;

  static const MethodChannel _systemChannel =
      MethodChannel('it.matticori.weekly_planner/system');

  /// Exports all user data into either a ZIP archive (optionally password-protected)
  /// or pretty-printed JSON.
  Future<({Uint8List bytes, String fileName, String mimeType})> createBackup({
    required BackupFormat format,
    String? password,
  }) async {
    final planners = await _repository.loadPlanners();
    final sheets = await _repository.loadAllSheets();
    final notebooks = await _repository.loadNotebooks();
    final notes = await _repository.loadNotes();
    final reminders = await _repository.loadReminders();
    final repeatedRules = await _repository.loadRepeatedRules();
    final handwritingBlocks = await _repository.loadAllHandwritingBlocks();
    final attachments = await _repository.loadAttachments();
    final settings = await _repository.loadSettings();

    final snapshot = BackupSnapshot(
      version: BackupSnapshot.currentVersion,
      exportedAt: DateTime.now(),
      planners: planners,
      sheets: sheets,
      notebooks: notebooks,
      notes: notes,
      reminders: reminders,
      repeatedRules: repeatedRules,
      handwritingBlocks: handwritingBlocks,
      attachments: attachments,
      settings: settings,
    );

    final jsonString = format == BackupFormat.readableJson
        ? const JsonEncoder.withIndent('  ').convert(snapshot.toJson())
        : jsonEncode(snapshot.toJson());
    final jsonBytes = Uint8List.fromList(utf8.encode(jsonString));
    final trimmedPass = password?.trim() ?? '';
    final stamp =
        DateTime.now().toIso8601String().replaceAll(':', '-').split('.').first;

    if (trimmedPass.isNotEmpty || format == BackupFormat.compact) {
      final archive = Archive()
        ..addFile(ArchiveFile('backup.json', jsonBytes.length, jsonBytes));
      final encoder = trimmedPass.isNotEmpty
          ? ZipEncoder(password: trimmedPass)
          : ZipEncoder();
      final zipBytes = encoder.encodeBytes(archive);
      return (
        bytes: zipBytes,
        fileName: 'planner_backup_$stamp.zip',
        mimeType: 'application/zip',
      );
    }

    return (
      bytes: jsonBytes,
      fileName: 'planner_backup_$stamp.json',
      mimeType: 'application/json',
    );
  }

  /// Auto-detects ZIP vs JSON backup, prompts for/validates password if encrypted.
  BackupInspectResult inspectBackupBytes(
    Uint8List bytes, {
    String? password,
  }) {
    if (bytes.isEmpty) {
      return const BackupInspectResult(errorMessage: 'Il file selezionato è vuoto.');
    }

    final isZip = bytes.length >= 2 && bytes[0] == 0x50 && bytes[1] == 0x4B;
    final cleanPass = (password != null && password.isNotEmpty) ? password : null;

    try {
      String rawJson;
      int uncompressedEstimate = bytes.length;

      if (isZip) {
        final archive = ZipDecoder().decodeBytes(
          bytes,
          verify: true,
          password: cleanPass,
        );
        final jsonFile = archive.files.where(
          (f) => f.isFile && f.name.toLowerCase().endsWith('.json'),
        ).firstOrNull;
        if (jsonFile == null) {
          return const BackupInspectResult(
            errorMessage: 'Archivio ZIP non valido: nessun file JSON trovato.',
          );
        }
        final decodedBytes = jsonFile.content as List<int>;
        uncompressedEstimate = decodedBytes.length;
        rawJson = utf8.decode(decodedBytes);
      } else {
        rawJson = utf8.decode(bytes);
      }

      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) {
        return const BackupInspectResult(
          errorMessage: 'Formato del backup non riconosciuto.',
        );
      }
      final snapshot = BackupSnapshot.fromJson(decoded);
      if (snapshot.planners.isEmpty) {
        return const BackupInspectResult(
          errorMessage: 'Il backup non contiene alcun planner valido.',
        );
      }
      return BackupInspectResult(
        snapshot: snapshot,
        estimatedBytes: uncompressedEstimate,
      );
    } on ArchivePasswordException {
      if (cleanPass == null) {
        return BackupInspectResult(
          needsPassword: true,
          estimatedBytes: bytes.length,
        );
      }
      return BackupInspectResult(
        needsPassword: true,
        invalidPassword: true,
        estimatedBytes: bytes.length,
      );
    } on ArchiveMacException {
      return BackupInspectResult(
        needsPassword: true,
        invalidPassword: cleanPass != null,
        estimatedBytes: bytes.length,
      );
    } catch (e) {
      return BackupInspectResult(
        errorMessage: 'Impossibile leggere il backup: $e',
      );
    }
  }

  /// Queries free internal storage in bytes on Android, or `null` if unavailable.
  Future<int?> getAvailableStorageBytes() async {
    try {
      return await _systemChannel.invokeMethod<int>('getAvailableStorageBytes');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Restores [snapshot] into [PlannerRepository], checking free device space first.
  Future<void> restoreSnapshot(
    BackupSnapshot snapshot, {
    required bool restorePreferences,
    int? estimatedBytes,
  }) async {
    final available = await getAvailableStorageBytes();
    final requiredBytes = (estimatedBytes ?? 0) * 2;
    if (available != null && requiredBytes > 0 && available < requiredBytes) {
      throw const FormatException(
        'Spazio di archiviazione insufficiente sul dispositivo per ripristinare il backup.',
      );
    }

    final currentSettings = await _repository.loadSettings();
    await _repository.clearAllDataForRestore();

    await _repository.savePlanners(snapshot.planners);
    for (final s in snapshot.sheets) {
      await _repository.saveSheet(s);
    }
    if (snapshot.notebooks.isNotEmpty) {
      await _repository.saveNotebooks(snapshot.notebooks);
    }
    for (final n in snapshot.notes) {
      await _repository.saveNote(n);
    }
    for (final r in snapshot.reminders) {
      await _repository.saveReminder(r);
    }
    await _repository.saveRepeatedRules(snapshot.repeatedRules);
    for (final hw in snapshot.handwritingBlocks) {
      await _repository.saveHandwritingBlock(hw);
    }
    for (final att in snapshot.attachments) {
      await _repository.saveAttachment(att);
    }

    final baseSettings = restorePreferences ? snapshot.settings : currentSettings;
    final activePlannerStillExists =
        snapshot.planners.any((p) => p.id == baseSettings.activePlannerId);
    final finalSettings = activePlannerStillExists
        ? baseSettings
        : baseSettings.copyWith(activePlannerId: snapshot.planners.first.id);
    await _repository.saveSettings(finalSettings);
  }

  /// Writes backup bytes to temp file and launches OS share sheet.
  Future<void> shareBackupFile({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
  }) async {
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, fileName));
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path, mimeType: mimeType)]),
    );
  }
}
