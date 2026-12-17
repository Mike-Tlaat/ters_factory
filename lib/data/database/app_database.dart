import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'tables/tables.dart';

part 'app_database.g.dart';

/// Canonical list of all 16 toggleable ERP modules matching `settings.modules_enabled`.
const List<String> kAllModuleKeys = <String>[
  'raw_materials',
  'employees',
  'attendance',
  'deduction_requests_manager',
  'production_attendance_rules',
  'products',
  'sold_products',
  'salaries',
  'reports',
  'daily_expenses',
  'factories',
  'employee_advances',
  'supplier_advances',
  'debts_and_receivables',
  'regular_employees',
  'overall_summary',
];

/// Resolves canonical local paths for the SQLite database file and stored uploaded images.
class LocalStoragePaths {
  const LocalStoragePaths._();

  static const String dbFileName = 'ters_factory.sqlite';

  /// Returns the application data root directory on Windows or Android.
  static Future<Directory> dataRootDir() async {
    final base = await getApplicationSupportDirectory();
    final dir = Directory(p.join(base.path, 'ters_factory_data'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Returns the SQLite database file location.
  static Future<File> databaseFile() async {
    final root = await dataRootDir();
    return File(p.join(root.path, dbFileName));
  }

  /// Returns the local uploads root directory (`uploads/<category>/<file>`).
  static Future<Directory> uploadsRootDir() async {
    final root = await dataRootDir();
    final dir = Directory(p.join(root.path, 'uploads'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }
}

/// Primary local SQLite database for TERS Factory ERP built with Drift.
@DriftDatabase(
  tables: [
    Settings,
    Users,
    RawMaterials,
    Products,
    SyncLogs,
    Employees,
    DeletedEmployees,
    Attendance,
    DeductionRequests,
    Salaries,
    SalaryTransactions,
    FixedSalaryEmployees,
    FixedSalaryTransactions,
    SalaryPayments,
    EmployeeAdvances,
    DailyExpenses,
    DailyIncome,
    Suppliers,
    SupplierChildAdvances,
    Invoices,
    Factories,
    FactoryOutputs,
    FactoryAdvances,
    FactoryReturns,
    FactoryDiscounts,
    FactoryRewards,
    FactoryDifferences,
    FactoryCashAdvances,
    FactoryNotes,
    FactoryItemPrices,
    FactorySpecificItemPrices,
    MaterialPrices,
    FactorySpecificMaterialPrices,
    ClientInvoices,
    SoldProducts,
    SpecialClients,
    SpecialClientPrices,
    SpecialInvoices,
    SpecialSoldProducts,
    SpecialClientAccountEntries,
    SpecialClientShareTokens,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openDefaultConnection());

  @override
  int get schemaVersion => 1;

  static QueryExecutor _openDefaultConnection() {
    return LazyDatabase(() async {
      final file = await LocalStoragePaths.databaseFile();
      return NativeDatabase.createInBackground(
        file,
        setup: (db) {
          db.execute('PRAGMA foreign_keys = ON;');
          db.execute('PRAGMA journal_mode = WAL;');
          db.execute('PRAGMA synchronous = NORMAL;');
        },
      );
    });
  }

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (Migrator m) async {
        await m.createAll();
        await _createPerformanceIndexes();
        await ensureDefaultSeedData();
      },
      beforeOpen: (OpeningDetails details) async {
        await customStatement('PRAGMA foreign_keys = ON;');
        if (details.wasCreated == false) {
          await ensureDefaultSeedData();
        }
      },
    );
  }

  Future<void> _createPerformanceIndexes() async {
    const indexes = <String>[
      'CREATE INDEX IF NOT EXISTS idx_attendance_emp_date ON attendance(employee_id, date);',
      'CREATE INDEX IF NOT EXISTS idx_deduction_emp_date ON deduction_requests(employee_id, date);',
      'CREATE INDEX IF NOT EXISTS idx_daily_expenses_date ON daily_expenses(date);',
      'CREATE INDEX IF NOT EXISTS idx_daily_expenses_src ON daily_expenses(source_table, source_id);',
      'CREATE INDEX IF NOT EXISTS idx_daily_income_date ON daily_income(date);',
      'CREATE INDEX IF NOT EXISTS idx_daily_income_src ON daily_income(source_table, source_id);',
      'CREATE INDEX IF NOT EXISTS idx_salary_tx_emp_date ON salary_transactions(employee_id, date);',
      'CREATE INDEX IF NOT EXISTS idx_fixed_tx_emp_date ON fixed_salary_transactions(employee_id, date);',
      'CREATE INDEX IF NOT EXISTS idx_emp_adv_emp_date ON employee_advances(employee_id, date);',
      'CREATE INDEX IF NOT EXISTS idx_factory_out_fac_date ON factory_outputs(factory_id, date);',
      'CREATE INDEX IF NOT EXISTS idx_factory_ret_fac_date ON factory_returns(factory_id, date);',
      'CREATE INDEX IF NOT EXISTS idx_factory_adv_fac_date ON factory_advances(factory_id, date);',
      'CREATE INDEX IF NOT EXISTS idx_client_inv_date ON client_invoices(sale_date);',
      'CREATE INDEX IF NOT EXISTS idx_special_inv_client_date ON special_invoices(client_id, sale_date);',
      'CREATE INDEX IF NOT EXISTS idx_special_acc_client ON special_client_account_entries(client_id, created_at);',
    ];
    for (final sql in indexes) {
      await customStatement(sql);
    }
  }

  /// Idempotently seeds required baseline configuration, admin user `1/1`, and material price keys.
  Future<void> ensureDefaultSeedData() async {
    final existingSettings = await (select(
      settings,
    )..where((t) => t.id.equals(1))).getSingleOrNull();
    if (existingSettings == null) {
      await into(settings).insert(
        SettingsCompanion.insert(
          id: const Value(1),
          factoryName: const Value('مصنع الملابس'),
          themeColor: const Value('#1e3a8a'),
          modulesEnabled: Value(kAllModuleKeys.join(',')),
          dangerColor: const Value('#ef4444'),
          editColor: const Value('#f59e0b'),
          saveColor: const Value('#10b981'),
          addColor: const Value('#3b82f6'),
          backgroundColor: const Value('#f8fafc'),
        ),
      );
    }

    final existingUsers = await select(users).get();
    if (existingUsers.isEmpty) {
      await into(users).insert(
        UsersCompanion.insert(
          username: '1',
          password: '1',
        ),
      );
    }

    final nowStr = DateTime.now().toIso8601String();
    const defaultMaterialKeys = <String>[
      'thread_colors',
      'thread_black_white',
      'thread_wrapped_rolls',
      'elastic_kg',
    ];
    for (final key in defaultMaterialKeys) {
      await into(materialPrices).insert(
        MaterialPricesCompanion.insert(
          itemKey: key,
          price: const Value(0),
          updatedAt: nowStr,
        ),
        mode: InsertMode.insertOrIgnore,
      );
    }
  }

  /// Flushes WAL changes into the main SQLite database file prior to backup/sync export.
  Future<void> checkpointWal() async {
    await customStatement('PRAGMA wal_checkpoint(TRUNCATE);');
  }
}
