import 'package:flutter/material.dart';

import 'figma_tokens.dart';

/// Semantic colour roles for the app, sourced from the Figma design system.
///
/// Every value here is an alias of [FxColors]; nothing is invented locally, so a
/// change in the design system flows through the whole app.
class AppColors {
  const AppColors._();

  static const Color seedPrimary = FxColors.primary;
  static const Color subtleAccent = FxColors.primaryDark;

  // Neutral surfaces (Light)
  static const Color lightBackground = FxColors.background;
  static const Color lightSurface = FxColors.surface;
  static const Color lightSurfaceVariant = FxColors.surfaceSubtle;
  static const Color lightOutline = FxColors.border;
  static const Color lightTextPrimary = FxColors.textStrong;
  static const Color lightTextSecondary = FxColors.textMuted;

  // Neutral surfaces (Dark) — the design is light-only; these are the calm
  // counterparts used when the user turns dark mode on in code.
  static const Color darkBackground = Color(0xFF0B1120);
  static const Color darkSurface = Color(0xFF141C2E);
  static const Color darkSurfaceVariant = Color(0xFF1E293B);
  static const Color darkOutline = Color(0xFF2B3445);
  static const Color darkTextPrimary = Color(0xFFF1F5F9);
  static const Color darkTextSecondary = Color(0xFFCBD5E1);

  // Semantic colors
  static const Color success = FxColors.success;
  static const Color warning = FxColors.warning;
  static const Color error = FxColors.danger;
  static const Color info = FxColors.primary;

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
