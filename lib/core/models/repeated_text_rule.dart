import 'package:flutter/foundation.dart';

import '../calendar/calendar_systems.dart';
import 'rich_document.dart';

/// Recurrence pattern for repeating text across planner days.
enum RepeatScheduleType {
  daily('Tutti i giorni'),
  weekdaysEveryNWeeks('Giorni della settimana'),
  daysOfMonth('Giorni del mese'),
  yearly("Una volta all'anno");

  const RepeatScheduleType(this.labelIt);
  final String labelIt;
}

/// Rule defining a recurring text/task inserted into a weekly planner.
@immutable
class RepeatedTextRule {
  const RepeatedTextRule({
    required this.id,
    required this.plannerId,
    required this.text,
    this.timeText = '',
    this.listType = LineListType.none,
    required this.scheduleType,
    this.weekInterval = 1,
    this.weekdays = const {},
    this.daysOfMonth = const {},
    this.yearlyMonth = 1,
    this.yearlyDay = 1,
    required this.startDate,
    required this.endDate,
    required this.sortOrder,
    this.appliedDateKeys = const [],
    this.detachedDateKeys = const {},
    required this.createdAt,
  });

  final String id;
  final String plannerId;
  final String text;
  final String timeText;
  final LineListType listType;
  final RepeatScheduleType scheduleType;

  /// Used when [scheduleType] is [RepeatScheduleType.weekdaysEveryNWeeks] (1 = every week, 2 = every 2 weeks...).
  final int weekInterval;

  /// Set of `DateTime.monday`..`DateTime.sunday` (`1..7`).
  final Set<int> weekdays;

  /// Set of `1..31` (`31` = last day of each month).
  final Set<int> daysOfMonth;

  /// `1..12` & `1..31` for [RepeatScheduleType.yearly].
  final int yearlyMonth;
  final int yearlyDay;

  final DateTime startDate;
  final DateTime endDate;
  final int sortOrder;
  final List<String> appliedDateKeys;

  /// Days where the user manually edited the inserted text and should no longer be overwritten.
  final Set<String> detachedDateKeys;
  final DateTime createdAt;

  /// Expands this rule into ordered `YYYY-MM-DD` target keys within `[startDate, endDate]`.
  List<String> computeTargetDateKeys() {
    final start = CalendarUtils.dateOnly(startDate);
    final end = CalendarUtils.dateOnly(endDate);
    if (end.isBefore(start)) return const [];

    final keys = <String>[];

    switch (scheduleType) {
      case RepeatScheduleType.daily:
        var cur = start;
        while (!cur.isAfter(end)) {
          keys.add(CalendarUtils.dateKey(cur));
          cur = cur.add(const Duration(days: 1));
        }

      case RepeatScheduleType.weekdaysEveryNWeeks:
        if (weekdays.isEmpty) return const [];
        final interval = weekInterval < 1 ? 1 : weekInterval;
        final anchorWeek = CalendarUtils.weekStartFor(start, DateTime.monday);
        var cur = start;
        while (!cur.isAfter(end)) {
          if (weekdays.contains(cur.weekday)) {
            final curWeek = CalendarUtils.weekStartFor(cur, DateTime.monday);
            final weeksDiff = curWeek.difference(anchorWeek).inDays ~/ 7;
            if (weeksDiff % interval == 0) {
              keys.add(CalendarUtils.dateKey(cur));
            }
          }
          cur = cur.add(const Duration(days: 1));
        }

      case RepeatScheduleType.daysOfMonth:
        if (daysOfMonth.isEmpty) return const [];
        var year = start.year;
        var month = start.month;
        while (year < end.year || (year == end.year && month <= end.month)) {
          final lastDay = DateTime(year, month + 1, 0).day;
          final resolvedDays = daysOfMonth
              .map((d) => d.clamp(1, lastDay))
              .toSet()
              .toList()
            ..sort();
          for (final day in resolvedDays) {
            final candidate = DateTime(year, month, day);
            if (!candidate.isBefore(start) && !candidate.isAfter(end)) {
              keys.add(CalendarUtils.dateKey(candidate));
            }
          }
          month++;
          if (month > 12) {
            month = 1;
            year++;
          }
        }

      case RepeatScheduleType.yearly:
        for (var y = start.year; y <= end.year; y++) {
          final lastDay = DateTime(y, yearlyMonth + 1, 0).day;
          final day = yearlyDay.clamp(1, lastDay);
          final candidate = DateTime(y, yearlyMonth, day);
          if (!candidate.isBefore(start) && !candidate.isAfter(end)) {
            keys.add(CalendarUtils.dateKey(candidate));
          }
        }
    }

    return keys;
  }

  RepeatedTextRule copyWith({
    String? text,
    String? timeText,
    LineListType? listType,
    RepeatScheduleType? scheduleType,
    int? weekInterval,
    Set<int>? weekdays,
    Set<int>? daysOfMonth,
    int? yearlyMonth,
    int? yearlyDay,
    DateTime? startDate,
    DateTime? endDate,
    int? sortOrder,
    List<String>? appliedDateKeys,
    Set<String>? detachedDateKeys,
  }) {
    return RepeatedTextRule(
      id: id,
      plannerId: plannerId,
      text: text ?? this.text,
      timeText: timeText ?? this.timeText,
      listType: listType ?? this.listType,
      scheduleType: scheduleType ?? this.scheduleType,
      weekInterval: weekInterval ?? this.weekInterval,
      weekdays: weekdays ?? this.weekdays,
      daysOfMonth: daysOfMonth ?? this.daysOfMonth,
      yearlyMonth: yearlyMonth ?? this.yearlyMonth,
      yearlyDay: yearlyDay ?? this.yearlyDay,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      sortOrder: sortOrder ?? this.sortOrder,
      appliedDateKeys: appliedDateKeys ?? this.appliedDateKeys,
      detachedDateKeys: detachedDateKeys ?? this.detachedDateKeys,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'plannerId': plannerId,
        'text': text,
        'timeText': timeText,
        'listType': listType.name,
        'scheduleType': scheduleType.name,
        'weekInterval': weekInterval,
        'weekdays': weekdays.toList(),
        'daysOfMonth': daysOfMonth.toList(),
        'yearlyMonth': yearlyMonth,
        'yearlyDay': yearlyDay,
        'startDate': startDate.toIso8601String(),
        'endDate': endDate.toIso8601String(),
        'sortOrder': sortOrder,
        'appliedDateKeys': appliedDateKeys,
        'detachedDateKeys': detachedDateKeys.toList(),
        'createdAt': createdAt.toIso8601String(),
      };

  factory RepeatedTextRule.fromJson(Map<String, dynamic> json) {
    return RepeatedTextRule(
      id: json['id'] as String,
      plannerId: json['plannerId'] as String,
      text: json['text'] as String? ?? '',
      timeText: json['timeText'] as String? ?? '',
      listType: LineListType.values.firstWhere(
        (e) => e.name == json['listType'],
        orElse: () => LineListType.none,
      ),
      scheduleType: RepeatScheduleType.values.firstWhere(
        (e) => e.name == json['scheduleType'],
        orElse: () => RepeatScheduleType.daily,
      ),
      weekInterval: (json['weekInterval'] as int? ?? 1).clamp(1, 52),
      weekdays: (json['weekdays'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toSet() ??
          const {},
      daysOfMonth: (json['daysOfMonth'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toSet() ??
          const {},
      yearlyMonth: (json['yearlyMonth'] as int? ?? 1).clamp(1, 12),
      yearlyDay: (json['yearlyDay'] as int? ?? 1).clamp(1, 31),
      startDate: DateTime.parse(json['startDate'] as String),
      endDate: DateTime.parse(json['endDate'] as String),
      sortOrder: json['sortOrder'] as int? ?? 0,
      appliedDateKeys: (json['appliedDateKeys'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      detachedDateKeys: (json['detachedDateKeys'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toSet() ??
          const {},
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }
}
