import 'package:flutter/material.dart';

/// Canonical design tokens lifted from the TERS Factory Figma file
/// (`Ters Factory — Design System & Screens`, sheet `DS-1 Design System`).
///
/// This file is the single source of truth for the visual language. Every colour,
/// radius, space and text style in the app reads from here, so changing one value
/// changes every screen. The Figma palette is documented below with its exact hex
/// values as they appear in the file's `Selection colors` list.
class FxColors {
  const FxColors._();

  // ---- Brand -----------------------------------------------------------------
  /// Primary action blue used on every filled button, active tab and key accent.
  static const Color primary = Color(0xFF2F4CC0);

  /// Pressed / darker primary used for gradients, pressed states and headings on tint.
  static const Color primaryDark = Color(0xFF24399A);

  /// Primary tint used for selected rows, chips and the header band.
  static const Color primaryTint = Color(0xFFEFF3FE);

  /// Border of a primary-tinted surface.
  static const Color primaryTintBorder = Color(0xFFDDE5FB);

  // ---- Surfaces --------------------------------------------------------------
  /// App background behind cards.
  static const Color background = Color(0xFFF5F7FB);

  /// Card, sheet and field surface.
  static const Color surface = Color(0xFFFFFFFF);

  /// Subtle filled surface (inputs, table headers, quiet chips).
  static const Color surfaceSubtle = Color(0xFFEFF2F7);

  /// Hairline border around cards and fields.
  static const Color border = Color(0xFFE4E9F2);

  // ---- Text ------------------------------------------------------------------
  /// Headings and primary numbers.
  static const Color textStrong = Color(0xFF0E1729);

  /// Body copy.
  static const Color textBody = Color(0xFF334155);

  /// Secondary labels and metadata.
  static const Color textMuted = Color(0xFF64748B);

  /// Placeholder text, disabled icons, faint separators.
  static const Color textFaint = Color(0xFF94A3B8);

  // ---- Semantic --------------------------------------------------------------
  static const Color success = Color(0xFF0E9F6E);
  static const Color successTint = Color(0xFFE4F6EF);
  static const Color warning = Color(0xFFB45309);
  static const Color warningTint = Color(0xFFFDF1E1);
  static const Color danger = Color(0xFFB42318);
  static const Color dangerTint = Color(0xFFFDECEA);

  /// Pure black, used only for modal scrims and PDF export.
  static const Color ink = Color(0xFF000000);
}

/// Spacing scale from the Figma spacing row: 4 8 12 16 20 24 32 40 48 64.
class FxSpace {
  const FxSpace._();

  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 40;
  static const double huge = 48;
  static const double giant = 64;

  /// Horizontal page padding on phones.
  static const EdgeInsets pageMobile = EdgeInsets.symmetric(horizontal: md, vertical: sm);

  /// Horizontal page padding on desktop.
  static const EdgeInsets pageDesktop = EdgeInsets.symmetric(horizontal: xl, vertical: lg);
}

/// Corner radii from the Figma radius samples.
class FxRadius {
  const FxRadius._();

  static const double chip = 8;
  static const double field = 12;
  static const double button = 14;
  static const double card = 16;
  static const double sheet = 24;
  static const double pill = 999;

  static const BorderRadius chipR = BorderRadius.all(Radius.circular(chip));
  static const BorderRadius fieldR = BorderRadius.all(Radius.circular(field));
  static const BorderRadius buttonR = BorderRadius.all(Radius.circular(button));
  static const BorderRadius cardR = BorderRadius.all(Radius.circular(card));
  static const BorderRadius sheetR = BorderRadius.all(Radius.circular(sheet));
  static const BorderRadius pillR = BorderRadius.all(Radius.circular(pill));
}

/// Elevation samples from the Figma shadows row (three calm levels, never heavy).
class FxShadow {
  const FxShadow._();

  /// Resting card.
  static const List<BoxShadow> level1 = <BoxShadow>[
    BoxShadow(color: Color(0x0A0E1729), blurRadius: 2, offset: Offset(0, 1)),
  ];

  /// Raised card / dropdown.
  static const List<BoxShadow> level2 = <BoxShadow>[
    BoxShadow(color: Color(0x0F0E1729), blurRadius: 12, offset: Offset(0, 4)),
  ];

  /// Sheet / dialog.
  static const List<BoxShadow> level3 = <BoxShadow>[
    BoxShadow(color: Color(0x140E1729), blurRadius: 28, offset: Offset(0, 10)),
  ];
}

/// Cairo type scale. The app ships Cairo at 400/500/600/700/800.
class FxType {
  const FxType._();

  static const String family = 'Cairo';

  // The scale below is read straight off DS-1 section 02 "الخطوط" in the Figma:
  // each style's size / line-height / weight, in the design's own names.

  /// 30 / 40 / 800
  static const TextStyle display = TextStyle(
    fontFamily: family,
    fontSize: 30,
    height: 40 / 30,
    fontWeight: FontWeight.w800,
    color: FxColors.textStrong,
  );

  /// 24 / 34 / 700
  static const TextStyle h1 = TextStyle(
    fontFamily: family,
    fontSize: 24,
    height: 34 / 24,
    fontWeight: FontWeight.w700,
    color: FxColors.textStrong,
  );

  /// 20 / 30 / 700
  static const TextStyle h2 = TextStyle(
    fontFamily: family,
    fontSize: 20,
    height: 30 / 20,
    fontWeight: FontWeight.w700,
    color: FxColors.textStrong,
  );

  /// 17 / 26 / 600
  static const TextStyle h3 = TextStyle(
    fontFamily: family,
    fontSize: 17,
    height: 26 / 17,
    fontWeight: FontWeight.w600,
    color: FxColors.textStrong,
  );

  /// 15 / 24 / 400
  static const TextStyle bodyL = TextStyle(
    fontFamily: family,
    fontSize: 15,
    height: 24 / 15,
    fontWeight: FontWeight.w400,
    color: FxColors.textBody,
  );

  /// 14 / 22 / 400
  static const TextStyle body = TextStyle(
    fontFamily: family,
    fontSize: 14,
    height: 22 / 14,
    fontWeight: FontWeight.w400,
    color: FxColors.textBody,
  );

  /// 13 / 20 / 500 — field labels and button text.
  static const TextStyle label = TextStyle(
    fontFamily: family,
    fontSize: 13,
    height: 20 / 13,
    fontWeight: FontWeight.w500,
    color: FxColors.textBody,
  );

  /// 12 / 18 / 400
  static const TextStyle caption = TextStyle(
    fontFamily: family,
    fontSize: 12,
    height: 18 / 12,
    fontWeight: FontWeight.w400,
    color: FxColors.textMuted,
  );

  /// 11 / 16 / 600
  static const TextStyle micro = TextStyle(
    fontFamily: family,
    fontSize: 11,
    height: 16 / 11,
    fontWeight: FontWeight.w600,
    color: FxColors.textFaint,
  );

  /// 15 / 22 / 700 — all money and table figures, tabular so digits do not jump.
  static const TextStyle money = TextStyle(
    fontFamily: family,
    fontSize: 15,
    height: 22 / 15,
    fontWeight: FontWeight.w700,
    color: FxColors.textStrong,
    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
  );

  // Aliases kept so the rest of the app keeps compiling against the same names.

  /// Alias of [h3] for card and section titles.
  static const TextStyle title = h3;

  /// Body text at weight 600, for values and row titles.
  static const TextStyle bodyStrong = TextStyle(
    fontFamily: family,
    fontSize: 14,
    height: 22 / 14,
    fontWeight: FontWeight.w600,
    color: FxColors.textStrong,
  );

  /// Secondary line under a title.
  static const TextStyle bodySmall = caption;
}

/// Icon sizes used across the design. The Figma draws Lucide at 20 with a
/// 1.75 stroke; the smaller and larger sizes step from there.
class FxIcons {
  const FxIcons._();

  static const double stroke = 1.75;
  static const double sm = 16;
  static const double md = 20;
  static const double lg = 24;
  static const double xl = 28;
}

/// Icon sizes used across the design.
class FxIcon {
  const FxIcon._();

  static const double sm = 16;
  static const double md = 20;
  static const double lg = 24;
  static const double xl = 28;
}

/// Layout constants shared by the shells.
class FxLayout {
  const FxLayout._();

  /// Phone breakpoint: below this the bottom bar shell is used.
  static const double phoneMax = 600;

  /// Tablet breakpoint: rail shell between phone and this.
  static const double tabletMax = 1024;

  /// Maximum content width on very wide desktop windows.
  static const double contentMaxWidth = 1320;

  /// Height of the mobile header band.
  static const double mobileHeaderHeight = 96;

  /// Height of the bottom navigation bar.
  static const double bottomBarHeight = 68;

  /// Minimum tap target.
  static const double minTapTarget = 44;
}import 'package:flutter/material.dart';

/// Canonical design tokens lifted from the TERS Factory Figma file
/// (`Ters Factory — Design System & Screens`, sheet `DS-1 Design System`).
///
/// This file is the single source of truth for the visual language. Every colour,
/// radius, space and text style in the app reads from here, so changing one value
/// changes every screen. The Figma palette is documented below with its exact hex
/// values as they appear in the file's `Selection colors` list.
class FxColors {
  const FxColors._();

  // ---- Brand -----------------------------------------------------------------
  /// Primary action blue used on every filled button, active tab and key accent.
  static const Color primary = Color(0xFF2F4CC0);

  /// Pressed / darker primary used for gradients, pressed states and headings on tint.
  static const Color primaryDark = Color(0xFF24399A);

  /// Primary tint used for selected rows, chips and the header band.
  static const Color primaryTint = Color(0xFFEFF3FE);

  /// Border of a primary-tinted surface.
  static const Color primaryTintBorder = Color(0xFFDDE5FB);

  // ---- Surfaces --------------------------------------------------------------
  /// App background behind cards.
  static const Color background = Color(0xFFF5F7FB);

  /// Card, sheet and field surface.
  static const Color surface = Color(0xFFFFFFFF);

  /// Subtle filled surface (inputs, table headers, quiet chips).
  static const Color surfaceSubtle = Color(0xFFEFF2F7);

  /// Hairline border around cards and fields.
  static const Color border = Color(0xFFE4E9F2);

  // ---- Text ------------------------------------------------------------------
  /// Headings and primary numbers.
  static const Color textStrong = Color(0xFF0E1729);

  /// Body copy.
  static const Color textBody = Color(0xFF334155);

  /// Secondary labels and metadata.
  static const Color textMuted = Color(0xFF64748B);

  /// Placeholder text, disabled icons, faint separators.
  static const Color textFaint = Color(0xFF94A3B8);

  // ---- Semantic --------------------------------------------------------------
  static const Color success = Color(0xFF0E9F6E);
  static const Color successTint = Color(0xFFE4F6EF);
  static const Color warning = Color(0xFFB45309);
  static const Color warningTint = Color(0xFFFDF1E1);
  static const Color danger = Color(0xFFB42318);
  static const Color dangerTint = Color(0xFFFDECEA);

  /// Pure black, used only for modal scrims and PDF export.
  static const Color ink = Color(0xFF000000);
}

/// Spacing scale from the Figma spacing row: 4 8 12 16 20 24 32 40 48 64.
class FxSpace {
  const FxSpace._();

  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 40;
  static const double huge = 48;
  static const double giant = 64;

  /// Horizontal page padding on phones.
  static const EdgeInsets pageMobile = EdgeInsets.symmetric(horizontal: md, vertical: sm);

  /// Horizontal page padding on desktop.
  static const EdgeInsets pageDesktop = EdgeInsets.symmetric(horizontal: xl, vertical: lg);
}

/// Corner radii from the Figma radius samples.
class FxRadius {
  const FxRadius._();

  static const double chip = 8;
  static const double field = 12;
  static const double button = 14;
  static const double card = 16;
  static const double sheet = 24;
  static const double pill = 999;

  static const BorderRadius chipR = BorderRadius.all(Radius.circular(chip));
  static const BorderRadius fieldR = BorderRadius.all(Radius.circular(field));
  static const BorderRadius buttonR = BorderRadius.all(Radius.circular(button));
  static const BorderRadius cardR = BorderRadius.all(Radius.circular(card));
  static const BorderRadius sheetR = BorderRadius.all(Radius.circular(sheet));
  static const BorderRadius pillR = BorderRadius.all(Radius.circular(pill));
}

/// Elevation samples from the Figma shadows row (three calm levels, never heavy).
class FxShadow {
  const FxShadow._();

  /// Resting card.
  static const List<BoxShadow> level1 = <BoxShadow>[
    BoxShadow(color: Color(0x0A0E1729), blurRadius: 2, offset: Offset(0, 1)),
  ];

  /// Raised card / dropdown.
  static const List<BoxShadow> level2 = <BoxShadow>[
    BoxShadow(color: Color(0x0F0E1729), blurRadius: 12, offset: Offset(0, 4)),
  ];

  /// Sheet / dialog.
  static const List<BoxShadow> level3 = <BoxShadow>[
    BoxShadow(color: Color(0x140E1729), blurRadius: 28, offset: Offset(0, 10)),
  ];
}

/// Cairo type scale. The app ships Cairo at 400/500/600/700/800.
class FxType {
  const FxType._();

  static const String family = 'Cairo';

  // The scale below is read straight off DS-1 section 02 "الخطوط" in the Figma:
  // each style's size / line-height / weight, in the design's own names.

  /// 30 / 40 / 800
  static const TextStyle display = TextStyle(
    fontFamily: family,
    fontSize: 30,
    height: 40 / 30,
    fontWeight: FontWeight.w800,
    color: FxColors.textStrong,
  );

  /// 24 / 34 / 700
  static const TextStyle h1 = TextStyle(
    fontFamily: family,
    fontSize: 24,
    height: 34 / 24,
    fontWeight: FontWeight.w700,
    color: FxColors.textStrong,
  );

  /// 20 / 30 / 700
  static const TextStyle h2 = TextStyle(
    fontFamily: family,
    fontSize: 20,
    height: 30 / 20,
    fontWeight: FontWeight.w700,
    color: FxColors.textStrong,
  );

  /// 17 / 26 / 600
  static const TextStyle h3 = TextStyle(
    fontFamily: family,
    fontSize: 17,
    height: 26 / 17,
    fontWeight: FontWeight.w600,
    color: FxColors.textStrong,
  );

  /// 15 / 24 / 400
  static const TextStyle bodyL = TextStyle(
    fontFamily: family,
    fontSize: 15,
    height: 24 / 15,
    fontWeight: FontWeight.w400,
    color: FxColors.textBody,
  );

  /// 14 / 22 / 400
  static const TextStyle body = TextStyle(
    fontFamily: family,
    fontSize: 14,
    height: 22 / 14,
    fontWeight: FontWeight.w400,
    color: FxColors.textBody,
  );

  /// 13 / 20 / 500 — field labels and button text.
  static const TextStyle label = TextStyle(
    fontFamily: family,
    fontSize: 13,
    height: 20 / 13,
    fontWeight: FontWeight.w500,
    color: FxColors.textBody,
  );

  /// 12 / 18 / 400
  static const TextStyle caption = TextStyle(
    fontFamily: family,
    fontSize: 12,
    height: 18 / 12,
    fontWeight: FontWeight.w400,
    color: FxColors.textMuted,
  );

  /// 11 / 16 / 600
  static const TextStyle micro = TextStyle(
    fontFamily: family,
    fontSize: 11,
    height: 16 / 11,
    fontWeight: FontWeight.w600,
    color: FxColors.textFaint,
  );

  /// 15 / 22 / 700 — all money and table figures, tabular so digits do not jump.
  static const TextStyle money = TextStyle(
    fontFamily: family,
    fontSize: 15,
    height: 22 / 15,
    fontWeight: FontWeight.w700,
    color: FxColors.textStrong,
    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
  );

  // Aliases kept so the rest of the app keeps compiling against the same names.

  /// Alias of [h3] for card and section titles.
  static const TextStyle title = h3;

  /// Body text at weight 600, for values and row titles.
  static const TextStyle bodyStrong = TextStyle(
    fontFamily: family,
    fontSize: 14,
    height: 22 / 14,
    fontWeight: FontWeight.w600,
    color: FxColors.textStrong,
  );

  /// Secondary line under a title.
  static const TextStyle bodySmall = caption;
}

/// Icon sizes used across the design. The Figma draws Lucide at 20 with a
/// 1.75 stroke; the smaller and larger sizes step from there.
class FxIcons {
  const FxIcons._();

  static const double stroke = 1.75;
  static const double sm = 16;
  static const double md = 20;
  static const double lg = 24;
  static const double xl = 28;
}

/// Icon sizes used across the design.
class FxIcon {
  const FxIcon._();

  static const double sm = 16;
  static const double md = 20;
  static const double lg = 24;
  static const double xl = 28;
}

/// Layout constants shared by the shells.
class FxLayout {
  const FxLayout._();

  /// Phone breakpoint: below this the bottom bar shell is used.
  static const double phoneMax = 600;

  /// Tablet breakpoint: rail shell between phone and this.
  static const double tabletMax = 1024;

  /// Maximum content width on very wide desktop windows.
  static const double contentMaxWidth = 1320;

  /// Height of the mobile header band.
  static const double mobileHeaderHeight = 96;

  /// Height of the bottom navigation bar.
  static const double bottomBarHeight = 68;

  /// Minimum tap target.
  static const double minTapTarget = 44;
}
