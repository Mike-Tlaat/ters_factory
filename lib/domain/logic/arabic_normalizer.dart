/// Utilities for normalizing Arabic strings and parsing structured text lines.
class ArabicNormalizer {
  const ArabicNormalizer._();

  static final RegExp _diacriticsRegex = RegExp(r'[\u064B-\u065F\u0670\u0640]');
  static final RegExp _alefRegex = RegExp(r'[أإآٱ]');
  static final RegExp _whitespaceRegex = RegExp(r'\s+');
  static final RegExp _leadingBulletRegex = RegExp(r'^[-*•·]+\s*');

  /// Normalizes Arabic and Latin text for tolerant matching (items, products, search).
  static String normalize(String input) {
    final withoutDiacritics = input.trim().replaceAll(_diacriticsRegex, '');
    final unifiedAlef = withoutDiacritics
        .replaceAll(_alefRegex, 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي');
    return unifiedAlef.replaceAll(_whitespaceRegex, ' ').trim().toLowerCase();
  }

  /// Checks whether [haystack] contains [needle] after Arabic normalization.
  static bool containsNormalized(String haystack, String needle) {
    final normNeedle = normalize(needle);
    if (normNeedle.isEmpty) return true;
    return normalize(haystack).contains(normNeedle);
  }

  /// Extracts the first whitespace-delimited word from [input].
  ///
  /// Matches the PHP factory item grouping and price-lookup convention where
  /// e.g. `"بنطلون أطفال"` resolves to `"بنطلون"`.
  static String firstWord(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return '';
    final parts = trimmed.split(_whitespaceRegex);
    return parts.first;
  }

  /// Splits multi-line notes into clean bullet lines, matching `parseNotesLines`.
  static List<String> parseNotesLines(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const [];
    final lines = raw.split(RegExp(r'\r\n|\n|\r'));
    final cleaned = <String>[];
    for (final line in lines) {
      final stripped = line.trim().replaceFirst(_leadingBulletRegex, '').trim();
      if (stripped.isNotEmpty) {
        cleaned.add(stripped);
      }
    }
    return cleaned;
  }
}
