import 'package:flutter/foundation.dart';

/// Metadata for a country available in the offline/online holiday catalog.
@immutable
class HolidayCountry {
  const HolidayCountry({
    required this.code,
    required this.nameIt,
    required this.flag,
    this.isBuiltInOffline = true,
  });

  final String code;
  final String nameIt;
  final String flag;
  final bool isBuiltInOffline;
}

/// Persisted record of an imported national holiday linked to a weekly planner sheet.
@immutable
class HolidayEntry {
  const HolidayEntry({
    required this.id,
    required this.plannerId,
    required this.dateKey,
    required this.countryCode,
    required this.name,
    required this.originalName,
    required this.year,
    this.importedLineId,
  });

  static String composeId(String plannerId, String dateKey, String countryCode) =>
      '${plannerId}_${dateKey}_${countryCode.toUpperCase()}';

  final String id;
  final String plannerId;
  final String dateKey;
  final String countryCode;
  final String name;
  final String originalName;
  final int year;
  final String? importedLineId;

  HolidayEntry copyWith({
    String? name,
    String? originalName,
    String? importedLineId,
    bool clearImportedLineId = false,
  }) {
    return HolidayEntry(
      id: id,
      plannerId: plannerId,
      dateKey: dateKey,
      countryCode: countryCode,
      name: name ?? this.name,
      originalName: originalName ?? this.originalName,
      year: year,
      importedLineId: clearImportedLineId
          ? null
          : (importedLineId ?? this.importedLineId),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'plannerId': plannerId,
        'dateKey': dateKey,
        'countryCode': countryCode,
        'name': name,
        'originalName': originalName,
        'year': year,
        'importedLineId': importedLineId,
      };

  factory HolidayEntry.fromJson(Map<String, dynamic> json) {
    return HolidayEntry(
      id: json['id'] as String,
      plannerId: json['plannerId'] as String,
      dateKey: json['dateKey'] as String,
      countryCode: json['countryCode'] as String,
      name: json['name'] as String,
      originalName: json['originalName'] as String? ?? json['name'] as String,
      year: json['year'] as int? ??
          int.tryParse((json['dateKey'] as String).split('-').first) ??
          DateTime.now().year,
      importedLineId: json['importedLineId'] as String?,
    );
  }
}
