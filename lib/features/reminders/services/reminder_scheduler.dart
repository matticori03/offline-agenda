import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../core/models/reminder.dart';

/// Current Android notification, exact-alarm, and battery-optimization permissions.
@immutable
class ReminderPermissionStatus {
  const ReminderPermissionStatus({
    required this.notificationsGranted,
    required this.exactAlarmsGranted,
    required this.ignoringBatteryOptimizations,
  });

  final bool notificationsGranted;
  final bool exactAlarmsGranted;
  final bool ignoringBatteryOptimizations;

  static const ReminderPermissionStatus unknown = ReminderPermissionStatus(
    notificationsGranted: true,
    exactAlarmsGranted: true,
    ignoringBatteryOptimizations: true,
  );
}

/// Platform scheduling contract so tests can swap out native `MethodChannel`.
abstract class ReminderPlatformScheduler {
  Future<void> schedule(Reminder reminder);
  Future<void> cancel(int notificationId);
  Future<ReminderPermissionStatus> getPermissionStatus();
  Future<void> requestNotificationPermission();
  Future<void> openExactAlarmSettings();
  Future<void> openBatteryOptimizationSettings();
  Future<void> openAppSettings();
}

/// Native Android `AlarmManager` + `NotificationManager` bridge.
class MethodChannelReminderScheduler implements ReminderPlatformScheduler {
  static const MethodChannel _channel =
      MethodChannel('it.matticori.weekly_planner/alarms');

  @override
  Future<void> schedule(Reminder reminder) async {
    try {
      await _channel.invokeMethod<void>('scheduleReminder', {
        'notificationId': reminder.notificationId,
        'title': reminder.title,
        'body': reminder.body,
        'triggerAtMillis': reminder.scheduledAt.millisecondsSinceEpoch,
        'isAlarm': reminder.mode == ReminderMode.alarm,
        'soundEnabled': reminder.soundEnabled,
        'vibrationEnabled': reminder.vibrationEnabled,
        'recurrenceUnit': reminder.recurrence.unit.name,
        'recurrenceInterval': reminder.recurrence.interval,
      });
    } on MissingPluginException {
      // Ignored on non-Android targets or widget tests.
    } on PlatformException {
      // Safely ignore platform rejection here; UI handles permissions explicitly.
    }
  }

  @override
  Future<void> cancel(int notificationId) async {
    try {
      await _channel.invokeMethod<void>('cancelReminder', {
        'notificationId': notificationId,
      });
    } on MissingPluginException {
      // Ignored in tests / desktop.
    } on PlatformException {
      // Best-effort cancellation.
    }
  }

  @override
  Future<ReminderPermissionStatus> getPermissionStatus() async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'getPermissionStatus',
      );
      if (raw == null) return ReminderPermissionStatus.unknown;
      return ReminderPermissionStatus(
        notificationsGranted: raw['notificationsGranted'] as bool? ?? true,
        exactAlarmsGranted: raw['exactAlarmsGranted'] as bool? ?? true,
        ignoringBatteryOptimizations:
            raw['ignoringBatteryOptimizations'] as bool? ?? true,
      );
    } on MissingPluginException {
      return ReminderPermissionStatus.unknown;
    } on PlatformException {
      return ReminderPermissionStatus.unknown;
    }
  }

  @override
  Future<void> requestNotificationPermission() async {
    try {
      await _channel.invokeMethod<void>('requestNotificationPermission');
    } on MissingPluginException {
      // No-op in tests.
    }
  }

  @override
  Future<void> openExactAlarmSettings() async {
    try {
      await _channel.invokeMethod<void>('openExactAlarmSettings');
    } on MissingPluginException {
      // No-op in tests.
    }
  }

  @override
  Future<void> openBatteryOptimizationSettings() async {
    try {
      await _channel.invokeMethod<void>('openBatteryOptimizationSettings');
    } on MissingPluginException {
      // No-op in tests.
    }
  }

  @override
  Future<void> openAppSettings() async {
    try {
      await _channel.invokeMethod<void>('openAppSettings');
    } on MissingPluginException {
      // No-op in tests.
    }
  }
}

/// Deterministic in-memory scheduler for unit and widget tests.
class InMemoryReminderScheduler implements ReminderPlatformScheduler {
  final Map<int, Reminder> scheduled = {};
  final List<int> cancelledIds = [];

  @override
  Future<void> schedule(Reminder reminder) async {
    scheduled[reminder.notificationId] = reminder;
  }

  @override
  Future<void> cancel(int notificationId) async {
    scheduled.remove(notificationId);
    cancelledIds.add(notificationId);
  }

  @override
  Future<ReminderPermissionStatus> getPermissionStatus() async =>
      ReminderPermissionStatus.unknown;

  @override
  Future<void> requestNotificationPermission() async {}

  @override
  Future<void> openExactAlarmSettings() async {}

  @override
  Future<void> openBatteryOptimizationSettings() async {}

  @override
  Future<void> openAppSettings() async {}
}
