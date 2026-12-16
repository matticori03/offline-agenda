import 'package:flutter/foundation.dart';

/// Delivery behavior of a reminder: standard notification vs full-screen alarm.
enum ReminderMode {
  notification('Notifica'),
  alarm('Sveglia');

  const ReminderMode(this.labelIt);
  final String labelIt;
}

/// Time unit for reminder recurrence rules.
enum RecurrenceUnit {
  none('Una volta'),
  days('Giorni'),
  months('Mesi');

  const RecurrenceUnit(this.labelIt);
  final String labelIt;
}

/// Repeat option (either built-in default or user-created every X days/months).
@immutable
class RecurrenceOption {
  const RecurrenceOption({
    required this.id,
    required this.unit,
    required this.interval,
    this.isBuiltIn = false,
  });

  final String id;
  final RecurrenceUnit unit;
  final int interval;
  final bool isBuiltIn;

  static const RecurrenceOption once = RecurrenceOption(
    id: 'once',
    unit: RecurrenceUnit.none,
    interval: 0,
    isBuiltIn: true,
  );
  static const RecurrenceOption daily = RecurrenceOption(
    id: 'daily',
    unit: RecurrenceUnit.days,
    interval: 1,
    isBuiltIn: true,
  );
  static const RecurrenceOption weekly = RecurrenceOption(
    id: 'weekly',
    unit: RecurrenceUnit.days,
    interval: 7,
    isBuiltIn: true,
  );
  static const RecurrenceOption monthly = RecurrenceOption(
    id: 'monthly',
    unit: RecurrenceUnit.months,
    interval: 1,
    isBuiltIn: true,
  );
  static const RecurrenceOption yearly = RecurrenceOption(
    id: 'yearly',
    unit: RecurrenceUnit.months,
    interval: 12,
    isBuiltIn: true,
  );

  static const List<RecurrenceOption> builtInDefaults = [
    once,
    daily,
    weekly,
    monthly,
    yearly,
  ];

  String get labelIt {
    switch (unit) {
      case RecurrenceUnit.none:
        return 'Una volta';
      case RecurrenceUnit.days:
        if (interval == 1) return 'Giornaliera';
        if (interval == 7) return 'Settimanale';
        return 'Ogni $interval giorni';
      case RecurrenceUnit.months:
        if (interval == 1) return 'Mensile';
        if (interval == 12) return 'Annuale';
        return 'Ogni $interval mesi';
    }
  }

  /// Computes the next occurrence strictly following [from], or `null` for one-shot.
  DateTime? computeNextOccurrence(DateTime from) {
    switch (unit) {
      case RecurrenceUnit.none:
        return null;
      case RecurrenceUnit.days:
        if (interval <= 0) return null;
        return DateTime(
          from.year,
          from.month,
          from.day + interval,
          from.hour,
          from.minute,
          from.second,
        );
      case RecurrenceUnit.months:
        if (interval <= 0) return null;
        final totalMonths = (from.year * 12 + (from.month - 1)) + interval;
        final targetYear = totalMonths ~/ 12;
        final targetMonth = (totalMonths % 12) + 1;
        final maxDay = DateTime(targetYear, targetMonth + 1, 0).day;
        final targetDay = from.day <= maxDay ? from.day : maxDay;
        return DateTime(
          targetYear,
          targetMonth,
          targetDay,
          from.hour,
          from.minute,
          from.second,
        );
    }
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'unit': unit.name,
        'interval': interval,
        'isBuiltIn': isBuiltIn,
      };

  factory RecurrenceOption.fromJson(Map<String, dynamic> json) {
    final unitName = json['unit'] as String? ?? 'none';
    final unit = RecurrenceUnit.values.firstWhere(
      (e) => e.name == unitName,
      orElse: () => RecurrenceUnit.none,
    );
    return RecurrenceOption(
      id: json['id'] as String? ?? 'once',
      unit: unit,
      interval: json['interval'] as int? ?? 0,
      isBuiltIn: json['isBuiltIn'] as bool? ?? false,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is RecurrenceOption &&
      other.id == id &&
      other.unit == unit &&
      other.interval == interval;

  @override
  int get hashCode => Object.hash(id, unit, interval);
}

/// Reminder / exact-alarm entity optionally linked to a planner day sheet.
@immutable
class Reminder {
  const Reminder({
    required this.id,
    required this.notificationId,
    required this.title,
    this.body = '',
    required this.scheduledAt,
    this.mode = ReminderMode.notification,
    this.recurrence = RecurrenceOption.once,
    this.soundEnabled = true,
    this.vibrationEnabled = true,
    this.isEnabled = true,
    this.linkedPlannerId,
    this.linkedDateKey,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final int notificationId;
  final String title;
  final String body;
  final DateTime scheduledAt;
  final ReminderMode mode;
  final RecurrenceOption recurrence;
  final bool soundEnabled;
  final bool vibrationEnabled;
  final bool isEnabled;
  final String? linkedPlannerId;
  final String? linkedDateKey;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isRecurring => recurrence.unit != RecurrenceUnit.none;

  bool get isLinkedToPlanner =>
      linkedPlannerId != null && linkedDateKey != null;

  /// Advances [scheduledAt] using [recurrence] until strictly after [reference].
  DateTime? nextOccurrenceAfter(DateTime reference) {
    if (!isRecurring) return null;
    var candidate = scheduledAt;
    for (var i = 0; i < 10000; i++) {
      final next = recurrence.computeNextOccurrence(candidate);
      if (next == null) return null;
      candidate = next;
      if (candidate.isAfter(reference)) return candidate;
    }
    return candidate;
  }

  Reminder copyWith({
    String? title,
    String? body,
    DateTime? scheduledAt,
    ReminderMode? mode,
    RecurrenceOption? recurrence,
    bool? soundEnabled,
    bool? vibrationEnabled,
    bool? isEnabled,
    String? linkedPlannerId,
    String? linkedDateKey,
    bool clearPlannerLink = false,
    DateTime? updatedAt,
  }) {
    return Reminder(
      id: id,
      notificationId: notificationId,
      title: title ?? this.title,
      body: body ?? this.body,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      mode: mode ?? this.mode,
      recurrence: recurrence ?? this.recurrence,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      vibrationEnabled: vibrationEnabled ?? this.vibrationEnabled,
      isEnabled: isEnabled ?? this.isEnabled,
      linkedPlannerId: clearPlannerLink
          ? null
          : (linkedPlannerId ?? this.linkedPlannerId),
      linkedDateKey:
          clearPlannerLink ? null : (linkedDateKey ?? this.linkedDateKey),
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'notificationId': notificationId,
        'title': title,
        'body': body,
        'scheduledAt': scheduledAt.toIso8601String(),
        'mode': mode.name,
        'recurrence': recurrence.toJson(),
        'soundEnabled': soundEnabled,
        'vibrationEnabled': vibrationEnabled,
        'isEnabled': isEnabled,
        'linkedPlannerId': linkedPlannerId,
        'linkedDateKey': linkedDateKey,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory Reminder.fromJson(Map<String, dynamic> json) {
    final modeName = json['mode'] as String? ?? 'notification';
    return Reminder(
      id: json['id'] as String,
      notificationId: json['notificationId'] as int? ?? 1,
      title: json['title'] as String,
      body: json['body'] as String? ?? '',
      scheduledAt: DateTime.parse(json['scheduledAt'] as String),
      mode: ReminderMode.values.firstWhere(
        (e) => e.name == modeName,
        orElse: () => ReminderMode.notification,
      ),
      recurrence: json['recurrence'] is Map
          ? RecurrenceOption.fromJson(
              Map<String, dynamic>.from(json['recurrence'] as Map),
            )
          : RecurrenceOption.once,
      soundEnabled: json['soundEnabled'] as bool? ?? true,
      vibrationEnabled: json['vibrationEnabled'] as bool? ?? true,
      isEnabled: json['isEnabled'] as bool? ?? true,
      linkedPlannerId: json['linkedPlannerId'] as String?,
      linkedDateKey: json['linkedDateKey'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
    );
  }
}
