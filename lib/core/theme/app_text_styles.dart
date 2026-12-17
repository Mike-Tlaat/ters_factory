import 'package:flutter/material.dart';

/// Material 3 typography scale configured with bundled `Cairo` font and tabular numerals.
class AppTextStyles {
  const AppTextStyles._();

  static const String fontFamily = 'Cairo';
  static const List<FontFeature> tabularFigures = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  static TextTheme buildTextTheme({
    required bool isDark,
    required Color primaryColor,
    required Color secondaryColor,
  }) {
    final base = isDark ? Typography.material2021().white : Typography.material2021().black;

    return base
        .apply(
          fontFamily: fontFamily,
          bodyColor: primaryColor,
          displayColor: primaryColor,
        )
        .copyWith(
          displaySmall: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 32,
            fontWeight: FontWeight.w800,
            height: 1.25,
            fontFeatures: tabularFigures,
          ),
          headlineMedium: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 26,
            fontWeight: FontWeight.w700,
            height: 1.3,
            fontFeatures: tabularFigures,
          ),
          headlineSmall: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 22,
            fontWeight: FontWeight.w700,
            height: 1.35,
            fontFeatures: tabularFigures,
          ),
          titleLarge: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 19,
            fontWeight: FontWeight.w700,
            height: 1.35,
            fontFeatures: tabularFigures,
          ),
          titleMedium: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 16,
            fontWeight: FontWeight.w600,
            height: 1.4,
            fontFeatures: tabularFigures,
          ),
          titleSmall: TextStyle(
            fontFamily: fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w600,
            height: 1.4,
            color: secondaryColor,
            fontFeatures: tabularFigures,
          ),
          bodyLarge: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 15,
            fontWeight: FontWeight.w500,
            height: 1.5,
            fontFeatures: tabularFigures,
          ),
          bodyMedium: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w400,
            height: 1.5,
            fontFeatures: tabularFigures,
          ),
          bodySmall: TextStyle(
            fontFamily: fontFamily,
            fontSize: 12.5,
            fontWeight: FontWeight.w400,
            height: 1.45,
            color: secondaryColor,
            fontFeatures: tabularFigures,
          ),
          labelLarge: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w600,
            fontFeatures: tabularFigures,
          ),
          labelSmall: TextStyle(
            fontFamily: fontFamily,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: secondaryColor,
            fontFeatures: tabularFigures,
          ),
        );
  }
}
