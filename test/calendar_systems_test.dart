import 'package:flutter_test/flutter_test.dart';
import 'package:weekly_planner/core/calendar/calendar_systems.dart';

void main() {
  group('CalendarUtils', () {
    test('weekStartFor respects configurable firstDayOfWeek', () {
      // 2026-12-16 is a Wednesday (weekday = 3).
      final wed = DateTime(2026, 12, 16);
      expect(CalendarUtils.weekStartFor(wed, DateTime.monday), DateTime(2026, 12, 14));
      expect(CalendarUtils.weekStartFor(wed, DateTime.sunday), DateTime(2026, 12, 13));
      expect(CalendarUtils.weekStartFor(wed, DateTime.wednesday), DateTime(2026, 12, 16));
    });

    test('isoWeekNumber computes standard ISO weeks', () {
      expect(CalendarUtils.isoWeekNumber(DateTime(2026, 1, 1)), 1);
      expect(CalendarUtils.isoWeekNumber(DateTime(2026, 12, 16)), 51);
    });

    test('converts Gregorian dates across all 5 calendar systems', () {
      final d = DateTime(2026, 3, 21);
      final greg = CalendarUtils.convert(d, CalendarSystem.gregorian);
      expect(greg.year, 2026);
      expect(greg.month, 3);
      expect(greg.day, 21);

      final persian = CalendarUtils.convert(d, CalendarSystem.persian);
      expect(persian.year, 1405);
      expect(persian.month, 1);
      expect(persian.day, 1);

      final hijri = CalendarUtils.convert(d, CalendarSystem.hijri);
      final hijriPlus1 = CalendarUtils.convert(
        d,
        CalendarSystem.hijri,
        hijriOffsetDays: 1,
      );
      expect(hijri.year, greaterThan(1440));
      expect(hijriPlus1.day != hijri.day || hijriPlus1.month != hijri.month, isTrue);

      final eth = CalendarUtils.convert(d, CalendarSystem.ethiopian);
      expect(eth.year, 2018);

      final nep = CalendarUtils.convert(d, CalendarSystem.nepali);
      expect(nep.year, 2082);
    });
  });
}
