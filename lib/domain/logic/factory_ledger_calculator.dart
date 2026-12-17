import 'arabic_normalizer.dart';

/// Pure calculations for manufacturing ledgers, material/item pricing, treasury, and overall summary.
class FactoryLedgerCalculator {
  const FactoryLedgerCalculator._();

  static const String cashWalletPrefix = 'مصاريف الكاش:';

  static double _round2(double value) => (value * 100).roundToDouble() / 100;

  /// Canonical material kinds stored in `material_prices` and `factory_specific_material_prices`.
  static const Map<String, ({String label, String unit})> materialKinds = {
    'thread_colors': (label: 'خيط ألوان', unit: 'كيلو'),
    'thread_black_white': (label: 'خيط أبيض/أسود', unit: 'كيلو'),
    'thread_wrapped_rolls': (label: 'خيط بكر ملفوف', unit: 'قطعة'),
    'elastic_kg': (label: 'استك', unit: 'كيلو'),
  };

  /// Returns whether a `daily_expenses.description` represents a Cash Wallet note
  /// that must be excluded from treasury balance deductions.
  static bool isCashWalletExpense(String? description) {
    if (description == null) return false;
    return description.trimLeft().startsWith(cashWalletPrefix);
  }

  /// Strips the `مصاريف الكاش:` prefix for display on cash wallet screens.
  static String stripCashWalletPrefix(String description) {
    final trimmed = description.trimLeft();
    if (!trimmed.startsWith(cashWalletPrefix)) return description;
    return trimmed.substring(cashWalletPrefix.length).trim();
  }

  /// Adds the canonical `مصاريف الكاش: ` prefix for saving a cash wallet expense.
  static String withCashWalletPrefix(String description) {
    final clean = stripCashWalletPrefix(description).trim();
    return '$cashWalletPrefix $clean';
  }

  /// Computes remaining treasury balance: `totalIncome - totalNonCashWalletExpenses`.
  static double computeTreasuryBalance({
    required double totalIncome,
    required double totalNonCashWalletExpenses,
  }) {
    return _round2(totalIncome - totalNonCashWalletExpenses);
  }

  /// Computes net payable balance for a sewing factory:
  /// `(returnsTotal + rewardsTotal) - (advancesTotal + discountsTotal)`.
  static double computeFactoryNetPayable({
    required double returnsTotal,
    required double rewardsTotal,
    required double advancesTotal,
    required double discountsTotal,
  }) {
    return _round2((returnsTotal + rewardsTotal) - (advancesTotal + discountsTotal));
  }

  /// Computes `overall_summary` totals matching `reports/overall_summary_view.php`.
  static ({double factoriesNetTotal, double expensesSummary, double totalNet})
  computeOverallSummary({
    required double totalReturns,
    required double totalRewards,
    required double totalAdvances,
    required double totalDiscounts,
    required double nonCashWalletExpenses,
  }) {
    final double factoriesNet = computeFactoryNetPayable(
      returnsTotal: totalReturns,
      rewardsTotal: totalRewards,
      advancesTotal: totalAdvances,
      discountsTotal: totalDiscounts,
    );
    final double exp = _round2(nonCashWalletExpenses);
    return (
      factoriesNetTotal: factoriesNet,
      expensesSummary: exp,
      totalNet: _round2(factoriesNet + exp),
    );
  }

  /// Computes factory output vs. return piece difference (`outputQuantity - returnQuantity`).
  static int computeFactoryDifference({
    required int outputQuantity,
    required int returnQuantity,
  }) {
    return outputQuantity - returnQuantity;
  }

  /// Resolves item price per unit prioritizing factory-specific price over global item price.
  /// Matches exact item name or first word (case/Arabic-diacritic normalized).
  static double resolveItemPrice({
    required String itemName,
    required Map<String, double> factorySpecificPrices,
    required Map<String, double> globalPrices,
  }) {
    final String first = ArabicNormalizer.firstWord(itemName);
    final String normFull = ArabicNormalizer.normalize(itemName);
    final String normFirst = ArabicNormalizer.normalize(first);

    double? lookup(Map<String, double> map) {
      if (map.containsKey(itemName)) return map[itemName];
      if (map.containsKey(first)) return map[first];
      for (final entry in map.entries) {
        final keyNorm = ArabicNormalizer.normalize(entry.key);
        if (keyNorm == normFull || (normFirst.isNotEmpty && keyNorm == normFirst)) {
          return entry.value;
        }
      }
      return null;
    }

    return lookup(factorySpecificPrices) ?? lookup(globalPrices) ?? 0.0;
  }

  /// Resolves material unit price prioritizing factory-specific price over global `material_prices`.
  static double resolveMaterialPrice({
    required String itemKey,
    required Map<String, double> factorySpecificPrices,
    required Map<String, double> globalPrices,
  }) {
    return factorySpecificPrices[itemKey] ?? globalPrices[itemKey] ?? 0.0;
  }
}
