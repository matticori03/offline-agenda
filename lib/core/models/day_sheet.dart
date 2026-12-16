import 'package:flutter/foundation.dart';

/// Content of a single day sheet belonging to a planner.
@immutable
class DaySheet {
  const DaySheet({
    required this.id,
    required this.plannerId,
    required this.dateKey,
    this.plainText = '',
    this.deltaJson,
    this.timeColumnLines = const [],
    required this.updatedAt,
  });

  /// Composite key: `plannerId::dateKey`.
  final String id;
  final String plannerId;

  /// `YYYY-MM-DD` for weekly planners, or `fixed_1`..`fixed_7` for fixed ones.
  final String dateKey;
  final String plainText;

  /// Reserved for Phase 2 Quill Delta JSON array.
  final String? deltaJson;
  final List<String> timeColumnLines;
  final DateTime updatedAt;

  static String composeId(String plannerId, String dateKey) =>
      '$plannerId::$dateKey';

  DaySheet copyWith({
    String? plainText,
    String? deltaJson,
    bool clearDeltaJson = false,
    List<String>? timeColumnLines,
    DateTime? updatedAt,
  }) {
    return DaySheet(
      id: id,
      plannerId: plannerId,
      dateKey: dateKey,
      plainText: plainText ?? this.plainText,
      deltaJson: clearDeltaJson ? null : (deltaJson ?? this.deltaJson),
      timeColumnLines: timeColumnLines ?? this.timeColumnLines,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'plannerId': plannerId,
        'dateKey': dateKey,
        'plainText': plainText,
        'deltaJson': deltaJson,
        'timeColumnLines': timeColumnLines,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory DaySheet.fromJson(Map<String, dynamic> json) {
    return DaySheet(
      id: json['id'] as String,
      plannerId: json['plannerId'] as String,
      dateKey: json['dateKey'] as String,
      plainText: json['plainText'] as String? ?? '',
      deltaJson: json['deltaJson'] as String?,
      timeColumnLines: (json['timeColumnLines'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      updatedAt: DateTime.parse(json['updatedAt'] as String),
    );
  }
}
