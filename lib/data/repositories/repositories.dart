import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';
import 'hr_repository.dart';
import 'inventory_sales_repository.dart';
import 'manufacturing_repository.dart';
import 'settings_repository.dart';
import 'treasury_repository.dart';

export 'hr_repository.dart';
export 'inventory_sales_repository.dart';
export 'manufacturing_repository.dart';
export 'settings_repository.dart';
export 'treasury_repository.dart';

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(ref.watch(databaseProvider)),
);

final treasuryRepositoryProvider = Provider<TreasuryRepository>(
  (ref) => TreasuryRepository(ref.watch(databaseProvider)),
);

final hrRepositoryProvider = Provider<HrRepository>(
  (ref) => HrRepository(ref.watch(databaseProvider), ref.watch(treasuryRepositoryProvider)),
);

final manufacturingRepositoryProvider = Provider<ManufacturingRepository>(
  (ref) => ManufacturingRepository(ref.watch(databaseProvider)),
);

final inventorySalesRepositoryProvider = Provider<InventorySalesRepository>(
  (ref) => InventorySalesRepository(ref.watch(databaseProvider)),
);
