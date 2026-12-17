import 'package:drift/drift.dart';

import '../../domain/logic/arabic_normalizer.dart';
import '../../domain/logic/formatters.dart';
import '../../domain/logic/invoice_calculator.dart';
import '../database/app_database.dart';

/// Input line DTO used when creating or editing regular or special invoices.
class InvoiceLineInput {
  const InvoiceLineInput({
    this.productId,
    this.priceId,
    required this.productName,
    this.productCode,
    required this.sacks,
    required this.sackDozens,
    required this.pieces,
    required this.unitPrice,
  });

  final int? productId;
  final int? priceId;
  final String productName;
  final String? productCode;
  final int sacks;
  final int sackDozens;
  final int pieces;
  final double unitPrice;
}

/// Manages raw materials, finished products catalog, regular invoices, and special/private accounts.
class InventorySalesRepository {
  InventorySalesRepository(this._db);

  final AppDatabase _db;

  // ===================== RAW MATERIALS =====================

  Stream<List<RawMaterialRecord>> watchRawMaterials() {
    return (_db.select(_db.rawMaterials)..orderBy([(t) => OrderingTerm.asc(t.name)])).watch();
  }

  /// Adds/merges raw material on `(name, unit, supplierName)` matching PHP `raw_materials_add.php`.
  Future<int> saveRawMaterial({
    int? existingId,
    required String name,
    required double quantity,
    required String unit,
    String? supplierName,
  }) async {
    final cleanName = name.trim();
    final cleanUnit = unit.trim();
    final cleanSupplier = supplierName?.trim();

    if (existingId != null) {
      await (_db.update(_db.rawMaterials)..where((t) => t.id.equals(existingId))).write(
        RawMaterialsCompanion(
          name: Value(cleanName),
          quantity: Value(quantity),
          unit: Value(cleanUnit),
          supplierName: Value(cleanSupplier),
        ),
      );
      return existingId;
    }

    final existing =
        await (_db.select(_db.rawMaterials)..where(
              (t) =>
                  t.name.equals(cleanName) &
                  t.unit.equals(cleanUnit) &
                  (cleanSupplier == null
                      ? t.supplierName.isNull()
                      : t.supplierName.equals(cleanSupplier)),
            ))
            .getSingleOrNull();
    if (existing != null) {
      await (_db.update(_db.rawMaterials)..where((t) => t.id.equals(existing.id))).write(
        RawMaterialsCompanion(quantity: Value(existing.quantity + quantity)),
      );
      return existing.id;
    }

    return _db
        .into(_db.rawMaterials)
        .insert(
          RawMaterialsCompanion.insert(
            name: cleanName,
            quantity: Value(quantity),
            unit: cleanUnit,
            supplierName: Value(cleanSupplier),
          ),
        );
  }

  Future<void> deleteRawMaterial(int id) async {
    await (_db.delete(_db.rawMaterials)..where((t) => t.id.equals(id))).go();
  }

  // ===================== FINISHED PRODUCTS =====================

  Stream<List<ProductRecord>> watchProducts() {
    return (_db.select(_db.products)
          ..where((t) => t.isDeleted.equals(0))
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .watch();
  }

  Future<List<ProductRecord>> getProducts() {
    return (_db.select(_db.products)
          ..where((t) => t.isDeleted.equals(0))
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .get();
  }

  Future<int> saveProduct({
    int? existingId,
    required String name,
    required int quantity,
    String? productCode,
    String? image,
  }) async {
    final cleanName = name.trim();
    final cleanCode = productCode?.trim();
    if (existingId != null) {
      await (_db.update(_db.products)..where((t) => t.id.equals(existingId))).write(
        ProductsCompanion(
          name: Value(cleanName),
          quantity: Value(quantity),
          productCode: Value(cleanCode),
          image: Value(image),
        ),
      );
      return existingId;
    }

    final existing =
        await (_db.select(_db.products)..where(
              (t) =>
                  t.name.equals(cleanName) &
                  (cleanCode == null ? t.productCode.isNull() : t.productCode.equals(cleanCode)),
            ))
            .getSingleOrNull();
    if (existing != null) {
      final restoredQty = existing.isDeleted == 1 ? quantity : (existing.quantity + quantity);
      await (_db.update(_db.products)..where((t) => t.id.equals(existing.id))).write(
        ProductsCompanion(
          quantity: Value(restoredQty),
          isDeleted: const Value(0),
          image: Value(image ?? existing.image),
        ),
      );
      return existing.id;
    }

    return _db
        .into(_db.products)
        .insert(
          ProductsCompanion.insert(
            name: cleanName,
            quantity: Value(quantity),
            productCode: Value(cleanCode),
            image: Value(image),
          ),
        );
  }

  Future<void> softDeleteProduct(int id) async {
    await (_db.update(
      _db.products,
    )..where((t) => t.id.equals(id))).write(const ProductsCompanion(isDeleted: Value(1)));
  }

  Future<void> restoreProduct(int id) async {
    await (_db.update(
      _db.products,
    )..where((t) => t.id.equals(id))).write(const ProductsCompanion(isDeleted: Value(0)));
  }

  // ===================== REGULAR CLIENT INVOICES =====================

  Stream<List<ClientInvoiceRecord>> watchClientInvoices() {
    return (_db.select(
      _db.clientInvoices,
    )..orderBy([(t) => OrderingTerm.desc(t.saleDate), (t) => OrderingTerm.desc(t.id)])).watch();
  }

  Future<({ClientInvoiceRecord invoice, List<SoldProductRecord> lines})> getClientInvoiceDetails(
    int invoiceId,
  ) async {
    final inv = await (_db.select(
      _db.clientInvoices,
    )..where((t) => t.id.equals(invoiceId))).getSingle();
    final lines =
        await (_db.select(_db.soldProducts)
              ..where((t) => t.invoiceId.equals(invoiceId))
              ..orderBy([(t) => OrderingTerm.asc(t.id)]))
            .get();
    return (invoice: inv, lines: lines);
  }

  Future<int> saveClientInvoice({
    int? existingId,
    required String clientName,
    String? clientPhone,
    required String saleDate,
    double discountAmount = 0,
    String? discountNote,
    double additionalAmount = 0,
    String? additionalAmountNote,
    String? imagesJson,
    required List<InvoiceLineInput> lines,
  }) async {
    if (lines.isEmpty) {
      throw ArgumentError('يجب إضافة صنف واحد على الأقل للفاتورة');
    }

    final computed = lines.map((line) {
      final err = InvoiceCalculator.validatePackaging(
        sacks: line.sacks,
        sackDozens: line.sackDozens,
        pieces: line.pieces,
      );
      if (err != null) throw ArgumentError('${line.productName}: $err');
      return (
        input: line,
        calc: InvoiceCalculator.computeLine(
          sacks: line.sacks,
          sackDozens: line.sackDozens,
          pieces: line.pieces,
          unitPrice: line.unitPrice,
        ),
      );
    }).toList();

    final subtotal = computed.fold<double>(0, (acc, e) => acc + e.calc.lineTotal);
    final grandTotal = InvoiceCalculator.calculateGrandTotal(
      subtotal: subtotal,
      discountAmount: discountAmount,
      additionalAmount: additionalAmount,
    );

    return _db.transaction(() async {
      late int invoiceId;
      if (existingId == null) {
        invoiceId = await _db
            .into(_db.clientInvoices)
            .insert(
              ClientInvoicesCompanion.insert(
                clientName: clientName.trim(),
                clientPhone: Value(clientPhone?.trim()),
                totalAmount: Value(subtotal),
                discountAmount: Value(discountAmount),
                discountNote: Value(discountNote?.trim()),
                grandTotal: Value(grandTotal),
                saleDate: saleDate,
                images: Value(imagesJson),
                additionalAmount: Value(additionalAmount),
                additionalAmountNote: Value(additionalAmountNote?.trim()),
              ),
            );
      } else {
        await (_db.update(_db.clientInvoices)..where((t) => t.id.equals(existingId))).write(
          ClientInvoicesCompanion(
            clientName: Value(clientName.trim()),
            clientPhone: Value(clientPhone?.trim()),
            totalAmount: Value(subtotal),
            discountAmount: Value(discountAmount),
            discountNote: Value(discountNote?.trim()),
            grandTotal: Value(grandTotal),
            saleDate: Value(saleDate),
            images: Value(imagesJson),
            additionalAmount: Value(additionalAmount),
            additionalAmountNote: Value(additionalAmountNote?.trim()),
          ),
        );
        await (_db.delete(_db.soldProducts)..where((t) => t.invoiceId.equals(existingId))).go();
        invoiceId = existingId;
      }

      for (final row in computed) {
        await _db
            .into(_db.soldProducts)
            .insert(
              SoldProductsCompanion.insert(
                invoiceId: invoiceId,
                productId: Value(row.input.productId),
                productName: row.input.productName.trim(),
                productCode: Value(row.input.productCode?.trim()),
                quantity: Value(row.calc.totalPieces),
                unitPrice: Value(row.calc.unitPrice),
                total: Value(row.calc.lineTotal),
                sackDozens: Value(row.calc.sackDozens),
                sacks: Value(row.calc.sacks),
                dozens: Value(row.calc.dozens),
                pieces: Value(row.calc.pieces),
              ),
            );
      }
      return invoiceId;
    });
  }

  Future<void> deleteClientInvoice(int invoiceId) async {
    await (_db.delete(_db.clientInvoices)..where((t) => t.id.equals(invoiceId))).go();
  }

  // ===================== SPECIAL / PRIVATE CLIENT SALES & ACCOUNTS =====================

  Stream<List<SpecialClientRecord>> watchSpecialClients() {
    return (_db.select(_db.specialClients)..orderBy([(t) => OrderingTerm.asc(t.name)])).watch();
  }

  Future<SpecialClientRecord?> getSpecialClient(int clientId) {
    return (_db.select(_db.specialClients)..where((t) => t.id.equals(clientId))).getSingleOrNull();
  }

  Future<int> saveSpecialClient({int? id, required String name, String? phone}) async {
    final cleanName = name.trim();
    if (id == null) {
      return _db
          .into(_db.specialClients)
          .insert(
            SpecialClientsCompanion.insert(
              name: cleanName,
              phone: Value(phone?.trim()),
              createdAt: AppFormatters.formatDateTime(DateTime.now()),
            ),
          );
    }
    await (_db.update(_db.specialClients)..where((t) => t.id.equals(id))).write(
      SpecialClientsCompanion(name: Value(cleanName), phone: Value(phone?.trim())),
    );
    return id;
  }

  Stream<List<SpecialClientPriceRecord>> watchSpecialClientPrices(int clientId) {
    return (_db.select(_db.specialClientPrices)
          ..where((t) => t.clientId.equals(clientId))
          ..orderBy([(t) => OrderingTerm.asc(t.itemName)]))
        .watch();
  }

  Future<void> saveSpecialClientPrice({
    int? existingId,
    required int clientId,
    required String itemName,
    String? productCode,
    required double pricePerUnit,
  }) async {
    final now = AppFormatters.formatDateTime(DateTime.now());
    if (existingId == null) {
      await _db
          .into(_db.specialClientPrices)
          .insert(
            SpecialClientPricesCompanion.insert(
              clientId: clientId,
              itemName: itemName.trim(),
              productCode: Value(productCode?.trim()),
              pricePerUnit: Value(pricePerUnit),
              createdAt: now,
              updatedAt: now,
            ),
          );
    } else {
      await (_db.update(_db.specialClientPrices)..where((t) => t.id.equals(existingId))).write(
        SpecialClientPricesCompanion(
          itemName: Value(itemName.trim()),
          productCode: Value(productCode?.trim()),
          pricePerUnit: Value(pricePerUnit),
          updatedAt: Value(now),
        ),
      );
    }
  }

  Future<void> deleteSpecialClientPrice(int id) async {
    await (_db.delete(_db.specialClientPrices)..where((t) => t.id.equals(id))).go();
  }

  /// Resolves price item ID & rate for a special client by product code or Arabic-normalized name.
  Future<SpecialClientPriceRecord?> resolveSpecialPrice({
    required int clientId,
    required String productName,
    String? productCode,
  }) async {
    final catalog = await (_db.select(
      _db.specialClientPrices,
    )..where((t) => t.clientId.equals(clientId))).get();
    final cleanCode = productCode?.trim();
    if (cleanCode != null && cleanCode.isNotEmpty) {
      for (final p in catalog) {
        if ((p.productCode ?? '').trim().toLowerCase() == cleanCode.toLowerCase()) {
          return p;
        }
      }
    }
    final normName = ArabicNormalizer.normalize(productName);
    for (final p in catalog) {
      if (ArabicNormalizer.normalize(p.itemName) == normName) return p;
    }
    return null;
  }

  Stream<List<SpecialInvoiceRecord>> watchSpecialInvoices({int? clientId}) {
    final q = _db.select(_db.specialInvoices);
    if (clientId != null) q.where((t) => t.clientId.equals(clientId));
    q.orderBy([(t) => OrderingTerm.desc(t.saleDate), (t) => OrderingTerm.desc(t.id)]);
    return q.watch();
  }

  Future<
    ({
      SpecialInvoiceRecord invoice,
      SpecialClientRecord client,
      List<SpecialSoldProductRecord> lines,
    })
  >
  getSpecialInvoiceDetails(int invoiceId) async {
    final inv = await (_db.select(
      _db.specialInvoices,
    )..where((t) => t.id.equals(invoiceId))).getSingle();
    final client = await (_db.select(
      _db.specialClients,
    )..where((t) => t.id.equals(inv.clientId))).getSingle();
    final lines =
        await (_db.select(_db.specialSoldProducts)
              ..where((t) => t.invoiceId.equals(invoiceId))
              ..orderBy([(t) => OrderingTerm.asc(t.id)]))
            .get();
    return (invoice: inv, client: client, lines: lines);
  }

  /// Saves special invoice and automatically syncs debit entry in `special_client_account_entries`.
  Future<int> saveSpecialInvoice({
    int? existingId,
    required int clientId,
    required String saleDate,
    double discountAmount = 0,
    String? discountNote,
    double additionalAmount = 0,
    String? additionalAmountNote,
    String? imagesJson,
    required List<InvoiceLineInput> lines,
  }) async {
    if (lines.isEmpty) {
      throw ArgumentError('يجب إضافة صنف واحد على الأقل للفاتورة الخاصة');
    }

    final computed = lines.map((line) {
      final err = InvoiceCalculator.validatePackaging(
        sacks: line.sacks,
        sackDozens: line.sackDozens,
        pieces: line.pieces,
      );
      if (err != null) throw ArgumentError('${line.productName}: $err');
      return (
        input: line,
        calc: InvoiceCalculator.computeLine(
          sacks: line.sacks,
          sackDozens: line.sackDozens,
          pieces: line.pieces,
          unitPrice: line.unitPrice,
        ),
      );
    }).toList();

    final subtotal = computed.fold<double>(0, (acc, e) => acc + e.calc.lineTotal);
    final grandTotal = InvoiceCalculator.calculateGrandTotal(
      subtotal: subtotal,
      discountAmount: discountAmount,
      additionalAmount: additionalAmount,
    );

    return _db.transaction(() async {
      late int invoiceId;
      if (existingId == null) {
        invoiceId = await _db
            .into(_db.specialInvoices)
            .insert(
              SpecialInvoicesCompanion.insert(
                clientId: clientId,
                totalAmount: Value(subtotal),
                discountAmount: Value(discountAmount),
                discountNote: Value(discountNote?.trim()),
                grandTotal: Value(grandTotal),
                saleDate: saleDate,
                images: Value(imagesJson),
                additionalAmount: Value(additionalAmount),
                additionalAmountNote: Value(additionalAmountNote?.trim()),
              ),
            );
      } else {
        await (_db.update(_db.specialInvoices)..where((t) => t.id.equals(existingId))).write(
          SpecialInvoicesCompanion(
            clientId: Value(clientId),
            totalAmount: Value(subtotal),
            discountAmount: Value(discountAmount),
            discountNote: Value(discountNote?.trim()),
            grandTotal: Value(grandTotal),
            saleDate: Value(saleDate),
            images: Value(imagesJson),
            additionalAmount: Value(additionalAmount),
            additionalAmountNote: Value(additionalAmountNote?.trim()),
          ),
        );
        await (_db.delete(
          _db.specialSoldProducts,
        )..where((t) => t.invoiceId.equals(existingId))).go();
        invoiceId = existingId;
      }

      for (final row in computed) {
        await _db
            .into(_db.specialSoldProducts)
            .insert(
              SpecialSoldProductsCompanion.insert(
                invoiceId: invoiceId,
                priceId: Value(row.input.priceId),
                productName: row.input.productName.trim(),
                productCode: Value(row.input.productCode?.trim()),
                sackDozens: Value(row.calc.sackDozens),
                sacks: Value(row.calc.sacks),
                dozens: Value(row.calc.dozens),
                pieces: Value(row.calc.pieces),
                quantity: Value(row.calc.totalPieces),
                unitPrice: Value(row.calc.unitPrice),
                total: Value(row.calc.lineTotal),
              ),
            );
      }

      // Sync account debit entry
      final existingEntry = await (_db.select(
        _db.specialClientAccountEntries,
      )..where((t) => t.relatedInvoiceId.equals(invoiceId))).getSingleOrNull();
      if (existingEntry == null) {
        await _db
            .into(_db.specialClientAccountEntries)
            .insert(
              SpecialClientAccountEntriesCompanion.insert(
                clientId: clientId,
                entryType: 'invoice',
                direction: 'debit',
                amount: Value(grandTotal),
                relatedInvoiceId: Value(invoiceId),
                notes: Value('فاتورة مبيعات خاصة #$invoiceId'),
                createdAt: saleDate,
              ),
            );
      } else {
        await (_db.update(
          _db.specialClientAccountEntries,
        )..where((t) => t.id.equals(existingEntry.id))).write(
          SpecialClientAccountEntriesCompanion(
            clientId: Value(clientId),
            amount: Value(grandTotal),
            createdAt: Value(saleDate),
          ),
        );
      }
      return invoiceId;
    });
  }

  Future<void> deleteSpecialInvoice(int invoiceId) async {
    await (_db.delete(_db.specialInvoices)..where((t) => t.id.equals(invoiceId))).go();
  }

  Stream<List<SpecialClientAccountEntryRecord>> watchClientAccountEntries(int clientId) {
    return (_db.select(_db.specialClientAccountEntries)
          ..where((t) => t.clientId.equals(clientId))
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt), (t) => OrderingTerm.asc(t.id)]))
        .watch();
  }

  Future<void> addClientAccountEntry({
    required int clientId,
    required String entryType, // 'payment' | 'old_balance'
    required String direction, // 'debit' | 'credit'
    required double amount,
    String? notes,
    required String dateStr,
  }) async {
    await _db
        .into(_db.specialClientAccountEntries)
        .insert(
          SpecialClientAccountEntriesCompanion.insert(
            clientId: clientId,
            entryType: entryType,
            direction: direction,
            amount: Value(amount),
            notes: Value(notes?.trim()),
            createdAt: dateStr,
          ),
        );
  }

  Future<void> updateClientAccountEntry({
    required int entryId,
    required int clientId,
    required double amount,
    required String direction,
    required String dateStr,
    String? notes,
  }) async {
    final entry = await (_db.select(
      _db.specialClientAccountEntries,
    )..where((t) => t.id.equals(entryId) & t.clientId.equals(clientId))).getSingleOrNull();
    if (entry == null) throw StateError('الحركة المالية غير موجودة.');
    if (entry.entryType == 'invoice' || entry.relatedInvoiceId != null) {
      throw StateError('تعديل قيد الفاتورة يتم مباشرة من خلال تعديل الفاتورة نفسها.');
    }

    final time = entry.createdAt.contains(' ')
        ? entry.createdAt.substring(entry.createdAt.lastIndexOf(' ') + 1)
        : '00:00:00';
    final resolvedDirection = entry.entryType == 'payment' ? 'credit' : direction;
    await (_db.update(_db.specialClientAccountEntries)..where((t) => t.id.equals(entryId))).write(
      SpecialClientAccountEntriesCompanion(
        amount: Value(amount),
        direction: Value(resolvedDirection),
        notes: Value(notes?.trim()),
        createdAt: Value('${dateStr.substring(0, 10)} $time'),
      ),
    );
  }

  Future<void> deleteClientAccountEntry(int entryId) async {
    final row = await (_db.select(
      _db.specialClientAccountEntries,
    )..where((t) => t.id.equals(entryId))).getSingleOrNull();
    if (row != null && row.relatedInvoiceId != null) {
      throw StateError('حركة الفاتورة تُعدّل أو تُحذف من شاشة الفواتير الخاصة.');
    }
    await (_db.delete(_db.specialClientAccountEntries)..where((t) => t.id.equals(entryId))).go();
  }
}
