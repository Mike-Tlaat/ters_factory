import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/core_widgets.dart';
import '../../../data/providers/app_providers.dart';
import '../../../data/repositories/repositories.dart';
import '../../../domain/logic/formatters.dart';
import '../../core/widgets/date_range_bar.dart';
import '../../core/widgets/enterprise_data_table.dart';
import '../../core/widgets/kpi_card.dart';

/// Lists non-production employees with punctual attendance on every non-Friday date in a range.
class RegularEmployeesScreen extends ConsumerStatefulWidget {
  const RegularEmployeesScreen({super.key});

  @override
  ConsumerState<RegularEmployeesScreen> createState() => _RegularEmployeesScreenState();
}

class _RegularEmployeesScreenState extends ConsumerState<RegularEmployeesScreen> {
  late DateTime _start;
  late DateTime _end;

  @override
  void initState() {
    super.initState();
    final bounds = AppFormatters.monthBounds(DateTime.now());
    _start = bounds.start;
    _end = bounds.end;
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(databaseProvider);
    final repository = ref.watch(hrRepositoryProvider);

    return FutureBuilder<List<RegularAttendanceEmployee>>(
      future: repository.findRegularAttendanceEmployees(start: _start, end: _end),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return ErrorView(
            message: 'تعذر تحميل تقرير العمال المنتظمين',
            onRetry: () => setState(() {}),
          );
        }
        if (!snapshot.hasData) return const LoadingView();
        final employees = snapshot.data!;

        return RefreshIndicator(
          onRefresh: () async => setState(() {}),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: AppSpacing.pagePaddingForWidth(context.screenWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DateRangeBar(
                  startDate: _start,
                  endDate: _end,
                  onRangeChanged: (start, end) => setState(() {
                    _start = start;
                    _end = end;
                  }),
                ),
                const SizedBox(height: AppSpacing.sm),
                KpiCard(
                  title: 'عمال بلا تأخير في كل أيام العمل',
                  value: '${employees.length}',
                  icon: Icons.verified_user_outlined,
                  accentColor: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: AppSpacing.sm),
                EnterpriseDataTable<RegularAttendanceEmployee>(
                  items: employees,
                  emptyIcon: Icons.event_busy_outlined,
                  emptyMessage: 'لا يوجد عامل مستوفٍ لشروط الانتظام في هذه الفترة',
                  mobileCardBuilder: (context, row) => ListTile(
                    title: Text(row.employee.name),
                    subtitle: Text('${row.employee.id} • ${row.attendedDays} يوم عمل'),
                  ),
                  columns: [
                    EnterpriseColumn(
                      label: 'الكود',
                      cellBuilder: (_, row) => Text(row.employee.id),
                    ),
                    EnterpriseColumn(
                      label: 'اسم العامل',
                      cellBuilder: (_, row) => Text(
                        row.employee.name,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    EnterpriseColumn(
                      label: 'أيام العمل المنتظم',
                      numeric: true,
                      cellBuilder: (_, row) => Text('${row.attendedDays}'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
