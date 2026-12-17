import 'package:drift/drift.dart';

import '../../domain/logic/arabic_normalizer.dart';
import '../../domain/logic/factory_ledger_calculator.dart';
import '../../domain/logic/formatters.dart';
import '../database/app_database.dart';

/// Complete financial & production statement for a single sewing factory.
class FactoryLedgerSnapshot {
  const FactoryLedgerSnapshot({
    required this.factory,
    required this.outputs,
    required this.returns,
    required this.advances,
    required this.rewards,
    required this.discounts,
    required this.differences,
    required this.cashAdvances,
    required this.notes,
    required this.returnsTotalValue,
    required this.rewardsTotal,
    required this.advancesTotal,
    required this.discountsTotal,
    required this.netPayable,
  });

  final FactoryRecord factory;
  final List<FactoryOutputRecord> outputs;
  final List<FactoryReturnRecord> returns;
  final List<FactoryAdvanceRecord> advances;
  final List<FactoryRewardRecord> rewards;
  final List<FactoryDiscountRecord> discounts;
  final List<FactoryDifferenceRecord> differences;
  final List<FactoryCashAdvanceRecord> cashAdvances;
  final List<FactoryNoteRecord> notes;
  final double returnsTotalValue;
  final double rewardsTotal;
  final double advancesTotal;
  final double discountsTotal;
  final double netPayable;
}

/// Manages sewing factories, outputs, returns, advances, item/material pricing, rewards, discounts & diffs.
class ManufacturingRepository {
  ManufacturingRepository(this._db);

  final AppDatabase _db;

  Stream<List<FactoryRecord>> watchFactories() {
    return (_db.select(_db.factories)..orderBy([(t) => OrderingTerm.asc(t.name)])).watch();
  }

  Future<int> saveFactory({int? id, required String name, String? phone}) async {
    if (id == null) {
      return _db
          .into(_db.factories)
          .insert(
            FactoriesCompanion.insert(name: name.trim(), phone: Value(phone?.trim())),
          );
    }
    await (_db.update(_db.factories)..where((t) => t.id.equals(id))).write(
      FactoriesCompanion(name: Value(name.trim()), phone: Value(phone?.trim())),
    );
    return id;
  }

  Future<void> deleteFactory(int id) async {
    await _db.transaction(() async {
      // Remove any linked treasury entries from factory_cash_advances first.
      final cashAdvs = await (_db.select(
        _db.factoryCashAdvances,
      )..where((t) => t.factoryId.equals(id))).get();
      for (final c in cashAdvs) {
        await (_db.delete(_db.dailyExpenses)..where(
              (t) => t.sourceTable.equals('factory_cash_advances') & t.sourceId.equals(c.id),
            ))
            .go();
        await (_db.delete(_db.dailyIncome)..where(
              (t) => t.sourceTable.equals('factory_cash_advances') & t.sourceId.equals(c.id),
            ))
            .go();
      }
      await (_db.delete(_db.factories)..where((t) => t.id.equals(id))).go();
    });
  }

  // ===================== ITEM & MATERIAL PRICING =====================

  Future<Map<String, double>> getGlobalItemPricesMap() async {
    final rows = await _db.select(_db.factoryItemPrices).get();
    return {for (final r in rows) r.itemName: r.pricePerUnit};
  }

  Future<Map<String, double>> getFactorySpecificItemPricesMap(int factoryId) async {
    final rows = await (_db.select(
      _db.factorySpecificItemPrices,
    )..where((t) => t.factoryId.equals(factoryId))).get();
    return {for (final r in rows) r.itemName: r.pricePerUnit};
  }

  Stream<List<FactoryItemPriceRecord>> watchGlobalItemPrices() {
    return (_db.select(
      _db.factoryItemPrices,
    )..orderBy([(t) => OrderingTerm.asc(t.itemName)])).watch();
  }

  Future<void> upsertGlobalItemPrice(String itemName, double pricePerUnit) async {
    final clean = itemName.trim();
    final now = AppFormatters.formatDateTime(DateTime.now());
    final existing = await (_db.select(
      _db.factoryItemPrices,
    )..where((t) => t.itemName.equals(clean))).getSingleOrNull();
    if (existing == null) {
      await _db
          .into(_db.factoryItemPrices)
          .insert(
            FactoryItemPricesCompanion.insert(
              itemName: clean,
              pricePerUnit: Value(pricePerUnit),
              createdAt: now,
              updatedAt: now,
            ),
          );
    } else {
      await (_db.update(_db.factoryItemPrices)..where((t) => t.id.equals(existing.id))).write(
        FactoryItemPricesCompanion(pricePerUnit: Value(pricePerUnit), updatedAt: Value(now)),
      );
    }
  }

  Future<void> deleteGlobalItemPrice(int id) async {
    await (_db.delete(_db.factoryItemPrices)..where((t) => t.id.equals(id))).go();
  }

  Stream<List<FactorySpecificItemPriceRecord>> watchFactorySpecificPrices(int factoryId) {
    return (_db.select(_db.factorySpecificItemPrices)
          ..where((t) => t.factoryId.equals(factoryId))
          ..orderBy([(t) => OrderingTerm.asc(t.itemName)]))
        .watch();
  }

  Future<void> upsertFactorySpecificItemPrice({
    required int factoryId,
    required String itemName,
    required double pricePerUnit,
  }) async {
    final clean = itemName.trim();
    final now = AppFormatters.formatDateTime(DateTime.now());
    final existing = await (_db.select(
      _db.factorySpecificItemPrices,
    )..where((t) => t.factoryId.equals(factoryId) & t.itemName.equals(clean))).getSingleOrNull();
    if (existing == null) {
      await _db
          .into(_db.factorySpecificItemPrices)
          .insert(
            FactorySpecificItemPricesCompanion.insert(
              factoryId: factoryId,
              itemName: clean,
              pricePerUnit: Value(pricePerUnit),
              createdAt: now,
              updatedAt: now,
            ),
          );
    } else {
      await (_db.update(
        _db.factorySpecificItemPrices,
      )..where((t) => t.id.equals(existing.id))).write(
        FactorySpecificItemPricesCompanion(
          pricePerUnit: Value(pricePerUnit),
          updatedAt: Value(now),
        ),
      );
    }
  }

  Future<void> deleteFactorySpecificItemPrice(int id) async {
    await (_db.delete(_db.factorySpecificItemPrices)..where((t) => t.id.equals(id))).go();
  }

  Future<Map<String, double>> getGlobalMaterialPricesMap() async {
    final rows = await _db.select(_db.materialPrices).get();
    return {for (final r in rows) r.itemKey: r.price};
  }

  Future<Map<String, double>> getFactorySpecificMaterialPricesMap(int factoryId) async {
    final rows = await (_db.select(
      _db.factorySpecificMaterialPrices,
    )..where((t) => t.factoryId.equals(factoryId))).get();
    return {for (final r in rows) r.itemKey: r.price};
  }

  Future<void> setMaterialPrice({
    required String itemKey,
    required double price,
    int? factoryId,
  }) async {
    final now = AppFormatters.formatDateTime(DateTime.now());
    if (factoryId == null) {
      await _db
          .into(_db.materialPrices)
          .insert(
            MaterialPricesCompanion.insert(
              itemKey: itemKey,
              price: Value(price),
              updatedAt: now,
            ),
            mode: InsertMode.insertOrReplace,
          );
      return;
    }
    final existing = await (_db.select(
      _db.factorySpecificMaterialPrices,
    )..where((t) => t.factoryId.equals(factoryId) & t.itemKey.equals(itemKey))).getSingleOrNull();
    if (existing == null) {
      await _db
          .into(_db.factorySpecificMaterialPrices)
          .insert(
            FactorySpecificMaterialPricesCompanion.insert(
              factoryId: factoryId,
              itemKey: itemKey,
              price: Value(price),
              updatedAt: now,
            ),
          );
    } else {
      await (_db.update(
        _db.factorySpecificMaterialPrices,
      )..where((t) => t.id.equals(existing.id))).write(
        FactorySpecificMaterialPricesCompanion(price: Value(price), updatedAt: Value(now)),
      );
    }
  }

  Future<double> resolveReturnPricePerUnit({
    required int factoryId,
    required String itemName,
  }) async {
    final facPrices = await getFactorySpecificItemPricesMap(factoryId);
    final globalPrices = await getGlobalItemPricesMap();
    return FactoryLedgerCalculator.resolveItemPrice(
      itemName: itemName,
      factorySpecificPrices: facPrices,
      globalPrices: globalPrices,
    );
  }

  Future<double> resolveMaterialUnitPrice({
    required int factoryId,
    required String itemKey,
  }) async {
    final facPrices = await getFactorySpecificMaterialPricesMap(factoryId);
    final globalPrices = await getGlobalMaterialPricesMap();
    return FactoryLedgerCalculator.resolveMaterialPrice(
      itemKey: itemKey,
      factorySpecificPrices: facPrices,
      globalPrices: globalPrices,
    );
  }

  // ===================== LEDGER SNAPSHOT =====================

  Future<FactoryLedgerSnapshot> getFactoryLedger(
    int factoryId, {
    DateTime? start,
    DateTime? end,
  }) async {
    final factory = await (_db.select(
      _db.factories,
    )..where((t) => t.id.equals(factoryId))).getSingleOrNull();
    if (factory == null) {
      throw StateError('لم يتم العثور على المصنع المطلوب (#$factoryId)');
    }
    final sDate = start != null ? AppFormatters.formatDate(start) : null;
    final eDate = end != null ? AppFormatters.formatDate(end) : null;

    bool inRange(String d) {
      final dOnly = d.length >= 10 ? d.substring(0, 10) : d;
      if (sDate != null && dOnly.compareTo(sDate) < 0) return false;
      if (eDate != null && dOnly.compareTo(eDate) > 0) return false;
      return true;
    }

    final outputs =
        (await (_db.select(_db.factoryOutputs)
                  ..where((t) => t.factoryId.equals(factoryId))
                  ..orderBy([(t) => OrderingTerm.desc(t.date), (t) => OrderingTerm.desc(t.id)]))
                .get())
            .where((e) => inRange(e.date))
            .toList();

    final returns =
        (await (_db.select(_db.factoryReturns)
                  ..where((t) => t.factoryId.equals(factoryId))
                  ..orderBy([(t) => OrderingTerm.desc(t.date), (t) => OrderingTerm.desc(t.id)]))
                .get())
            .where((e) => inRange(e.date))
            .toList();

    final advances =
        (await (_db.select(_db.factoryAdvances)
                  ..where((t) => t.factoryId.equals(factoryId))
                  ..orderBy([(t) => OrderingTerm.desc(t.date), (t) => OrderingTerm.desc(t.id)]))
                .get())
            .where((e) => inRange(e.date))
            .toList();

    final rewards =
        (await (_db.select(_db.factoryRewards)
                  ..where((t) => t.factoryId.equals(factoryId))
                  ..orderBy([(t) => OrderingTerm.desc(t.date), (t) => OrderingTerm.desc(t.id)]))
                .get())
            .where((e) => inRange(e.date))
            .toList();

    final discounts =
        (await (_db.select(_db.factoryDiscounts)
                  ..where((t) => t.factoryId.equals(factoryId))
                  ..orderBy([(t) => OrderingTerm.desc(t.date), (t) => OrderingTerm.desc(t.id)]))
                .get())
            .where((e) => inRange(e.date))
            .toList();

    final differences =
        await (_db.select(_db.factoryDifferences)
              ..where((t) => t.factoryId.equals(factoryId))
              ..orderBy([(t) => OrderingTerm.desc(t.date), (t) => OrderingTerm.desc(t.id)]))
            .get();

    final cashAdvances =
        (await (_db.select(_db.factoryCashAdvances)
                  ..where((t) => t.factoryId.equals(factoryId))
                  ..orderBy([(t) => OrderingTerm.desc(t.date), (t) => OrderingTerm.desc(t.id)]))
                .get())
            .where((e) => inRange(e.date))
            .toList();

    final notes =
        await (_db.select(_db.factoryNotes)
              ..where((t) => t.factoryId.equals(factoryId))
              ..orderBy([(t) => OrderingTerm.desc(t.date), (t) => OrderingTerm.desc(t.id)]))
            .get();

    final returnsVal = returns.fold<double>(0, (acc, r) => acc + (r.quantity * r.pricePerUnit));
    final rewardsVal = rewards.fold<double>(0, (acc, r) => acc + r.amount);
    final advancesVal = advances.fold<double>(0, (acc, a) {
      if (a.type == 'cash') return acc + (a.cashAmount ?? 0);
      return acc + ((a.threadQuantity ?? 0) * (a.threadPricePerKg ?? 0));
    });
    final discountsVal = discounts.fold<double>(0, (acc, d) => acc + d.amount);
    final netPayable = FactoryLedgerCalculator.computeFactoryNetPayable(
      returnsTotal: returnsVal,
      rewardsTotal: rewardsVal,
      advancesTotal: advancesVal,
      discountsTotal: discountsVal,
    );

    return FactoryLedgerSnapshot(
      factory: factory,
      outputs: outputs,
      returns: returns,
      advances: advances,
      rewards: rewards,
      discounts: discounts,
      differences: differences,
      cashAdvances: cashAdvances,
      notes: notes,
      returnsTotalValue: returnsVal,
      rewardsTotal: rewardsVal,
      advancesTotal: advancesVal,
      discountsTotal: discountsVal,
      netPayable: netPayable,
    );
  }

  // ===================== OUTPUTS (خوارج) =====================

  Future<int> saveFactoryOutput({
    int? existingId,
    required int factoryId,
    required String itemName,
    required int quantity,
    required String dateStr,
    String? image,
    String? materialType,
    String? materialOther,
    String? materialUnit,
    double? materialQuantity,
    String? materialDate,
  }) async {
    final cleanItem = itemName.trim();
    if (existingId != null) {
      await (_db.update(_db.factoryOutputs)..where((t) => t.id.equals(existingId))).write(
        FactoryOutputsCompanion(
          itemName: Value(cleanItem),
          quantity: Value(quantity),
          date: Value(dateStr),
          image: Value(image),
          materialType: Value(materialType),
          materialOther: Value(materialOther),
          materialUnit: Value(materialUnit),
          materialQuantity: Value(materialQuantity),
          materialDate: Value(materialDate),
        ),
      );
      return existingId;
    }

    // Merge identical (factory_id, item_name, date)
    final existing =
        await (_db.select(_db.factoryOutputs)..where(
              (t) =>
                  t.factoryId.equals(factoryId) &
                  t.itemName.equals(cleanItem) &
                  t.date.equals(dateStr),
            ))
            .getSingleOrNull();
    if (existing != null) {
      await (_db.update(_db.factoryOutputs)..where((t) => t.id.equals(existing.id))).write(
        FactoryOutputsCompanion(
          quantity: Value(existing.quantity + quantity),
          image: Value(image ?? existing.image),
          materialType: Value(materialType ?? existing.materialType),
          materialOther: Value(materialOther ?? existing.materialOther),
          materialUnit: Value(materialUnit ?? existing.materialUnit),
          materialQuantity: Value(materialQuantity ?? existing.materialQuantity),
          materialDate: Value(materialDate ?? existing.materialDate),
        ),
      );
      return existing.id;
    }

    return _db
        .into(_db.factoryOutputs)
        .insert(
          FactoryOutputsCompanion.insert(
            factoryId: factoryId,
            itemName: cleanItem,
            quantity: Value(quantity),
            date: dateStr,
            image: Value(image),
            materialType: Value(materialType),
            materialOther: Value(materialOther),
            materialUnit: Value(materialUnit),
            materialQuantity: Value(materialQuantity),
            materialDate: Value(materialDate),
          ),
        );
  }

  Future<void> deleteFactoryOutput(int id) async {
    await (_db.delete(_db.factoryOutputs)..where((t) => t.id.equals(id))).go();
  }

  // ===================== RETURNS (راجع) =====================

  Future<int> saveFactoryReturn({
    int? existingId,
    required int factoryId,
    required String itemName,
    required int quantity,
    required String dateStr,
    double? manualPricePerUnit,
  }) async {
    final cleanItem = itemName.trim();
    final price =
        manualPricePerUnit ??
        await resolveReturnPricePerUnit(factoryId: factoryId, itemName: cleanItem);

    if (existingId != null) {
      await (_db.update(_db.factoryReturns)..where((t) => t.id.equals(existingId))).write(
        FactoryReturnsCompanion(
          itemName: Value(cleanItem),
          quantity: Value(quantity),
          date: Value(dateStr),
          pricePerUnit: Value(price),
        ),
      );
      return existingId;
    }

    // Merge identical (factory_id, item_name, date, price_per_unit)
    final existing =
        await (_db.select(_db.factoryReturns)..where(
              (t) =>
                  t.factoryId.equals(factoryId) &
                  t.itemName.equals(cleanItem) &
                  t.date.equals(dateStr) &
                  t.pricePerUnit.equals(price),
            ))
            .getSingleOrNull();
    if (existing != null) {
      await (_db.update(_db.factoryReturns)..where((t) => t.id.equals(existing.id))).write(
        FactoryReturnsCompanion(quantity: Value(existing.quantity + quantity)),
      );
      return existing.id;
    }

    return _db
        .into(_db.factoryReturns)
        .insert(
          FactoryReturnsCompanion.insert(
            factoryId: factoryId,
            itemName: cleanItem,
            quantity: Value(quantity),
            date: dateStr,
            pricePerUnit: Value(price),
          ),
        );
  }

  Future<void> deleteFactoryReturn(int id) async {
    await (_db.delete(_db.factoryReturns)..where((t) => t.id.equals(id))).go();
  }

  // ===================== FACTORY ADVANCES, REWARDS, DISCOUNTS, DIFFERENCES, NOTES =====================

  Future<int> saveFactoryAdvance({
    int? existingId,
    required int factoryId,
    required String type, // 'thread' | 'cash'
    String? threadColor,
    double? threadQuantity,
    double? threadPricePerKg,
    double? cashAmount,
    String? notes,
    required String dateStr,
  }) async {
    if (type == 'thread' &&
        threadColor == 'بكر ملفوف' &&
        threadQuantity != null &&
        threadQuantity % 1 != 0) {
      throw ArgumentError('كمية البكر الملفوف يجب أن تكون رقماً صحيحاً (بدون كسور)');
    }
    final companion = FactoryAdvancesCompanion(
      factoryId: Value(factoryId),
      type: Value(type),
      threadColor: Value(threadColor),
      threadQuantity: Value(threadQuantity),
      threadPricePerKg: Value(threadPricePerKg),
      cashAmount: Value(cashAmount),
      notes: Value(notes?.trim()),
      date: Value(dateStr),
    );
    if (existingId != null) {
      await (_db.update(
        _db.factoryAdvances,
      )..where((t) => t.id.equals(existingId))).write(companion);
      return existingId;
    }
    return _db.into(_db.factoryAdvances).insert(companion);
  }

  Future<void> deleteFactoryAdvance(int id) async {
    await (_db.delete(_db.factoryAdvances)..where((t) => t.id.equals(id))).go();
  }

  Future<void> saveFactoryReward({
    int? existingId,
    required int factoryId,
    required double amount,
    String? notes,
    required String dateStr,
  }) async {
    if (existingId == null) {
      await _db
          .into(_db.factoryRewards)
          .insert(
            FactoryRewardsCompanion.insert(
              factoryId: factoryId,
              amount: Value(amount),
              notes: Value(notes?.trim()),
              date: dateStr,
            ),
          );
    } else {
      await (_db.update(_db.factoryRewards)..where((t) => t.id.equals(existingId))).write(
        FactoryRewardsCompanion(
          amount: Value(amount),
          notes: Value(notes?.trim()),
          date: Value(dateStr),
        ),
      );
    }
  }

  Future<void> deleteFactoryReward(int id) async {
    await (_db.delete(_db.factoryRewards)..where((t) => t.id.equals(id))).go();
  }

  Future<void> saveFactoryDiscount({
    int? existingId,
    required int factoryId,
    required double amount,
    String? notes,
    required String dateStr,
  }) async {
    if (existingId == null) {
      await _db
          .into(_db.factoryDiscounts)
          .insert(
            FactoryDiscountsCompanion.insert(
              factoryId: factoryId,
              amount: Value(amount),
              notes: Value(notes?.trim()),
              date: dateStr,
            ),
          );
    } else {
      await (_db.update(_db.factoryDiscounts)..where((t) => t.id.equals(existingId))).write(
        FactoryDiscountsCompanion(
          amount: Value(amount),
          notes: Value(notes?.trim()),
          date: Value(dateStr),
        ),
      );
    }
  }

  Future<void> deleteFactoryDiscount(int id) async {
    await (_db.delete(_db.factoryDiscounts)..where((t) => t.id.equals(id))).go();
  }

  Future<void> calculateAndSaveDifference({
    int? existingId,
    required int factoryId,
    required String itemName,
    required int outputQuantity,
    required int returnQuantity,
    required String outputDate,
    required String calcDate,
  }) async {
    final diff = FactoryLedgerCalculator.computeFactoryDifference(
      outputQuantity: outputQuantity,
      returnQuantity: returnQuantity,
    );
    if (existingId == null) {
      await _db
          .into(_db.factoryDifferences)
          .insert(
            FactoryDifferencesCompanion.insert(
              factoryId: factoryId,
              itemName: itemName.trim(),
              outputQuantity: Value(outputQuantity),
              returnQuantity: Value(returnQuantity),
              difference: Value(diff),
              outputDate: outputDate,
              date: calcDate,
            ),
          );
    } else {
      await (_db.update(_db.factoryDifferences)..where((t) => t.id.equals(existingId))).write(
        FactoryDifferencesCompanion(
          itemName: Value(itemName.trim()),
          outputQuantity: Value(outputQuantity),
          returnQuantity: Value(returnQuantity),
          difference: Value(diff),
          outputDate: Value(outputDate),
          date: Value(calcDate),
        ),
      );
    }
  }

  Future<void> deleteFactoryDifference(int id) async {
    await (_db.delete(_db.factoryDifferences)..where((t) => t.id.equals(id))).go();
  }

  Future<void> addFactoryNote({
    required int factoryId,
    required String note,
    required String dateStr,
  }) async {
    await _db
        .into(_db.factoryNotes)
        .insert(
          FactoryNotesCompanion.insert(
            factoryId: factoryId,
            note: note.trim(),
            date: dateStr,
            createdAt: AppFormatters.formatDateTime(DateTime.now()),
          ),
        );
  }

  Future<void> deleteFactoryNote(int id) async {
    await (_db.delete(_db.factoryNotes)..where((t) => t.id.equals(id))).go();
  }

  /// Cross-factory quantities grouped by normalized first word (`factory_quantities_all_items`).
  Future<List<({String baseItem, int totalQuantity, double totalValue, int factoryCount})>>
  getAggregatedItemQuantities({DateTime? start, DateTime? end}) async {
    final allReturns = await _db.select(_db.factoryReturns).get();
    final sDate = start != null ? AppFormatters.formatDate(start) : null;
    final eDate = end != null ? AppFormatters.formatDate(end) : null;

    final grouped = <String, ({int qty, double val, Set<int> factories})>{};
    for (final r in allReturns) {
      if (sDate != null && r.date.compareTo(sDate) < 0) continue;
      if (eDate != null && r.date.compareTo(eDate) > 0) continue;
      final base = ArabicNormalizer.firstWord(r.itemName);
      if (base.isEmpty) continue;
      final prev = grouped[base];
      if (prev == null) {
        grouped[base] = (
          qty: r.quantity,
          val: r.quantity * r.pricePerUnit,
          factories: {r.factoryId},
        );
      } else {
        grouped[base] = (
          qty: prev.qty + r.quantity,
          val: prev.val + (r.quantity * r.pricePerUnit),
          factories: {...prev.factories, r.factoryId},
        );
      }
    }

    final list = grouped.entries
        .map(
          (e) => (
            baseItem: e.key,
            totalQuantity: e.value.qty,
            totalValue: e.value.val,
            factoryCount: e.value.factories.length,
          ),
        )
        .toList();
    list.sort((a, b) => b.totalQuantity.compareTo(a.totalQuantity));
    return list;
  }

  /// Cross-factory return totals summary (`factory_returns_all_factories`).
  Future<List<({FactoryRecord factory, int totalPieces, double totalValue})>>
  getAllFactoriesReturnsSummary({DateTime? start, DateTime? end}) async {
    final facs = await (_db.select(
      _db.factories,
    )..orderBy([(t) => OrderingTerm.asc(t.name)])).get();
    final rets = await _db.select(_db.factoryReturns).get();
    final sDate = start != null ? AppFormatters.formatDate(start) : null;
    final eDate = end != null ? AppFormatters.formatDate(end) : null;

    return facs.map((f) {
      final fRets = rets.where((r) {
        if (r.factoryId != f.id) return false;
        if (sDate != null && r.date.compareTo(sDate) < 0) return false;
        if (eDate != null && r.date.compareTo(eDate) > 0) return false;
        return true;
      });
      final qty = fRets.fold<int>(0, (acc, r) => acc + r.quantity);
      final val = fRets.fold<double>(0, (acc, r) => acc + (r.quantity * r.pricePerUnit));
      return (factory: f, totalPieces: qty, totalValue: val);
    }).toList();
  }
}
