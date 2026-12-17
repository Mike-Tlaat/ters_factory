import 'dart:math' as math;

/// Result of calculating attendance overtime and lateness hours for one day.
class AttendanceCalculationResult {
  const AttendanceCalculationResult({
    required this.checkIn,
    required this.checkOut,
    required this.overtimeHours,
    required this.lateHours,
    required this.workedHours,
    required this.missingCheckout,
  });

  final DateTime checkIn;
  final DateTime checkOut;
  final double overtimeHours;
  final double lateHours;
  final double workedHours;
  final bool missingCheckout;
}

/// Exact port of PHP `calculateAttendanceHours`, deduction request math, and fixed cycle resolution.
class AttendanceCalculator {
  const AttendanceCalculator._();

  static double _round2(double value) => (value * 100).roundToDouble() / 100;

  /// Calculates `overtimeHours` and `lateHours` from check-in/out and employee rules.
  ///
  /// [employeeType] is `'regular'` or `'production'`.
  /// [requiredCheckInTime] is an optional `'HH:mm'` or `'HH:mm:ss'` threshold.
  static AttendanceCalculationResult calculateAttendanceHours({
    required DateTime checkIn,
    DateTime? checkOut,
    required double workingHours,
    required String employeeType,
    String? requiredCheckInTime,
  }) {
    final double w = math.max(0.1, workingHours);

    // Handle missing checkout or checkout within 60 seconds of check-in.
    if (checkOut == null || checkOut.difference(checkIn).inSeconds <= 60) {
      return AttendanceCalculationResult(
        checkIn: checkIn,
        checkOut: checkIn,
        overtimeHours: 0,
        lateHours: _round2(w),
        workedHours: 0,
        missingCheckout: true,
      );
    }

    final int workedSeconds = math.max(0, checkOut.difference(checkIn).inSeconds);
    final double workedHours = workedSeconds / 3600.0;
    final DateTime? reqCheckIn = _combineDateAndTime(checkIn, requiredCheckInTime);
    final Duration workingDuration = Duration(seconds: (w * 3600).round());

    double overtimeHours = 0;
    double lateHours = 0;

    if (employeeType == 'production') {
      // Production workers do not accrue overtime hours.
      overtimeHours = 0;
      if (reqCheckIn != null) {
        final double delayHours;
        final DateTime targetEnd;
        if (checkIn.isBefore(reqCheckIn)) {
          delayHours = 0;
          targetEnd = checkIn.add(workingDuration);
        } else {
          delayHours = checkIn.difference(reqCheckIn).inSeconds / 3600.0;
          targetEnd = reqCheckIn.add(workingDuration);
        }

        if (!checkOut.isAfter(targetEnd)) {
          final double earlyLeaveHours = targetEnd.difference(checkOut).inSeconds / 3600.0;
          lateHours = delayHours + earlyLeaveHours;
        } else {
          final double extraAtEndHours = checkOut.difference(targetEnd).inSeconds / 3600.0;
          lateHours = math.max(0, delayHours - extraAtEndHours);
        }
        lateHours = math.min(w, lateHours);
      } else {
        lateHours = math.max(0, w - workedHours);
      }
    } else {
      // Regular employees use double-penalty lateness on arrival delay when threshold is set.
      if (reqCheckIn != null) {
        final double delayHours;
        final DateTime targetEnd;
        if (checkIn.isBefore(reqCheckIn)) {
          delayHours = 0;
          targetEnd = checkIn.add(workingDuration);
        } else {
          delayHours = checkIn.difference(reqCheckIn).inSeconds / 3600.0;
          targetEnd = reqCheckIn.add(workingDuration);
        }

        if (!checkOut.isAfter(targetEnd)) {
          final double earlyLeaveHours = targetEnd.difference(checkOut).inSeconds / 3600.0;
          lateHours = (2 * delayHours) + earlyLeaveHours;
          overtimeHours = 0;
        } else {
          final double extraAtEndHours = checkOut.difference(targetEnd).inSeconds / 3600.0;
          final double compensated = math.min(extraAtEndHours, delayHours);
          lateHours = (2 * delayHours) - compensated;
          overtimeHours = math.max(0, extraAtEndHours - delayHours);
        }
      } else {
        if (workedHours < w) {
          lateHours = w - workedHours;
          overtimeHours = 0;
        } else {
          lateHours = 0;
          overtimeHours = workedHours - w;
        }
      }
    }

    return AttendanceCalculationResult(
      checkIn: checkIn,
      checkOut: checkOut,
      overtimeHours: _round2(math.max(0, overtimeHours)),
      lateHours: _round2(math.max(0, lateHours)),
      workedHours: _round2(workedHours),
      missingCheckout: false,
    );
  }

  /// Calculates deducted hours between [fromTime] and [toTime] (HH:mm[:ss]),
  /// wrapping to the next day if `toTime <= fromTime`.
  static double calculateDeductionHours({
    required String dateStr,
    required String fromTime,
    required String toTime,
  }) {
    final DateTime? date = DateTime.tryParse(dateStr);
    if (date == null) return 0;
    final DateTime? fromDt = _combineDateAndTime(date, fromTime);
    DateTime? toDt = _combineDateAndTime(date, toTime);
    if (fromDt == null || toDt == null) return 0;
    if (!toDt.isAfter(fromDt)) {
      toDt = toDt.add(const Duration(days: 1));
    }
    return _round2(toDt.difference(fromDt).inSeconds / 3600.0);
  }

  /// Checks whether two time intervals on the same day overlap.
  static bool intervalsOverlap({
    required DateTime baseDate,
    required String fromA,
    required String toA,
    required String fromB,
    required String toB,
  }) {
    final startA = _combineDateAndTime(baseDate, fromA);
    var endA = _combineDateAndTime(baseDate, toA);
    final startB = _combineDateAndTime(baseDate, fromB);
    var endB = _combineDateAndTime(baseDate, toB);
    if (startA == null || endA == null || startB == null || endB == null) return false;
    if (!endA.isAfter(startA)) endA = endA.add(const Duration(days: 1));
    if (!endB.isAfter(startB)) endB = endB.add(const Duration(days: 1));
    return startA.isBefore(endB) && startB.isBefore(endA);
  }

  /// Resolves the fixed-salary cycle number (1..4) for a transaction date.
  static int cycleNoForDate(DateTime date, String payoutType) {
    switch (payoutType) {
      case 'week':
        return ((date.day / 7.0).ceil()).clamp(1, 4);
      case 'custom':
        return date.day <= 15 ? 1 : 2;
      case 'month':
      default:
        return 1;
    }
  }

  /// Returns how many salary cycles exist per month for a given `payoutType`.
  static int cyclesPerMonth(String payoutType) {
    switch (payoutType) {
      case 'week':
        return 4;
      case 'custom':
        return 2;
      case 'month':
      default:
        return 1;
    }
  }

  static DateTime? _combineDateAndTime(DateTime date, String? timeStr) {
    if (timeStr == null) return null;
    final clean = timeStr.trim();
    if (clean.isEmpty) return null;
    final match = RegExp(r'^(\d{1,2}):(\d{2})(?::(\d{2}))?$').firstMatch(clean);
    if (match == null) return null;
    final h = int.tryParse(match.group(1)!);
    final m = int.tryParse(match.group(2)!);
    final s = int.tryParse(match.group(3) ?? '0');
    if (h == null || m == null || s == null) return null;
    return DateTime(date.year, date.month, date.day, h, m, s);
  }
}
