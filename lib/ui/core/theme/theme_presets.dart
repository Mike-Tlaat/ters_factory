import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// All 25 customizable design tokens matching the Custom Theme Studio.
@immutable
class CustomThemeTokens {
  const CustomThemeTokens({
    this.primary = const Color(0xFF1E3A8A),
    this.primaryLight = const Color(0xFF3B82F6),
    this.primaryDark = const Color(0xFF172554),
    this.secondary = const Color(0xFF0EA5E9),
    this.background = const Color(0xFFF8FAFC),
    this.surface = const Color(0xFFFFFFFF),
    this.surfaceVariant = const Color(0xFFF1F5F9),
    this.sidebarBg = const Color(0xFF0F172A),
    this.sidebarText = const Color(0xFFE2E8F0),
    this.sidebarActiveBg = const Color(0xFF1E40AF),
    this.headerBg = const Color(0xFFFFFFFF),
    this.headerText = const Color(0xFF0F172A),
    this.textPrimary = const Color(0xFF0F172A),
    this.textSecondary = const Color(0xFF475569),
    this.textMuted = const Color(0xFF64748B),
    this.border = const Color(0xFFE2E8F0),
    this.danger = const Color(0xFFEF4444),
    this.edit = const Color(0xFFF59E0B),
    this.save = const Color(0xFF10B981),
    this.add = const Color(0xFF3B82F6),
    this.warning = const Color(0xFFF97316),
    this.info = const Color(0xFF0284C7),
    this.tableHeaderBg = const Color(0xFFF1F5F9),
    this.tableHeaderText = const Color(0xFF1E293B),
    this.badgeBg = const Color(0xFFEFF6FF),
  });

  final Color primary;
  final Color primaryLight;
  final Color primaryDark;
  final Color secondary;
  final Color background;
  final Color surface;
  final Color surfaceVariant;
  final Color sidebarBg;
  final Color sidebarText;
  final Color sidebarActiveBg;
  final Color headerBg;
  final Color headerText;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color border;
  final Color danger;
  final Color edit;
  final Color save;
  final Color add;
  final Color warning;
  final Color info;
  final Color tableHeaderBg;
  final Color tableHeaderText;
  final Color badgeBg;

  Map<String, String> toHexMap() => <String, String>{
    'primary': colorToHex(primary),
    'primaryLight': colorToHex(primaryLight),
    'primaryDark': colorToHex(primaryDark),
    'secondary': colorToHex(secondary),
    'background': colorToHex(background),
    'surface': colorToHex(surface),
    'surfaceVariant': colorToHex(surfaceVariant),
    'sidebarBg': colorToHex(sidebarBg),
    'sidebarText': colorToHex(sidebarText),
    'sidebarActiveBg': colorToHex(sidebarActiveBg),
    'headerBg': colorToHex(headerBg),
    'headerText': colorToHex(headerText),
    'textPrimary': colorToHex(textPrimary),
    'textSecondary': colorToHex(textSecondary),
    'textMuted': colorToHex(textMuted),
    'border': colorToHex(border),
    'danger': colorToHex(danger),
    'edit': colorToHex(edit),
    'save': colorToHex(save),
    'add': colorToHex(add),
    'warning': colorToHex(warning),
    'info': colorToHex(info),
    'tableHeaderBg': colorToHex(tableHeaderBg),
    'tableHeaderText': colorToHex(tableHeaderText),
    'badgeBg': colorToHex(badgeBg),
  };

  static CustomThemeTokens fromHexMap(Map<String, dynamic> map) {
    Color parse(String key, Color fallback) {
      final raw = map[key]?.toString();
      return parseHexColor(raw) ?? fallback;
    }

    const d = CustomThemeTokens();
    return CustomThemeTokens(
      primary: parse('primary', d.primary),
      primaryLight: parse('primaryLight', d.primaryLight),
      primaryDark: parse('primaryDark', d.primaryDark),
      secondary: parse('secondary', d.secondary),
      background: parse('background', d.background),
      surface: parse('surface', d.surface),
      surfaceVariant: parse('surfaceVariant', d.surfaceVariant),
      sidebarBg: parse('sidebarBg', d.sidebarBg),
      sidebarText: parse('sidebarText', d.sidebarText),
      sidebarActiveBg: parse('sidebarActiveBg', d.sidebarActiveBg),
      headerBg: parse('headerBg', d.headerBg),
      headerText: parse('headerText', d.headerText),
      textPrimary: parse('textPrimary', d.textPrimary),
      textSecondary: parse('textSecondary', d.textSecondary),
      textMuted: parse('textMuted', d.textMuted),
      border: parse('border', d.border),
      danger: parse('danger', d.danger),
      edit: parse('edit', d.edit),
      save: parse('save', d.save),
      add: parse('add', d.add),
      warning: parse('warning', d.warning),
      info: parse('info', d.info),
      tableHeaderBg: parse('tableHeaderBg', d.tableHeaderBg),
      tableHeaderText: parse('tableHeaderText', d.tableHeaderText),
      badgeBg: parse('badgeBg', d.badgeBg),
    );
  }

  CustomThemeTokens copyWithToken(String key, Color value) {
    final hex = toHexMap();
    hex[key] = colorToHex(value);
    return fromHexMap(hex);
  }
}

/// Named preset definition representing one of the 10 system themes.
class ThemePreset {
  const ThemePreset({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.primaryHex,
    required this.tokens,
  });

  final String id;
  final String nameAr;
  final String nameEn;
  final String primaryHex;
  final CustomThemeTokens tokens;
}

/// Parses `#RRGGBB` or `#AARRGGBB` into a [Color].
Color? parseHexColor(String? hex) {
  if (hex == null) return null;
  var clean = hex.trim().replaceFirst('#', '');
  if (clean.length == 6) {
    clean = 'FF$clean';
  }
  if (clean.length != 8) return null;
  final parsed = int.tryParse(clean, radix: 16);
  return parsed == null ? null : Color(parsed);
}

/// Serializes a [Color] to lowercase `#rrggbb`.
String colorToHex(Color color) {
  final int r = (color.r * 255).round().clamp(0, 255);
  final int g = (color.g * 255).round().clamp(0, 255);
  final int b = (color.b * 255).round().clamp(0, 255);
  return '#${r.toRadixString(16).padLeft(2, '0')}'
      '${g.toRadixString(16).padLeft(2, '0')}'
      '${b.toRadixString(16).padLeft(2, '0')}';
}

/// Complete list of the 10 themes ported faithfully from `themes.css` and `theme.js`.
final List<ThemePreset> kThemePresets = <ThemePreset>[
  const ThemePreset(
    id: 'default',
    nameAr: 'الأزرق الكلاسيكي',
    nameEn: 'Default Classic',
    primaryHex: '#1e3a8a',
    tokens: CustomThemeTokens(
      primary: Color(0xFF1E3A8A),
      primaryLight: Color(0xFF3B82F6),
      primaryDark: Color(0xFF172554),
      secondary: Color(0xFF2563EB),
      background: Color(0xFFF8FAFC),
      sidebarBg: Color(0xFF0F172A),
      sidebarActiveBg: Color(0xFF1E40AF),
    ),
  ),
  const ThemePreset(
    id: 'ocean',
    nameAr: 'المحيط الهادئ',
    nameEn: 'Ocean Teal',
    primaryHex: '#0f766e',
    tokens: CustomThemeTokens(
      primary: Color(0xFF0F766E),
      primaryLight: Color(0xFF14B8A6),
      primaryDark: Color(0xFF134E4A),
      secondary: Color(0xFF0D9488),
      background: Color(0xFFF0FDFA),
      sidebarBg: Color(0xFF042F2E),
      sidebarActiveBg: Color(0xFF0F766E),
      add: Color(0xFF0D9488),
      badgeBg: Color(0xFFCCFBF1),
    ),
  ),
  const ThemePreset(
    id: 'emerald',
    nameAr: 'الزمرد الأخضر',
    nameEn: 'Emerald Forest',
    primaryHex: '#047857',
    tokens: CustomThemeTokens(
      primary: Color(0xFF047857),
      primaryLight: Color(0xFF10B981),
      primaryDark: Color(0xFF064E3B),
      secondary: Color(0xFF059669),
      background: Color(0xFFECFDF5),
      sidebarBg: Color(0xFF022C22),
      sidebarActiveBg: Color(0xFF047857),
      add: Color(0xFF059669),
      badgeBg: Color(0xFFD1FAE5),
    ),
  ),
  const ThemePreset(
    id: 'royal',
    nameAr: 'البنفسجي الملكي',
    nameEn: 'Royal Violet',
    primaryHex: '#6d28d9',
    tokens: CustomThemeTokens(
      primary: Color(0xFF6D28D9),
      primaryLight: Color(0xFF8B5CF6),
      primaryDark: Color(0xFF4C1D95),
      secondary: Color(0xFF7C3AED),
      background: Color(0xFFF5F3FF),
      sidebarBg: Color(0xFF1E1B4B),
      sidebarActiveBg: Color(0xFF6D28D9),
      add: Color(0xFF7C3AED),
      badgeBg: Color(0xFFEDE9FE),
    ),
  ),
  const ThemePreset(
    id: 'slate',
    nameAr: 'الرمادي التنفيذي',
    nameEn: 'Slate Corporate',
    primaryHex: '#334155',
    tokens: CustomThemeTokens(
      primary: Color(0xFF334155),
      primaryLight: Color(0xFF64748B),
      primaryDark: Color(0xFF0F172A),
      secondary: Color(0xFF475569),
      background: Color(0xFFF8FAFC),
      sidebarBg: Color(0xFF090D16),
      sidebarActiveBg: Color(0xFF334155),
      add: Color(0xFF475569),
      badgeBg: Color(0xFFE2E8F0),
    ),
  ),
  const ThemePreset(
    id: 'amber',
    nameAr: 'الذهبي الدافئ',
    nameEn: 'Amber Gold',
    primaryHex: '#b45309',
    tokens: CustomThemeTokens(
      primary: Color(0xFFB45309),
      primaryLight: Color(0xFFF59E0B),
      primaryDark: Color(0xFF78350F),
      secondary: Color(0xFFD97706),
      background: Color(0xFFFFFBEB),
      sidebarBg: Color(0xFF27170A),
      sidebarActiveBg: Color(0xFFB45309),
      add: Color(0xFFD97706),
      badgeBg: Color(0xFFFEF3C7),
    ),
  ),
  const ThemePreset(
    id: 'rose',
    nameAr: 'الوردي المشرق',
    nameEn: 'Rose Blossom',
    primaryHex: '#be123c',
    tokens: CustomThemeTokens(
      primary: Color(0xFFBE123C),
      primaryLight: Color(0xFFF43F5E),
      primaryDark: Color(0xFF881337),
      secondary: Color(0xFFE11D48),
      background: Color(0xFFFFF1F2),
      sidebarBg: Color(0xFF2E0B16),
      sidebarActiveBg: Color(0xFFBE123C),
      add: Color(0xFFE11D48),
      badgeBg: Color(0xFFFFE4E6),
    ),
  ),
  const ThemePreset(
    id: 'indigo',
    nameAr: 'النيلي العميق',
    nameEn: 'Deep Indigo',
    primaryHex: '#3730a3',
    tokens: CustomThemeTokens(
      primary: Color(0xFF3730A3),
      primaryLight: Color(0xFF6366F1),
      primaryDark: Color(0xFF1E1B4B),
      secondary: Color(0xFF4F46E5),
      background: Color(0xFFEEF2FF),
      sidebarBg: Color(0xFF111033),
      sidebarActiveBg: Color(0xFF3730A3),
      add: Color(0xFF4F46E5),
      badgeBg: Color(0xFFE0E7FF),
    ),
  ),
  const ThemePreset(
    id: 'colorblind',
    nameAr: 'وضع عمى الألوان (تباين عالٍ)',
    nameEn: 'Colorblind High Contrast',
    primaryHex: '#0072b2',
    tokens: CustomThemeTokens(
      primary: Color(0xFF0072B2),
      primaryLight: Color(0xFF56B4E9),
      primaryDark: Color(0xFF004C78),
      secondary: Color(0xFF009E73),
      background: Color(0xFFFFFFFF),
      surface: Color(0xFFFFFFFF),
      surfaceVariant: Color(0xFFF3F4F6),
      sidebarBg: Color(0xFF0B192C),
      sidebarActiveBg: Color(0xFF0072B2),
      border: Color(0xFF94A3B8),
      danger: Color(0xFFD55E00),
      edit: Color(0xFFE69F00),
      save: Color(0xFF009E73),
      add: Color(0xFF0072B2),
      warning: Color(0xFFCC79A7),
      info: Color(0xFF56B4E9),
      badgeBg: Color(0xFFE0F2FE),
    ),
  ),
  const ThemePreset(
    id: 'custom',
    nameAr: 'استوديو الألوان المخصص',
    nameEn: 'Custom Studio',
    primaryHex: '#1e3a8a',
    tokens: CustomThemeTokens(),
  ),
];

/// Extension exposing semantic ERP action colors on [ThemeData].
class ErpActionColors extends ThemeExtension<ErpActionColors> {
  const ErpActionColors({
    required this.danger,
    required this.edit,
    required this.save,
    required this.add,
    required this.warning,
    required this.info,
    required this.sidebarBg,
    required this.sidebarText,
    required this.sidebarActiveBg,
    required this.tableHeaderBg,
    required this.tableHeaderText,
    required this.badgeBg,
    required this.border,
  });

  final Color danger;
  final Color edit;
  final Color save;
  final Color add;
  final Color warning;
  final Color info;
  final Color sidebarBg;
  final Color sidebarText;
  final Color sidebarActiveBg;
  final Color tableHeaderBg;
  final Color tableHeaderText;
  final Color badgeBg;
  final Color border;

  @override
  ErpActionColors copyWith({
    Color? danger,
    Color? edit,
    Color? save,
    Color? add,
    Color? warning,
    Color? info,
    Color? sidebarBg,
    Color? sidebarText,
    Color? sidebarActiveBg,
    Color? tableHeaderBg,
    Color? tableHeaderText,
    Color? badgeBg,
    Color? border,
  }) {
    return ErpActionColors(
      danger: danger ?? this.danger,
      edit: edit ?? this.edit,
      save: save ?? this.save,
      add: add ?? this.add,
      warning: warning ?? this.warning,
      info: info ?? this.info,
      sidebarBg: sidebarBg ?? this.sidebarBg,
      sidebarText: sidebarText ?? this.sidebarText,
      sidebarActiveBg: sidebarActiveBg ?? this.sidebarActiveBg,
      tableHeaderBg: tableHeaderBg ?? this.tableHeaderBg,
      tableHeaderText: tableHeaderText ?? this.tableHeaderText,
      badgeBg: badgeBg ?? this.badgeBg,
      border: border ?? this.border,
    );
  }

  @override
  ErpActionColors lerp(ThemeExtension<ErpActionColors>? other, double t) {
    if (other is! ErpActionColors) return this;
    return ErpActionColors(
      danger: Color.lerp(danger, other.danger, t) ?? danger,
      edit: Color.lerp(edit, other.edit, t) ?? edit,
      save: Color.lerp(save, other.save, t) ?? save,
      add: Color.lerp(add, other.add, t) ?? add,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      info: Color.lerp(info, other.info, t) ?? info,
      sidebarBg: Color.lerp(sidebarBg, other.sidebarBg, t) ?? sidebarBg,
      sidebarText: Color.lerp(sidebarText, other.sidebarText, t) ?? sidebarText,
      sidebarActiveBg: Color.lerp(sidebarActiveBg, other.sidebarActiveBg, t) ?? sidebarActiveBg,
      tableHeaderBg: Color.lerp(tableHeaderBg, other.tableHeaderBg, t) ?? tableHeaderBg,
      tableHeaderText: Color.lerp(tableHeaderText, other.tableHeaderText, t) ?? tableHeaderText,
      badgeBg: Color.lerp(badgeBg, other.badgeBg, t) ?? badgeBg,
      border: Color.lerp(border, other.border, t) ?? border,
    );
  }
}

/// Builds clean Material 3 Light and Dark [ThemeData] using `Cairo` & tabular numerals.
class AppThemeBuilder {
  const AppThemeBuilder._();

  static ThemePreset findPresetByIdOrHex({String? presetId, String? themeHex}) {
    if (presetId != null) {
      for (final p in kThemePresets) {
        if (p.id == presetId) return p;
      }
    }
    if (themeHex != null) {
      final norm = themeHex.trim().toLowerCase();
      for (final p in kThemePresets) {
        if (p.primaryHex.toLowerCase() == norm) return p;
      }
    }
    return kThemePresets.first;
  }

  /// Generates Material 3 [ThemeData] for either light or dark brightness.
  static ThemeData build({
    required CustomThemeTokens tokens,
    required bool isDark,
  }) {
    return AppTheme.build(tokens: tokens, isDark: isDark);
  }
}

/// Convenience getter for [ErpActionColors] from [BuildContext].
extension ErpThemeContextX on BuildContext {
  ErpActionColors get erpColors =>
      Theme.of(this).extension<ErpActionColors>() ??
      const ErpActionColors(
        danger: Color(0xFFEF4444),
        edit: Color(0xFFF59E0B),
        save: Color(0xFF10B981),
        add: Color(0xFF3B82F6),
        warning: Color(0xFFF97316),
        info: Color(0xFF0284C7),
        sidebarBg: Color(0xFF0F172A),
        sidebarText: Color(0xFFE2E8F0),
        sidebarActiveBg: Color(0xFF1E40AF),
        tableHeaderBg: Color(0xFFF1F5F9),
        tableHeaderText: Color(0xFF1E293B),
        badgeBg: Color(0xFFEFF6FF),
        border: Color(0xFFE2E8F0),
      );
}
