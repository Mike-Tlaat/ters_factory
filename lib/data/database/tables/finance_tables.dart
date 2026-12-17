import 'package:drift/drift.dart';

/// Daily treasury expenses & cash-wallet informational entries (`daily_expenses`).
@DataClassName('DailyExpenseRecord')
class DailyExpenses extends Table {
  @override
  String get tableName => 'daily_expenses';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get description => text()();
  RealColumn get amount => real().withDefault(const Constant(0))();
  TextColumn get date => text()();
  TextColumn get sourceTable => text().nullable()();
  IntColumn get sourceId => integer().nullable()();
}

/// Daily treasury cash inflows (`daily_income`).
@DataClassName('DailyIncomeRecord')
class DailyIncome extends Table {
  @override
  String get tableName => 'daily_income';

  IntColumn get id => integer().autoIncrement()();
  RealColumn get amount => real().withDefault(const Constant(0))();
  TextColumn get notes => text().nullable()();
  TextColumn get date => text()();
  TextColumn get sourceTable => text().nullable()();
  IntColumn get sourceId => integer().nullable()();
}

/// Raw material / external suppliers directory (`suppliers`).
@DataClassName('SupplierRecord')
class Suppliers extends Table {
  @override
  String get tableName => 'suppliers';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get phone => text().nullable()();
}

/// Supplier cash advances & repayments (`supplier_child_advances`).
@DataClassName('SupplierChildAdvanceRecord')
class SupplierChildAdvances extends Table {
  @override
  String get tableName => 'supplier_child_advances';

  IntColumn get id => integer().autoIncrement()();
  IntColumn get supplierId => integer().references(
    Suppliers,
    #id,
    onDelete: KeyAction.cascade,
    onUpdate: KeyAction.cascade,
  )();
  IntColumn get advanceNumber => integer().withDefault(const Constant(1))();
  RealColumn get amount => real().withDefault(const Constant(0))();
  TextColumn get date => text()();
  TextColumn get notes => text().nullable()();
  TextColumn get type => text().withDefault(const Constant('deposit'))();
  TextColumn get repayMethod => text().withDefault(const Constant('daily'))();
}

/// Legacy supplier purchase invoices table (`invoices`).
@DataClassName('LegacyInvoiceRecord')
class Invoices extends Table {
  @override
  String get tableName => 'invoices';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get supplierName => text()();
  TextColumn get supplierPhone => text().nullable()();
  RealColumn get totalAmount => real().withDefault(const Constant(0))();
  RealColumn get paidAmount => real().withDefault(const Constant(0))();
  RealColumn get remainingAmount => real().withDefault(const Constant(0))();
  TextColumn get invoiceDate => text()();
  TextColumn get images => text().nullable()();
}
