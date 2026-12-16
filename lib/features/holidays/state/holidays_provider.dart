import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/calendar/calendar_systems.dart';
import '../../../core/models/app_settings.dart';
import '../../../core/models/holiday.dart';
import '../../../core/models/rich_document.dart';
import '../../../data/storage/planner_repository.dart';
import '../../planner/state/planner_providers.dart';
import '../services/holiday_catalog.dart';

final holidaysProvider =
    StateNotifierProvider<HolidaysNotifier, List<HolidayEntry>>((ref) {
  final repo = ref.watch(repositoryProvider);
  return HolidaysNotifier(repo, ref);
});

/// Key for querying imported holidays matching a specific sheet.
typedef HolidaySheetKey = ({String plannerId, String dateKey});

final holidaysForSheetProvider =
    Provider.family<List<HolidayEntry>, HolidaySheetKey>((ref, key) {
  final all = ref.watch(holidaysProvider);
  return all
      .where((h) => h.plannerId == key.plannerId && h.dateKey == key.dateKey)
      .toList();
});

class HolidaysNotifier extends StateNotifier<List<HolidayEntry>> {
  HolidaysNotifier(this._repository, this._ref) : super(const []) {
    reload();
  }

  final PlannerRepository _repository;
  final Ref _ref;

  Future<void> reload() async {
    state = await _repository.loadHolidays();
  }

  /// Imports holidays for [countryCode] and [years] into weekly [plannerId].
  Future<({int added, int skippedExisting})> importHolidays({
    required String plannerId,
    required String countryCode,
    required List<int> years,
    required AppSettings settings,
    bool preferOnline = false,
  }) async {
    final code = countryCode.trim().toUpperCase();
    final current = List<HolidayEntry>.from(state);
    var added = 0;
    var skipped = 0;
    final touchedSheets = <SheetKey>{};

    for (final year in years) {
      final list = await HolidayCatalog.resolveHolidays(
        countryCode: code,
        year: year,
        preferOnline: preferOnline,
      );
      for (final item in list) {
        final dateKey = CalendarUtils.dateKey(item.date);
        final entryId = HolidayEntry.composeId(plannerId, dateKey, code);
        if (current.any((h) => h.id == entryId)) {
          skipped++;
          continue;
        }

        final sheet = await _repository.getOrCreateSheet(plannerId, dateKey);
        final doc = SheetDocument.fromDeltaJson(
          sheet.deltaJson,
          fallbackPlainText: sheet.plainText,
          fallbackTimes: sheet.timeColumnLines,
        );

        final lineAttrs = TextStyleAttrs(
          bold: settings.holidayTextBold,
          colorValue: settings.holidayHighlightName
              ? settings.holidayTextColorValue
              : null,
        );
        final holidayLine = SheetLine(
          text: item.name,
          attrs: lineAttrs,
        );

        final isSingleEmpty = doc.lines.length == 1 &&
            doc.lines.first.text.trim().isEmpty &&
            !doc.lines.first.isEmbed;
        final nextDoc = isSingleEmpty
            ? SheetDocument(lines: [holidayLine])
            : doc.insertLine(0, holidayLine);

        await _repository.saveSheet(
          sheet.copyWith(
            plainText: nextDoc.toPlainText(),
            deltaJson: nextDoc.toDeltaJson(),
            timeColumnLines: nextDoc.toTimeColumnLines(),
            updatedAt: DateTime.now(),
          ),
        );
        touchedSheets.add(SheetKey(plannerId: plannerId, dateKey: dateKey));

        current.add(
          HolidayEntry(
            id: entryId,
            plannerId: plannerId,
            dateKey: dateKey,
            countryCode: code,
            name: item.name,
            originalName: item.name,
            year: year,
            importedLineId: holidayLine.id,
          ),
        );
        added++;
      }
    }

    await _repository.saveHolidays(current);
    state = current;
    for (final key in touchedSheets) {
      _ref.invalidate(daySheetProvider(key));
    }
    return (added: added, skippedExisting: skipped);
  }

  /// Removes imported holidays cleanly while preserving any lines manually edited by the user.
  Future<({int removed, int preservedManuallyEdited})> removeHolidays({
    String? plannerId,
    String? countryCode,
  }) async {
    final code = countryCode?.trim().toUpperCase();
    final remaining = <HolidayEntry>[];
    final toRemove = <HolidayEntry>[];
    for (final h in state) {
      final matchesPlanner = plannerId == null || h.plannerId == plannerId;
      final matchesCountry = code == null || h.countryCode == code;
      if (matchesPlanner && matchesCountry) {
        toRemove.add(h);
      } else {
        remaining.add(h);
      }
    }

    var removed = 0;
    var preserved = 0;
    final touchedSheets = <SheetKey>{};

    for (final entry in toRemove) {
      final sheet =
          await _repository.getOrCreateSheet(entry.plannerId, entry.dateKey);
      final doc = SheetDocument.fromDeltaJson(
        sheet.deltaJson,
        fallbackPlainText: sheet.plainText,
        fallbackTimes: sheet.timeColumnLines,
      );

      var idx = -1;
      if (entry.importedLineId != null) {
        idx = doc.lines.indexWhere((l) => l.id == entry.importedLineId);
      }
      if (idx == -1) {
        idx = doc.lines.indexWhere(
          (l) => l.text.trim() == entry.originalName.trim(),
        );
      }

      if (idx != -1) {
        final line = doc.lines[idx];
        if (line.text.trim() == entry.originalName.trim()) {
          final nextDoc = doc.lines.length <= 1
              ? SheetDocument.empty()
              : doc.removeLine(idx);
          await _repository.saveSheet(
            sheet.copyWith(
              plainText: nextDoc.toPlainText(),
              deltaJson: nextDoc.toDeltaJson(),
              timeColumnLines: nextDoc.toTimeColumnLines(),
              updatedAt: DateTime.now(),
            ),
          );
          touchedSheets.add(
            SheetKey(plannerId: entry.plannerId, dateKey: entry.dateKey),
          );
          removed++;
        } else {
          preserved++;
        }
      } else {
        // Line already changed/removed manually; do not re-create or overwrite.
        preserved++;
      }
    }

    await _repository.saveHolidays(remaining);
    state = remaining;
    for (final key in touchedSheets) {
      _ref.invalidate(daySheetProvider(key));
    }
    return (removed: removed, preservedManuallyEdited: preserved);
  }
}
