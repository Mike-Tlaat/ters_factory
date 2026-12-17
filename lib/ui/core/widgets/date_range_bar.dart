import 'package:flutter/material.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../domain/logic/formatters.dart';

/// Unified filter & date-range toolbar supporting start/end dates, quick presets, and search.
class DateRangeBar extends StatelessWidget {
  const DateRangeBar({
    super.key,
    required this.startDate,
    required this.endDate,
    required this.onRangeChanged,
    this.searchController,
    this.searchHint = 'بحث...',
    this.onSearchChanged,
    this.extraActions = const [],
  });

  final DateTime startDate;
  final DateTime endDate;
  final void Function(DateTime start, DateTime end) onRangeChanged;
  final TextEditingController? searchController;
  final String searchHint;
  final ValueChanged<String>? onSearchChanged;
  final List<Widget> extraActions;

  Future<void> _pickSingleDate(BuildContext context, {required bool isStart}) async {
    final initial = isStart ? startDate : endDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      locale: const Locale('ar'),
    );
    if (picked == null) return;
    if (isStart) {
      final adjustedEnd = picked.isAfter(endDate) ? picked : endDate;
      onRangeChanged(
        DateTime(picked.year, picked.month, picked.day, 0, 0, 0),
        DateTime(adjustedEnd.year, adjustedEnd.month, adjustedEnd.day, 23, 59, 59),
      );
    } else {
      final adjustedStart = picked.isBefore(startDate) ? picked : startDate;
      onRangeChanged(
        DateTime(adjustedStart.year, adjustedStart.month, adjustedStart.day, 0, 0, 0),
        DateTime(picked.year, picked.month, picked.day, 23, 59, 59),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Card(
      child: Padding(
        padding: AppSpacing.cardCompact,
        child: Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (searchController != null || onSearchChanged != null)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: context.isCompact ? double.infinity : 260,
                ),
                child: TextField(
                  controller: searchController,
                  onChanged: onSearchChanged,
                  decoration: InputDecoration(
                    hintText: searchHint,
                    prefixIcon: const Icon(Icons.search, size: 20),
                  ),
                ),
              ),
            OutlinedButton.icon(
              onPressed: () => _pickSingleDate(context, isStart: true),
              icon: const Icon(Icons.date_range, size: 18),
              label: Text('من: ${AppFormatters.formatDate(startDate)}'),
            ),
            OutlinedButton.icon(
              onPressed: () => _pickSingleDate(context, isStart: false),
              icon: const Icon(Icons.event, size: 18),
              label: Text('إلى: ${AppFormatters.formatDate(endDate)}'),
            ),
            ActionChip(
              label: const Text('اليوم'),
              onPressed: () {
                final b = AppFormatters.dayBounds(now);
                onRangeChanged(b.start, b.end);
              },
            ),
            ActionChip(
              label: const Text('هذا الأسبوع'),
              onPressed: () {
                final b = AppFormatters.currentWorkWeekRange(now);
                onRangeChanged(b.start, b.end);
              },
            ),
            ActionChip(
              label: const Text('هذا الشهر'),
              onPressed: () {
                final b = AppFormatters.monthBounds(now);
                onRangeChanged(b.start, b.end);
              },
            ),
            ...extraActions,
          ],
        ),
      ),
    );
  }
}
