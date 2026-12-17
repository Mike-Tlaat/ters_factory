import 'package:flutter/material.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/core_widgets.dart';
import '../theme/theme_presets.dart';

/// Column definition for [EnterpriseDataTable].
class EnterpriseColumn<T> {
  const EnterpriseColumn({
    required this.label,
    required this.cellBuilder,
    this.width,
    this.numeric = false,
  });

  final String label;
  final Widget Function(BuildContext context, T item) cellBuilder;
  final double? width;
  final bool numeric;
}

/// Clean responsive ERP table that renders a full structured table on desktop/tablet
/// and scannable cards on narrow mobile screens, with optional footer totals.
class EnterpriseDataTable<T> extends StatefulWidget {
  const EnterpriseDataTable({
    super.key,
    required this.items,
    required this.columns,
    this.emptyMessage = 'لا توجد بيانات مسجلة حتى الآن',
    this.emptyIcon = Icons.inbox_outlined,
    this.onRowTap,
    this.mobileCardBuilder,
    this.footerSummary,
  });

  final List<T> items;
  final List<EnterpriseColumn<T>> columns;
  final String emptyMessage;
  final IconData emptyIcon;
  final void Function(T item)? onRowTap;
  final Widget Function(BuildContext context, T item)? mobileCardBuilder;
  final Widget? footerSummary;

  @override
  State<EnterpriseDataTable<T>> createState() => _EnterpriseDataTableState<T>();
}

class _EnterpriseDataTableState<T> extends State<EnterpriseDataTable<T>> {
  final ScrollController _horizontalScrollController = ScrollController();

  @override
  void dispose() {
    _horizontalScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.erpColors;

    if (widget.items.isEmpty) {
      return AppCard(
        child: EmptyState(
          icon: widget.emptyIcon,
          message: widget.emptyMessage,
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool useMobileCards = constraints.maxWidth < 640 && widget.mobileCardBuilder != null;
        if (useMobileCards) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...widget.items.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs + 2),
                  child: InkWell(
                    onTap: widget.onRowTap != null ? () => widget.onRowTap!(item) : null,
                    borderRadius: AppRadius.card,
                    child: widget.mobileCardBuilder!(context, item),
                  ),
                ),
              ),
              if (widget.footerSummary != null) ...[
                const SizedBox(height: AppSpacing.xxs),
                Card(
                  color: colors.tableHeaderBg,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: widget.footerSummary,
                  ),
                ),
              ],
            ],
          );
        }

        return Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Scrollbar(
                controller: _horizontalScrollController,
                child: SingleChildScrollView(
                  controller: _horizontalScrollController,
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minWidth: constraints.hasBoundedWidth ? constraints.maxWidth : 0,
                    ),
                    child: DataTable(
                      headingRowColor: WidgetStatePropertyAll(colors.tableHeaderBg),
                      headingTextStyle: theme.textTheme.titleSmall?.copyWith(
                        color: colors.tableHeaderText,
                        fontWeight: FontWeight.w700,
                      ),
                      dataRowMinHeight: 56,
                      dataRowMaxHeight: 76,
                      columnSpacing: AppSpacing.lg,
                      horizontalMargin: AppSpacing.md,
                      showCheckboxColumn: false,
                      columns: widget.columns
                          .map(
                            (col) => DataColumn(
                              numeric: col.numeric,
                              label: col.width != null
                                  ? SizedBox(width: col.width, child: Text(col.label))
                                  : Text(col.label),
                            ),
                          )
                          .toList(),
                      rows: List<DataRow>.generate(widget.items.length, (idx) {
                        final item = widget.items[idx];
                        final isAlt = idx.isOdd;
                        return DataRow(
                          color: isAlt
                              ? WidgetStatePropertyAll(
                                  theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
                                )
                              : null,
                          onSelectChanged: widget.onRowTap != null
                              ? (_) => widget.onRowTap!(item)
                              : null,
                          mouseCursor: widget.onRowTap != null
                              ? const WidgetStatePropertyAll(SystemMouseCursors.click)
                              : null,
                          cells: widget.columns
                              .map((col) => DataCell(col.cellBuilder(context, item)))
                              .toList(),
                        );
                      }),
                    ),
                  ),
                ),
              ),
              if (widget.footerSummary != null) ...[
                const Divider(height: 1),
                Container(
                  color: colors.tableHeaderBg,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: widget.footerSummary,
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
