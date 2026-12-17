import 'package:drift/drift.dart';

/// Application and factory settings table (`settings`).
@DataClassName('SettingRecord')
class Settings extends Table {
  @override
  String get tableName => 'settings';

  IntColumn get id => integer()();
  TextColumn get factoryName => text().withDefault(const Constant('مصنع الملابس'))();
  TextColumn get logo => text().nullable()();
  TextColumn get themeColor => text().withDefault(const Constant('#1e3a8a'))();
  TextColumn get modulesEnabled => text().nullable()();
  TextColumn get productionRequiredCheckIn => text().nullable()();
  TextColumn get regularRequiredCheckIn => text().nullable()();
  TextColumn get invoicePasswordHash => text().nullable()();
  TextColumn get dangerColor => text().withDefault(const Constant('#ef4444'))();
  TextColumn get editColor => text().withDefault(const Constant('#f59e0b'))();
  TextColumn get saveColor => text().withDefault(const Constant('#10b981'))();
  TextColumn get addColor => text().withDefault(const Constant('#3b82f6'))();
  TextColumn get backgroundColor => text().withDefault(const Constant('#f8fafc'))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// System user accounts table (`users`).
@DataClassName('UserRecord')
class Users extends Table {
  @override
  String get tableName => 'users';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get username => text().unique()();
  TextColumn get password => text()();
}

/// Raw materials inventory table (`raw_materials`).
@DataClassName('RawMaterialRecord')
class RawMaterials extends Table {
  @override
  String get tableName => 'raw_materials';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  RealColumn get quantity => real().withDefault(const Constant(0))();
  TextColumn get unit => text()();
  TextColumn get supplierName => text().nullable()();
}

/// Finished products catalog table (`products`).
@DataClassName('ProductRecord')
class Products extends Table {
  @override
  String get tableName => 'products';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  IntColumn get quantity => integer().withDefault(const Constant(0))();
  TextColumn get productCode => text().nullable()();
  TextColumn get image => text().nullable()();
  IntColumn get isDeleted => integer().withDefault(const Constant(0))();
}

/// Local backup and Google Drive synchronization history (`sync_logs`).
@DataClassName('SyncLogRecord')
class SyncLogs extends Table {
  @override
  String get tableName => 'sync_logs';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get action => text()();
  TextColumn get provider => text()();
  TextColumn get fileName => text().nullable()();
  TextColumn get checksum => text().nullable()();
  TextColumn get status => text()();
  TextColumn get details => text().nullable()();
  TextColumn get createdAt => text()();
}
