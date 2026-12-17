import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:clothing_factory/data/database/app_database.dart';
import 'package:clothing_factory/data/repositories/hr_repository.dart';
import 'package:clothing_factory/data/repositories/inventory_sales_repository.dart';
import 'package:clothing_factory/data/repositories/manufacturing_repository.dart';
import 'package:clothing_factory/data/repositories/treasury_repository.dart';
import 'package:clothing_factory/data/services/sql_dump_importer.dart';

void main() {
  late AppDatabase db;
  late TreasuryRepository treasury;
  late HrRepository hr;
  late ManufacturingRepository mfg;
  late InventorySalesRepository sales;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await db.ensureDefaultSeedData();
    treasury = TreasuryRepository(db);
    hr = HrRepository(db, treasury);
    mfg = ManufacturingRepository(db);
    sales = InventorySalesRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('seeds baseline settings, default user 1/1, and material_prices keys', () async {
    final user = await db.select(db.users).getSingle();
    final setting = await db.select(db.settings).getSingle();
    final matPrices = await db.select(db.materialPrices).get();

    expect(user.username, '1');
    expect(user.password, '1');
    expect(setting.factoryName, 'مصنع الملابس');
    expect(matPrices.length, 4);
  });

  test('employee advance take/repay syncs treasury and payroll transactions', () async {
    final empId = await hr.saveEmployee(
      name: 'محمد أحمد',
      workingHours: 8,
      dailySalary: 200,
      employeeType: 'regular',
      gender: 'male',
    );
    expect(empId, 'E0001');

    // Take 500 => creates daily_expenses entry
    final takeId = await hr.saveEmployeeAdvance(
      employeeId: empId,
      amount: 500,
      type: 'take',
      dateStr: '2026-11-15 10:00:00',
    );
    var exps = await db.select(db.dailyExpenses).get();
    expect(exps.length, 1);
    expect(exps.first.amount, 500);
    expect(exps.first.sourceTable, 'employee_advances');

    // Repay via salary => adds salary_transactions deduction
    await hr.saveEmployeeAdvance(
      employeeId: empId,
      amount: 200,
      type: 'repay',
      repayMethod: 'salary',
      salaryDeductionDate: '2026-11-16',
      dateStr: '2026-11-16 10:00:00',
    );
    final salTx = await db.select(db.salaryTransactions).get();
    expect(salTx.length, 1);
    expect(salTx.first.type, 'deduction');
    expect(salTx.first.amount, 200);

    // Delete initial take => cleans linked daily_expenses
    await hr.deleteEmployeeAdvance(takeId);
    exps = await db.select(db.dailyExpenses).get();
    expect(exps, isEmpty);
  });

  test('worker pay statement includes paid leave, attendance, Friday leave, and absence', () async {
    final employeeId = await hr.saveEmployee(
      name: 'عامل التقرير',
      workingHours: 8,
      dailySalary: 160,
      employeeType: 'regular',
      gender: 'male',
      transportAmount: 12,
    );
    await hr.saveAttendance(
      employeeId: employeeId,
      checkIn: DateTime(2026, 12, 16, 8),
      attendanceType: 'paid_leave',
    );
    await hr.saveAttendance(
      employeeId: employeeId,
      checkIn: DateTime(2026, 12, 17, 8),
      checkOut: DateTime(2026, 12, 17, 16),
    );

    final statement = await hr.getRegularWorkerPayStatement(
      employeeId: employeeId,
      start: DateTime(2026, 12, 16),
      end: DateTime(2026, 12, 19),
    );

    expect(statement, isNotNull);
    expect(statement!.days.map((day) => day.status), ['present', 'present', 'leave', 'absent']);
    expect(statement.days[0].transportAmount, 12);
    expect(statement.days[2].checkIn, isNull);
    expect(statement.days[3].checkIn, isNull);
  });

  test('regular employee report excludes Fridays, late workers, and production workers', () async {
    final punctualId = await hr.saveEmployee(
      name: 'عامل منتظم',
      workingHours: 8,
      dailySalary: 200,
      employeeType: 'regular',
      gender: 'male',
    );
    final lateId = await hr.saveEmployee(
      name: 'عامل متأخر',
      workingHours: 8,
      dailySalary: 200,
      employeeType: 'regular',
      gender: 'male',
    );
    final productionId = await hr.saveEmployee(
      name: 'عامل إنتاج',
      workingHours: 8,
      dailySalary: 200,
      employeeType: 'production',
      gender: 'male',
    );

    final workdays = [
      DateTime(2026, 12, 14),
      DateTime(2026, 12, 15),
      DateTime(2026, 12, 16),
      DateTime(2026, 12, 17),
      DateTime(2026, 12, 19),
    ];
    for (final date in workdays) {
      await hr.saveAttendance(
        employeeId: punctualId,
        checkIn: DateTime(date.year, date.month, date.day, 8),
        checkOut: DateTime(date.year, date.month, date.day, 16),
      );
      await hr.saveAttendance(
        employeeId: lateId,
        checkIn: DateTime(date.year, date.month, date.day, date.day == 16 ? 9 : 8),
        checkOut: DateTime(date.year, date.month, date.day, 16),
      );
      await hr.saveAttendance(
        employeeId: productionId,
        checkIn: DateTime(date.year, date.month, date.day, 8),
        checkOut: DateTime(date.year, date.month, date.day, 16),
      );
    }

    final regularEmployees = await hr.findRegularAttendanceEmployees(
      start: DateTime(2026, 12, 14),
      end: DateTime(2026, 12, 19),
    );

    expect(regularEmployees.map((row) => row.employee.id), [punctualId]);
    expect(regularEmployees.single.attendedDays, 5);
  });

  test('factory returns merge duplicate key and resolve global vs specific pricing', () async {
    final fid = await mfg.saveFactory(name: 'مصنع النور');
    await mfg.upsertGlobalItemPrice('تيشيرت', 15);
    await mfg.upsertFactorySpecificItemPrice(
      factoryId: fid,
      itemName: 'تيشيرت',
      pricePerUnit: 18,
    );

    await mfg.saveFactoryReturn(
      factoryId: fid,
      itemName: 'تيشيرت قطن',
      quantity: 40,
      dateStr: '2026-11-20',
    );
    await mfg.saveFactoryReturn(
      factoryId: fid,
      itemName: 'تيشيرت قطن',
      quantity: 60,
      dateStr: '2026-11-20',
    );

    final ledger = await mfg.getFactoryLedger(fid);
    expect(ledger.returns.length, 1);
    expect(ledger.returns.first.quantity, 100);
    expect(ledger.returns.first.pricePerUnit, 18);
    expect(ledger.netPayable, 1800);
  });

  test('special invoice posts automatic debit entry to client account', () async {
    final cid = await sales.saveSpecialClient(name: 'شركة الهدى');
    final invId = await sales.saveSpecialInvoice(
      clientId: cid,
      saleDate: '2026-11-22',
      discountAmount: 100,
      lines: const [
        InvoiceLineInput(
          productName: 'طقم أطفال',
          sacks: 1,
          sackDozens: 2,
          pieces: 0,
          unitPrice: 50,
        ),
      ],
    );
    // 1 * 2 * 12 = 24 pcs * 50 = 1200 - 100 = 1100
    final entries = await sales.watchClientAccountEntries(cid).first;
    expect(entries.length, 1);
    expect(entries.first.relatedInvoiceId, invId);
    expect(entries.first.direction, 'debit');
    expect(entries.first.amount, 1100);
  });

  test('imports MySQL INSERT dump cleanly into SQLite tables', () async {
    const sampleDump = '''
-- MySQL sample dump
INSERT INTO `suppliers` (`id`, `name`, `phone`) VALUES
(10, 'مورد الغزل', '0100000001'),
(11, 'مورد الأقمشة', '0100000002');
INSERT INTO `raw_materials` (`id`, `name`, `quantity`, `unit`, `supplier_name`) VALUES
(5, 'قطن مصري', 250.5, 'كيلو', 'مورد الغزل');
''';
    final report = await SqlDumpImporter.importMySqlDump(db: db, sqlContent: sampleDump);
    expect(report.tableRowCounts['suppliers'], 2);
    expect(report.tableRowCounts['raw_materials'], 1);

    final sups = await db.select(db.suppliers).get();
    expect(sups.length, 2);
  });
}
