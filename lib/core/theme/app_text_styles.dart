import 'package:flutter/material.dart';

import 'figma_tokens.dart';

/// Material text theme assembled from the Figma Cairo scale in [FxType].
///
/// Sizes and weights come from the design system, not from Material defaults, so a
/// screen that uses `theme.textTheme.titleLarge` is already on the design scale.
class AppTextStyles {
  const AppTextStyles._();

  static const String fontFamily = FxType.family;
  static const List<FontFeature> tabularFigures = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  static TextTheme buildTextTheme({
    required bool isDark,
    required Color primaryColor,
    required Color secondaryColor,
  }) {
    TextStyle on(Color color) => TextStyle(color: color);
    final Color strong = isDark ? AppTextStyles.darkStrong : FxColors.textStrong;
    final Color bodyColor = isDark ? AppTextStyles.darkBody : FxColors.textBody;
    final Color muted = isDark ? AppTextStyles.darkMuted : FxColors.textMuted;

    return TextTheme(
      displayLarge: FxType.display.copyWith(fontSize: 34, color: strong),
      displayMedium: FxType.display.copyWith(color: strong),
      displaySmall: FxType.display.copyWith(color: strong),
      headlineLarge: FxType.h1.copyWith(fontSize: 26, color: strong),
      headlineMedium: FxType.h1.copyWith(color: strong),
      headlineSmall: FxType.h2.copyWith(color: strong),
      titleLarge: FxType.h3.copyWith(color: strong),
      titleMedium: FxType.title.copyWith(color: strong),
      titleSmall: FxType.label.copyWith(color: bodyColor),
      bodyLarge: FxType.bodyStrong.copyWith(color: strong),
      bodyMedium: FxType.body.copyWith(color: bodyColor),
      bodySmall: FxType.bodySmall.copyWith(color: muted),
      labelLarge: FxType.label.copyWith(color: bodyColor),
      labelMedium: FxType.caption.copyWith(color: muted),
      labelSmall: FxType.caption.copyWith(color: muted),
    );
  }

  static const Color darkStrong = Color(0xFFF1F5F9);
  static const Color darkBody = Color(0xFFE2E8F0);
  static const Color darkMuted = Color(0xFFCBD5E1);
}
