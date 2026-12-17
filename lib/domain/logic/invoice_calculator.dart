/// Computed line item result for regular and special client sales invoices.
class ComputedInvoiceLine {
  const ComputedInvoiceLine({
    required this.sacks,
    required this.sackDozens,
    required this.dozens,
    required this.pieces,
    required this.totalPieces,
    required this.unitPrice,
    required this.lineTotal,
  });

  final int sacks;
  final int sackDozens;
  final int dozens;
  final int pieces;
  final int totalPieces;
  final double unitPrice;
  final double lineTotal;
}

/// Pure invoice and client account calculation rules matching `sales/`.
class InvoiceCalculator {
  const InvoiceCalculator._();

  static double _round2(double value) => (value * 100).roundToDouble() / 100;

  /// Validates packaging quantities: when [sacks] > 0, [sackDozens] must be > 0.
  static String? validatePackaging({
    required int sacks,
    required int sackDozens,
    required int pieces,
  }) {
    if (sacks < 0 || sackDozens < 0 || pieces < 0) {
      return 'لا يمكن إدخال كميات سالبة';
    }
    if (sacks > 0 && sackDozens <= 0) {
      return 'عند إدخال عدد الشكاير يجب تحديد عدد الدست في الشكارة (أكبر من صفر)';
    }
    final int total = calculateTotalPieces(
      sacks: sacks,
      sackDozens: sackDozens,
      pieces: pieces,
    );
    if (total <= 0) {
      return 'يجب أن يكون إجمالي القطع أكبر من صفر';
    }
    return null;
  }

  /// Computes total pieces: `(sacks * sackDozens * 12) + pieces`.
  /// Note: when [sacks] is 0 and caller enters dozens directly via helper,
  /// [calculatePiecesWithDozens] can also convert `dozens * 12`.
  static int calculateTotalPieces({
    required int sacks,
    required int sackDozens,
    required int pieces,
  }) {
    return (sacks * sackDozens * 12) + pieces;
  }

  /// Computes total dozens carried by sacks (`sacks * sackDozens`).
  static int calculateSackTotalDozens({
    required int sacks,
    required int sackDozens,
  }) {
    return sacks * sackDozens;
  }

  /// Computes a full invoice line summary.
  static ComputedInvoiceLine computeLine({
    required int sacks,
    required int sackDozens,
    required int pieces,
    required double unitPrice,
  }) {
    final int totalDozens = sacks * sackDozens;
    final int totalPieces = calculateTotalPieces(
      sacks: sacks,
      sackDozens: sackDozens,
      pieces: pieces,
    );
    final double lineTotal = _round2(totalPieces * unitPrice);
    return ComputedInvoiceLine(
      sacks: sacks,
      sackDozens: sackDozens,
      dozens: totalDozens,
      pieces: pieces,
      totalPieces: totalPieces,
      unitPrice: _round2(unitPrice),
      lineTotal: lineTotal,
    );
  }

  /// Computes invoice grand total: `subtotal - discount + additionalAmount`.
  static double calculateGrandTotal({
    required double subtotal,
    double discountAmount = 0,
    double additionalAmount = 0,
  }) {
    return _round2(subtotal - discountAmount + additionalAmount);
  }

  /// Applies one special client ledger entry (`debit` adds to client debt, `credit` reduces it).
  static double applyAccountEntry({
    required double currentBalance,
    required String direction,
    required double amount,
  }) {
    return direction == 'credit'
        ? _round2(currentBalance - amount)
        : _round2(currentBalance + amount);
  }
}
