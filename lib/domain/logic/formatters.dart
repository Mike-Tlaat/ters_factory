import 'package:intl/intl.dart';

/// Shared number, currency, date, time, and Egyptian work-week formatters.
class AppFormatters {
  const AppFormatters._();

  static final NumberFormat _enDecimal = NumberFormat('#,##0.##', 'en_US');
  static final NumberFormat _enFixed2 = NumberFormat('#,##0.00', 'en_US');
  static final DateFormat _dateOnly = DateFormat('yyyy-MM-dd', 'en_US');
  static final DateFormat _dateTime = DateFormat('yyyy-MM-dd HH:mm:ss', 'en_US');
  static final DateFormat _timeOnly = DateFormat('HH:mm:ss', 'en_US');
  static final DateFormat _timeShort = DateFormat('HH:mm', 'en_US');
  static final DateFormat _monthKey = DateFormat('yyyy-MM', 'en_US');

  static const List<String> _arabicWeekdays = <String>[
    'الإثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];

  static const List<String> _arabicMonths = <String>[
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];

  /// Converts Arabic-Indic (`٠-٩`) & Eastern Arabic (`۰-۹`) digits to ASCII `0-9`.
  static String normalizeDigits(String input) {
    const arabicIndic = '٠١٢٣٤٥٦٧٨٩';
    const easternArabic = '۰۱۲۳۴۵۶۷۸۹';
    final buf = StringBuffer();
    for (final rune in input.runes) {
      final ch = String.fromCharCode(rune);
      final idxA = arabicIndic.indexOf(ch);
      if (idxA >= 0) {
        buf.write(idxA);
        continue;
      }
      final idxE = easternArabic.indexOf(ch);
      if (idxE >= 0) {
        buf.write(idxE);
        continue;
      }
      if (ch == '٫' || ch == ',') {
        // Treat Arabic decimal separator `٫` as `.`; strip thousands commas `,`.
        if (ch == '٫') buf.write('.');
        continue;
      }
      buf.write(ch);
    }
    return buf.toString();
  }

  /// Parses a localized / comma-formatted number safely, returning `null` if empty or invalid.
  static double? parseNumber(String? raw) {
    if (raw == null) return null;
    final cleaned = normalizeDigits(raw).replaceAll(RegExp(r'\s+'), '').trim();
    if (cleaned.isEmpty) return null;
    return double.tryParse(cleaned);
  }

  /// Parses a localized integer safely, returning `null` if empty or invalid.
  static int? parseInt(String? raw) {
    if (raw == null) return null;
    final cleaned = normalizeDigits(raw).replaceAll(RegExp(r'\s+'), '').trim();
    if (cleaned.isEmpty) return null;
    return int.tryParse(cleaned);
  }

  /// Formats a numeric value using PHP `format_number()` semantics:
  /// up to [decimals] fractional digits, stripping trailing zeros and `-0`.
  static String formatNumber(num? value, {int decimals = 2}) {
    if (value == null || value.isNaN || value.isInfinite) return '0';
    final double rounded = _roundTo(value.toDouble(), decimals);
    final double normalized = rounded == 0 ? 0.0 : rounded;
    if (decimals == 2) {
      return _enDecimal.format(normalized);
    }
    final pattern = decimals <= 0 ? '#,##0' : '#,##0.${'#' * decimals}';
    return NumberFormat(pattern, 'en_US').format(normalized);
  }

  /// Formats a numeric value always showing two decimal places.
  static String formatFixed2(num? value) {
    if (value == null || value.isNaN || value.isInfinite) return '0.00';
    final double normalized = value == 0 ? 0.0 : value.toDouble();
    return _enFixed2.format(normalized);
  }

  /// Formats a monetary amount with currency suffix (default Egyptian Pound).
  static String formatCurrency(num? value, {String suffix = 'ج.م'}) {
    return '${formatNumber(value)} $suffix';
  }

  /// Rounds a double to [decimals] decimal places.
  static double _roundTo(double value, int decimals) {
    if (decimals <= 0) return value.roundToDouble();
    num factor = 1;
    for (int i = 0; i < decimals; i++) {
      factor *= 10;
    }
    return (value * factor).roundToDouble() / factor;
  }

  /// Formats a date as `yyyy-MM-dd` (English digits for DB compatibility).
  static String formatDate(DateTime date) => _dateOnly.format(date);

  /// Formats a datetime as `yyyy-MM-dd HH:mm:ss`.
  static String formatDateTime(DateTime date) => _dateTime.format(date);

  /// Formats time as `HH:mm:ss`.
  static String formatTime(DateTime date) => _timeOnly.format(date);

  /// Formats time as `HH:mm`.
  static String formatTimeShort(DateTime date) => _timeShort.format(date);

  /// Formats a year-month key as `yyyy-MM`.
  static String formatMonthKey(DateTime date) => _monthKey.format(date);

  /// Formats a full Arabic date string such as `الأربعاء، 25 نوفمبر 2026`.
  static String formatArabicFullDate(DateTime date) {
    final dayName = _arabicWeekdays[date.weekday - 1];
    final monthName = _arabicMonths[date.month - 1];
    return '$dayName، ${date.day} $monthName ${date.year}';
  }

  /// Formats a 12-hour Arabic time label such as `08:30 ص` or `05:15 م`.
  static String formatTime12hArabic(DateTime? dateTime) {
    if (dateTime == null) return '-';
    final int hour24 = dateTime.hour;
    final String period = hour24 >= 12 ? 'م' : 'ص';
    int hour12 = hour24 % 12;
    if (hour12 == 0) hour12 = 12;
    final String h = hour12.toString().padLeft(2, '0');
    final String m = dateTime.minute.toString().padLeft(2, '0');
    return '$h:$m $period';
  }

  /// Parses flexible date/datetime/time strings (`yyyy-MM-dd`, ISO8601, `HH:mm[:ss]`).
  static DateTime? parseFlexibleDateTime(String? raw, {DateTime? fallbackDate}) {
    if (raw == null) return null;
    final s = raw.trim();
    if (s.isEmpty) return null;

    // Handle pure time strings such as HH:mm or HH:mm:ss.
    final timeMatch = RegExp(r'^(\d{1,2}):(\d{2})(?::(\d{2}))?$').firstMatch(s);
    if (timeMatch != null) {
      final base = fallbackDate ?? DateTime.now();
      return DateTime(
        base.year,
        base.month,
        base.day,
        int.parse(timeMatch.group(1)!),
        int.parse(timeMatch.group(2)!),
        int.parse(timeMatch.group(3) ?? '0'),
      );
    }

    final normalized = s.replaceFirst('T', ' ');
    final direct = DateTime.tryParse(normalized);
    if (direct != null) return direct;

    // Handle dd/MM/yyyy or yyyy/MM/dd inputs.
    final slashParts = normalized.split(RegExp(r'[/\-]'));
    if (slashParts.length == 3 && slashParts[0].length <= 2) {
      final d = int.tryParse(slashParts[0]);
      final m = int.tryParse(slashParts[1]);
      final y = int.tryParse(slashParts[2]);
      if (d != null && m != null && y != null) {
        return DateTime(y, m, d);
      }
    }
    return null;
  }

  /// Computes the Saturday-to-today Egyptian factory week boundaries matching `home.php`.
  static ({DateTime start, DateTime end}) currentWorkWeekRange(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final int daysSinceSaturday = (today.weekday + 1) % 7;
    final start = today.subtract(Duration(days: daysSinceSaturday));
    final end = DateTime(today.year, today.month, today.day, 23, 59, 59);
    return (start: start, end: end);
  }

  /// Computes start/end timestamps for the start/end of a single day.
  static ({DateTime start, DateTime end}) dayBounds(DateTime date) {
    return (
      start: DateTime(date.year, date.month, date.day, 0, 0, 0),
      end: DateTime(date.year, date.month, date.day, 23, 59, 59),
    );
  }

  /// Computes start/end timestamps for the month containing [date].
  static ({DateTime start, DateTime end}) monthBounds(DateTime date) {
    final start = DateTime(date.year, date.month, 1, 0, 0, 0);
    final lastDay = DateTime(date.year, date.month + 1, 0);
    final end = DateTime(lastDay.year, lastDay.month, lastDay.day, 23, 59, 59);
    return (start: start, end: end);
  }

  /// Computes the month bounds for a `yyyy-MM` string.
  static ({DateTime start, DateTime end}) monthKeyBounds(String monthKey) {
    final parts = monthKey.split('-');
    if (parts.length == 2) {
      final y = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      if (y != null && m != null && m >= 1 && m <= 12) {
        return monthBounds(DateTime(y, m, 1));
      }
    }
    return monthBounds(DateTime.now());
  }
}
