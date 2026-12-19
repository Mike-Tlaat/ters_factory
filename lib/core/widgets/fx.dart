import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../theme/figma_tokens.dart';

/// Components matching DS-1 in the Ters Factory Figma file.
///
/// The sheet is the specification: sections 05 buttons, 06 fields, 07 badges
/// and tabs, 08 table, 09 cards. Every value here comes from that sheet, and
/// every icon is Lucide at 20 with the design's 1.75 stroke.

/// Lucide glyphs used by the design, so no screen reaches for Material icons.
class FxGlyph {
  const FxGlyph._();

  static const IconData home = LucideIcons.layoutDashboard;
  static const IconData sales = LucideIcons.receipt;
  static const IconData factories = LucideIcons.factory;
  static const IconData employees = LucideIcons.users;
  static const IconData more = LucideIcons.menu;
  static const IconData treasury = LucideIcons.wallet;
  static const IconData money = LucideIcons.banknote;
  static const IconData bell = LucideIcons.bell;
  static const IconData filter = LucideIcons.filter;
  static const IconData search = LucideIcons.search;
  static const IconData add = LucideIcons.plus;
  static const IconData upload = LucideIcons.upload;
  static const IconData download = LucideIcons.download;
  static const IconData close = LucideIcons.x;
  static const IconData alert = LucideIcons.alertCircle;
  static const IconData back = LucideIcons.arrowUpRight;
  static const IconData forward = LucideIcons.arrowDownLeft;
  static const IconData chart = LucideIcons.pieChart;
  static const IconData trending = LucideIcons.trendingUp;
  static const IconData calendar = LucideIcons.calendar;
  static const IconData card = LucideIcons.creditCard;
  static const IconData file = LucideIcons.fileText;
  static const IconData settings = LucideIcons.settings;
  static const IconData user = LucideIcons.user;
  static const IconData edit = LucideIcons.pencil;
  static const IconData delete = LucideIcons.trash2;
  static const IconData check = LucideIcons.check;
  static const IconData clock = LucideIcons.clock;
  static const IconData chevronDown = LucideIcons.chevronDown;
  static const IconData logout = LucideIcons.logOut;
  static const IconData shield = LucideIcons.shield;
}

/// White card, hairline border, 16 radius (DS-1 section 09).
class FxCard extends StatelessWidget {
  const FxCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(FxSpace.md),
    this.onTap,
    this.margin,
    this.color,
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? margin;
  final Color? color;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: color ?? FxColors.surface,
        borderRadius: FxRadius.cardR,
        border: Border.all(color: borderColor ?? FxColors.border),
        boxShadow: FxShadow.level1,
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
    );
  }
}

/// Card or section title with an optional quiet trailing action.
class FxSectionHeader extends StatelessWidget {
  const FxSectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title, style: FxType.h3),
              if (subtitle != null) ...<Widget>[
                const SizedBox(height: 2),
                Text(subtitle!, style: FxType.caption),
              ],
            ],
          ),
        ),
        if (actionLabel != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              foregroundColor: FxColors.primary,
              padding: const EdgeInsets.symmetric(horizontal: FxSpace.xs),
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(actionLabel!, style: FxType.label.copyWith(color: FxColors.primary)),
          ),
      ],
    );
  }
}

/// Button kinds on the design sheet: primary, secondary, ghost.
enum FxButtonKind { primary, secondary, ghost }

/// Button sizes on the design sheet: three steps.
enum FxButtonSize { small, medium, large }

/// The design's button: 14 radius, icon then label (RTL puts the icon right),
/// blue primary with white text, secondary white with a hairline border,
/// ghost as text only.
class FxButton extends StatelessWidget {
  const FxButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.kind = FxButtonKind.primary,
    this.size = FxButtonSize.large,
    this.busy = false,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final FxButtonKind kind;
  final FxButtonSize size;
  final bool busy;
  final bool expand;

  double get _height => switch (size) {
        FxButtonSize.small => 36,
        FxButtonSize.medium => 44,
        FxButtonSize.large => 50,
      };

  double get _iconSize => switch (size) {
        FxButtonSize.small => FxIcons.sm,
        FxButtonSize.medium => FxIcons.md,
        FxButtonSize.large => FxIcons.md,
      };

  @override
  Widget build(BuildContext context) {
    final bool enabled = onPressed != null && !busy;

    final (Color bg, Color fg, BorderSide side) = switch (kind) {
      FxButtonKind.primary => (
          FxColors.primary,
          Colors.white,
          BorderSide.none,
        ),
      FxButtonKind.secondary => (
          FxColors.surface,
          FxColors.textStrong,
          const BorderSide(color: FxColors.border),
        ),
      FxButtonKind.ghost => (
          Colors.transparent,
          FxColors.primary,
          BorderSide.none,
        ),
    };

    final Widget content = busy
        ? SizedBox(
            height: 18,
            width: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: fg),
          )
        : Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (icon != null) ...<Widget>[
                Icon(icon, size: _iconSize, color: fg),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: FxType.label.copyWith(
                  color: fg,
                  fontWeight: FontWeight.w600,
                  fontSize: size == FxButtonSize.small ? 12 : 13,
                ),
              ),
            ],
          );

    return SizedBox(
      width: expand ? double.infinity : null,
      height: _height,
      child: Material(
        color: enabled ? bg : bg.withValues(alpha: 0.5),
        borderRadius: FxRadius.buttonR,
        child: InkWell(
          onTap: enabled ? onPressed : null,
          borderRadius: FxRadius.buttonR,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: FxRadius.buttonR,
              border: side == BorderSide.none ? null : Border.fromBorderSide(side),
            ),
            padding: const EdgeInsets.symmetric(horizontal: FxSpace.md),
            alignment: Alignment.center,
            child: content,
          ),
        ),
      ),
    );
  }
}

/// The design's text field: label above, 12 radius, hairline border, 44 tall.
class FxField extends StatelessWidget {
  const FxField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.keyboardType,
    this.obscure = false,
    this.icon,
    this.suffixIcon,
    this.onChanged,
    this.enabled = true,
    this.readOnly = false,
    this.onTap,
    this.maxLines = 1,
    this.errorText,
    this.initialValue,
    this.textInputAction,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final TextInputType? keyboardType;
  final bool obscure;
  final IconData? icon;
  final IconData? suffixIcon;
  final ValueChanged<String>? onChanged;
  final bool enabled;
  final bool readOnly;
  final VoidCallback? onTap;
  final int maxLines;
  final String? errorText;
  final String? initialValue;
  final TextInputAction? textInputAction;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: FxType.label),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          initialValue: initialValue,
          keyboardType: keyboardType,
          obscureText: obscure,
          onChanged: onChanged,
          enabled: enabled,
          readOnly: readOnly,
          onTap: onTap,
          maxLines: obscure ? 1 : maxLines,
          textInputAction: textInputAction,
          style: FxType.body,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: FxType.body.copyWith(color: FxColors.textFaint),
            errorText: errorText,
            filled: true,
            fillColor: enabled ? FxColors.surface : FxColors.surfaceSubtle,
            prefixIcon: icon == null
                ? null
                : Icon(icon, size: FxIcons.md, color: FxColors.textMuted),
            suffixIcon: suffixIcon == null
                ? null
                : Icon(suffixIcon, size: FxIcons.md, color: FxColors.textMuted),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: FxSpace.sm,
              vertical: 12,
            ),
            constraints: const BoxConstraints(minHeight: 44),
            border: const OutlineInputBorder(
              borderRadius: FxRadius.fieldR,
              borderSide: BorderSide(color: FxColors.border),
            ),
            enabledBorder: const OutlineInputBorder(
              borderRadius: FxRadius.fieldR,
              borderSide: BorderSide(color: FxColors.border),
            ),
            focusedBorder: const OutlineInputBorder(
              borderRadius: FxRadius.fieldR,
              borderSide: BorderSide(color: FxColors.primary, width: 1.5),
            ),
            errorBorder: const OutlineInputBorder(
              borderRadius: FxRadius.fieldR,
              borderSide: BorderSide(color: FxColors.danger),
            ),
            focusedErrorBorder: const OutlineInputBorder(
              borderRadius: FxRadius.fieldR,
              borderSide: BorderSide(color: FxColors.danger, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}

/// The badge vocabulary from DS-1 section 07.
enum FxBadgeKind { active, draft, financial, late, paid, info }

class FxBadge extends StatelessWidget {
  const FxBadge({super.key, required this.label, this.kind = FxBadgeKind.info});

  final String label;
  final FxBadgeKind kind;

  /// Convenience: pick the badge from an Arabic or English status word.
  factory FxBadge.forStatus(String status) {
    switch (status.trim()) {
      case 'نشط':
      case 'active':
        return FxBadge(label: 'نشط', kind: FxBadgeKind.active);
      case 'مسودة':
      case 'draft':
        return FxBadge(label: 'مسودة', kind: FxBadgeKind.draft);
      case 'مالي':
      case 'financial':
        return FxBadge(label: 'مالي', kind: FxBadgeKind.financial);
      case 'متأخر':
      case 'late':
        return FxBadge(label: 'متأخر', kind: FxBadgeKind.late);
      case 'مدفوع':
      case 'paid':
        return FxBadge(label: 'مدفوع', kind: FxBadgeKind.paid);
      default:
        return FxBadge(label: status, kind: FxBadgeKind.info);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = switch (kind) {
      FxBadgeKind.active => (FxColors.primaryTint, FxColors.primary),
      FxBadgeKind.draft => (FxColors.surfaceSubtle, FxColors.textMuted),
      FxBadgeKind.financial => (FxColors.successTint, FxColors.success),
      FxBadgeKind.paid => (FxColors.successTint, FxColors.success),
      FxBadgeKind.late => (FxColors.warningTint, FxColors.warning),
      FxBadgeKind.info => (FxColors.primaryTint, FxColors.primary),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: FxRadius.pillR),
      child: Text(label, style: FxType.micro.copyWith(color: fg)),
    );
  }
}

/// Underline tabs from DS-1 section 07.
class FxTabs extends StatelessWidget {
  const FxTabs({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
    this.scrollable = false,
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final List<Widget> tabs = <Widget>[];
    for (int i = 0; i < labels.length; i++) {
      final bool active = i == index;
      tabs.add(
        InkWell(
          onTap: () => onChanged(i),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: FxSpace.sm, vertical: 10),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: active ? FxColors.primary : Colors.transparent,
                  width: 2,
                ),
              ),
            ),
            child: Text(
              labels[i],
              style: FxType.label.copyWith(
                color: active ? FxColors.primary : FxColors.textMuted,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ),
      );
    }
    final Widget row = Row(
      mainAxisSize: scrollable ? MainAxisSize.min : MainAxisSize.max,
      children: scrollable
          ? tabs
          : tabs.map((Widget t) => Expanded(child: Center(child: t))).toList(),
    );
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: FxColors.border)),
      ),
      child: scrollable ? SingleChildScrollView(scrollDirection: Axis.horizontal, child: row) : row,
    );
  }
}

/// One column of an [FxTable].
class FxColumn {
  const FxColumn(this.label, {this.flex = 1, this.align = TextAlign.start, this.money = false});

  final String label;
  final int flex;
  final TextAlign align;
  final bool money;
}

/// The table from DS-1 section 08: muted header row, hairline row dividers,
/// right-aligned RTL cells.
class FxTable extends StatelessWidget {
  const FxTable({
    super.key,
    required this.columns,
    required this.rows,
    this.onRowTap,
    this.emptyLabel = 'لا توجد بيانات',
  });

  final List<FxColumn> columns;
  final List<List<Widget>> rows;
  final void Function(int index)? onRowTap;
  final String emptyLabel;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: FxSpace.xl),
        child: Center(child: Text(emptyLabel, style: FxType.caption)),
      );
    }
    return Column(
      children: <Widget>[
        Container(
          color: FxColors.surfaceSubtle,
          padding: const EdgeInsets.symmetric(horizontal: FxSpace.sm, vertical: 10),
          child: Row(
            children: columns
                .map((FxColumn c) => Expanded(
                      flex: c.flex,
                      child: Text(
                        c.label,
                        textAlign: c.align,
                        style: FxType.caption.copyWith(
                          fontWeight: FontWeight.w600,
                          color: FxColors.textMuted,
                        ),
                      ),
                    ))
                .toList(),
          ),
        ),
        ...List<Widget>.generate(rows.length, (int i) {
          return InkWell(
            onTap: onRowTap == null ? null : () => onRowTap!(i),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: FxSpace.sm, vertical: 12),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: FxColors.border)),
              ),
              child: Row(
                children: columns
                    .map((FxColumn c) => Expanded(
                          flex: c.flex,
                          child: DefaultTextStyle(
                            style: c.money ? FxType.money : FxType.body,
                            textAlign: c.align,
                            child: Align(
                              alignment: c.align == TextAlign.end
                                  ? Alignment.centerLeft
                                  : (c.align == TextAlign.center
                                      ? Alignment.center
                                      : Alignment.centerRight),
                              child: rows[i][columns.indexOf(c)],
                            ),
                          ),
                        ))
                    .toList(),
              ),
            ),
          );
        }),
      ],
    );
  }
}

/// Tinted header band that opens a mobile screen.
class FxHeaderBand extends StatelessWidget {
  const FxHeaderBand({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.actions = const <Widget>[],
    this.rounded = true,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final List<Widget> actions;
  final bool rounded;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        FxSpace.md,
        MediaQuery.paddingOf(context).top + FxSpace.sm,
        FxSpace.md,
        FxSpace.lg,
      ),
      decoration: BoxDecoration(
        color: FxColors.primaryTint,
        borderRadius: rounded
            ? const BorderRadius.vertical(bottom: Radius.circular(FxRadius.sheet))
            : BorderRadius.zero,
      ),
      child: Row(
        children: <Widget>[
          if (leading != null) ...<Widget>[leading!, const SizedBox(width: FxSpace.sm)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: FxType.h1),
                if (subtitle != null) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: FxType.caption),
                ],
              ],
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

/// Round icon button used in the header band.
class FxIconButton extends StatelessWidget {
  const FxIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.background = FxColors.surface,
    this.foreground = FxColors.primary,
    this.size = 40,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final Color background;
  final Color foreground;
  final double size;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: FxRadius.fieldR,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: background,
          borderRadius: FxRadius.fieldR,
          border: Border.all(color: FxColors.primaryTintBorder),
        ),
        child: Icon(icon, size: FxIcons.md, color: foreground),
      ),
    );
  }
}

/// One label-over-value metric.
class FxMetric extends StatelessWidget {
  const FxMetric({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
    this.align = CrossAxisAlignment.start,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final CrossAxisAlignment align;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: align,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(label, style: FxType.caption),
        const SizedBox(height: 4),
        Text(
          value,
          style: FxType.money.copyWith(color: valueColor ?? FxColors.textStrong),
        ),
      ],
    );
  }
}

/// List row: leading icon chip, two lines of text, trailing value.
class FxListRow extends StatelessWidget {
  const FxListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.icon,
    this.onTap,
    this.showDivider = true,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: FxSpace.sm),
            child: Row(
              children: <Widget>[
                if (icon != null) ...<Widget>[
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: FxColors.primaryTint,
                      borderRadius: FxRadius.fieldR,
                    ),
                    child: Icon(icon, size: FxIcons.md, color: FxColors.primary),
                  ),
                  const SizedBox(width: FxSpace.sm),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(title,
                          style: FxType.bodyStrong,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      if (subtitle != null) ...<Widget>[
                        const SizedBox(height: 2),
                        Text(subtitle!,
                            style: FxType.caption,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                      ],
                    ],
                  ),
                ),
                if (trailing != null) ...<Widget>[const SizedBox(width: FxSpace.sm), trailing!],
              ],
            ),
          ),
          if (showDivider) const Divider(height: 1, color: FxColors.border),
        ],
      ),
    );
  }
}

/// One bottom-bar destination.
class FxNavItem {
  const FxNavItem({
    required this.label,
    required this.icon,
    required this.route,
  });

  final String label;
  final IconData icon;
  final String route;
}

/// Bottom bar as drawn in the Figma mobile screens.
class FxBottomBar extends StatelessWidget {
  const FxBottomBar({
    super.key,
    required this.items,
    required this.currentRoute,
    required this.onSelect,
  });

  final List<FxNavItem> items;
  final String currentRoute;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: FxColors.surface,
        border: Border(top: BorderSide(color: FxColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: FxLayout.bottomBarHeight,
          child: Row(
            children: items.map((FxNavItem item) {
              final bool active = currentRoute == item.route;
              final Color color = active ? FxColors.primary : FxColors.textMuted;
              return Expanded(
                child: InkWell(
                  onTap: () => onSelect(item.route),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Icon(item.icon, size: FxIcons.lg, color: color),
                      const SizedBox(height: 3),
                      Text(
                        item.label,
                        style: FxType.micro.copyWith(
                          color: color,
                          fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}
