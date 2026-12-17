import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../ui/core/theme/theme_presets.dart';
import 'app_colors.dart';
import 'app_spacing.dart';
import 'app_text_styles.dart';

/// Builds the unified Material 3 Light and Dark [ThemeData] with complete global component themes.
class AppTheme {
  const AppTheme._();

  static bool get _isDesktopPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.linux ||
          defaultTargetPlatform == TargetPlatform.macOS);

  static ThemeData build({
    required CustomThemeTokens tokens,
    required bool isDark,
  }) {
    final Color bg = isDark ? AppColors.darkBackground : tokens.background;
    final Color surface = isDark ? AppColors.darkSurface : tokens.surface;
    final Color surfaceVar = isDark ? AppColors.darkSurfaceVariant : tokens.surfaceVariant;
    final Color textPrim = isDark ? AppColors.darkTextPrimary : tokens.textPrimary;
    final Color textSec = isDark ? AppColors.darkTextSecondary : tokens.textSecondary;
    final Color border = isDark ? AppColors.darkOutline : tokens.border;
    final Color primary = isDark ? tokens.primaryLight : tokens.primary;
    final double minButtonHeight = _isDesktopPlatform ? 40 : 48;

    final scheme =
        AppColors.buildScheme(
          primarySeed: primary,
          accent: tokens.secondary,
          background: bg,
          surface: surface,
          surfaceVariant: surfaceVar,
          outline: border,
          textPrimary: textPrim,
          textSecondary: textSec,
          errorColor: tokens.danger,
          isDark: isDark,
        ).copyWith(
          primaryContainer: isDark ? tokens.primaryDark : tokens.badgeBg,
          onPrimaryContainer: isDark ? Colors.white : tokens.primaryDark,
        );

    final textTheme = AppTextStyles.buildTextTheme(
      isDark: isDark,
      primaryColor: textPrim,
      secondaryColor: textSec,
    );

    final actionColors = ErpActionColors(
      danger: tokens.danger,
      edit: tokens.edit,
      save: tokens.save,
      add: tokens.add,
      warning: tokens.warning,
      info: tokens.info,
      sidebarBg: isDark ? const Color(0xFF070C17) : tokens.sidebarBg,
      sidebarText: tokens.sidebarText,
      sidebarActiveBg: isDark ? primary : tokens.sidebarActiveBg,
      tableHeaderBg: isDark ? const Color(0xFF0F172A) : tokens.tableHeaderBg,
      tableHeaderText: isDark ? const Color(0xFFE2E8F0) : tokens.tableHeaderText,
      badgeBg: isDark ? primary.withValues(alpha: 0.18) : tokens.badgeBg,
      border: border,
    );

    final buttonShape = RoundedRectangleBorder(borderRadius: AppRadius.control);

    return ThemeData(
      useMaterial3: true,
      brightness: scheme.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      fontFamily: AppTextStyles.fontFamily,
      textTheme: textTheme,
      dividerTheme: DividerThemeData(color: border, thickness: 1, space: 1),
      appBarTheme: AppBarTheme(
        backgroundColor: isDark ? const Color(0xFF0F172A) : tokens.headerBg,
        foregroundColor: isDark ? Colors.white : tokens.headerText,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.card,
          side: BorderSide(color: border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? const Color(0xFF0F172A) : surface,
        isDense: _isDesktopPlatform,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: textPrim.withValues(alpha: 0.38),
        ),
        labelStyle: textTheme.bodyMedium?.copyWith(color: textSec),
        border: OutlineInputBorder(
          borderRadius: AppRadius.control,
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadius.control,
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadius.control,
          borderSide: BorderSide(color: primary, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: AppRadius.control,
          borderSide: BorderSide(color: tokens.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: AppRadius.control,
          borderSide: BorderSide(color: tokens.danger, width: 1.8),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          minimumSize: Size(0, minButtonHeight),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          shape: buttonShape,
          textStyle: textTheme.labelLarge,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          minimumSize: Size(0, minButtonHeight),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          shape: buttonShape,
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrim,
          side: BorderSide(color: border),
          minimumSize: Size(0, minButtonHeight),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          shape: buttonShape,
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: Size(0, minButtonHeight),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          shape: buttonShape,
          textStyle: textTheme.labelLarge,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.card),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.control),
        elevation: 2,
      ),
      listTileTheme: ListTileThemeData(
        minTileHeight: 56,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xxs,
        ),
        shape: RoundedRectangleBorder(borderRadius: AppRadius.control),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: primary.withValues(alpha: 0.14),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: surface,
        indicatorColor: primary.withValues(alpha: 0.14),
        selectedIconTheme: IconThemeData(color: primary),
        selectedLabelTextStyle: textTheme.labelLarge?.copyWith(color: primary),
        unselectedLabelTextStyle: textTheme.bodySmall,
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: AppRadius.chip),
        side: BorderSide(color: border),
        backgroundColor: surfaceVar,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? Colors.white : textSec,
        ),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbVisibility: WidgetStatePropertyAll(_isDesktopPlatform),
        interactive: true,
        thickness: WidgetStatePropertyAll(_isDesktopPlatform ? 8 : 4),
        radius: const Radius.circular(AppRadius.sm),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      extensions: <ThemeExtension<dynamic>>[actionColors],
    );
  }
}
