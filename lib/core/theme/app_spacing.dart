import 'package:flutter/material.dart';

/// Standardized spacing and corner radius design tokens used app-wide.
class AppSpacing {
  const AppSpacing._();

  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;

  static const EdgeInsets pageMobile = EdgeInsets.all(md);
  static const EdgeInsets pageDesktop = EdgeInsets.all(lg);
  static const EdgeInsets cardPadding = EdgeInsets.all(md);
  static const EdgeInsets cardCompact = EdgeInsets.all(sm);

  /// Adaptive horizontal/vertical page padding based on viewport width.
  static EdgeInsets pagePaddingForWidth(double width) {
    return width >= 600 ? pageDesktop : pageMobile;
  }
}

/// Standardized corner radii tokens.
class AppRadius {
  const AppRadius._();

  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;

  static final BorderRadius card = BorderRadius.circular(lg);
  static final BorderRadius control = BorderRadius.circular(md);
  static final BorderRadius chip = BorderRadius.circular(sm);
}

/// Responsive layout breakpoints and context helpers.
class AppBreakpoints {
  const AppBreakpoints._();

  static const double compactMax = 600;
  static const double mediumMax = 1024;
  static const double formMaxWidth = 680;
  static const double contentMaxWidth = 1160;
}

extension ResponsiveContextX on BuildContext {
  double get screenWidth => MediaQuery.sizeOf(this).width;
  bool get isCompact => screenWidth < AppBreakpoints.compactMax;
  bool get isMedium =>
      screenWidth >= AppBreakpoints.compactMax && screenWidth <= AppBreakpoints.mediumMax;
  bool get isExpanded => screenWidth > AppBreakpoints.mediumMax;
  EdgeInsets get pagePadding => AppSpacing.pagePaddingForWidth(screenWidth);
}
