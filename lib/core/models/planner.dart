import 'package:flutter/foundation.dart';

import 'app_settings.dart';

/// Type of planner: date-based weekly or undated fixed routine.
enum PlannerType {
  weekly('Settimanale'),
  fixed('Fisso');

  const PlannerType(this.labelIt);
  final String labelIt;
}

/// Optional per-planner overrides when separated from global settings.
@immutable
class PlannerOverrideSettings {
  const PlannerOverrideSettings({
    this.appColorValue,
    this.sheetColorValue,
    this.layoutMode,
    this.showTimeColumn,
  });

  final int? appColorValue;
  final int? sheetColorValue;
  final SheetLayoutMode? layoutMode;
  final bool? showTimeColumn;

  PlannerOverrideSettings copyWith({
    int? appColorValue,
    bool clearAppColor = false,
    int? sheetColorValue,
    bool clearSheetColor = false,
    SheetLayoutMode? layoutMode,
    bool clearLayoutMode = false,
    bool? showTimeColumn,
    bool clearTimeColumn = false,
  }) {
    return PlannerOverrideSettings(
      appColorValue:
          clearAppColor ? null : (appColorValue ?? this.appColorValue),
      sheetColorValue:
          clearSheetColor ? null : (sheetColorValue ?? this.sheetColorValue),
      layoutMode: clearLayoutMode ? null : (layoutMode ?? this.layoutMode),
      showTimeColumn:
          clearTimeColumn ? null : (showTimeColumn ?? this.showTimeColumn),
    );
  }

  Map<String, dynamic> toJson() => {
        'appColorValue': appColorValue,
        'sheetColorValue': sheetColorValue,
        'layoutMode': layoutMode?.name,
        'showTimeColumn': showTimeColumn,
      };

  factory PlannerOverrideSettings.fromJson(Map<String, dynamic> json) {
    final layoutName = json['layoutMode'] as String?;
    return PlannerOverrideSettings(
      appColorValue: json['appColorValue'] as int?,
      sheetColorValue: json['sheetColorValue'] as int?,
      layoutMode: layoutName == null
          ? null
          : SheetLayoutMode.values.firstWhere(
              (e) => e.name == layoutName,
              orElse: () => SheetLayoutMode.sevenSheets,
            ),
      showTimeColumn: json['showTimeColumn'] as bool?,
    );
  }
}

/// A weekly or fixed routine planner.
@immutable
class Planner {
  const Planner({
    required this.id,
    required this.name,
    required this.type,
    required this.sortOrder,
    required this.createdAt,
    required this.updatedAt,
    this.overrides = const PlannerOverrideSettings(),
  });

  final String id;
  final String name;
  final PlannerType type;
  final int sortOrder;
  final DateTime createdAt;
  final DateTime updatedAt;
  final PlannerOverrideSettings overrides;

  Planner copyWith({
    String? name,
    PlannerType? type,
    int? sortOrder,
    DateTime? updatedAt,
    PlannerOverrideSettings? overrides,
  }) {
    return Planner(
      id: id,
      name: name ?? this.name,
      type: type ?? this.type,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      overrides: overrides ?? this.overrides,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type.name,
        'sortOrder': sortOrder,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'overrides': overrides.toJson(),
      };

  factory Planner.fromJson(Map<String, dynamic> json) {
    final typeName = json['type'] as String? ?? 'weekly';
    return Planner(
      id: json['id'] as String,
      name: json['name'] as String,
      type: PlannerType.values.firstWhere(
        (e) => e.name == typeName,
        orElse: () => PlannerType.weekly,
      ),
      sortOrder: json['sortOrder'] as int? ?? 0,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
      overrides: json['overrides'] is Map
          ? PlannerOverrideSettings.fromJson(
              Map<String, dynamic>.from(json['overrides'] as Map),
            )
          : const PlannerOverrideSettings(),
    );
  }

  /// Validates planner name against original rules:
  /// non-empty, no `/`, cannot start with a digit, no duplicates.
  static String? validateName(
    String rawName,
    Iterable<String> existingNames, {
    String? currentName,
  }) {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) {
      return 'Il nome del planner non può essere vuoto';
    }
    if (trimmed.contains('/')) {
      return 'Il nome non può contenere il carattere barra (/)';
    }
    if (RegExp(r'^[0-9]').hasMatch(trimmed)) {
      return 'La prima lettera del nome non può essere un numero';
    }
    final normalized = trimmed.toLowerCase();
    final currentNormalized = currentName?.trim().toLowerCase();
    final duplicate = existingNames.any(
      (n) =>
          n.trim().toLowerCase() == normalized &&
          n.trim().toLowerCase() != currentNormalized,
    );
    if (duplicate) {
      return 'Esiste già un planner con lo stesso nome';
    }
    return null;
  }
}
