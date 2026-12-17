import 'package:drift/drift.dart';

import '../../domain/logic/factory_ledger_calculator.dart';
import '../../domain/logic/formatters.dart';
import '../database/app_database.dart';

/// Executive KPIs displayed on `home.php` equivalent screen.
class DashboardKpiSummary {
  const DashboardKpiSummary({
    required this.periodLabel,
    required this.activeEmployees,
    required this.presentToday,
    required this.paidLeaveToday,
    required this.attendanceRatePercent,
    required this.employeeReceivables,
    required this.employeePayables,
    required this.treasuryIncome,
    required this.treasuryExpenses,
    required this.treasuryRemaining,
    required this.salesTotal,
    required this.invoiceCount,
    required this.recentInvoices,
    required this.recentExpenses,
    required this.lowStockProducts,
    required this.cashFlowChartPoints,
  });

  final String periodLabel;
  final int activeEmployees;
  final int presentToday;
  final int paidLeaveToday;
  final double attendanceRatePercent;
  final double employeeReceivables;
  final double employeePayables;
  final double treasuryIncome;
  final double treasuryExpenses;
  final double treasuryRemaining;
  final double salesTotal;
  final int invoiceCount;
  final List<ClientInvoiceRecord> recentInvoices;
  final List<DailyExpenseRecord> recentExpenses;
  final List<ProductRecord> lowStockProducts;
  final List<({String label, double income, double expense})> cashFlowChartPoints;
}

/// Aggregated debt/receivable balance for either a sewing factory or a supplier.
class UnifiedDebtEntity {
  const UnifiedDebtEntity({
    required this.entityType,
    required this.entityId,
    required this.name,
    required this.phone,
    required this.totalDeposits,
    required this.totalWithdrawals,
  });

  final String entityType; // 'factory' or 'supplier'
  final int entityId;
  final String name;
  final String phone;
  final double totalDeposits;
  final double totalWithdrawals;

  /// Positive = receivable ("لنا عند الغير"), Negative = payable debt ("علينا للغير").
  double get balance => totalDeposits - totalWithdrawals;
}

/// Single debt/advance movement line in unified debt details view.
class DebtMovementRow {
  const DebtMovementRow({
    required this.id,
    required this.entityType,
    required this.entityId,
    required this.type,
    required this.repayMethod,
    required this.amount,
    required this.date,
    required this.notes,
  });

  final int id;
  final String entityType;
  final int entityId;
  final String type; // 'deposit' | 'withdrawal'
  final String repayMethod; // 'daily' | 'advances_only'
  final double amount;
  final String date;
  final String? notes;
}

/// Manages treasury inflows/outflows, supplier advances, unified debts, and dashboard metrics.
class TreasuryRepository {
  TreasuryRepository(this._db);

  final AppDatabase _db;

  /// Shared helper syncing linked cash rows in `daily_expenses` or `daily_income`.
  Future<void> syncAdvanceCashEntry({
    required String targetTable, // 'daily_expenses' or 'daily_income'
    required String sourceTable,
    required int sourceId,
    required double amount,
    required String description,
    required String dateStr,
  }) async {
    await deleteLinkedCashEntry(sourceTable: sourceTable, sourceId: sourceId);
    if (targetTable == 'daily_expenses') {
      await _db
          .into(_db.dailyExpenses)
          .insert(
            DailyExpensesCompanion.insert(
              description: description,
              amount: Value(amount),
              date: dateStr,
              sourceTable: Value(sourceTable),
              sourceId: Value(sourceId),
            ),
          );
    } else {
      await _db
          .into(_db.dailyIncome)
          .insert(
            DailyIncomeCompanion.insert(
              amount: Value(amount),
              notes: Value(description),
              date: dateStr,
              sourceTable: Value(sourceTable),
              sourceId: Value(sourceId),
            ),
          );
    }
  }

  /// Removes any linked cash row in `daily_expenses` and `daily_income`.
  Future<void> deleteLinkedCashEntry({
    required String sourceTable,
    required int sourceId,
  }) async {
    await (_db.delete(
      _db.dailyExpenses,
    )..where((t) => t.sourceTable.equals(sourceTable) & t.sourceId.equals(sourceId))).go();
    await (_db.delete(
      _db.dailyIncome,
    )..where((t) => t.sourceTable.equals(sourceTable) & t.sourceId.equals(sourceId))).go();
  }

  // ===================== DAILY EXPENSES & INCOME =====================

  Stream<List<DailyExpenseRecord>> watchExpensesInRange(DateTime start, DateTime end) {
    final s = AppFormatters.formatDateTime(start);
    final e = AppFormatters.formatDateTime(end);
    return (_db.select(_db.dailyExpenses)
          ..where((t) => t.date.isBiggerOrEqualValue(s) & t.date.isSmallerOrEqualValue(e))
          ..orderBy([(t) => OrderingTerm.desc(t.date), (t) => OrderingTerm.desc(t.id)]))
        .watch();
  }

  Stream<List<DailyIncomeRecord>> watchIncomeInRange(DateTime start, DateTime end) {
    final s = AppFormatters.formatDateTime(start);
    final e = AppFormatters.formatDateTime(end);
    return (_db.select(_db.dailyIncome)
          ..where((t) => t.date.isBiggerOrEqualValue(s) & t.date.isSmallerOrEqualValue(e))
          ..orderBy([(t) => OrderingTerm.desc(t.date), (t) => OrderingTerm.desc(t.id)]))
        .watch();
  }

  Future<int> addExpense({
    required String description,
    required double amount,
    required String dateStr,
    bool isCashWalletNote = false,
  }) async {
    final finalDesc = isCashWalletNote
        ? FactoryLedgerCalculator.withCashWalletPrefix(description)
        : description.trim();
    return _db
        .into(_db.dailyExpenses)
        .insert(
          DailyExpensesCompanion.insert(
            description: finalDesc,
            amount: Value(amount),
            date: dateStr,
          ),
        );
  }

  Future<void> updateExpense({
    required int id,
    required String description,
    required double amount,
    required String dateStr,
  }) async {
    final existing = await (_db.select(
      _db.dailyExpenses,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (existing == null) return;
    final finalDesc = FactoryLedgerCalculator.isCashWalletExpense(existing.description)
        ? FactoryLedgerCalculator.withCashWalletPrefix(description)
        : description.trim();
    await (_db.update(_db.dailyExpenses)..where((t) => t.id.equals(id))).write(
      DailyExpensesCompanion(
        description: Value(finalDesc),
        amount: Value(amount),
        date: Value(dateStr),
      ),
    );
  }

  Future<void> deleteExpense(int id) async {
    final row = await (_db.select(
      _db.dailyExpenses,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (row != null && row.sourceTable != null && row.sourceId != null) {
      throw StateError(
        'هذا البند مرتبط تلقائياً بسجل من قسم (${row.sourceTable}). يرجى تعديله أو حذفه من شاشة السلفة الأصلية.',
      );
    }
    await (_db.delete(_db.dailyExpenses)..where((t) => t.id.equals(id))).go();
  }

  Future<int> addIncome({
    required double amount,
    required String notes,
    required String dateStr,
  }) {
    return _db
        .into(_db.dailyIncome)
        .insert(
          DailyIncomeCompanion.insert(
            amount: Value(amount),
            notes: Value(notes.trim().isEmpty ? null : notes.trim()),
            date: dateStr,
          ),
        );
  }

  Future<void> updateIncome({
    required int id,
    required double amount,
    required String notes,
    required String dateStr,
  }) {
    return (_db.update(_db.dailyIncome)..where((t) => t.id.equals(id))).write(
      DailyIncomeCompanion(
        amount: Value(amount),
        notes: Value(notes.trim().isEmpty ? null : notes.trim()),
        date: Value(dateStr),
      ),
    );
  }

  Future<void> deleteIncome(int id) async {
    final row = await (_db.select(
      _db.dailyIncome,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (row != null && row.sourceTable != null && row.sourceId != null) {
      throw StateError(
        'هذا الإيراد مرتبط تلقائياً بسلفة (${row.sourceTable}). يرجى تعديله أو حذفه من قسم السلف الأصلي.',
      );
    }
    await (_db.delete(_db.dailyIncome)..where((t) => t.id.equals(id))).go();
  }

  // ===================== SUPPLIERS & SUPPLIER ADVANCES =====================

  Stream<List<SupplierRecord>> watchSuppliers() {
    return (_db.select(_db.suppliers)..orderBy([(t) => OrderingTerm.asc(t.name)])).watch();
  }

  Future<int> saveSupplier({int? id, required String name, String? phone}) async {
    final cleanName = name.trim();
    final cleanPhone = phone?.trim();
    if (id == null) {
      return _db
          .into(_db.suppliers)
          .insert(
            SuppliersCompanion.insert(
              name: cleanName,
              phone: Value(cleanPhone),
            ),
          );
    }
    await (_db.update(_db.suppliers)..where((t) => t.id.equals(id))).write(
      SuppliersCompanion(name: Value(cleanName), phone: Value(cleanPhone)),
    );
    return id;
  }

  Future<void> deleteSupplier(int id) async {
    await _db.transaction(() async {
      final advances = await (_db.select(
        _db.supplierChildAdvances,
      )..where((t) => t.supplierId.equals(id))).get();
      for (final adv in advances) {
        await deleteLinkedCashEntry(sourceTable: 'supplier_child_advances', sourceId: adv.id);
      }
      await (_db.delete(_db.suppliers)..where((t) => t.id.equals(id))).go();
    });
  }

  Stream<List<SupplierChildAdvanceRecord>> watchSupplierAdvances(int supplierId) {
    return (_db.select(_db.supplierChildAdvances)
          ..where((t) => t.supplierId.equals(supplierId))
          ..orderBy([(t) => OrderingTerm.desc(t.date), (t) => OrderingTerm.asc(t.id)]))
        .watch();
  }

  Future<void> _resequenceSupplierAdvances(int supplierId) async {
    final list =
        await (_db.select(_db.supplierChildAdvances)
              ..where((t) => t.supplierId.equals(supplierId))
              ..orderBy([(t) => OrderingTerm.desc(t.date), (t) => OrderingTerm.asc(t.id)]))
            .get();
    for (int i = 0; i < list.length; i++) {
      await (_db.update(_db.supplierChildAdvances)..where((t) => t.id.equals(list[i].id))).write(
        SupplierChildAdvancesCompanion(advanceNumber: Value(i + 1)),
      );
    }
  }

  Future<int> saveSupplierAdvance({
    int? id,
    required int supplierId,
    required double amount,
    required String dateStr,
    String? notes,
    required String type, // 'deposit' | 'withdrawal'
    required String repayMethod, // 'daily' | 'advances_only'
  }) async {
    return _db.transaction(() async {
      final supplier = await (_db.select(
        _db.suppliers,
      )..where((t) => t.id.equals(supplierId))).getSingle();
      late int recordId;
      if (id == null) {
        recordId = await _db
            .into(_db.supplierChildAdvances)
            .insert(
              SupplierChildAdvancesCompanion.insert(
                supplierId: supplierId,
                amount: Value(amount),
                date: dateStr,
                notes: Value(notes),
                type: Value(type),
                repayMethod: Value(repayMethod),
              ),
            );
      } else {
        await (_db.update(_db.supplierChildAdvances)..where((t) => t.id.equals(id))).write(
          SupplierChildAdvancesCompanion(
            amount: Value(amount),
            date: Value(dateStr),
            notes: Value(notes),
            type: Value(type),
            repayMethod: Value(repayMethod),
          ),
        );
        recordId = id;
      }

      if (repayMethod == 'daily') {
        await syncAdvanceCashEntry(
          targetTable: type == 'deposit' ? 'daily_expenses' : 'daily_income',
          sourceTable: 'supplier_child_advances',
          sourceId: recordId,
          amount: amount,
          description: type == 'deposit'
              ? 'سُلفة للمورد: ${supplier.name}'
              : 'رد سلفة (مورد): ${supplier.name}',
          dateStr: dateStr,
        );
      } else {
        await deleteLinkedCashEntry(
          sourceTable: 'supplier_child_advances',
          sourceId: recordId,
        );
      }

      await _resequenceSupplierAdvances(supplierId);
      return recordId;
    });
  }

  Future<void> deleteSupplierAdvance(int id, int supplierId) async {
    await _db.transaction(() async {
      await deleteLinkedCashEntry(sourceTable: 'supplier_child_advances', sourceId: id);
      await (_db.delete(_db.supplierChildAdvances)..where((t) => t.id.equals(id))).go();
      await _resequenceSupplierAdvances(supplierId);
    });
  }

  // ===================== UNIFIED DEBTS & RECEIVABLES =====================

  Future<List<UnifiedDebtEntity>> getUnifiedDebtEntities() async {
    final factoriesList = await _db.select(_db.factories).get();
    final fAdvList = await _db.select(_db.factoryCashAdvances).get();

    final suppliersList = await _db.select(_db.suppliers).get();
    final sAdvList = await _db.select(_db.supplierChildAdvances).get();

    final entities = <UnifiedDebtEntity>[];

    for (final f in factoriesList) {
      double dep = 0;
      double wd = 0;
      for (final a in fAdvList.where((e) => e.factoryId == f.id)) {
        if (a.type == 'withdrawal') {
          wd += a.amount;
        } else {
          dep += a.amount;
        }
      }
      if (dep > 0 || wd > 0) {
        entities.add(
          UnifiedDebtEntity(
            entityType: 'factory',
            entityId: f.id,
            name: f.name,
            phone: f.phone ?? '-',
            totalDeposits: dep,
            totalWithdrawals: wd,
          ),
        );
      }
    }

    for (final s in suppliersList) {
      double dep = 0;
      double wd = 0;
      for (final a in sAdvList.where((e) => e.supplierId == s.id)) {
        if (a.type == 'withdrawal') {
          wd += a.amount;
        } else {
          dep += a.amount;
        }
      }
      if (dep > 0 || wd > 0) {
        entities.add(
          UnifiedDebtEntity(
            entityType: 'supplier',
            entityId: s.id,
            name: s.name,
            phone: s.phone ?? '-',
            totalDeposits: dep,
            totalWithdrawals: wd,
          ),
        );
      }
    }

    entities.sort((a, b) => b.balance.abs().compareTo(a.balance.abs()));
    return entities;
  }

  Future<List<DebtMovementRow>> getDebtMovements({
    required String entityType,
    required int entityId,
  }) async {
    if (entityType == 'factory') {
      final rows =
          await (_db.select(_db.factoryCashAdvances)
                ..where((t) => t.factoryId.equals(entityId))
                ..orderBy([(t) => OrderingTerm.desc(t.date), (t) => OrderingTerm.desc(t.id)]))
              .get();
      return rows
          .map(
            (r) => DebtMovementRow(
              id: r.id,
              entityType: 'factory',
              entityId: entityId,
              type: r.type,
              repayMethod: r.repayMethod,
              amount: r.amount,
              date: r.date,
              notes: r.notes,
            ),
          )
          .toList();
    } else {
      final rows =
          await (_db.select(_db.supplierChildAdvances)
                ..where((t) => t.supplierId.equals(entityId))
                ..orderBy([(t) => OrderingTerm.desc(t.date), (t) => OrderingTerm.desc(t.id)]))
              .get();
      return rows
          .map(
            (r) => DebtMovementRow(
              id: r.id,
              entityType: 'supplier',
              entityId: entityId,
              type: r.type,
              repayMethod: r.repayMethod,
              amount: r.amount,
              date: r.date,
              notes: r.notes,
            ),
          )
          .toList();
    }
  }

  Future<void> addFactoryCashAdvance({
    required int factoryId,
    required double amount,
    required String dateStr,
    String? notes,
    required String type, // 'deposit' | 'withdrawal'
    required String repayMethod, // 'daily' | 'advances_only'
  }) async {
    await _db.transaction(() async {
      final factory = await (_db.select(
        _db.factories,
      )..where((t) => t.id.equals(factoryId))).getSingle();
      final id = await _db
          .into(_db.factoryCashAdvances)
          .insert(
            FactoryCashAdvancesCompanion.insert(
              factoryId: factoryId,
              amount: Value(amount),
              date: dateStr,
              notes: Value(notes),
              type: Value(type),
              repayMethod: Value(repayMethod),
            ),
          );
      if (repayMethod == 'daily') {
        await syncAdvanceCashEntry(
          targetTable: type == 'deposit' ? 'daily_expenses' : 'daily_income',
          sourceTable: 'factory_cash_advances',
          sourceId: id,
          amount: amount,
          description: type == 'deposit'
              ? 'سُلفة للمصنع: ${factory.name}'
              : 'رد سلفة (مصنع): ${factory.name}',
          dateStr: dateStr,
        );
      }
    });
  }

  Future<void> updateFactoryCashAdvance({
    required int id,
    required int factoryId,
    required double amount,
    required String dateStr,
    String? notes,
    required String type,
    required String repayMethod,
  }) async {
    await _db.transaction(() async {
      final factory = await (_db.select(
        _db.factories,
      )..where((t) => t.id.equals(factoryId))).getSingle();
      await (_db.update(_db.factoryCashAdvances)..where((t) => t.id.equals(id))).write(
        FactoryCashAdvancesCompanion(
          amount: Value(amount),
          date: Value(dateStr),
          notes: Value(notes),
          type: Value(type),
          repayMethod: Value(repayMethod),
        ),
      );
      if (repayMethod == 'daily') {
        await syncAdvanceCashEntry(
          targetTable: type == 'deposit' ? 'daily_expenses' : 'daily_income',
          sourceTable: 'factory_cash_advances',
          sourceId: id,
          amount: amount,
          description: type == 'deposit'
              ? 'سُلفة للمصنع: ${factory.name}'
              : 'رد سلفة (مصنع): ${factory.name}',
          dateStr: dateStr,
        );
      } else {
        await deleteLinkedCashEntry(sourceTable: 'factory_cash_advances', sourceId: id);
      }
    });
  }

  Future<void> deleteFactoryCashAdvance(int id) async {
    await _db.transaction(() async {
      await deleteLinkedCashEntry(sourceTable: 'factory_cash_advances', sourceId: id);
      await (_db.delete(_db.factoryCashAdvances)..where((t) => t.id.equals(id))).go();
    });
  }

  // ===================== OVERALL SUMMARY & DASHBOARD =====================

  /// Computes `overall_summary` totals for all factories (or a single [factoryId]) and expenses.
  Future<
    ({
      double totalReturns,
      double totalRewards,
      double totalAdvances,
      double totalDiscounts,
      double nonCashWalletExpenses,
      double factoriesNetTotal,
      double totalNet,
    })
  >
  getOverallSummary({
    required DateTime start,
    required DateTime end,
    int? factoryId,
  }) async {
    final sDate = AppFormatters.formatDate(start);
    final eDate = AppFormatters.formatDate(end);
    final sDt = AppFormatters.formatDateTime(start);
    final eDt = AppFormatters.formatDateTime(end);

    final returnsQ = _db.select(_db.factoryReturns)
      ..where((t) => t.date.isBiggerOrEqualValue(sDate) & t.date.isSmallerOrEqualValue(eDate));
    if (factoryId != null) returnsQ.where((t) => t.factoryId.equals(factoryId));
    final returnsList = await returnsQ.get();
    final totalReturns = returnsList.fold<double>(
      0,
      (acc, r) => acc + (r.quantity * r.pricePerUnit),
    );

    final rewardsQ = _db.select(_db.factoryRewards)
      ..where((t) => t.date.isBiggerOrEqualValue(sDate) & t.date.isSmallerOrEqualValue(eDate));
    if (factoryId != null) rewardsQ.where((t) => t.factoryId.equals(factoryId));
    final totalRewards = (await rewardsQ.get()).fold<double>(0, (acc, r) => acc + r.amount);

    final advQ = _db.select(_db.factoryAdvances)
      ..where((t) => t.date.isBiggerOrEqualValue(sDate) & t.date.isSmallerOrEqualValue(eDate));
    if (factoryId != null) advQ.where((t) => t.factoryId.equals(factoryId));
    final advList = await advQ.get();
    final totalAdvances = advList.fold<double>(0, (acc, a) {
      if (a.type == 'cash') return acc + (a.cashAmount ?? 0);
      return acc + ((a.threadQuantity ?? 0) * (a.threadPricePerKg ?? 0));
    });

    final discQ = _db.select(_db.factoryDiscounts)
      ..where((t) => t.date.isBiggerOrEqualValue(sDate) & t.date.isSmallerOrEqualValue(eDate));
    if (factoryId != null) discQ.where((t) => t.factoryId.equals(factoryId));
    final totalDiscounts = (await discQ.get()).fold<double>(0, (acc, d) => acc + d.amount);

    final expensesList = await (_db.select(
      _db.dailyExpenses,
    )..where((t) => t.date.isBiggerOrEqualValue(sDt) & t.date.isSmallerOrEqualValue(eDt))).get();
    final nonCashExp = expensesList
        .where((e) => !FactoryLedgerCalculator.isCashWalletExpense(e.description))
        .fold<double>(0, (acc, e) => acc + e.amount);

    final computed = FactoryLedgerCalculator.computeOverallSummary(
      totalReturns: totalReturns,
      totalRewards: totalRewards,
      totalAdvances: totalAdvances,
      totalDiscounts: totalDiscounts,
      nonCashWalletExpenses: nonCashExp,
    );

    return (
      totalReturns: totalReturns,
      totalRewards: totalRewards,
      totalAdvances: totalAdvances,
      totalDiscounts: totalDiscounts,
      nonCashWalletExpenses: computed.expensesSummary,
      factoriesNetTotal: computed.factoriesNetTotal,
      totalNet: computed.totalNet,
    );
  }

  /// Loads complete Home Executive Dashboard statistics matching `home.php` period filters.
  Future<DashboardKpiSummary> loadDashboardSummary(String period) async {
    final now = DateTime.now();
    late final ({DateTime start, DateTime end}) range;
    late final String periodLabel;
    switch (period) {
      case 'week':
        range = AppFormatters.currentWorkWeekRange(now);
        periodLabel = 'هذا الأسبوع (من السبت)';
      case 'month':
        range = AppFormatters.monthBounds(now);
        periodLabel = 'هذا الشهر';
      case 'today':
      default:
        range = AppFormatters.dayBounds(now);
        periodLabel = 'اليوم';
    }

    final todayBounds = AppFormatters.dayBounds(now);
    final todayPrefix = AppFormatters.formatDate(now);

    final activeEmps = await (_db.select(_db.employees)..where((t) => t.isDeleted.equals(0))).get();
    final todayAtt = await (_db.select(
      _db.attendance,
    )..where((t) => t.date.like('$todayPrefix%'))).get();

    final presentIds = <String>{};
    final paidLeaveIds = <String>{};
    for (final a in todayAtt) {
      if (a.employeeId == null) continue;
      if (a.attendanceType == 'paid_leave') {
        paidLeaveIds.add(a.employeeId!);
      } else {
        presentIds.add(a.employeeId!);
      }
    }
    final activeCount = activeEmps.length;
    final attRate = activeCount > 0 ? (presentIds.length / activeCount) * 100.0 : 0.0;

    // Employee net advance balances (splits receivables vs payables per employee)
    final allEmpAdv = await _db.select(_db.employeeAdvances).get();
    final Map<String, double> perEmpBal = <String, double>{};
    for (final adv in allEmpAdv) {
      if (adv.employeeId == null) continue;
      final delta = adv.type == 'take' ? adv.amount : -adv.amount;
      perEmpBal[adv.employeeId!] = (perEmpBal[adv.employeeId!] ?? 0) + delta;
    }
    double empReceivables = 0;
    double empPayables = 0;
    for (final bal in perEmpBal.values) {
      if (bal > 0) {
        empReceivables += bal;
      } else if (bal < 0) {
        empPayables += bal.abs();
      }
    }

    // Period treasury
    final sDt = AppFormatters.formatDateTime(range.start);
    final eDt = AppFormatters.formatDateTime(range.end);
    final incomePeriod = await (_db.select(
      _db.dailyIncome,
    )..where((t) => t.date.isBiggerOrEqualValue(sDt) & t.date.isSmallerOrEqualValue(eDt))).get();
    final expensesPeriod = await (_db.select(
      _db.dailyExpenses,
    )..where((t) => t.date.isBiggerOrEqualValue(sDt) & t.date.isSmallerOrEqualValue(eDt))).get();

    final totalIncome = incomePeriod.fold<double>(0, (acc, e) => acc + e.amount);
    final totalExp = expensesPeriod
        .where((e) => !FactoryLedgerCalculator.isCashWalletExpense(e.description))
        .fold<double>(0, (acc, e) => acc + e.amount);

    // Overall cumulative treasury balance across all time (exact live box balance)
    final allIncome = await _db.select(_db.dailyIncome).get();
    final allExp = await _db.select(_db.dailyExpenses).get();
    final liveIncome = allIncome.fold<double>(0, (acc, e) => acc + e.amount);
    final liveExp = allExp
        .where((e) => !FactoryLedgerCalculator.isCashWalletExpense(e.description))
        .fold<double>(0, (acc, e) => acc + e.amount);
    final remainingTreasury = FactoryLedgerCalculator.computeTreasuryBalance(
      totalIncome: liveIncome,
      totalNonCashWalletExpenses: liveExp,
    );

    // Sales in period (regular + special)
    final sDateOnly = AppFormatters.formatDate(range.start);
    final eDateOnly = AppFormatters.formatDate(range.end);
    final clientInvs =
        await (_db.select(_db.clientInvoices)..where(
              (t) =>
                  (t.saleDate.isBiggerOrEqualValue(sDateOnly) &
                  t.saleDate.isSmallerOrEqualValue('$eDateOnly 23:59:59')),
            ))
            .get();
    final specialInvs =
        await (_db.select(_db.specialInvoices)..where(
              (t) =>
                  (t.saleDate.isBiggerOrEqualValue(sDateOnly) &
                  t.saleDate.isSmallerOrEqualValue('$eDateOnly 23:59:59')),
            ))
            .get();

    final salesTotal =
        clientInvs.fold<double>(0, (acc, i) => acc + i.grandTotal) +
        specialInvs.fold<double>(0, (acc, i) => acc + i.grandTotal);

    final recentInvoices =
        await (_db.select(_db.clientInvoices)
              ..orderBy([(t) => OrderingTerm.desc(t.id)])
              ..limit(6))
            .get();
    final recentExpenses =
        await (_db.select(_db.dailyExpenses)
              ..orderBy([(t) => OrderingTerm.desc(t.date), (t) => OrderingTerm.desc(t.id)])
              ..limit(8))
            .get();
    final lowStock =
        await (_db.select(_db.products)
              ..where((t) => t.isDeleted.equals(0) & t.quantity.isSmallerOrEqualValue(10))
              ..orderBy([(t) => OrderingTerm.asc(t.quantity)])
              ..limit(8))
            .get();

    // Build 7-day cash flow points for the executive dashboard chart
    final chartPoints = <({String label, double income, double expense})>[];
    for (int offset = 6; offset >= 0; offset--) {
      final d = todayBounds.start.subtract(Duration(days: offset));
      final prefix = AppFormatters.formatDate(d);
      final dayInc = allIncome
          .where((i) => i.date.startsWith(prefix))
          .fold<double>(0, (acc, i) => acc + i.amount);
      final dayExp = allExp
          .where(
            (e) =>
                e.date.startsWith(prefix) &&
                !FactoryLedgerCalculator.isCashWalletExpense(e.description),
          )
          .fold<double>(0, (acc, e) => acc + e.amount);
      chartPoints.add((label: '${d.day}/${d.month}', income: dayInc, expense: dayExp));
    }

    return DashboardKpiSummary(
      periodLabel: periodLabel,
      activeEmployees: activeCount,
      presentToday: presentIds.length,
      paidLeaveToday: paidLeaveIds.length,
      attendanceRatePercent: attRate,
      employeeReceivables: empReceivables,
      employeePayables: empPayables,
      treasuryIncome: totalIncome,
      treasuryExpenses: totalExp,
      treasuryRemaining: remainingTreasury,
      salesTotal: salesTotal,
      invoiceCount: clientInvs.length + specialInvs.length,
      recentInvoices: recentInvoices,
      recentExpenses: recentExpenses,
      lowStockProducts: lowStock,
      cashFlowChartPoints: chartPoints,
    );
  }
}
