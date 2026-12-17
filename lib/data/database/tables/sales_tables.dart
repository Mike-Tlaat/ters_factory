import 'package:drift/drift.dart';

import 'core_tables.dart';

/// Standard customer invoices header table (`client_invoices`).
@DataClassName('ClientInvoiceRecord')
class ClientInvoices extends Table {
  @override
  String get tableName => 'client_invoices';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get clientName => text()();
  TextColumn get clientPhone => text().nullable()();
  RealColumn get totalAmount => real().withDefault(const Constant(0))();
  RealColumn get discountAmount => real().withDefault(const Constant(0))();
  TextColumn get discountNote => text().nullable()();
  RealColumn get grandTotal => real().withDefault(const Constant(0))();
  TextColumn get saleDate => text()();
  TextColumn get images => text().nullable()();
  RealColumn get additionalAmount => real().withDefault(const Constant(0))();
  TextColumn get additionalAmountNote => text().nullable()();
}

/// Line items on standard customer invoices (`sold_products`).
@DataClassName('SoldProductRecord')
class SoldProducts extends Table {
  @override
  String get tableName => 'sold_products';

  IntColumn get id => integer().autoIncrement()();
  IntColumn get invoiceId => integer().references(
    ClientInvoices,
    #id,
    onDelete: KeyAction.cascade,
    onUpdate: KeyAction.cascade,
  )();
  IntColumn get productId => integer().nullable().references(
    Products,
    #id,
    onDelete: KeyAction.setNull,
    onUpdate: KeyAction.cascade,
  )();
  TextColumn get productName => text()();
  TextColumn get productCode => text().nullable()();
  IntColumn get quantity => integer().withDefault(const Constant(0))();
  RealColumn get unitPrice => real().withDefault(const Constant(0))();
  RealColumn get total => real().withDefault(const Constant(0))();
  IntColumn get sackDozens => integer().withDefault(const Constant(0))();
  IntColumn get sacks => integer().withDefault(const Constant(0))();
  IntColumn get dozens => integer().withDefault(const Constant(0))();
  IntColumn get pieces => integer().withDefault(const Constant(0))();
}

/// VIP / Private wholesale clients directory (`special_clients`).
@DataClassName('SpecialClientRecord')
class SpecialClients extends Table {
  @override
  String get tableName => 'special_clients';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().unique()();
  TextColumn get phone => text().nullable()();
  TextColumn get createdAt => text()();
}

/// Per-client custom product pricing catalog (`special_client_prices`).
@DataClassName('SpecialClientPriceRecord')
class SpecialClientPrices extends Table {
  @override
  String get tableName => 'special_client_prices';

  IntColumn get id => integer().autoIncrement()();
  IntColumn get clientId => integer().references(
    SpecialClients,
    #id,
    onDelete: KeyAction.cascade,
    onUpdate: KeyAction.cascade,
  )();
  TextColumn get itemName => text()();
  TextColumn get productCode => text().nullable()();
  RealColumn get pricePerUnit => real().withDefault(const Constant(0))();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();
}

/// Special client invoice headers (`special_invoices`).
@DataClassName('SpecialInvoiceRecord')
class SpecialInvoices extends Table {
  @override
  String get tableName => 'special_invoices';

  IntColumn get id => integer().autoIncrement()();
  IntColumn get clientId => integer().references(
    SpecialClients,
    #id,
    onDelete: KeyAction.cascade,
    onUpdate: KeyAction.cascade,
  )();
  RealColumn get totalAmount => real().withDefault(const Constant(0))();
  RealColumn get discountAmount => real().withDefault(const Constant(0))();
  TextColumn get discountNote => text().nullable()();
  RealColumn get grandTotal => real().withDefault(const Constant(0))();
  TextColumn get saleDate => text()();
  TextColumn get images => text().nullable()();
  RealColumn get additionalAmount => real().withDefault(const Constant(0))();
  TextColumn get additionalAmountNote => text().nullable()();
}

/// Line items on special client invoices (`special_sold_products`).
@DataClassName('SpecialSoldProductRecord')
class SpecialSoldProducts extends Table {
  @override
  String get tableName => 'special_sold_products';

  IntColumn get id => integer().autoIncrement()();
  IntColumn get invoiceId => integer().references(
    SpecialInvoices,
    #id,
    onDelete: KeyAction.cascade,
    onUpdate: KeyAction.cascade,
  )();
  IntColumn get priceId => integer().nullable().references(
    SpecialClientPrices,
    #id,
    onDelete: KeyAction.setNull,
    onUpdate: KeyAction.cascade,
  )();
  TextColumn get productName => text()();
  TextColumn get productCode => text().nullable()();
  IntColumn get sackDozens => integer().withDefault(const Constant(0))();
  IntColumn get sacks => integer().withDefault(const Constant(0))();
  IntColumn get dozens => integer().withDefault(const Constant(0))();
  IntColumn get pieces => integer().withDefault(const Constant(0))();
  IntColumn get quantity => integer().withDefault(const Constant(0))();
  RealColumn get unitPrice => real().withDefault(const Constant(0))();
  RealColumn get total => real().withDefault(const Constant(0))();
}

/// Account ledger movements for special clients (`special_client_account_entries`).
@DataClassName('SpecialClientAccountEntryRecord')
class SpecialClientAccountEntries extends Table {
  @override
  String get tableName => 'special_client_account_entries';

  IntColumn get id => integer().autoIncrement()();
  IntColumn get clientId => integer().references(
    SpecialClients,
    #id,
    onDelete: KeyAction.cascade,
    onUpdate: KeyAction.cascade,
  )();
  TextColumn get entryType => text()();
  TextColumn get direction => text()();
  RealColumn get amount => real().withDefault(const Constant(0))();
  IntColumn get relatedInvoiceId => integer().nullable().references(
    SpecialInvoices,
    #id,
    onDelete: KeyAction.cascade,
    onUpdate: KeyAction.cascade,
  )();
  TextColumn get notes => text().nullable()();
  TextColumn get createdAt => text()();
}

/// Share tokens for exporting/verifying special client account statements (`special_client_share_tokens`).
@DataClassName('SpecialClientShareTokenRecord')
class SpecialClientShareTokens extends Table {
  @override
  String get tableName => 'special_client_share_tokens';

  IntColumn get id => integer().autoIncrement()();
  IntColumn get clientId => integer().unique().references(
    SpecialClients,
    #id,
    onDelete: KeyAction.cascade,
    onUpdate: KeyAction.cascade,
  )();
  TextColumn get token => text().unique()();
  TextColumn get createdAt => text()();
}
