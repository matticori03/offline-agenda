import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import '../../../core/models/holiday.dart';

/// Single computed or fetched holiday date + name.
class ComputedHoliday {
  const ComputedHoliday({
    required this.date,
    required this.name,
  });

  final DateTime date;
  final String name;
}

/// Offline + optional online catalog of public holidays by country.
class HolidayCatalog {
  const HolidayCatalog._();

  static const List<HolidayCountry> builtInCountries = [
    HolidayCountry(code: 'IT', nameIt: 'Italia', flag: '🇮🇹'),
    HolidayCountry(code: 'SM', nameIt: 'San Marino', flag: '🇸🇲'),
    HolidayCountry(code: 'VA', nameIt: 'Città del Vaticano', flag: '🇻🇦'),
    HolidayCountry(code: 'CH', nameIt: 'Svizzera', flag: '🇨🇭'),
    HolidayCountry(code: 'FR', nameIt: 'Francia', flag: '🇫🇷'),
    HolidayCountry(code: 'DE', nameIt: 'Germania', flag: '🇩🇪'),
    HolidayCountry(code: 'ES', nameIt: 'Spagna', flag: '🇪🇸'),
    HolidayCountry(code: 'AT', nameIt: 'Austria', flag: '🇦🇹'),
    HolidayCountry(code: 'GB', nameIt: 'Regno Unito', flag: '🇬🇧'),
    HolidayCountry(code: 'US', nameIt: 'Stati Uniti', flag: '🇺🇸'),
    HolidayCountry(code: 'PT', nameIt: 'Portogallo', flag: '🇵🇹'),
    HolidayCountry(code: 'BR', nameIt: 'Brasile', flag: '🇧🇷'),
  ];

  /// Gauss/Meeus Gregorian Easter Sunday calculation.
  static DateTime easterSunday(int year) {
    final a = year % 19;
    final b = year ~/ 100;
    final c = year % 100;
    final d = b ~/ 4;
    final e = b % 4;
    final f = (b + 8) ~/ 25;
    final g = (b - f + 1) ~/ 3;
    final h = (19 * a + b - d - g + 15) % 30;
    final i = c ~/ 4;
    final k = c % 4;
    final l = (32 + 2 * e + 2 * i - h - k) % 7;
    final m = (a + 11 * h + 22 * l) ~/ 451;
    final month = (h + l - 7 * m + 114) ~/ 31;
    final day = ((h + l - 7 * m + 114) % 31) + 1;
    return DateTime(year, month, day);
  }

  static DateTime _nthWeekdayOfMonth(
    int year,
    int month,
    int weekday,
    int nth,
  ) {
    var d = DateTime(year, month, 1);
    while (d.weekday != weekday) {
      d = d.add(const Duration(days: 1));
    }
    return d.add(Duration(days: (nth - 1) * 7));
  }

  static DateTime _lastWeekdayOfMonth(int year, int month, int weekday) {
    var d = DateTime(year, month + 1, 0);
    while (d.weekday != weekday) {
      d = d.subtract(const Duration(days: 1));
    }
    return d;
  }

  /// Offline holiday rules for supported countries (returns sorted list).
  static List<ComputedHoliday> holidaysForYear(String countryCode, int year) {
    final code = countryCode.trim().toUpperCase();
    final easter = easterSunday(year);
    final easterMonday = easter.add(const Duration(days: 1));
    final goodFriday = easter.subtract(const Duration(days: 2));
    final ascension = easter.add(const Duration(days: 39));
    final whitMonday = easter.add(const Duration(days: 50));
    final corpusChristi = easter.add(const Duration(days: 60));

    final list = <ComputedHoliday>[];
    switch (code) {
      case 'IT':
        list.addAll([
          ComputedHoliday(date: DateTime(year, 1, 1), name: 'Capodanno'),
          ComputedHoliday(date: DateTime(year, 1, 6), name: 'Epifania'),
          ComputedHoliday(date: easter, name: 'Pasqua'),
          ComputedHoliday(
            date: easterMonday,
            name: "Lunedì dell'Angelo (Pasquetta)",
          ),
          ComputedHoliday(
            date: DateTime(year, 4, 25),
            name: 'Festa della Liberazione',
          ),
          ComputedHoliday(
            date: DateTime(year, 5, 1),
            name: 'Festa dei Lavoratori',
          ),
          ComputedHoliday(
            date: DateTime(year, 6, 2),
            name: 'Festa della Repubblica',
          ),
          ComputedHoliday(
            date: DateTime(year, 8, 15),
            name: 'Assunzione di Maria (Ferragosto)',
          ),
          ComputedHoliday(date: DateTime(year, 11, 1), name: 'Tutti i Santi'),
          ComputedHoliday(
            date: DateTime(year, 12, 8),
            name: 'Immacolata Concezione',
          ),
          ComputedHoliday(date: DateTime(year, 12, 25), name: 'Natale'),
          ComputedHoliday(date: DateTime(year, 12, 26), name: 'Santo Stefano'),
        ]);
      case 'SM':
        list.addAll([
          ComputedHoliday(date: DateTime(year, 1, 1), name: 'Capodanno'),
          ComputedHoliday(date: DateTime(year, 1, 6), name: 'Epifania'),
          ComputedHoliday(
            date: DateTime(year, 2, 5),
            name: 'Festa di Sant’Agata',
          ),
          ComputedHoliday(
            date: DateTime(year, 3, 25),
            name: 'Anniversario dell’Arengo',
          ),
          ComputedHoliday(date: easter, name: 'Pasqua'),
          ComputedHoliday(date: easterMonday, name: "Lunedì dell'Angelo"),
          ComputedHoliday(
            date: DateTime(year, 5, 1),
            name: 'Festa dei Lavoratori',
          ),
          ComputedHoliday(date: corpusChristi, name: 'Corpus Domini'),
          ComputedHoliday(
            date: DateTime(year, 7, 28),
            name: 'Caduta del Fascismo',
          ),
          ComputedHoliday(date: DateTime(year, 8, 15), name: 'Ferragosto'),
          ComputedHoliday(
            date: DateTime(year, 9, 3),
            name: 'Festa di San Marino e della Repubblica',
          ),
          ComputedHoliday(date: DateTime(year, 11, 1), name: 'Tutti i Santi'),
          ComputedHoliday(
            date: DateTime(year, 11, 2),
            name: 'Commemorazione dei Defunti',
          ),
          ComputedHoliday(
            date: DateTime(year, 12, 8),
            name: 'Immacolata Concezione',
          ),
          ComputedHoliday(date: DateTime(year, 12, 25), name: 'Natale'),
          ComputedHoliday(date: DateTime(year, 12, 26), name: 'Santo Stefano'),
        ]);
      case 'VA':
        list.addAll([
          ComputedHoliday(date: DateTime(year, 1, 1), name: 'Maria SS. Madre di Dio'),
          ComputedHoliday(date: DateTime(year, 1, 6), name: 'Epifania'),
          ComputedHoliday(
            date: DateTime(year, 2, 11),
            name: 'Anniversario dei Patti Lateranensi',
          ),
          ComputedHoliday(date: DateTime(year, 3, 19), name: 'San Giuseppe'),
          ComputedHoliday(date: easter, name: 'Pasqua'),
          ComputedHoliday(date: easterMonday, name: "Lunedì dell'Angelo"),
          ComputedHoliday(
            date: DateTime(year, 5, 1),
            name: 'San Giuseppe Lavoratore',
          ),
          ComputedHoliday(date: DateTime(year, 6, 29), name: 'Santi Pietro e Paolo'),
          ComputedHoliday(date: DateTime(year, 8, 15), name: 'Assunzione di Maria'),
          ComputedHoliday(date: DateTime(year, 11, 1), name: 'Tutti i Santi'),
          ComputedHoliday(
            date: DateTime(year, 12, 8),
            name: 'Immacolata Concezione',
          ),
          ComputedHoliday(date: DateTime(year, 12, 25), name: 'Natale'),
          ComputedHoliday(date: DateTime(year, 12, 26), name: 'Santo Stefano'),
        ]);
      case 'CH':
        list.addAll([
          ComputedHoliday(date: DateTime(year, 1, 1), name: 'Capodanno'),
          ComputedHoliday(date: goodFriday, name: 'Venerdì Santo'),
          ComputedHoliday(date: easterMonday, name: 'Lunedì di Pasqua'),
          ComputedHoliday(date: ascension, name: 'Ascensione'),
          ComputedHoliday(date: whitMonday, name: 'Lunedì di Pentecoste'),
          ComputedHoliday(date: DateTime(year, 8, 1), name: 'Festa Nazionale Svizzera'),
          ComputedHoliday(date: DateTime(year, 12, 25), name: 'Natale'),
          ComputedHoliday(date: DateTime(year, 12, 26), name: 'Santo Stefano'),
        ]);
      case 'FR':
        list.addAll([
          ComputedHoliday(date: DateTime(year, 1, 1), name: 'Capodanno'),
          ComputedHoliday(date: easterMonday, name: 'Lunedì di Pasqua'),
          ComputedHoliday(date: DateTime(year, 5, 1), name: 'Festa dei Lavoratori'),
          ComputedHoliday(date: DateTime(year, 5, 8), name: 'Festa della Vittoria 1945'),
          ComputedHoliday(date: ascension, name: 'Ascensione'),
          ComputedHoliday(date: whitMonday, name: 'Lunedì di Pentecoste'),
          ComputedHoliday(date: DateTime(year, 7, 14), name: 'Presa della Bastiglia'),
          ComputedHoliday(date: DateTime(year, 8, 15), name: 'Assunzione'),
          ComputedHoliday(date: DateTime(year, 11, 1), name: 'Ognissanti'),
          ComputedHoliday(date: DateTime(year, 11, 11), name: 'Armistizio 1918'),
          ComputedHoliday(date: DateTime(year, 12, 25), name: 'Natale'),
        ]);
      case 'DE':
        list.addAll([
          ComputedHoliday(date: DateTime(year, 1, 1), name: 'Capodanno'),
          ComputedHoliday(date: goodFriday, name: 'Venerdì Santo'),
          ComputedHoliday(date: easterMonday, name: 'Lunedì di Pasqua'),
          ComputedHoliday(date: DateTime(year, 5, 1), name: 'Festa dei Lavoratori'),
          ComputedHoliday(date: ascension, name: 'Ascensione'),
          ComputedHoliday(date: whitMonday, name: 'Lunedì di Pentecoste'),
          ComputedHoliday(date: DateTime(year, 10, 3), name: 'Giorno dell’Unità Tedesca'),
          ComputedHoliday(date: DateTime(year, 12, 25), name: 'Natale'),
          ComputedHoliday(date: DateTime(year, 12, 26), name: 'Santo Stefano'),
        ]);
      case 'ES':
        list.addAll([
          ComputedHoliday(date: DateTime(year, 1, 1), name: 'Capodanno'),
          ComputedHoliday(date: DateTime(year, 1, 6), name: 'Epifania'),
          ComputedHoliday(date: goodFriday, name: 'Venerdì Santo'),
          ComputedHoliday(date: DateTime(year, 5, 1), name: 'Festa dei Lavoratori'),
          ComputedHoliday(date: DateTime(year, 8, 15), name: 'Assunzione'),
          ComputedHoliday(date: DateTime(year, 10, 12), name: 'Festa Nazionale di Spagna'),
          ComputedHoliday(date: DateTime(year, 11, 1), name: 'Tutti i Santi'),
          ComputedHoliday(date: DateTime(year, 12, 6), name: 'Giorno della Costituzione'),
          ComputedHoliday(date: DateTime(year, 12, 8), name: 'Immacolata Concezione'),
          ComputedHoliday(date: DateTime(year, 12, 25), name: 'Natale'),
        ]);
      case 'AT':
        list.addAll([
          ComputedHoliday(date: DateTime(year, 1, 1), name: 'Capodanno'),
          ComputedHoliday(date: DateTime(year, 1, 6), name: 'Epifania'),
          ComputedHoliday(date: easterMonday, name: 'Lunedì di Pasqua'),
          ComputedHoliday(date: DateTime(year, 5, 1), name: 'Festa di Stato'),
          ComputedHoliday(date: ascension, name: 'Ascensione'),
          ComputedHoliday(date: whitMonday, name: 'Lunedì di Pentecoste'),
          ComputedHoliday(date: corpusChristi, name: 'Corpus Domini'),
          ComputedHoliday(date: DateTime(year, 8, 15), name: 'Assunzione'),
          ComputedHoliday(date: DateTime(year, 10, 26), name: 'Festa Nazionale Austriaca'),
          ComputedHoliday(date: DateTime(year, 11, 1), name: 'Tutti i Santi'),
          ComputedHoliday(date: DateTime(year, 12, 8), name: 'Immacolata Concezione'),
          ComputedHoliday(date: DateTime(year, 12, 25), name: 'Natale'),
          ComputedHoliday(date: DateTime(year, 12, 26), name: 'Santo Stefano'),
        ]);
      case 'GB':
        list.addAll([
          ComputedHoliday(date: DateTime(year, 1, 1), name: 'New Year\'s Day'),
          ComputedHoliday(date: goodFriday, name: 'Good Friday'),
          ComputedHoliday(date: easterMonday, name: 'Easter Monday'),
          ComputedHoliday(
            date: _nthWeekdayOfMonth(year, 5, DateTime.monday, 1),
            name: 'Early May Bank Holiday',
          ),
          ComputedHoliday(
            date: _lastWeekdayOfMonth(year, 5, DateTime.monday),
            name: 'Spring Bank Holiday',
          ),
          ComputedHoliday(
            date: _lastWeekdayOfMonth(year, 8, DateTime.monday),
            name: 'Summer Bank Holiday',
          ),
          ComputedHoliday(date: DateTime(year, 12, 25), name: 'Christmas Day'),
          ComputedHoliday(date: DateTime(year, 12, 26), name: 'Boxing Day'),
        ]);
      case 'US':
        list.addAll([
          ComputedHoliday(date: DateTime(year, 1, 1), name: 'New Year\'s Day'),
          ComputedHoliday(
            date: _nthWeekdayOfMonth(year, 1, DateTime.monday, 3),
            name: 'Martin Luther King Jr. Day',
          ),
          ComputedHoliday(
            date: _nthWeekdayOfMonth(year, 2, DateTime.monday, 3),
            name: 'Presidents\' Day',
          ),
          ComputedHoliday(
            date: _lastWeekdayOfMonth(year, 5, DateTime.monday),
            name: 'Memorial Day',
          ),
          ComputedHoliday(date: DateTime(year, 6, 19), name: 'Juneteenth'),
          ComputedHoliday(date: DateTime(year, 7, 4), name: 'Independence Day'),
          ComputedHoliday(
            date: _nthWeekdayOfMonth(year, 9, DateTime.monday, 1),
            name: 'Labor Day',
          ),
          ComputedHoliday(
            date: _nthWeekdayOfMonth(year, 10, DateTime.monday, 2),
            name: 'Columbus Day',
          ),
          ComputedHoliday(date: DateTime(year, 11, 11), name: 'Veterans Day'),
          ComputedHoliday(
            date: _nthWeekdayOfMonth(year, 11, DateTime.thursday, 4),
            name: 'Thanksgiving Day',
          ),
          ComputedHoliday(date: DateTime(year, 12, 25), name: 'Christmas Day'),
        ]);
      case 'PT':
        list.addAll([
          ComputedHoliday(date: DateTime(year, 1, 1), name: 'Capodanno'),
          ComputedHoliday(date: goodFriday, name: 'Venerdì Santo'),
          ComputedHoliday(date: easter, name: 'Pasqua'),
          ComputedHoliday(date: DateTime(year, 4, 25), name: 'Giorno della Libertà'),
          ComputedHoliday(date: DateTime(year, 5, 1), name: 'Festa dei Lavoratori'),
          ComputedHoliday(date: corpusChristi, name: 'Corpus Domini'),
          ComputedHoliday(date: DateTime(year, 6, 10), name: 'Giorno del Portogallo'),
          ComputedHoliday(date: DateTime(year, 8, 15), name: 'Assunzione'),
          ComputedHoliday(date: DateTime(year, 10, 5), name: 'Impianto della Repubblica'),
          ComputedHoliday(date: DateTime(year, 11, 1), name: 'Ognissanti'),
          ComputedHoliday(date: DateTime(year, 12, 1), name: 'Restaurazione dell\'Indipendenza'),
          ComputedHoliday(date: DateTime(year, 12, 8), name: 'Immacolata Concezione'),
          ComputedHoliday(date: DateTime(year, 12, 25), name: 'Natale'),
        ]);
      case 'BR':
        list.addAll([
          ComputedHoliday(date: DateTime(year, 1, 1), name: 'Confraternização Universal'),
          ComputedHoliday(date: goodFriday, name: 'Sexta-feira Santa'),
          ComputedHoliday(date: DateTime(year, 4, 21), name: 'Tiradentes'),
          ComputedHoliday(date: DateTime(year, 5, 1), name: 'Dia do Trabalhador'),
          ComputedHoliday(date: DateTime(year, 9, 7), name: 'Independência do Brasil'),
          ComputedHoliday(date: DateTime(year, 10, 12), name: 'Nossa Senhora Aparecida'),
          ComputedHoliday(date: DateTime(year, 11, 2), name: 'Finados'),
          ComputedHoliday(date: DateTime(year, 11, 15), name: 'Proclamação da República'),
          ComputedHoliday(date: DateTime(year, 12, 25), name: 'Natal'),
        ]);
    }
    list.sort((a, b) => a.date.compareTo(b.date));
    return list;
  }

  /// Fetches holidays from Nager.Date public API if available, with offline fallback.
  static Future<List<ComputedHoliday>> resolveHolidays({
    required String countryCode,
    required int year,
    bool preferOnline = false,
  }) async {
    final code = countryCode.trim().toUpperCase();
    final offline = holidaysForYear(code, year);
    if (!preferOnline && offline.isNotEmpty) return offline;

    final fetched = await fetchOnlineHolidays(code, year);
    if (fetched.isNotEmpty) return fetched;
    return offline;
  }

  /// Queries `https://date.nager.at/api/v3/PublicHolidays/{year}/{countryCode}`.
  static Future<List<ComputedHoliday>> fetchOnlineHolidays(
    String countryCode,
    int year,
  ) async {
    final code = countryCode.trim().toUpperCase();
    if (code.length != 2) return const [];
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final uri = Uri.parse(
        'https://date.nager.at/api/v3/PublicHolidays/$year/$code',
      );
      final req = await client.getUrl(uri);
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final res = await req.close().timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return const [];
      final raw = await res.transform(utf8.decoder).join();
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final out = <ComputedHoliday>[];
      for (final item in decoded) {
        if (item is! Map) continue;
        final dateStr = item['date'] as String?;
        final localName = (item['localName'] as String?) ??
            (item['name'] as String?) ??
            '';
        if (dateStr == null || localName.trim().isEmpty) continue;
        final parsed = DateTime.tryParse(dateStr);
        if (parsed == null) continue;
        out.add(ComputedHoliday(date: parsed, name: localName.trim()));
      }
      out.sort((a, b) => a.date.compareTo(b.date));
      return out;
    } catch (_) {
      return const [];
    } finally {
      client.close(force: true);
    }
  }
}

/// WCAG contrast ratio helper for holiday header & text readability warnings.
class HolidayContrastUtils {
  const HolidayContrastUtils._();

  static double _linearize(double c) =>
      c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

  static double relativeLuminance(Color color) {
    final r = _linearize(color.r);
    final g = _linearize(color.g);
    final b = _linearize(color.b);
    return 0.2126 * r + 0.7152 * g + 0.0722 * b;
  }

  static double contrastRatio(Color a, Color b) {
    final l1 = relativeLuminance(a);
    final l2 = relativeLuminance(b);
    final lighter = math.max(l1, l2);
    final darker = math.min(l1, l2);
    return (lighter + 0.05) / (darker + 0.05);
  }

  /// Blends foreground [fg] over opaque [bg] using alpha composition.
  static Color compositeOver(Color fg, Color bg) {
    final a = fg.a;
    return Color.from(
      alpha: 1.0,
      red: fg.r * a + bg.r * (1.0 - a),
      green: fg.g * a + bg.g * (1.0 - a),
      blue: fg.b * a + bg.b * (1.0 - a),
    );
  }

  static bool hasLowHeaderContrast({
    required Color headerBg,
    required Color headerText,
  }) =>
      contrastRatio(headerText, headerBg) < 3.0;

  static bool hasLowTextContrast({
    required Color textColor,
    required Color sheetBg,
  }) =>
      contrastRatio(textColor, sheetBg) < 4.5;
}
