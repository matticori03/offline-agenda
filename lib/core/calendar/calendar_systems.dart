import '../l10n/app_strings.dart';

/// Supported calendar systems for sheet date headers.
enum CalendarSystem {
  gregorian('Gregoriano'),
  hijri('Egiriano (islamico)'),
  persian('Persiano (egiriano solare)'),
  ethiopian('Etiope'),
  nepali('Nepalese (Bikram Sambat)');

  const CalendarSystem(this.labelIt);
  final String labelIt;
}

/// Converted date components in a target calendar system.
class ConvertedDate {
  const ConvertedDate({
    required this.year,
    required this.month,
    required this.day,
    required this.monthName,
    required this.shortMonthName,
  });

  final int year;
  final int month;
  final int day;
  final String monthName;
  final String shortMonthName;
}

/// Pure-Dart date conversion and formatting helpers for Phase 1.
class CalendarUtils {
  CalendarUtils._();

  static const List<String> weekdayFullIt = [
    'Lunedì',
    'Martedì',
    'Mercoledì',
    'Giovedì',
    'Venerdì',
    'Sabato',
    'Domenica',
  ];

  static const List<String> weekdayShortIt = [
    'Lun',
    'Mar',
    'Mer',
    'Gio',
    'Ven',
    'Sab',
    'Dom',
  ];

  static const List<String> weekdayFullEn = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  static const List<String> weekdayShortEn = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  static const List<String> gregorianMonthsIt = [
    'Gennaio',
    'Febbraio',
    'Marzo',
    'Aprile',
    'Maggio',
    'Giugno',
    'Luglio',
    'Agosto',
    'Settembre',
    'Ottobre',
    'Novembre',
    'Dicembre',
  ];

  static const List<String> gregorianMonthsEn = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static const List<String> gregorianMonthsShortIt = [
    'Gen',
    'Feb',
    'Mar',
    'Apr',
    'Mag',
    'Giu',
    'Lug',
    'Ago',
    'Set',
    'Ott',
    'Nov',
    'Dic',
  ];

  static const List<String> gregorianMonthsShortEn = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static const List<String> hijriMonths = [
    'Muharram',
    'Safar',
    "Rabi' al-awwal",
    "Rabi' al-thani",
    'Jumada al-ula',
    'Jumada al-akhira',
    'Rajab',
    "Sha'ban",
    'Ramadan',
    'Shawwal',
    "Dhu l-qa'da",
    'Dhu l-hijja',
  ];

  static const List<String> hijriMonthsShort = [
    'Muh.',
    'Saf.',
    'Rab. I',
    'Rab. II',
    'Jum. I',
    'Jum. II',
    'Raj.',
    'Sha.',
    'Ram.',
    'Shaw.',
    'Dhu-Q.',
    'Dhu-H.',
  ];

  static const List<String> persianMonths = [
    'Farvardin',
    'Ordibehesht',
    'Khordad',
    'Tir',
    'Mordad',
    'Shahrivar',
    'Mehr',
    'Aban',
    'Azar',
    'Dey',
    'Bahman',
    'Esfand',
  ];

  static const List<String> ethiopianMonths = [
    'Meskerem',
    'Tekemt',
    'Hedar',
    'Tahsas',
    'Ter',
    'Yekatit',
    'Megabit',
    'Miazia',
    'Ghenbot',
    'Sene',
    'Hamle',
    'Nehasse',
    'Pagumen',
  ];

  static const List<String> nepaliMonths = [
    'Baisakh',
    'Jestha',
    'Asar',
    'Shrawan',
    'Bhadra',
    'Asoj',
    'Kartik',
    'Mangsir',
    'Poush',
    'Magh',
    'Falgun',
    'Chaitra',
  ];

  // Bikram Sambat month days table for BS 2075..2092 (2018..2036 CE).
  // Anchor: 2075-01-01 BS == 2018-04-14 CE (JDN 2458223).
  static const Map<int, List<int>> _bsMonthDays = {
    2075: [31, 31, 32, 31, 31, 31, 30, 29, 30, 29, 30, 30],
    2076: [31, 32, 31, 32, 31, 30, 30, 30, 29, 29, 30, 30],
    2077: [31, 32, 31, 32, 31, 30, 30, 30, 29, 30, 29, 31],
    2078: [31, 31, 31, 32, 31, 31, 30, 29, 30, 29, 30, 30],
    2079: [31, 31, 32, 31, 31, 31, 30, 29, 30, 29, 30, 30],
    2080: [31, 32, 31, 32, 31, 30, 30, 30, 29, 29, 30, 30],
    2081: [31, 31, 32, 32, 31, 30, 30, 30, 29, 30, 30, 30],
    2082: [31, 31, 32, 31, 31, 31, 30, 29, 30, 29, 30, 30],
    2083: [31, 31, 32, 31, 31, 30, 30, 30, 29, 30, 29, 31],
    2084: [31, 31, 32, 31, 31, 30, 30, 30, 29, 30, 29, 31],
    2085: [31, 32, 31, 32, 30, 31, 30, 30, 29, 30, 29, 31],
    2086: [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 29, 31],
    2087: [31, 31, 32, 31, 31, 31, 30, 29, 30, 29, 30, 30],
    2088: [31, 31, 32, 31, 31, 31, 30, 29, 30, 29, 30, 30],
    2089: [31, 32, 31, 32, 31, 30, 30, 30, 29, 29, 30, 30],
    2090: [31, 32, 31, 32, 31, 30, 30, 30, 29, 30, 29, 31],
    2091: [31, 31, 32, 31, 31, 31, 30, 29, 30, 29, 30, 30],
    2092: [31, 31, 32, 31, 31, 31, 30, 29, 30, 29, 30, 30],
  };

  /// Returns a date stripped to midnight local date-only.
  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Stable key for weekly planner day sheets (`YYYY-MM-DD`).
  static String dateKey(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  /// Stable key for fixed planner sheets (`fixed_1`..`fixed_7`, Mon=1..Sun=7).
  static String fixedWeekdayKey(int weekday) => 'fixed_$weekday';

  /// Localized weekday name for `weekday` (1 = Monday .. 7 = Sunday).
  static String weekdayName(
    int weekday, {
    bool abbreviated = false,
    String? languageCode,
  }) {
    final index = (weekday - 1).clamp(0, 6);
    final isEn = (languageCode ?? AppStrings.languageCode) == 'en';
    if (isEn) {
      return abbreviated ? weekdayShortEn[index] : weekdayFullEn[index];
    }
    return abbreviated ? weekdayShortIt[index] : weekdayFullIt[index];
  }

  /// Localized Gregorian month name for `month` (1..12).
  static String monthName(
    int month, {
    bool abbreviated = false,
    String? languageCode,
  }) {
    final index = (month - 1).clamp(0, 11);
    final isEn = (languageCode ?? AppStrings.languageCode) == 'en';
    if (isEn) {
      return abbreviated
          ? gregorianMonthsShortEn[index]
          : gregorianMonthsEn[index];
    }
    return abbreviated
        ? gregorianMonthsShortIt[index]
        : gregorianMonthsIt[index];
  }

  /// Returns the start of the week containing [date], given [firstDayOfWeek] (1=Mon..7=Sun).
  static DateTime weekStartFor(DateTime date, int firstDayOfWeek) {
    final normalized = dateOnly(date);
    final diff = (normalized.weekday - firstDayOfWeek + 7) % 7;
    return normalized.subtract(Duration(days: diff));
  }

  /// Computes ISO-8601 week number (1..53).
  static int isoWeekNumber(DateTime date) {
    final d = dateOnly(date);
    final thursday = d.add(Duration(days: DateTime.thursday - d.weekday));
    final firstJan = DateTime(thursday.year, 1, 1);
    return ((thursday.difference(firstJan).inDays) ~/ 7) + 1;
  }

  /// Gregorian date to Julian Day Number.
  static int toJdn(DateTime date) {
    final y = date.year;
    final m = date.month;
    final d = date.day;
    final a = (14 - m) ~/ 12;
    final y2 = y + 4800 - a;
    final m2 = m + 12 * a - 3;
    return d +
        ((153 * m2 + 2) ~/ 5) +
        365 * y2 +
        (y2 ~/ 4) -
        (y2 ~/ 100) +
        (y2 ~/ 400) -
        32045;
  }

  /// Converts a Gregorian [DateTime] into [system].
  static ConvertedDate convert(
    DateTime date,
    CalendarSystem system, {
    int hijriOffsetDays = 0,
  }) {
    switch (system) {
      case CalendarSystem.gregorian:
        return ConvertedDate(
          year: date.year,
          month: date.month,
          day: date.day,
          monthName: monthName(date.month),
          shortMonthName: monthName(date.month, abbreviated: true),
        );
      case CalendarSystem.hijri:
        return _toHijri(date, hijriOffsetDays);
      case CalendarSystem.persian:
        return _toPersian(date);
      case CalendarSystem.ethiopian:
        return _toEthiopian(date);
      case CalendarSystem.nepali:
        return _toNepali(date);
    }
  }

  static ConvertedDate _toHijri(DateTime date, int offsetDays) {
    final jdn = toJdn(date) + offsetDays;
    final l = jdn - 1948440 + 10632;
    final n = ((l - 1) ~/ 10631);
    var rem = l - 10631 * n + 354;
    final j = ((10985 - rem) ~/ 5316) * ((50 * rem) ~/ 17719) +
        (rem ~/ 5670) * ((43 * rem) ~/ 15238);
    rem = rem -
        ((30 - j) ~/ 15) * ((17719 * j) ~/ 50) -
        (j ~/ 16) * ((15238 * j) ~/ 43) +
        29;
    final month = (24 * rem) ~/ 709;
    final day = rem - (709 * month) ~/ 24;
    final year = 30 * n + j - 30;
    final safeMonth = month.clamp(1, 12);
    return ConvertedDate(
      year: year,
      month: safeMonth,
      day: day,
      monthName: hijriMonths[safeMonth - 1],
      shortMonthName: hijriMonthsShort[safeMonth - 1],
    );
  }

  static ConvertedDate _toPersian(DateTime date) {
    var gy = date.year;
    final gm = date.month;
    final gd = date.day;
    const gDaysInMonth = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334];
    final gy2 = (gm > 2) ? (gy + 1) : gy;
    var days = 355666 +
        (365 * gy) +
        ((gy2 + 3) ~/ 4) -
        ((gy2 + 99) ~/ 100) +
        ((gy2 + 399) ~/ 400) +
        gd +
        gDaysInMonth[gm - 1];
    var jy = -1595 + (33 * (days ~/ 12053));
    days %= 12053;
    jy += 4 * (days ~/ 1461);
    days %= 1461;
    if (days > 365) {
      jy += (days - 1) ~/ 365;
      days = (days - 1) % 365;
    }
    final int jm;
    final int jd;
    if (days < 186) {
      jm = 1 + (days ~/ 31);
      jd = 1 + (days % 31);
    } else {
      jm = 7 + ((days - 186) ~/ 30);
      jd = 1 + ((days - 186) % 30);
    }
    final safeMonth = jm.clamp(1, 12);
    final name = persianMonths[safeMonth - 1];
    return ConvertedDate(
      year: jy,
      month: safeMonth,
      day: jd,
      monthName: name,
      shortMonthName: name.substring(0, name.length >= 3 ? 3 : name.length),
    );
  }

  static ConvertedDate _toEthiopian(DateTime date) {
    const ethiopianEpoch = 1724221; // Meskerem 1, 1 EC
    final jdn = toJdn(date);
    final r = (jdn - ethiopianEpoch) % 1461;
    final n = (r % 365) + 365 * (r ~/ 1460);
    final year = 4 * ((jdn - ethiopianEpoch) ~/ 1461) +
        (r ~/ 365) -
        (r ~/ 1460) +
        1;
    final month = (n ~/ 30) + 1;
    final day = (n % 30) + 1;
    final safeMonth = month.clamp(1, 13);
    final name = ethiopianMonths[safeMonth - 1];
    return ConvertedDate(
      year: year,
      month: safeMonth,
      day: day,
      monthName: name,
      shortMonthName: name.substring(0, name.length >= 3 ? 3 : name.length),
    );
  }

  static ConvertedDate _toNepali(DateTime date) {
    const anchorJdn = 2458223; // 2075-01-01 BS == 2018-04-14 CE
    var delta = toJdn(date) - anchorJdn;
    if (delta >= 0) {
      for (final entry in _bsMonthDays.entries) {
        final year = entry.key;
        final months = entry.value;
        final yearTotal = months.fold<int>(0, (a, b) => a + b);
        if (delta < yearTotal) {
          for (var m = 0; m < 12; m++) {
            if (delta < months[m]) {
              final name = nepaliMonths[m];
              return ConvertedDate(
                year: year,
                month: m + 1,
                day: delta + 1,
                monthName: name,
                shortMonthName: name.substring(0, 3),
              );
            }
            delta -= months[m];
          }
        }
        delta -= yearTotal;
      }
    }
    // Fallback approximation outside the 2075..2092 BS lookup window.
    final approxDate = date.add(const Duration(days: 56 * 365 + 240));
    final safeMonth = approxDate.month;
    final name = nepaliMonths[safeMonth - 1];
    return ConvertedDate(
      year: date.year + 57,
      month: safeMonth,
      day: approxDate.day,
      monthName: name,
      shortMonthName: name.substring(0, 3),
    );
  }

  /// Formats a sheet header date string according to settings.
  static String formatSheetDate(
    DateTime date, {
    required CalendarSystem calendarSystem,
    int hijriOffsetDays = 0,
    bool abbreviated = false,
    bool includeYear = false,
  }) {
    final c = convert(
      date,
      calendarSystem,
      hijriOffsetDays: hijriOffsetDays,
    );
    final monthStr = abbreviated ? c.shortMonthName : c.monthName;
    if (includeYear) {
      return '${c.day} $monthStr ${c.year}';
    }
    return '${c.day} $monthStr';
  }
}
