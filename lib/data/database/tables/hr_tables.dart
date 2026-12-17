import 'package:drift/drift.dart';

/// Active and soft-deleted employees table (`employees`).
@DataClassName('EmployeeRecord')
class Employees extends Table {
  @override
  String get tableName => 'employees';

  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get phone => text().nullable()();
  RealColumn get workingHours => real().withDefault(const Constant(8))();
  RealColumn get dailySalary => real().withDefault(const Constant(0))();
  TextColumn get address => text().nullable()();
  TextColumn get jobTitle => text().nullable()();
  RealColumn get overtimeHourlyRate => real().nullable()();
  TextColumn get employeeType => text().withDefault(const Constant('regular'))();
  RealColumn get transportAmount => real().withDefault(const Constant(0))();
  TextColumn get gender => text().withDefault(const Constant('male'))();
  IntColumn get isDeleted => integer().withDefault(const Constant(0))();
  TextColumn get salaryType => text().withDefault(const Constant('regular'))();
  TextColumn get regularPayoutType => text().withDefault(const Constant('custom'))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Archive table of soft-deleted employees (`deleted_employees`).
@DataClassName('DeletedEmployeeRecord')
class DeletedEmployees extends Table {
  @override
  String get tableName => 'deleted_employees';

  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get phone => text().nullable()();
  RealColumn get workingHours => real()();
  RealColumn get dailySalary => real()();
  TextColumn get address => text().nullable()();
  TextColumn get jobTitle => text().nullable()();
  RealColumn get overtimeHourlyRate => real().nullable()();
  TextColumn get employeeType => text().withDefault(const Constant('regular'))();
  RealColumn get transportAmount => real().withDefault(const Constant(0))();
  TextColumn get gender => text().withDefault(const Constant('male'))();
  TextColumn get deletedAt => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Daily attendance & paid leave records (`attendance`).
@DataClassName('AttendanceRecord')
class Attendance extends Table {
  @override
  String get tableName => 'attendance';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get employeeId => text().nullable().references(
    Employees,
    #id,
    onDelete: KeyAction.setNull,
    onUpdate: KeyAction.cascade,
  )();
  TextColumn get date => text()();
  TextColumn get checkIn => text().nullable()();
  TextColumn get checkOut => text().nullable()();
  RealColumn get overtimeHours => real().withDefault(const Constant(0))();
  RealColumn get lateHours => real().withDefault(const Constant(0))();
  TextColumn get attendanceType => text().withDefault(const Constant('present'))();
}

/// Hourly deduction / permission requests (`deduction_requests`).
@DataClassName('DeductionRequestRecord')
class DeductionRequests extends Table {
  @override
  String get tableName => 'deduction_requests';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get employeeId =>
      text().references(Employees, #id, onDelete: KeyAction.cascade, onUpdate: KeyAction.cascade)();
  TextColumn get date => text()();
  TextColumn get deductFrom => text()();
  TextColumn get deductTo => text()();
  RealColumn get deductedHours => real().withDefault(const Constant(0))();
  TextColumn get notes => text().nullable()();
}

/// Historical manual salary records (`salaries`).
@DataClassName('SalaryRecord')
class Salaries extends Table {
  @override
  String get tableName => 'salaries';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get employeeId => text().nullable().references(
    Employees,
    #id,
    onDelete: KeyAction.setNull,
    onUpdate: KeyAction.cascade,
  )();
  TextColumn get date => text()();
  RealColumn get basicSalary => real().withDefault(const Constant(0))();
  RealColumn get overtimeSalary => real().withDefault(const Constant(0))();
  RealColumn get netSalary => real().withDefault(const Constant(0))();
  TextColumn get notes => text().nullable()();
}

/// Regular payroll bonuses & deductions ledger (`salary_transactions`).
@DataClassName('SalaryTransactionRecord')
class SalaryTransactions extends Table {
  @override
  String get tableName => 'salary_transactions';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get employeeId =>
      text().references(Employees, #id, onDelete: KeyAction.cascade, onUpdate: KeyAction.cascade)();
  TextColumn get type => text()();
  RealColumn get amount => real().withDefault(const Constant(0))();
  TextColumn get date => text()();
  TextColumn get notes => text().nullable()();
  TextColumn get sourceTable => text().nullable()();
  IntColumn get sourceId => integer().nullable()();
}

/// Fixed-salary employee enrollment & payout frequency (`fixed_salary_employees`).
@DataClassName('FixedSalaryEmployeeRecord')
class FixedSalaryEmployees extends Table {
  @override
  String get tableName => 'fixed_salary_employees';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get employeeId => text().unique().references(
    Employees,
    #id,
    onDelete: KeyAction.cascade,
    onUpdate: KeyAction.cascade,
  )();
  RealColumn get fixedSalaryAmount => real().withDefault(const Constant(0))();
  TextColumn get payoutType => text().withDefault(const Constant('month'))();
  TextColumn get notes => text().nullable()();
  IntColumn get isActive => integer().withDefault(const Constant(1))();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();
}

/// Cycle-based bonuses & deductions for fixed-salary staff (`fixed_salary_transactions`).
@DataClassName('FixedSalaryTransactionRecord')
class FixedSalaryTransactions extends Table {
  @override
  String get tableName => 'fixed_salary_transactions';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get employeeId =>
      text().references(Employees, #id, onDelete: KeyAction.cascade, onUpdate: KeyAction.cascade)();
  TextColumn get type => text()();
  IntColumn get cycleNo => integer().withDefault(const Constant(1))();
  RealColumn get amount => real().withDefault(const Constant(0))();
  TextColumn get date => text()();
  TextColumn get notes => text().nullable()();
  TextColumn get sourceTable => text().nullable()();
  IntColumn get sourceId => integer().nullable()();
}

/// Recorded salary payout disbursements (`salary_payments`).
@DataClassName('SalaryPaymentRecord')
class SalaryPayments extends Table {
  @override
  String get tableName => 'salary_payments';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get employeeId =>
      text().references(Employees, #id, onDelete: KeyAction.cascade, onUpdate: KeyAction.cascade)();
  TextColumn get payrollMode => text().withDefault(const Constant('regular'))();
  TextColumn get payoutMethod => text().withDefault(const Constant('range'))();
  TextColumn get paymentMonth => text().nullable()();
  IntColumn get fixedCycleNo => integer().nullable()();
  TextColumn get startDate => text()();
  TextColumn get endDate => text()();
  RealColumn get basicSalary => real().withDefault(const Constant(0))();
  RealColumn get overtimeSalary => real().withDefault(const Constant(0))();
  RealColumn get bonuses => real().withDefault(const Constant(0))();
  RealColumn get deductions => real().withDefault(const Constant(0))();
  RealColumn get lateDeduction => real().withDefault(const Constant(0))();
  RealColumn get deductionRequestDeduction => real().withDefault(const Constant(0))();
  RealColumn get netSalary => real().withDefault(const Constant(0))();
  TextColumn get notes => text().nullable()();
  TextColumn get paidAt => text()();
}

/// Employee advances & repayments (`employee_advances`).
@DataClassName('EmployeeAdvanceRecord')
class EmployeeAdvances extends Table {
  @override
  String get tableName => 'employee_advances';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get employeeId => text().nullable().references(
    Employees,
    #id,
    onDelete: KeyAction.setNull,
    onUpdate: KeyAction.cascade,
  )();
  RealColumn get amount => real().withDefault(const Constant(0))();
  TextColumn get type => text()();
  TextColumn get repayMethod => text().nullable()();
  TextColumn get salaryDeductionDate => text().nullable()();
  TextColumn get date => text()();
  TextColumn get notes => text().nullable()();
}
