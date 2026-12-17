import 'package:flutter_test/flutter_test.dart';

import 'package:clothing_factory/domain/logic/arabic_normalizer.dart';
import 'package:clothing_factory/domain/logic/attendance_calculator.dart';
import 'package:clothing_factory/domain/logic/factory_ledger_calculator.dart';
import 'package:clothing_factory/domain/logic/formatters.dart';
import 'package:clothing_factory/domain/logic/invoice_calculator.dart';
import 'package:clothing_factory/domain/logic/payroll_calculator.dart';

void main() {
  group('ArabicNormalizer & AppFormatters', () {
    test('normalizes Arabic alef variants, teh marbuta, and diacritics', () {
      expect(
        ArabicNormalizer.normalize('أَحْمَدُ المِصْرِيَّة'),
        'احمد المصريه',
      );
      expect(ArabicNormalizer.firstWord('  بنطلون   جبردين أطفال  '), 'بنطلون');
      expect(
        ArabicNormalizer.parseNotesLines('- سطر أول\n• سطر ثاني\n\n* سطر ثالث'),
        ['سطر أول', 'سطر ثاني', 'سطر ثالث'],
      );
    });

    test('formats numbers matching PHP format_number semantics', () {
      expect(AppFormatters.formatNumber(1500.00), '1,500');
      expect(AppFormatters.formatNumber(1500.50), '1,500.5');
      expect(AppFormatters.formatNumber(-0.0), '0');
    });

    test('parses comma-formatted and Arabic-Indic numbers safely', () {
      expect(AppFormatters.parseNumber('1,500.75'), 1500.75);
      expect(AppFormatters.parseNumber('١٢٣٤٫٥'), 1234.5);
      expect(AppFormatters.parseNumber(''), isNull);
      expect(AppFormatters.parseInt('٢٥٠'), 250);
    });

    test('computes Saturday-start Egyptian work week correctly', () {
      // 2026-11-25 is Wednesday -> 4 days since Saturday 2026-11-21
      final range = AppFormatters.currentWorkWeekRange(DateTime(2026, 11, 25));
      expect(AppFormatters.formatDate(range.start), '2026-11-21');
      expect(AppFormatters.formatDate(range.end), '2026-11-25');
    });
  });

  group('AttendanceCalculator', () {
    test('marks full working hours as late when checkout is missing', () {
      final res = AttendanceCalculator.calculateAttendanceHours(
        checkIn: DateTime(2026, 11, 10, 8, 0),
        checkOut: null,
        workingHours: 8,
        employeeType: 'regular',
      );
      expect(res.missingCheckout, isTrue);
      expect(res.overtimeHours, 0);
      expect(res.lateHours, 8);
    });

    test('applies double-penalty lateness for regular employee arrival delay', () {
      final res = AttendanceCalculator.calculateAttendanceHours(
        checkIn: DateTime(2026, 11, 10, 9, 0), // 1h late vs 08:00
        checkOut: DateTime(2026, 11, 10, 16, 0), // target end 16:00
        workingHours: 8,
        employeeType: 'regular',
        requiredCheckInTime: '08:00:00',
      );
      expect(res.lateHours, 2.0);
      expect(res.overtimeHours, 0.0);
    });

    test('production worker receives zero overtime even when staying late', () {
      final res = AttendanceCalculator.calculateAttendanceHours(
        checkIn: DateTime(2026, 11, 10, 8, 0),
        checkOut: DateTime(2026, 11, 10, 18, 0),
        workingHours: 8,
        employeeType: 'production',
        requiredCheckInTime: '08:00:00',
      );
      expect(res.overtimeHours, 0);
      expect(res.lateHours, 0);
    });

    test('wraps overnight deduction request intervals properly', () {
      final hrs = AttendanceCalculator.calculateDeductionHours(
        dateStr: '2026-11-10',
        fromTime: '22:00',
        toTime: '01:00',
      );
      expect(hrs, 3.0);
    });
  });

  group('PayrollCalculator', () {
    test('calculates regular payroll excluding vs including transport', () {
      final pay = PayrollCalculator.calculateRegularPayroll(
        employeeId: 'E0001',
        employeeType: 'regular',
        dailySalary: 200,
        workingHours: 8,
        overtimeHourlyRate: 37.5,
        transportAmount: 25,
        attendanceDays: 10,
        paidLeaveDays: 1,
        totalOvertimeHours: 4,
        totalLateHours: 2,
        totalDeductionRequestHours: 2,
        bonuses: 100,
        manualDeductions: 50,
      );
      // Basic=2000, OT=150, Bonuses=100, Manual=50, Late=50, DedReq=50 => NetWithout=2100
      // Transport=250 => NetWith=2350
      expect(pay.netSalaryWithoutTransport, 2100);
      expect(pay.netSalaryWithTransport, 2350);
    });

    test('calculates fixed cycles properly', () {
      final cycle = PayrollCalculator.calculateFixedCycle(
        cycleNo: 2,
        totalFixedSalary: 8000,
        payoutType: 'week',
        bonuses: 300,
        deductions: 100,
      );
      expect(cycle.baseSalaryPerCycle, 2000);
      expect(cycle.netSalary, 2200);
    });
  });

  group('InvoiceCalculator & FactoryLedgerCalculator', () {
    test('validates packaging and computes sack/dozens/pieces line total', () {
      expect(
        InvoiceCalculator.validatePackaging(sacks: 2, sackDozens: 0, pieces: 5),
        isNotNull,
      );
      final line = InvoiceCalculator.computeLine(
        sacks: 2,
        sackDozens: 5,
        pieces: 6,
        unitPrice: 100,
      );
      // 2 * 5 * 12 + 6 = 126 pieces => 12600
      expect(line.totalPieces, 126);
      expect(line.lineTotal, 12600);
    });

    test('excludes cash wallet notes from treasury deductions and computes summary', () {
      expect(FactoryLedgerCalculator.isCashWalletExpense('مصاريف الكاش: بنزين'), isTrue);
      expect(FactoryLedgerCalculator.isCashWalletExpense('صيانة ماكينة'), isFalse);

      final summary = FactoryLedgerCalculator.computeOverallSummary(
        totalReturns: 50000,
        totalRewards: 2000,
        totalAdvances: 15000,
        totalDiscounts: 1000,
        nonCashWalletExpenses: 4000,
      );
      expect(summary.factoriesNetTotal, 36000);
      expect(summary.totalNet, 40000);
    });

    test('prioritizes factory-specific price before global first-word price', () {
      final resolved = FactoryLedgerCalculator.resolveItemPrice(
        itemName: 'بنطلون جينز',
        factorySpecificPrices: {'بنطلون': 22.5},
        globalPrices: {'بنطلون': 18.0},
      );
      expect(resolved, 22.5);
    });
  });
}
