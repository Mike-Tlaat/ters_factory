import 'package:drift/drift.dart';

import '../../domain/logic/attendance_calculator.dart';
import '../../domain/logic/formatters.dart';
import '../../domain/logic/payroll_calculator.dart';
import '../database/app_database.dart';
import 'treasury_repository.dart';

/// Complete payroll statement row for one regular/production worker over a date range.
class RegularPayrollRow {
  const RegularPayrollRow({
    required this.employee,
    required this.summary,
    required this.attendanceRecords,
    required this.deductionRequests,
    required this.transactions,
  });

  final EmployeeRecord employee;
  final RegularPayrollSummary summary;
  final List<AttendanceRecord> attendanceRecords;
  final List<DeductionRequestRecord> deductionRequests;
  final List<SalaryTransactionRecord> transactions;
}

/// Employee who attended every non-Friday workday without late hours in a range.
class RegularAttendanceEmployee {
  const RegularAttendanceEmployee({required this.employee, required this.attendedDays});

  final EmployeeRecord employee;
  final int attendedDays;
}

/// One calendar date in an employee's detailed payroll report.
class WorkerDailyReportRow {
  const WorkerDailyReportRow({
    required this.date,
    required this.status,
    required this.checkIn,
    required this.checkOut,
    required this.overtimeHours,
    required this.lateHours,
    required this.deductionHours,
    required this.transportAmount,
  });

  final DateTime date;
  final String status;
  final String? checkIn;
  final String? checkOut;
  final double overtimeHours;
  final double lateHours;
  final double deductionHours;
  final double transportAmount;
}

/// Complete detailed employee payroll statement with a row for every date in the range.
class WorkerPayStatement {
  const WorkerPayStatement({required this.payroll, required this.days});

  final RegularPayrollRow payroll;
  final List<WorkerDailyReportRow> days;
}

/// Complete cycle breakdown for one fixed-salary worker over a selected month (`yyyy-MM`).
class FixedSalaryWorkerStatement {
  const FixedSalaryWorkerStatement({
    required this.employee,
    required this.enrollment,
    required this.monthKey,
    required this.cycles,
    required this.transactions,
  });

  final EmployeeRecord employee;
  final FixedSalaryEmployeeRecord enrollment;
  final String monthKey;
  final List<FixedCyclePayrollSummary> cycles;
  final List<FixedSalaryTransactionRecord> transactions;

  double get monthNetTotal => cycles.fold<double>(0, (acc, c) => acc + c.netSalary);
}

/// Manages employees, deleted employee archive, attendance, deduction requests, advances, and payroll.
class HrRepository {
  HrRepository(this._db, this._treasuryRepo);

  final AppDatabase _db;
  final TreasuryRepository _treasuryRepo;

  // ===================== EMPLOYEES =====================

  Stream<List<EmployeeRecord>> watchActiveEmployees({String? employeeTypeFilter}) {
    final query = _db.select(_db.employees)..where((t) => t.isDeleted.equals(0));
    if (employeeTypeFilter != null && employeeTypeFilter.isNotEmpty) {
      query.where((t) => t.employeeType.equals(employeeTypeFilter));
    }
    query.orderBy([(t) => OrderingTerm.asc(t.id)]);
    return query.watch();
  }

  Future<List<EmployeeRecord>> getActiveEmployees({String? employeeTypeFilter}) {
    final query = _db.select(_db.employees)..where((t) => t.isDeleted.equals(0));
    if (employeeTypeFilter != null && employeeTypeFilter.isNotEmpty) {
      query.where((t) => t.employeeType.equals(employeeTypeFilter));
    }
    query.orderBy([(t) => OrderingTerm.asc(t.id)]);
    return query.get();
  }

  /// Matches `employees/regular_employees.php`, including its Friday exclusion and zero-lateness rule.
  Future<List<RegularAttendanceEmployee>> findRegularAttendanceEmployees({
    required DateTime start,
    required DateTime end,
  }) async {
    final firstDay = DateTime(start.year, start.month, start.day);
    final lastDay = DateTime(end.year, end.month, end.day);
    if (lastDay.isBefore(firstDay)) return const [];

    var expectedWorkdays = 0;
    for (var day = firstDay; !day.isAfter(lastDay); day = day.add(const Duration(days: 1))) {
      if (day.weekday != DateTime.friday) expectedWorkdays++;
    }
    if (expectedWorkdays == 0) return const [];

    final startDate = AppFormatters.formatDate(firstDay);
    final endDate = AppFormatters.formatDate(lastDay);
    final employees =
        await (_db.select(_db.employees)..where(
              (t) => t.isDeleted.equals(0),
            ))
            .get();
    final attendance =
        await (_db.select(_db.attendance)..where(
              (t) =>
                  t.date.isBiggerOrEqualValue(startDate) &
                  t.date.isSmallerOrEqualValue('$endDate 23:59:59'),
            ))
            .get();

    final punctualDaysByEmployee = <String, Set<String>>{};
    for (final record in attendance) {
      if (record.employeeId == null || record.lateHours != 0) continue;
      final date = record.date.length >= 10 ? record.date.substring(0, 10) : record.date;
      punctualDaysByEmployee.putIfAbsent(record.employeeId!, () => <String>{}).add(date);
    }

    final matches =
        employees
            .where(
              (employee) =>
                  employee.employeeType != 'production' &&
                  punctualDaysByEmployee[employee.id]?.length == expectedWorkdays,
            )
            .map(
              (employee) => RegularAttendanceEmployee(
                employee: employee,
                attendedDays: expectedWorkdays,
              ),
            )
            .toList()
          ..sort((a, b) => a.employee.name.compareTo(b.employee.name));
    return matches;
  }

  Stream<List<DeletedEmployeeRecord>> watchDeletedEmployees() {
    return (_db.select(
      _db.deletedEmployees,
    )..orderBy([(t) => OrderingTerm.desc(t.deletedAt)])).watch();
  }

  /// Generates the next free sequential employee ID (`E0001`..`E9999`).
  Future<String> generateNextEmployeeId() async {
    final allEmps = await _db.select(_db.employees).get();
    final deletedEmps = await _db.select(_db.deletedEmployees).get();
    int maxNum = 0;
    for (final id in [
      ...allEmps.map((e) => e.id),
      ...deletedEmps.map((e) => e.id),
    ]) {
      final match = RegExp(r'^E(\d+)$').firstMatch(id.trim());
      if (match != null) {
        final numVal = int.tryParse(match.group(1)!) ?? 0;
        if (numVal > maxNum) maxNum = numVal;
      }
    }
    return 'E${(maxNum + 1).toString().padLeft(4, '0')}';
  }

  Future<String> saveEmployee({
    String? existingId,
    required String name,
    String? phone,
    required double workingHours,
    required double dailySalary,
    String? address,
    String? jobTitle,
    double? overtimeHourlyRate,
    required String employeeType, // 'regular' | 'production'
    double transportAmount = 0,
    required String gender, // 'male' | 'female'
    String salaryType = 'regular', // 'regular' | 'fixed'
    String regularPayoutType = 'custom',
  }) async {
    final cleanName = name.trim();
    final double? resolvedOvertime = employeeType == 'production'
        ? null
        : (overtimeHourlyRate ??
              PayrollCalculator.defaultOvertimeRate(
                employeeType: employeeType,
                dailySalary: dailySalary,
                workingHours: workingHours,
              ));

    if (existingId == null) {
      final nextId = await generateNextEmployeeId();
      await _db
          .into(_db.employees)
          .insert(
            EmployeesCompanion.insert(
              id: nextId,
              name: cleanName,
              phone: Value(phone?.trim()),
              workingHours: Value(workingHours),
              dailySalary: Value(dailySalary),
              address: Value(address?.trim()),
              jobTitle: Value(jobTitle?.trim()),
              overtimeHourlyRate: Value(resolvedOvertime),
              employeeType: Value(employeeType),
              transportAmount: Value(transportAmount),
              gender: Value(gender),
              salaryType: Value(salaryType),
              regularPayoutType: Value(regularPayoutType),
            ),
          );
      return nextId;
    }

    await (_db.update(_db.employees)..where((t) => t.id.equals(existingId))).write(
      EmployeesCompanion(
        name: Value(cleanName),
        phone: Value(phone?.trim()),
        workingHours: Value(workingHours),
        dailySalary: Value(dailySalary),
        address: Value(address?.trim()),
        jobTitle: Value(jobTitle?.trim()),
        overtimeHourlyRate: Value(resolvedOvertime),
        employeeType: Value(employeeType),
        transportAmount: Value(transportAmount),
        gender: Value(gender),
        salaryType: Value(salaryType),
        regularPayoutType: Value(regularPayoutType),
      ),
    );
    return existingId;
  }

  /// Soft-deletes employee into `deleted_employees` preserving attendance & advance history.
  Future<void> softDeleteEmployee(String employeeId) async {
    await _db.transaction(() async {
      final emp = await (_db.select(
        _db.employees,
      )..where((t) => t.id.equals(employeeId))).getSingle();
      await _db
          .into(_db.deletedEmployees)
          .insert(
            DeletedEmployeesCompanion.insert(
              id: emp.id,
              name: emp.name,
              phone: Value(emp.phone),
              workingHours: emp.workingHours,
              dailySalary: emp.dailySalary,
              address: Value(emp.address),
              jobTitle: Value(emp.jobTitle),
              overtimeHourlyRate: Value(emp.overtimeHourlyRate),
              employeeType: Value(emp.employeeType),
              transportAmount: Value(emp.transportAmount),
              gender: Value(emp.gender),
              deletedAt: AppFormatters.formatDateTime(DateTime.now()),
            ),
            mode: InsertMode.insertOrReplace,
          );
      await (_db.update(_db.employees)..where((t) => t.id.equals(employeeId))).write(
        const EmployeesCompanion(isDeleted: Value(1)),
      );
    });
  }

  Future<void> restoreDeletedEmployee(String employeeId) async {
    await _db.transaction(() async {
      await (_db.update(_db.employees)..where((t) => t.id.equals(employeeId))).write(
        const EmployeesCompanion(isDeleted: Value(0)),
      );
      await (_db.delete(_db.deletedEmployees)..where((t) => t.id.equals(employeeId))).go();
    });
  }

  Future<void> permanentlyDeleteArchivedEmployee(String employeeId) async {
    await _db.transaction(() async {
      await (_db.delete(_db.deletedEmployees)..where((t) => t.id.equals(employeeId))).go();
      await (_db.delete(_db.employees)..where((t) => t.id.equals(employeeId))).go();
    });
  }

  /// Bulk adjusts working hours, daily salary, or overtime rate across selected employee IDs.
  Future<void> bulkAdjustEmployees({
    required List<String> employeeIds,
    double salaryDelta = 0,
    double hoursDelta = 0,
    double overtimeDelta = 0,
  }) async {
    if (employeeIds.isEmpty) return;
    await _db.transaction(() async {
      for (final id in employeeIds) {
        final emp = await (_db.select(
          _db.employees,
        )..where((t) => t.id.equals(id))).getSingleOrNull();
        if (emp == null) continue;
        final newHours = (emp.workingHours + hoursDelta).clamp(1.0, 24.0);
        final newSalary = (emp.dailySalary + salaryDelta).clamp(0.0, 999999.0);
        final double? newOvertime = emp.employeeType == 'production'
            ? null
            : ((emp.overtimeHourlyRate ?? 0) + overtimeDelta).clamp(0.0, 99999.0);
        await (_db.update(_db.employees)..where((t) => t.id.equals(id))).write(
          EmployeesCompanion(
            workingHours: Value(newHours),
            dailySalary: Value(newSalary),
            overtimeHourlyRate: Value(newOvertime),
          ),
        );
      }
    });
  }

  // ===================== ATTENDANCE & DEDUCTION REQUESTS =====================

  Stream<List<AttendanceRecord>> watchAttendanceInRange(
    DateTime start,
    DateTime end, {
    String? employeeId,
  }) {
    final s = AppFormatters.formatDate(start);
    final e = '${AppFormatters.formatDate(end)} 23:59:59';
    final q = _db.select(_db.attendance)
      ..where((t) => t.date.isBiggerOrEqualValue(s) & t.date.isSmallerOrEqualValue(e));
    if (employeeId != null && employeeId.isNotEmpty) {
      q.where((t) => t.employeeId.equals(employeeId));
    }
    q.orderBy([(t) => OrderingTerm.desc(t.date), (t) => OrderingTerm.asc(t.employeeId)]);
    return q.watch();
  }

  /// Upserts daily attendance calculating overtime & late hours against employee & setting rules.
  Future<int> saveAttendance({
    int? existingId,
    required String employeeId,
    required DateTime checkIn,
    DateTime? checkOut,
    String attendanceType = 'present',
  }) async {
    final emp = await (_db.select(
      _db.employees,
    )..where((t) => t.id.equals(employeeId))).getSingle();
    final setting = await (_db.select(
      _db.settings,
    )..where((t) => t.id.equals(1))).getSingleOrNull();

    final String dateKey = AppFormatters.formatDate(checkIn);
    final String? reqCheckIn = emp.employeeType == 'production'
        ? setting?.productionRequiredCheckIn
        : setting?.regularRequiredCheckIn;

    late double overtimeHours;
    late double lateHours;
    late String checkInStr;
    late String checkOutStr;

    if (attendanceType == 'paid_leave') {
      final startTime = reqCheckIn ?? '08:00:00';
      final parsedStart =
          AppFormatters.parseFlexibleDateTime(startTime, fallbackDate: checkIn) ?? checkIn;
      final endDt = parsedStart.add(Duration(seconds: (emp.workingHours * 3600).round()));
      checkInStr = AppFormatters.formatDateTime(parsedStart);
      checkOutStr = AppFormatters.formatDateTime(endDt);
      overtimeHours = 0;
      lateHours = 0;
    } else {
      final calc = AttendanceCalculator.calculateAttendanceHours(
        checkIn: checkIn,
        checkOut: checkOut,
        workingHours: emp.workingHours,
        employeeType: emp.employeeType,
        requiredCheckInTime: reqCheckIn,
      );
      checkInStr = AppFormatters.formatDateTime(calc.checkIn);
      checkOutStr = AppFormatters.formatDateTime(calc.checkOut);
      overtimeHours = calc.overtimeHours;
      lateHours = calc.lateHours;
    }

    final companion = AttendanceCompanion(
      employeeId: Value(employeeId),
      date: Value('$dateKey 00:00:00'),
      checkIn: Value(checkInStr),
      checkOut: Value(checkOutStr),
      overtimeHours: Value(overtimeHours),
      lateHours: Value(lateHours),
      attendanceType: Value(attendanceType),
    );

    if (existingId != null) {
      await (_db.update(_db.attendance)..where((t) => t.id.equals(existingId))).write(companion);
      return existingId;
    }

    // Overwrite if row exists for same employee & calendar date
    final existing = await (_db.select(
      _db.attendance,
    )..where((t) => t.employeeId.equals(employeeId) & t.date.like('$dateKey%'))).getSingleOrNull();
    if (existing != null) {
      await (_db.update(_db.attendance)..where((t) => t.id.equals(existing.id))).write(companion);
      return existing.id;
    }

    return _db.into(_db.attendance).insert(companion);
  }

  Future<void> deleteAttendance(int id) async {
    await (_db.delete(_db.attendance)..where((t) => t.id.equals(id))).go();
  }

  /// Grants paid leave across a date range (max 90 days) overwriting existing attendance rows cleanly.
  Future<int> grantPaidLeaveRange({
    required List<String> employeeIds,
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final days = endDate.difference(startDate).inDays + 1;
    if (days <= 0 || days > 90) {
      throw ArgumentError('نطاق الإجازة مدفوعة الأجر يجب أن يكون بين يوم واحد و 90 يوماً');
    }
    int insertedCount = 0;
    await _db.transaction(() async {
      for (int offset = 0; offset < days; offset++) {
        final day = startDate.add(Duration(days: offset));
        for (final empId in employeeIds) {
          await saveAttendance(
            employeeId: empId,
            checkIn: day,
            attendanceType: 'paid_leave',
          );
          insertedCount++;
        }
      }
    });
    return insertedCount;
  }

  Stream<List<DeductionRequestRecord>> watchDeductionRequests({DateTime? start, DateTime? end}) {
    final q = _db.select(_db.deductionRequests);
    if (start != null && end != null) {
      final s = AppFormatters.formatDate(start);
      final e = AppFormatters.formatDate(end);
      q.where((t) => t.date.isBiggerOrEqualValue(s) & t.date.isSmallerOrEqualValue(e));
    }
    q.orderBy([(t) => OrderingTerm.desc(t.date), (t) => OrderingTerm.desc(t.id)]);
    return q.watch();
  }

  Future<int> saveDeductionRequest({
    int? existingId,
    required String employeeId,
    required DateTime date,
    required String deductFrom,
    required String deductTo,
    String? notes,
  }) async {
    final dateStr = AppFormatters.formatDate(date);
    final att = await (_db.select(
      _db.attendance,
    )..where((t) => t.employeeId.equals(employeeId) & t.date.like('$dateStr%'))).getSingleOrNull();
    if (att == null || att.attendanceType == 'paid_leave') {
      throw StateError('لا يمكن تسجيل إذن خصم ساعات إلا في يوم سُجّل فيه حضور عمل فعلي للعامل.');
    }

    final existingForDay = await (_db.select(
      _db.deductionRequests,
    )..where((t) => t.employeeId.equals(employeeId) & t.date.equals(dateStr))).get();
    for (final row in existingForDay) {
      if (existingId != null && row.id == existingId) continue;
      if (AttendanceCalculator.intervalsOverlap(
        baseDate: date,
        fromA: deductFrom,
        toA: deductTo,
        fromB: row.deductFrom,
        toB: row.deductTo,
      )) {
        throw StateError('يتداخل وقت الإذن المدخل مع إذن خصم مسجل مسبقاً في نفس اليوم.');
      }
    }

    final hours = AttendanceCalculator.calculateDeductionHours(
      dateStr: dateStr,
      fromTime: deductFrom,
      toTime: deductTo,
    );

    if (existingId != null) {
      await (_db.update(_db.deductionRequests)..where((t) => t.id.equals(existingId))).write(
        DeductionRequestsCompanion(
          employeeId: Value(employeeId),
          date: Value(dateStr),
          deductFrom: Value(deductFrom),
          deductTo: Value(deductTo),
          deductedHours: Value(hours),
          notes: Value(notes?.trim()),
        ),
      );
      return existingId;
    }

    return _db
        .into(_db.deductionRequests)
        .insert(
          DeductionRequestsCompanion.insert(
            employeeId: employeeId,
            date: dateStr,
            deductFrom: deductFrom,
            deductTo: deductTo,
            deductedHours: Value(hours),
            notes: Value(notes?.trim()),
          ),
        );
  }

  Future<void> deleteDeductionRequest(int id) async {
    await (_db.delete(_db.deductionRequests)..where((t) => t.id.equals(id))).go();
  }

  // ===================== EMPLOYEE ADVANCES =====================

  Stream<List<EmployeeAdvanceRecord>> watchEmployeeAdvances({String? employeeId}) {
    final q = _db.select(_db.employeeAdvances);
    if (employeeId != null && employeeId.isNotEmpty) {
      q.where((t) => t.employeeId.equals(employeeId));
    }
    q.orderBy([(t) => OrderingTerm.desc(t.date), (t) => OrderingTerm.desc(t.id)]);
    return q.watch();
  }

  /// Syncs salary-repayment employee advance with `salary_transactions` or `fixed_salary_transactions`.
  Future<void> _syncAdvanceSalaryDeduction({
    required int advanceId,
    required String employeeId,
    required double amount,
    required String deductionDateStr,
    String? notes,
  }) async {
    await _deleteAdvanceSalaryDeduction(advanceId);

    final emp = await (_db.select(
      _db.employees,
    )..where((t) => t.id.equals(employeeId))).getSingle();
    final noteLabel = notes != null && notes.trim().isNotEmpty
        ? 'سداد سلفة من الراتب: ${notes.trim()}'
        : 'سداد سلفة من الراتب';

    if (emp.salaryType == 'fixed') {
      final fixed = await (_db.select(
        _db.fixedSalaryEmployees,
      )..where((t) => t.employeeId.equals(employeeId))).getSingleOrNull();
      final payoutType = fixed?.payoutType ?? 'month';
      final parsedDt = DateTime.tryParse(deductionDateStr) ?? DateTime.now();
      final cycleNo = AttendanceCalculator.cycleNoForDate(parsedDt, payoutType);
      await _db
          .into(_db.fixedSalaryTransactions)
          .insert(
            FixedSalaryTransactionsCompanion.insert(
              employeeId: employeeId,
              type: 'deduction',
              cycleNo: Value(cycleNo),
              amount: Value(amount),
              date: deductionDateStr,
              notes: Value(noteLabel),
              sourceTable: const Value('employee_advances'),
              sourceId: Value(advanceId),
            ),
          );
    } else {
      await _db
          .into(_db.salaryTransactions)
          .insert(
            SalaryTransactionsCompanion.insert(
              employeeId: employeeId,
              type: 'deduction',
              amount: Value(amount),
              date: deductionDateStr,
              notes: Value(noteLabel),
              sourceTable: const Value('employee_advances'),
              sourceId: Value(advanceId),
            ),
          );
    }
  }

  Future<void> _deleteAdvanceSalaryDeduction(int advanceId) async {
    await (_db.delete(
      _db.salaryTransactions,
    )..where((t) => t.sourceTable.equals('employee_advances') & t.sourceId.equals(advanceId))).go();
    await (_db.delete(
      _db.fixedSalaryTransactions,
    )..where((t) => t.sourceTable.equals('employee_advances') & t.sourceId.equals(advanceId))).go();
  }

  Future<int> saveEmployeeAdvance({
    int? existingId,
    required String employeeId,
    required double amount,
    required String type, // 'take' | 'repay'
    String? repayMethod, // 'cash' | 'salary'
    String? salaryDeductionDate,
    required String dateStr,
    String? notes,
  }) async {
    return _db.transaction(() async {
      final emp = await (_db.select(
        _db.employees,
      )..where((t) => t.id.equals(employeeId))).getSingle();
      late int id;
      if (existingId == null) {
        id = await _db
            .into(_db.employeeAdvances)
            .insert(
              EmployeeAdvancesCompanion.insert(
                employeeId: Value(employeeId),
                amount: Value(amount),
                type: type,
                repayMethod: Value(type == 'repay' ? (repayMethod ?? 'cash') : null),
                salaryDeductionDate: Value(repayMethod == 'salary' ? salaryDeductionDate : null),
                date: dateStr,
                notes: Value(notes?.trim()),
              ),
            );
      } else {
        await (_db.update(_db.employeeAdvances)..where((t) => t.id.equals(existingId))).write(
          EmployeeAdvancesCompanion(
            employeeId: Value(employeeId),
            amount: Value(amount),
            type: Value(type),
            repayMethod: Value(type == 'repay' ? (repayMethod ?? 'cash') : null),
            salaryDeductionDate: Value(repayMethod == 'salary' ? salaryDeductionDate : null),
            date: Value(dateStr),
            notes: Value(notes?.trim()),
          ),
        );
        id = existingId;
      }

      if (type == 'take') {
        await _deleteAdvanceSalaryDeduction(id);
        await _treasuryRepo.syncAdvanceCashEntry(
          targetTable: 'daily_expenses',
          sourceTable: 'employee_advances',
          sourceId: id,
          amount: amount,
          description: 'سُلفة للعامل: ${emp.name}',
          dateStr: dateStr,
        );
      } else if ((repayMethod ?? 'cash') == 'salary') {
        await _treasuryRepo.deleteLinkedCashEntry(
          sourceTable: 'employee_advances',
          sourceId: id,
        );
        await _syncAdvanceSalaryDeduction(
          advanceId: id,
          employeeId: employeeId,
          amount: amount,
          deductionDateStr: salaryDeductionDate ?? dateStr.substring(0, 10),
          notes: notes,
        );
      } else {
        await _deleteAdvanceSalaryDeduction(id);
        await _treasuryRepo.syncAdvanceCashEntry(
          targetTable: 'daily_income',
          sourceTable: 'employee_advances',
          sourceId: id,
          amount: amount,
          description: 'رد سلفة (عامل): ${emp.name}',
          dateStr: dateStr,
        );
      }
      return id;
    });
  }

  Future<void> deleteEmployeeAdvance(int id) async {
    await _db.transaction(() async {
      await _treasuryRepo.deleteLinkedCashEntry(sourceTable: 'employee_advances', sourceId: id);
      await _deleteAdvanceSalaryDeduction(id);
      await (_db.delete(_db.employeeAdvances)..where((t) => t.id.equals(id))).go();
    });
  }

  // ===================== PAYROLL & WORKER PAY REPORTS =====================

  Future<List<RegularPayrollRow>> computeRegularPayroll({
    required DateTime start,
    required DateTime end,
    String? employeeId,
  }) async {
    final sDate = AppFormatters.formatDate(start);
    final eDate = AppFormatters.formatDate(end);

    final empQuery = _db.select(_db.employees)
      ..where((t) => t.isDeleted.equals(0) & t.salaryType.equals('regular'));
    if (employeeId != null && employeeId.isNotEmpty) {
      empQuery.where((t) => t.id.equals(employeeId));
    }
    empQuery.orderBy([(t) => OrderingTerm.asc(t.id)]);
    final emps = await empQuery.get();

    final attAll =
        await (_db.select(_db.attendance)..where(
              (t) =>
                  t.date.isBiggerOrEqualValue(sDate) &
                  t.date.isSmallerOrEqualValue('$eDate 23:59:59'),
            ))
            .get();
    final dedReqAll =
        await (_db.select(_db.deductionRequests)..where(
              (t) => t.date.isBiggerOrEqualValue(sDate) & t.date.isSmallerOrEqualValue(eDate),
            ))
            .get();
    final txAll =
        await (_db.select(_db.salaryTransactions)..where(
              (t) => t.date.isBiggerOrEqualValue(sDate) & t.date.isSmallerOrEqualValue(eDate),
            ))
            .get();

    final rows = <RegularPayrollRow>[];
    for (final emp in emps) {
      final empAtt = attAll.where((a) => a.employeeId == emp.id).toList();
      final attendedDates = <String>{};
      final nonPaidLeaveDates = <String>{};
      int paidLeaveDays = 0;
      double totalOvertime = 0;
      double totalLate = 0;

      for (final a in empAtt) {
        final dKey = a.date.length >= 10 ? a.date.substring(0, 10) : a.date;
        attendedDates.add(dKey);
        if (a.attendanceType == 'paid_leave') {
          paidLeaveDays++;
        } else {
          nonPaidLeaveDates.add(dKey);
          totalOvertime += a.overtimeHours;
          totalLate += a.lateHours;
        }
      }

      // Deduction requests only apply on attended non-paid-leave dates.
      final empDedReqs = dedReqAll
          .where((d) => d.employeeId == emp.id && nonPaidLeaveDates.contains(d.date))
          .toList();
      final totalDedReqHours = empDedReqs.fold<double>(0, (acc, d) => acc + d.deductedHours);

      final empTx = txAll.where((t) => t.employeeId == emp.id).toList();
      double bonuses = 0;
      double manualDeductions = 0;
      for (final tx in empTx) {
        if (tx.type == 'bonus') {
          bonuses += tx.amount;
        } else {
          manualDeductions += tx.amount;
        }
      }

      final summary = PayrollCalculator.calculateRegularPayroll(
        employeeId: emp.id,
        employeeType: emp.employeeType,
        dailySalary: emp.dailySalary,
        workingHours: emp.workingHours,
        overtimeHourlyRate: emp.overtimeHourlyRate,
        transportAmount: emp.transportAmount,
        attendanceDays: attendedDates.length,
        paidLeaveDays: paidLeaveDays,
        totalOvertimeHours: totalOvertime,
        totalLateHours: totalLate,
        totalDeductionRequestHours: totalDedReqHours,
        bonuses: bonuses,
        manualDeductions: manualDeductions,
      );

      rows.add(
        RegularPayrollRow(
          employee: emp,
          summary: summary,
          attendanceRecords: empAtt,
          deductionRequests: empDedReqs,
          transactions: empTx,
        ),
      );
    }

    return rows;
  }

  Future<WorkerPayStatement?> getRegularWorkerPayStatement({
    required String employeeId,
    required DateTime start,
    required DateTime end,
  }) async {
    final normalizedStart = DateTime(start.year, start.month, start.day);
    final normalizedEnd = DateTime(end.year, end.month, end.day);
    if (normalizedEnd.isBefore(normalizedStart)) return null;

    final payrollRows = await computeRegularPayroll(
      start: normalizedStart,
      end: normalizedEnd,
      employeeId: employeeId,
    );
    if (payrollRows.isEmpty) return null;
    final payroll = payrollRows.single;
    final attendanceByDate = <String, AttendanceRecord>{
      for (final record in payroll.attendanceRecords)
        (record.date.length >= 10 ? record.date.substring(0, 10) : record.date): record,
    };
    final deductionHoursByDate = <String, double>{};
    for (final request in payroll.deductionRequests) {
      deductionHoursByDate.update(
        request.date,
        (hours) => hours + request.deductedHours,
        ifAbsent: () => request.deductedHours,
      );
    }

    final days = <WorkerDailyReportRow>[];
    for (
      var date = normalizedStart;
      !date.isAfter(normalizedEnd);
      date = date.add(const Duration(days: 1))
    ) {
      final dateKey = AppFormatters.formatDate(date);
      final attendance = attendanceByDate[dateKey];
      if (attendance == null) {
        days.add(
          WorkerDailyReportRow(
            date: date,
            status: date.weekday == DateTime.friday ? 'leave' : 'absent',
            checkIn: null,
            checkOut: null,
            overtimeHours: 0,
            lateHours: 0,
            deductionHours: 0,
            transportAmount: 0,
          ),
        );
        continue;
      }

      days.add(
        WorkerDailyReportRow(
          date: date,
          status: attendance.attendanceType == 'paid_leave' ? 'present' : attendance.attendanceType,
          checkIn: attendance.checkIn,
          checkOut: attendance.checkOut,
          overtimeHours: attendance.overtimeHours,
          lateHours: attendance.lateHours,
          deductionHours: attendance.attendanceType == 'paid_leave'
              ? 0
              : (deductionHoursByDate[dateKey] ?? 0),
          transportAmount: payroll.employee.transportAmount,
        ),
      );
    }

    return WorkerPayStatement(payroll: payroll, days: days);
  }

  Future<void> addSalaryTransaction({
    required String employeeId,
    required String type, // 'bonus' | 'deduction'
    required double amount,
    required String dateStr,
    String? notes,
  }) async {
    await _db
        .into(_db.salaryTransactions)
        .insert(
          SalaryTransactionsCompanion.insert(
            employeeId: employeeId,
            type: type,
            amount: Value(amount),
            date: dateStr,
            notes: Value(notes?.trim()),
          ),
        );
  }

  Future<void> deleteSalaryTransaction(int id) async {
    await (_db.delete(_db.salaryTransactions)..where((t) => t.id.equals(id))).go();
  }

  // ===================== FIXED SALARIES =====================

  Future<void> enrollFixedSalaryEmployee({
    required String employeeId,
    required double fixedSalaryAmount,
    required String payoutType, // 'month' | 'week' | 'custom'
    String? notes,
  }) async {
    final now = AppFormatters.formatDateTime(DateTime.now());
    await _db.transaction(() async {
      await (_db.update(_db.employees)..where((t) => t.id.equals(employeeId))).write(
        const EmployeesCompanion(salaryType: Value('fixed')),
      );
      final existing = await (_db.select(
        _db.fixedSalaryEmployees,
      )..where((t) => t.employeeId.equals(employeeId))).getSingleOrNull();
      if (existing == null) {
        await _db
            .into(_db.fixedSalaryEmployees)
            .insert(
              FixedSalaryEmployeesCompanion.insert(
                employeeId: employeeId,
                fixedSalaryAmount: Value(fixedSalaryAmount),
                payoutType: Value(payoutType),
                notes: Value(notes?.trim()),
                isActive: const Value(1),
                createdAt: now,
                updatedAt: now,
              ),
            );
      } else {
        await (_db.update(_db.fixedSalaryEmployees)..where((t) => t.id.equals(existing.id))).write(
          FixedSalaryEmployeesCompanion(
            fixedSalaryAmount: Value(fixedSalaryAmount),
            payoutType: Value(payoutType),
            notes: Value(notes?.trim()),
            isActive: const Value(1),
            updatedAt: Value(now),
          ),
        );
      }
    });
  }

  Future<void> removeFromFixedSalary(String employeeId) async {
    await _db.transaction(() async {
      await (_db.update(_db.employees)..where((t) => t.id.equals(employeeId))).write(
        const EmployeesCompanion(salaryType: Value('regular')),
      );
      await (_db.update(
        _db.fixedSalaryEmployees,
      )..where((t) => t.employeeId.equals(employeeId))).write(
        FixedSalaryEmployeesCompanion(
          isActive: const Value(0),
          updatedAt: Value(AppFormatters.formatDateTime(DateTime.now())),
        ),
      );
    });
  }

  Future<List<FixedSalaryWorkerStatement>> computeFixedPayroll({
    required String monthKey,
    String? employeeId,
  }) async {
    final enrollments = await (_db.select(
      _db.fixedSalaryEmployees,
    )..where((t) => t.isActive.equals(1))).get();
    final txAll = await (_db.select(
      _db.fixedSalaryTransactions,
    )..where((t) => t.date.like('$monthKey%'))).get();
    final emps = await _db.select(_db.employees).get();

    final results = <FixedSalaryWorkerStatement>[];
    for (final enr in enrollments) {
      if (employeeId != null && enr.employeeId != employeeId) continue;
      final emp = emps.where((e) => e.id == enr.employeeId).firstOrNull;
      if (emp == null || emp.isDeleted == 1) continue;

      final empTx = txAll.where((t) => t.employeeId == emp.id).toList();
      final totalCycles = AttendanceCalculator.cyclesPerMonth(enr.payoutType);
      final cycles = <FixedCyclePayrollSummary>[];

      for (int c = 1; c <= totalCycles; c++) {
        final cycleTx = empTx.where((t) => t.cycleNo == c).toList();
        double bonuses = 0;
        double deductions = 0;
        for (final t in cycleTx) {
          if (t.type == 'bonus') {
            bonuses += t.amount;
          } else {
            deductions += t.amount;
          }
        }
        cycles.add(
          PayrollCalculator.calculateFixedCycle(
            cycleNo: c,
            totalFixedSalary: enr.fixedSalaryAmount,
            payoutType: enr.payoutType,
            bonuses: bonuses,
            deductions: deductions,
          ),
        );
      }

      results.add(
        FixedSalaryWorkerStatement(
          employee: emp,
          enrollment: enr,
          monthKey: monthKey,
          cycles: cycles,
          transactions: empTx,
        ),
      );
    }

    return results;
  }

  Future<void> addFixedSalaryTransaction({
    required String employeeId,
    required String type,
    required int cycleNo,
    required double amount,
    required String dateStr,
    String? notes,
  }) async {
    await _db
        .into(_db.fixedSalaryTransactions)
        .insert(
          FixedSalaryTransactionsCompanion.insert(
            employeeId: employeeId,
            type: type,
            cycleNo: Value(cycleNo),
            amount: Value(amount),
            date: dateStr,
            notes: Value(notes?.trim()),
          ),
        );
  }

  Future<void> deleteFixedSalaryTransaction(int id) async {
    await (_db.delete(_db.fixedSalaryTransactions)..where((t) => t.id.equals(id))).go();
  }

  Future<void> recordSalaryPayment({
    required String employeeId,
    required String payrollMode, // 'regular' | 'fixed'
    required String payoutMethod,
    String? paymentMonth,
    int? fixedCycleNo,
    required String startDate,
    required String endDate,
    required double basicSalary,
    required double overtimeSalary,
    required double bonuses,
    required double deductions,
    required double lateDeduction,
    required double deductionRequestDeduction,
    required double netSalary,
    String? notes,
  }) async {
    await _db
        .into(_db.salaryPayments)
        .insert(
          SalaryPaymentsCompanion.insert(
            employeeId: employeeId,
            payrollMode: Value(payrollMode),
            payoutMethod: Value(payoutMethod),
            paymentMonth: Value(paymentMonth),
            fixedCycleNo: Value(fixedCycleNo),
            startDate: startDate,
            endDate: endDate,
            basicSalary: Value(basicSalary),
            overtimeSalary: Value(overtimeSalary),
            bonuses: Value(bonuses),
            deductions: Value(deductions),
            lateDeduction: Value(lateDeduction),
            deductionRequestDeduction: Value(deductionRequestDeduction),
            netSalary: Value(netSalary),
            notes: Value(notes?.trim()),
            paidAt: AppFormatters.formatDateTime(DateTime.now()),
          ),
        );
  }

  Stream<List<SalaryPaymentRecord>> watchSalaryPayments({String? employeeId}) {
    final q = _db.select(_db.salaryPayments);
    if (employeeId != null) q.where((t) => t.employeeId.equals(employeeId));
    q.orderBy([(t) => OrderingTerm.desc(t.paidAt), (t) => OrderingTerm.desc(t.id)]);
    return q.watch();
  }
}
