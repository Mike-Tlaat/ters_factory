/// Aggregated payroll figures for a regular or production employee over a date range.
class RegularPayrollSummary {
  const RegularPayrollSummary({
    required this.employeeId,
    required this.attendanceDays,
    required this.paidLeaveDays,
    required this.totalOvertimeHours,
    required this.totalLateHours,
    required this.totalDeductionRequestHours,
    required this.basicSalary,
    required this.overtimeSalary,
    required this.hourlyRate,
    required this.lateDeduction,
    required this.deductionRequestDeduction,
    required this.bonuses,
    required this.manualDeductions,
    required this.transportTotal,
    required this.netSalaryWithoutTransport,
    required this.netSalaryWithTransport,
  });

  final String employeeId;
  final int attendanceDays;
  final int paidLeaveDays;
  final double totalOvertimeHours;
  final double totalLateHours;
  final double totalDeductionRequestHours;
  final double basicSalary;
  final double overtimeSalary;
  final double hourlyRate;
  final double lateDeduction;
  final double deductionRequestDeduction;
  final double bonuses;
  final double manualDeductions;
  final double transportTotal;

  /// Matches `salaries/salaries_regular.php` and `salaries_regular_view.php`.
  final double netSalaryWithoutTransport;

  /// Matches `reports/reports_view.php` and `reports_print*.php` (includes transport allowance).
  final double netSalaryWithTransport;
}

/// Aggregated payroll figures for a single fixed-salary cycle (`1..4`).
class FixedCyclePayrollSummary {
  const FixedCyclePayrollSummary({
    required this.cycleNo,
    required this.baseSalaryPerCycle,
    required this.bonuses,
    required this.deductions,
    required this.netSalary,
  });

  final int cycleNo;
  final double baseSalaryPerCycle;
  final double bonuses;
  final double deductions;
  final double netSalary;
}

/// Pure payroll calculations matching PHP `salaries/` and `reports/` modules.
class PayrollCalculator {
  const PayrollCalculator._();

  static double _round2(double value) => (value * 100).roundToDouble() / 100;

  /// Calculates complete regular/production payroll for a period.
  static RegularPayrollSummary calculateRegularPayroll({
    required String employeeId,
    required String employeeType,
    required double dailySalary,
    required double workingHours,
    required double? overtimeHourlyRate,
    required double transportAmount,
    required int attendanceDays,
    required int paidLeaveDays,
    required double totalOvertimeHours,
    required double totalLateHours,
    required double totalDeductionRequestHours,
    required double bonuses,
    required double manualDeductions,
  }) {
    final double basicSalary = dailySalary * attendanceDays;
    final double effectiveOvertimeRate = employeeType == 'production'
        ? 0.0
        : (overtimeHourlyRate ?? 0.0);
    final double overtimeSalary = employeeType == 'production'
        ? 0.0
        : (totalOvertimeHours * effectiveOvertimeRate);

    final double hourlyRate = workingHours > 0 ? (dailySalary / workingHours) : 0.0;
    final double lateDeduction = totalLateHours * hourlyRate;
    final double deductionReqDeduction = totalDeductionRequestHours * hourlyRate;
    final double transportTotal = transportAmount * attendanceDays;

    final double netWithoutTransport =
        basicSalary +
        overtimeSalary +
        bonuses -
        manualDeductions -
        lateDeduction -
        deductionReqDeduction;

    final double netWithTransport = netWithoutTransport + transportTotal;

    return RegularPayrollSummary(
      employeeId: employeeId,
      attendanceDays: attendanceDays,
      paidLeaveDays: paidLeaveDays,
      totalOvertimeHours: _round2(totalOvertimeHours),
      totalLateHours: _round2(totalLateHours),
      totalDeductionRequestHours: _round2(totalDeductionRequestHours),
      basicSalary: _round2(basicSalary),
      overtimeSalary: _round2(overtimeSalary),
      hourlyRate: _round2(hourlyRate),
      lateDeduction: _round2(lateDeduction),
      deductionRequestDeduction: _round2(deductionReqDeduction),
      bonuses: _round2(bonuses),
      manualDeductions: _round2(manualDeductions),
      transportTotal: _round2(transportTotal),
      netSalaryWithoutTransport: _round2(netWithoutTransport),
      netSalaryWithTransport: _round2(netWithTransport),
    );
  }

  /// Computes default overtime hourly rate (`1.5x` hourly wage) for regular employees.
  static double? defaultOvertimeRate({
    required String employeeType,
    required double dailySalary,
    required double workingHours,
  }) {
    if (employeeType == 'production' || workingHours <= 0) return null;
    return _round2((dailySalary / workingHours) * 1.5);
  }

  /// Calculates one cycle for a fixed-salary employee (`month`: 1, `custom`: 2, `week`: 4).
  static FixedCyclePayrollSummary calculateFixedCycle({
    required int cycleNo,
    required double totalFixedSalary,
    required String payoutType,
    required double bonuses,
    required double deductions,
  }) {
    final int cycles = switch (payoutType) {
      'week' => 4,
      'custom' => 2,
      _ => 1,
    };
    final double basePerCycle = totalFixedSalary / cycles;
    final double net = basePerCycle + bonuses - deductions;
    return FixedCyclePayrollSummary(
      cycleNo: cycleNo,
      baseSalaryPerCycle: _round2(basePerCycle),
      bonuses: _round2(bonuses),
      deductions: _round2(deductions),
      netSalary: _round2(net),
    );
  }
}
