import 'package:flutter/material.dart';

/// Soft, calm semantic color palette derived from [ColorScheme.fromSeed].
class AppColors {
  const AppColors._();

  static const Color seedPrimary = Color(0xFF1E3A8A);
  static const Color subtleAccent = Color(0xFF0EA5E9);

  // Neutral surfaces (Light)
  static const Color lightBackground = Color(0xFFF7F9FC);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceVariant = Color(0xFFF1F5F9);
  static const Color lightOutline = Color(0xFFE2E8F0);
  static const Color lightTextPrimary = Color(0xFF0F172A);
  static const Color lightTextSecondary = Color(0xFF475569);

  // Neutral surfaces (Dark)
  static const Color darkBackground = Color(0xFF0B1120);
  static const Color darkSurface = Color(0xFF162032);
  static const Color darkSurfaceVariant = Color(0xFF1E293B);
  static const Color darkOutline = Color(0xFF334155);
  static const Color darkTextPrimary = Color(0xFFF1F5F9);
  static const Color darkTextSecondary = Color(0xFFCBD5E1);

  // Semantic colors
  static const Color success = Color(0xFF0F9D68);
  static const Color warning = Color(0xFFD97706);
  static const Color error = Color(0xFFDC2626);
  static const Color info = Color(0xFF0284C7);

  static ColorScheme buildScheme({
    required Color primarySeed,
    required Color accent,
    required Color background,
    required Color surface,
    required Color surfaceVariant,
    required Color outline,
    required Color textPrimary,
    required Color textSecondary,
    required Color errorColor,
    required bool isDark,
  }) {
    final base = ColorScheme.fromSeed(
      seedColor: primarySeed,
      brightness: isDark ? Brightness.dark : Brightness.light,
    );
    return base.copyWith(
      primary: primarySeed,
      onPrimary: Colors.white,
      secondary: accent,
      onSecondary: Colors.white,
      error: errorColor,
      onError: Colors.white,
      surface: surface,
      onSurface: textPrimary,
      surfaceContainerLowest: background,
      surfaceContainerHighest: surfaceVariant,
      onSurfaceVariant: textSecondary,
      outline: outline,
      outlineVariant: outline.withValues(alpha: 0.6),
    );
  }
}
