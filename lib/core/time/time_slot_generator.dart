import 'package:flutter/foundation.dart';

/// Configuration for generating evenly spaced time slots.
@immutable
class TimeSlotConfig {
  const TimeSlotConfig({
    this.startHour = 8,
    this.startMinute = 0,
    this.endHour = 20,
    this.endMinute = 0,
    this.intervalMinutes = 60,
    this.use24HourFormat = true,
  });

  final int startHour;
  final int startMinute;
  final int endHour;
  final int endMinute;
  final int intervalMinutes;
  final bool use24HourFormat;

  int get startTotalMinutes => startHour * 60 + startMinute;
  int get endTotalMinutes => endHour * 60 + endMinute;

  String? validate() {
    if (intervalMinutes < 1) {
      return 'Inserisci un intervallo di almeno 1 minuto';
    }
    if (startTotalMinutes > endTotalMinutes) {
      return "L'ora di inizio non può essere successiva all'ora di fine";
    }
    return null;
  }
}

/// Generates formatted time slot lists in 24h or 12h (AM/PM) format.
class TimeSlotGenerator {
  TimeSlotGenerator._();

  static String formatTime(
    int totalMinutes, {
    required bool use24HourFormat,
  }) {
    final h24 = (totalMinutes ~/ 60) % 24;
    final m = totalMinutes % 60;
    final mm = m.toString().padLeft(2, '0');
    if (use24HourFormat) {
      return '${h24.toString().padLeft(2, '0')}:$mm';
    }
    final period = h24 < 12 ? 'AM' : 'PM';
    final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
    return '$h12:$mm $period';
  }

  static List<String> generateSlots(TimeSlotConfig config) {
    if (config.validate() != null) return const [];
    final slots = <String>[];
    var cursor = config.startTotalMinutes;
    while (cursor <= config.endTotalMinutes && slots.length < 200) {
      slots.add(
        formatTime(cursor, use24HourFormat: config.use24HourFormat),
      );
      cursor += config.intervalMinutes;
    }
    return slots;
  }
}
