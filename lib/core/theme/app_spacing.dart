import 'package:flutter/material.dart';

import 'figma_tokens.dart';

/// Spacing scale, sourced from the Figma spacing row (4 8 12 16 20 24 32 40 48 64).
class AppSpacing {
  const AppSpacing._();

  static const double xxs = FxSpace.xxs;
  static const double xs = FxSpace.xs;
  static const double sm = FxSpace.sm;
  static const double md = FxSpace.md;
  static const double lg = FxSpace.lg;
  static const double xl = FxSpace.xl;
  static const double xxl = FxSpace.xxl;

  static const EdgeInsets pageMobile = FxSpace.pageMobile;
  static const EdgeInsets pageDesktop = FxSpace.pageDesktop;
  static const EdgeInsets cardPadding = EdgeInsets.all(FxSpace.md);
  static const EdgeInsets cardCompact = EdgeInsets.all(FxSpace.sm);

  /// Adaptive horizontal/vertical page padding based on viewport width.
  static EdgeInsets pagePaddingForWidth(double width) {
    return width >= 600 ? pageDesktop : pageMobile;
  }
}

/// Corner radii, sourced from the Figma radius samples.
class AppRadius {
  const AppRadius._();

  static const double sm = FxRadius.chip;
  static const double md = FxRadius.field;
  static const double lg = FxRadius.card;
  static const double xl = FxRadius.sheet;

  static final BorderRadius card = FxRadius.cardR;
  static final BorderRadius control = FxRadius.fieldR;
  static final BorderRadius chip = FxRadius.chipR;
  static final BorderRadius button = FxRadius.buttonR;
}

/// Responsive layout breakpoints and context helpers.
class AppBreakpoints {
  const AppBreakpoints._();

  static const double compactMax = FxLayout.phoneMax;
  static const double mediumMax = FxLayout.tabletMax;
  static const double formMaxWidth = 680;
  static const double contentMaxWidth = FxLayout.contentMaxWidth;
}

extension ResponsiveContextX on BuildContext {
  double get screenWidth => MediaQuery.sizeOf(this).width;
  bool get isCompact => screenWidth < AppBreakpoints.compactMax;
  bool get isMedium =>
      screenWidth >= AppBreakpoints.compactMax && screenWidth <= AppBreakpoints.mediumMax;
  bool get isExpanded => screenWidth > AppBreakpoints.mediumMax;
  EdgeInsets get pagePadding => AppSpacing.pagePaddingForWidth(screenWidth);
}
