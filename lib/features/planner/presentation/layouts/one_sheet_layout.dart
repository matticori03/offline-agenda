import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/calendar/calendar_systems.dart';
import '../../../../core/models/planner.dart';
import '../widgets/day_sheet_card.dart';

/// Full-screen single-day view.
class OneSheetLayout extends ConsumerWidget {
  const OneSheetLayout({
    super.key,
    required this.planner,
    required this.anchorDate,
  });

  final Planner planner;
  final DateTime anchorDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isFixed = planner.type == PlannerType.fixed;
    final date = isFixed ? null : CalendarUtils.dateOnly(anchorDate);
    final weekday = anchorDate.weekday;
    final dateKey = isFixed
        ? CalendarUtils.fixedWeekdayKey(weekday)
        : CalendarUtils.dateKey(date!);

    return DaySheetCard(
      planner: planner,
      dateKey: dateKey,
      weekday: weekday,
      date: date,
    );
  }
}
