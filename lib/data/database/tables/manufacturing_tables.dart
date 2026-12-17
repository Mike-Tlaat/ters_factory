import 'package:drift/drift.dart';

/// Partner sewing factories table (`factories`).
@DataClassName('FactoryRecord')
class Factories extends Table {
  @override
  String get tableName => 'factories';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get phone => text().nullable()();
}

/// Items & raw materials dispatched out to a factory (`factory_outputs`).
@DataClassName('FactoryOutputRecord')
class FactoryOutputs extends Table {
  @override
  String get tableName => 'factory_outputs';

  IntColumn get id => integer().autoIncrement()();
  IntColumn get factoryId => integer().references(
    Factories,
    #id,
    onDelete: KeyAction.cascade,
    onUpdate: KeyAction.cascade,
  )();
  TextColumn get itemName => text()();
  IntColumn get quantity => integer().withDefault(const Constant(0))();
  TextColumn get date => text()();
  TextColumn get image => text().nullable()();
  TextColumn get materialType => text().nullable()();
  TextColumn get materialOther => text().nullable()();
  TextColumn get materialUnit => text().nullable()();
  RealColumn get materialQuantity => real().nullable()();
  TextColumn get materialDate => text().nullable()();
}

/// Thread/elastic & cash advances recorded inside factory ledger (`factory_advances`).
@DataClassName('FactoryAdvanceRecord')
class FactoryAdvances extends Table {
  @override
  String get tableName => 'factory_advances';

  IntColumn get id => integer().autoIncrement()();
  IntColumn get factoryId => integer().references(
    Factories,
    #id,
    onDelete: KeyAction.cascade,
    onUpdate: KeyAction.cascade,
  )();
  TextColumn get type => text()();
  TextColumn get threadColor => text().nullable()();
  RealColumn get threadQuantity => real().nullable()();
  RealColumn get threadPricePerKg => real().nullable()();
  RealColumn get cashAmount => real().nullable()();
  TextColumn get notes => text().nullable()();
  TextColumn get date => text()();
}

/// Finished sewn items returned from a factory (`factory_returns`).
@DataClassName('FactoryReturnRecord')
class FactoryReturns extends Table {
  @override
  String get tableName => 'factory_returns';

  IntColumn get id => integer().autoIncrement()();
  IntColumn get factoryId => integer().references(
    Factories,
    #id,
    onDelete: KeyAction.cascade,
    onUpdate: KeyAction.cascade,
  )();
  TextColumn get itemName => text()();
  IntColumn get quantity => integer().withDefault(const Constant(0))();
  TextColumn get date => text()();
  RealColumn get pricePerUnit => real().withDefault(const Constant(0))();
}

/// Financial deductions applied against a factory (`factory_discounts`).
@DataClassName('FactoryDiscountRecord')
class FactoryDiscounts extends Table {
  @override
  String get tableName => 'factory_discounts';

  IntColumn get id => integer().autoIncrement()();
  IntColumn get factoryId => integer().references(
    Factories,
    #id,
    onDelete: KeyAction.cascade,
    onUpdate: KeyAction.cascade,
  )();
  RealColumn get amount => real().withDefault(const Constant(0))();
  TextColumn get notes => text().nullable()();
  TextColumn get date => text()();
}

/// Financial rewards / bonuses credited to a factory (`factory_rewards`).
@DataClassName('FactoryRewardRecord')
class FactoryRewards extends Table {
  @override
  String get tableName => 'factory_rewards';

  IntColumn get id => integer().autoIncrement()();
  IntColumn get factoryId => integer().references(
    Factories,
    #id,
    onDelete: KeyAction.cascade,
    onUpdate: KeyAction.cascade,
  )();
  RealColumn get amount => real().withDefault(const Constant(0))();
  TextColumn get notes => text().nullable()();
  TextColumn get date => text()();
}

/// Output vs. return piece variance snapshots (`factory_differences`).
@DataClassName('FactoryDifferenceRecord')
class FactoryDifferences extends Table {
  @override
  String get tableName => 'factory_differences';

  IntColumn get id => integer().autoIncrement()();
  IntColumn get factoryId => integer().references(
    Factories,
    #id,
    onDelete: KeyAction.cascade,
    onUpdate: KeyAction.cascade,
  )();
  TextColumn get itemName => text()();
  IntColumn get outputQuantity => integer().withDefault(const Constant(0))();
  IntColumn get returnQuantity => integer().withDefault(const Constant(0))();
  IntColumn get difference => integer().withDefault(const Constant(0))();
  TextColumn get outputDate => text()();
  TextColumn get date => text()();
}

/// Treasury-linked cash advances & settlements for factories (`factory_cash_advances`).
@DataClassName('FactoryCashAdvanceRecord')
class FactoryCashAdvances extends Table {
  @override
  String get tableName => 'factory_cash_advances';

  IntColumn get id => integer().autoIncrement()();
  IntColumn get factoryId => integer().references(
    Factories,
    #id,
    onDelete: KeyAction.cascade,
    onUpdate: KeyAction.cascade,
  )();
  RealColumn get amount => real().withDefault(const Constant(0))();
  TextColumn get date => text()();
  TextColumn get notes => text().nullable()();
  TextColumn get type => text().withDefault(const Constant('deposit'))();
  TextColumn get repayMethod => text().withDefault(const Constant('daily'))();
}

/// Daily dated operational notes attached to a factory (`factory_notes`).
@DataClassName('FactoryNoteRecord')
class FactoryNotes extends Table {
  @override
  String get tableName => 'factory_notes';

  IntColumn get id => integer().autoIncrement()();
  IntColumn get factoryId => integer().references(
    Factories,
    #id,
    onDelete: KeyAction.cascade,
    onUpdate: KeyAction.cascade,
  )();
  TextColumn get note => text()();
  TextColumn get date => text()();
  TextColumn get createdAt => text()();
}

/// Global sewing unit prices (`factory_item_prices`).
@DataClassName('FactoryItemPriceRecord')
class FactoryItemPrices extends Table {
  @override
  String get tableName => 'factory_item_prices';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get itemName => text().unique()();
  RealColumn get pricePerUnit => real().withDefault(const Constant(0))();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();
}

/// Per-factory sewing unit price overrides (`factory_specific_item_prices`).
@DataClassName('FactorySpecificItemPriceRecord')
class FactorySpecificItemPrices extends Table {
  @override
  String get tableName => 'factory_specific_item_prices';

  IntColumn get id => integer().autoIncrement()();
  IntColumn get factoryId => integer().references(
    Factories,
    #id,
    onDelete: KeyAction.cascade,
    onUpdate: KeyAction.cascade,
  )();
  TextColumn get itemName => text()();
  RealColumn get pricePerUnit => real().withDefault(const Constant(0))();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {factoryId, itemName},
  ];
}

/// Global material pricing catalog (`material_prices`).
@DataClassName('MaterialPriceRecord')
class MaterialPrices extends Table {
  @override
  String get tableName => 'material_prices';

  TextColumn get itemKey => text()();
  RealColumn get price => real().withDefault(const Constant(0))();
  TextColumn get updatedAt => text()();

  @override
  Set<Column<Object>> get primaryKey => {itemKey};
}

/// Per-factory material pricing overrides (`factory_specific_material_prices`).
@DataClassName('FactorySpecificMaterialPriceRecord')
class FactorySpecificMaterialPrices extends Table {
  @override
  String get tableName => 'factory_specific_material_prices';

  IntColumn get id => integer().autoIncrement()();
  IntColumn get factoryId => integer().references(
    Factories,
    #id,
    onDelete: KeyAction.cascade,
    onUpdate: KeyAction.cascade,
  )();
  TextColumn get itemKey => text()();
  RealColumn get price => real().withDefault(const Constant(0))();
  TextColumn get updatedAt => text()();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {factoryId, itemKey},
  ];
}
