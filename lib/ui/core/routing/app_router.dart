import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/providers/app_providers.dart';
import '../../../data/services/google_drive_sync_service.dart';
import '../../features/auth/forgot_password_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/dashboard/home_dashboard_screen.dart';
import '../../features/debts/debts_screen.dart';
import '../../features/factories/factories_screen.dart';
import '../../features/factories/factory_details_screen.dart';
import '../../features/factories/factory_operation_summary_screen.dart';
import '../../features/hr/attendance_screen.dart';
import '../../features/hr/employee_advances_screen.dart';
import '../../features/hr/employees_screen.dart';
import '../../features/hr/regular_employees_screen.dart';
import '../../features/hr/salaries_screen.dart';
import '../../features/inventory/materials_products_screen.dart';
import '../../features/reports/overall_summary_pages.dart';
import '../../features/reports/fixed_salary_reports_screen.dart';
import '../../features/reports/worker_pay_detail_screen.dart';
import '../../features/reports/worker_pay_reports_screen.dart';
import '../../features/sales/private_sales_screen.dart';
import '../../features/sales/regular_sales_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/settings/settings_password_screen.dart';
import '../../features/suppliers/suppliers_screen.dart';
import '../../features/sync/sync_center_screen.dart';
import '../../features/treasury/expenses_treasury_screen.dart';
import '../shell/adaptive_app_shell.dart';

/// Global router provider guarding authenticated vs public routes and wrapping ERP views in [AdaptiveAppShell].
final appRouterProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authControllerProvider);

  return GoRouter(
    initialLocation: authState.isLoggedIn ? '/home' : '/login',
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('صفحة غير موجودة')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.explore_off_rounded, size: 48),
              const SizedBox(height: 12),
              Text(
                'تعذر العثور على المسار: ${state.uri}',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => context.go('/home'),
                icon: const Icon(Icons.home_rounded),
                label: const Text('العودة للرئيسية'),
              ),
            ],
          ),
        ),
      ),
    ),
    redirect: (context, state) {
      final loggedIn = ref.read(authControllerProvider).isLoggedIn;
      final loc = state.matchedLocation;
      final isPublic = loc == '/login' || loc == '/forgot-password';
      if (!loggedIn && !isPublic) return '/login';
      if (loggedIn && isPublic) return '/home';
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/reports/overall/print',
        builder: (context, state) => OverallSummaryPrintPage(
          startDate:
              DateTime.tryParse(state.uri.queryParameters['summary_start_date'] ?? '') ??
              DateTime(DateTime.now().year, DateTime.now().month, 1),
          endDate:
              DateTime.tryParse(state.uri.queryParameters['summary_end_date'] ?? '') ??
              DateTime.now(),
        ),
      ),
      ShellRoute(
        builder: (context, state, child) => Consumer(
          builder: (ctx, shellRef, _) {
            final syncState = shellRef.watch(googleDriveSyncProvider);
            return AdaptiveAppShell(
              location: state.matchedLocation,
              isSyncing: syncState.isBusy,
              onQuickSyncPressed: () => triggerOneClickDriveSync(
                ctx,
                shellRef,
                onNeedsConfig: () => ctx.go('/sync'),
              ),
              child: child,
            );
          },
        ),
        routes: [
          GoRoute(
            path: '/home',
            builder: (context, state) => const HomeDashboardScreen(),
          ),
          GoRoute(
            path: '/reports/overall',
            builder: (context, state) => const OverallSummaryFormPage(),
          ),
          GoRoute(
            path: '/reports/overall/view',
            builder: (context, state) {
              final now = DateTime.now();
              return OverallSummaryViewPage(
                startDate:
                    DateTime.tryParse(
                      state.uri.queryParameters['summary_start_date'] ?? '',
                    ) ??
                    DateTime(now.year, now.month, 1),
                endDate:
                    DateTime.tryParse(
                      state.uri.queryParameters['summary_end_date'] ?? '',
                    ) ??
                    DateTime(now.year, now.month, now.day),
              );
            },
          ),
          GoRoute(
            path: '/expenses',
            builder: (context, state) =>
                const ExpensesTreasuryScreen(key: ValueKey('expenses_main')),
          ),
          GoRoute(
            path: '/expenses/cash',
            builder: (context, state) => const ExpensesTreasuryScreen(
              key: ValueKey('expenses_cash'),
              initialCashWalletMode: true,
            ),
          ),
          GoRoute(
            path: '/suppliers',
            builder: (context, state) => const SuppliersScreen(),
          ),
          GoRoute(
            path: '/debts',
            builder: (context, state) => const DebtsScreen(),
          ),
          GoRoute(
            path: '/employees',
            builder: (context, state) => const EmployeesScreen(),
          ),
          GoRoute(
            path: '/employees/archived',
            builder: (context, state) => const EmployeesScreen(standaloneTab: 1),
          ),
          GoRoute(
            path: '/employees/regular',
            builder: (context, state) => const RegularEmployeesScreen(),
          ),
          GoRoute(
            path: '/attendance',
            builder: (context, state) => const AttendanceScreen(),
          ),
          GoRoute(
            path: '/attendance/paid-leaves',
            builder: (context, state) => const AttendanceScreen(standaloneTab: 1),
          ),
          GoRoute(
            path: '/attendance/deduction-requests',
            builder: (context, state) => const DeductionRequestsScreen(),
          ),
          GoRoute(
            path: '/attendance/rules',
            builder: (context, state) => const AttendanceRulesScreen(),
          ),
          GoRoute(
            path: '/employee-advances',
            builder: (context, state) => const EmployeeAdvancesScreen(),
          ),
          GoRoute(
            path: '/salaries',
            builder: (context, state) => const SalariesScreen(),
          ),
          GoRoute(
            path: '/salaries/regular',
            builder: (context, state) => const SalariesScreen(standaloneTab: 0),
          ),
          GoRoute(
            path: '/salaries/fixed',
            builder: (context, state) => const SalariesScreen(standaloneTab: 1),
          ),
          GoRoute(
            path: '/salaries/payments',
            builder: (context, state) => const SalariesScreen(standaloneTab: 2),
          ),
          GoRoute(
            path: '/reports/fixed',
            builder: (context, state) => const FixedSalaryReportsIndexScreen(),
          ),
          GoRoute(
            path: '/reports/fixed/view',
            builder: (context, state) {
              final now = DateTime.now();
              return FixedSalaryReportScreen(
                employeeId: state.uri.queryParameters['employee_id'] ?? '',
                payoutType: state.uri.queryParameters['payout_type'] ?? 'month',
                monthKey:
                    state.uri.queryParameters['salary_month'] ??
                    '${now.year}-${now.month.toString().padLeft(2, '0')}',
                cycleNo: int.tryParse(state.uri.queryParameters['cycle_no'] ?? '') ?? 1,
              );
            },
          ),
          GoRoute(
            path: '/reports/worker/:employeeId',
            builder: (context, state) {
              final now = DateTime.now();
              return WorkerPayDetailScreen(
                employeeId: state.pathParameters['employeeId'] ?? '',
                startDate:
                    DateTime.tryParse(state.uri.queryParameters['start_date'] ?? '') ??
                    DateTime(now.year, now.month, 1),
                endDate:
                    DateTime.tryParse(state.uri.queryParameters['end_date'] ?? '') ??
                    DateTime(now.year, now.month, now.day),
              );
            },
          ),
          GoRoute(
            path: '/reports',
            builder: (context, state) => const WorkerPayReportsScreen(),
          ),
          GoRoute(
            path: '/factories',
            builder: (context, state) => const FactoriesScreen(),
          ),
          GoRoute(
            path: '/factories/detail/:id',
            builder: (context, state) {
              final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
              return FactoryDetailsScreen(factoryId: id);
            },
          ),
          GoRoute(
            path: '/factories/detail/:id/outputs',
            builder: (context, state) => FactoryDetailsScreen(
              factoryId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
              initialSection: 0,
            ),
          ),
          GoRoute(
            path: '/factories/detail/:id/returns',
            builder: (context, state) => FactoryDetailsScreen(
              factoryId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
              initialSection: 1,
            ),
          ),
          GoRoute(
            path: '/factories/detail/:id/advances',
            builder: (context, state) => FactoryDetailsScreen(
              factoryId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
              initialSection: 2,
            ),
          ),
          GoRoute(
            path: '/factories/detail/:id/rewards',
            builder: (context, state) => FactoryDetailsScreen(
              factoryId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
              initialSection: 3,
            ),
          ),
          GoRoute(
            path: '/factories/detail/:id/cash-advances',
            builder: (context, state) => FactoryDetailsScreen(
              factoryId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
              initialSection: 4,
            ),
          ),
          GoRoute(
            path: '/factories/detail/:id/differences',
            builder: (context, state) => FactoryDetailsScreen(
              factoryId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
              initialSection: 5,
            ),
          ),
          GoRoute(
            path: '/factories/detail/:id/outputs/summary',
            builder: (context, state) {
              final now = DateTime.now();
              return FactoryOperationSummaryScreen(
                factoryId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
                operation: 'outputs',
                startDate:
                    DateTime.tryParse(
                      state.uri.queryParameters['summary_start_date'] ?? '',
                    ) ??
                    DateTime(now.year, now.month, 1),
                endDate:
                    DateTime.tryParse(
                      state.uri.queryParameters['summary_end_date'] ?? '',
                    ) ??
                    DateTime(now.year, now.month, now.day),
              );
            },
          ),
          GoRoute(
            path: '/factories/detail/:id/returns/summary',
            builder: (context, state) {
              final now = DateTime.now();
              return FactoryOperationSummaryScreen(
                factoryId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
                operation: 'returns',
                startDate:
                    DateTime.tryParse(
                      state.uri.queryParameters['summary_start_date'] ?? '',
                    ) ??
                    DateTime(now.year, now.month, 1),
                endDate:
                    DateTime.tryParse(
                      state.uri.queryParameters['summary_end_date'] ?? '',
                    ) ??
                    DateTime(now.year, now.month, now.day),
              );
            },
          ),
          GoRoute(
            path: '/factories/quantities',
            builder: (context, state) => const FactoryQuantitiesScreen(),
          ),
          GoRoute(
            path: '/factories/returns-all',
            builder: (context, state) => const AllFactoriesReturnsScreen(),
          ),
          GoRoute(
            path: '/factories/prices',
            builder: (context, state) => const FactoryPricesScreen(),
          ),
          GoRoute(
            path: '/materials',
            builder: (context, state) => const MaterialsScreen(),
          ),
          GoRoute(
            path: '/products',
            builder: (context, state) => const ProductsScreen(),
          ),
          GoRoute(
            path: '/sales',
            builder: (context, state) => const RegularSalesScreen(),
          ),
          GoRoute(
            path: '/sales/private',
            builder: (context, state) => const PrivateSalesScreen(),
          ),
          GoRoute(
            path: '/sync',
            builder: (context, state) => const SyncCenterScreen(),
          ),
          GoRoute(
            path: '/settings',
            builder: (context, state) => const SettingsScreen(),
          ),
          GoRoute(
            path: '/settings/change-password',
            builder: (context, state) => const SettingsPasswordScreen(),
          ),
        ],
      ),
    ],
  );
});
