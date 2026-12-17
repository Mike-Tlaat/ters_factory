import 'package:flutter/material.dart';

/// Descriptor for a single ERP destination inside a sidebar navigation group.
class NavDestinationItem {
  const NavDestinationItem({
    required this.title,
    required this.route,
    required this.icon,
    this.moduleKey,
  });

  final String title;
  final String route;
  final IconData icon;
  final String? moduleKey;
}

/// Logical sidebar section grouping related ERP modules (matching `header.php`).
class NavSectionGroup {
  const NavSectionGroup({
    required this.title,
    required this.icon,
    required this.items,
  });

  final String title;
  final IconData icon;
  final List<NavDestinationItem> items;
}

/// Complete ERP navigation hierarchy organized cleanly for both desktop sidebar & mobile drawer.
class NavigationRegistry {
  const NavigationRegistry._();

  static const List<NavSectionGroup> groups = <NavSectionGroup>[
    NavSectionGroup(
      title: 'الرئيسية والتحليلات',
      icon: Icons.dashboard_rounded,
      items: [
        NavDestinationItem(
          title: 'لوحة التحكم',
          route: '/home',
          icon: Icons.home_rounded,
        ),
        NavDestinationItem(
          title: 'الملخص الشامل',
          route: '/reports/overall',
          icon: Icons.analytics_outlined,
          moduleKey: 'overall_summary',
        ),
      ],
    ),
    NavSectionGroup(
      title: 'الخزينة والموردين والديون',
      icon: Icons.account_balance_wallet_rounded,
      items: [
        NavDestinationItem(
          title: 'المصروفات اليومية والخزينة',
          route: '/expenses',
          icon: Icons.receipt_long_rounded,
          moduleKey: 'daily_expenses',
        ),
        NavDestinationItem(
          title: 'مصاريف الكاش (ملاحظات)',
          route: '/expenses/cash',
          icon: Icons.money_off_csred_rounded,
          moduleKey: 'daily_expenses',
        ),
        NavDestinationItem(
          title: 'سلف الموردين',
          route: '/suppliers',
          icon: Icons.local_shipping_rounded,
          moduleKey: 'supplier_advances',
        ),
        NavDestinationItem(
          title: 'الديون والمستحقات',
          route: '/debts',
          icon: Icons.balance_rounded,
          moduleKey: 'debts_and_receivables',
        ),
      ],
    ),
    NavSectionGroup(
      title: 'الموارد البشرية والرواتب',
      icon: Icons.groups_rounded,
      items: [
        NavDestinationItem(
          title: 'العمال والموظفين',
          route: '/employees',
          icon: Icons.badge_rounded,
          moduleKey: 'employees',
        ),
        NavDestinationItem(
          title: 'العمال المنتظمون',
          route: '/employees/regular',
          icon: Icons.verified_user_outlined,
          moduleKey: 'regular_employees',
        ),
        NavDestinationItem(
          title: 'تسجيل الحضور والانصراف',
          route: '/attendance',
          icon: Icons.fingerprint_rounded,
          moduleKey: 'attendance',
        ),
        NavDestinationItem(
          title: 'أذونات خصم الساعات',
          route: '/attendance/deduction-requests',
          icon: Icons.schedule_rounded,
          moduleKey: 'deduction_requests_manager',
        ),
        NavDestinationItem(
          title: 'قواعد حضور الإنتاج والعمال',
          route: '/attendance/rules',
          icon: Icons.rule_rounded,
          moduleKey: 'production_attendance_rules',
        ),
        NavDestinationItem(
          title: 'سلف العمال',
          route: '/employee-advances',
          icon: Icons.payments_rounded,
          moduleKey: 'employee_advances',
        ),
        NavDestinationItem(
          title: 'كشوفات الرواتب',
          route: '/salaries',
          icon: Icons.account_balance_rounded,
          moduleKey: 'salaries',
        ),
        NavDestinationItem(
          title: 'تقارير دفع العمال',
          route: '/reports',
          icon: Icons.summarize_rounded,
          moduleKey: 'reports',
        ),
      ],
    ),
    NavSectionGroup(
      title: 'المصانع والتصنيع',
      icon: Icons.precision_manufacturing_rounded,
      items: [
        NavDestinationItem(
          title: 'مصانع الخياطة',
          route: '/factories',
          icon: Icons.factory_rounded,
          moduleKey: 'factories',
        ),
        NavDestinationItem(
          title: 'إجمالي كميات الأصناف',
          route: '/factories/quantities',
          icon: Icons.inventory_2_outlined,
          moduleKey: 'factories',
        ),
        NavDestinationItem(
          title: 'إجمالي المرتجعات للكل',
          route: '/factories/returns-all',
          icon: Icons.assignment_return_rounded,
          moduleKey: 'factories',
        ),
        NavDestinationItem(
          title: 'قائمة أسعار الموديلات',
          route: '/factories/prices',
          icon: Icons.price_change_rounded,
          moduleKey: 'factories',
        ),
      ],
    ),
    NavSectionGroup(
      title: 'المخازن والمبيعات',
      icon: Icons.storefront_rounded,
      items: [
        NavDestinationItem(
          title: 'الخامات والمخزن',
          route: '/materials',
          icon: Icons.layers_rounded,
          moduleKey: 'raw_materials',
        ),
        NavDestinationItem(
          title: 'المنتجات الجاهزة',
          route: '/products',
          icon: Icons.checkroom_rounded,
          moduleKey: 'products',
        ),
        NavDestinationItem(
          title: 'فواتير المبيعات العادية',
          route: '/sales',
          icon: Icons.point_of_sale_rounded,
          moduleKey: 'sold_products',
        ),
        NavDestinationItem(
          title: 'المبيعات الخاصة والحسابات',
          route: '/sales/private',
          icon: Icons.workspace_premium_rounded,
          moduleKey: 'sold_products',
        ),
      ],
    ),
    NavSectionGroup(
      title: 'الإعدادات والمزامنة',
      icon: Icons.settings_rounded,
      items: [
        NavDestinationItem(
          title: 'المزامنة و Google Drive',
          route: '/sync',
          icon: Icons.cloud_sync_rounded,
        ),
        NavDestinationItem(
          title: 'إعدادات النظام والثيمات',
          route: '/settings',
          icon: Icons.tune_rounded,
        ),
      ],
    ),
  ];

  /// Returns filtered groups honoring `modules_enabled` settings.
  static List<NavSectionGroup> visibleGroups(Set<String> enabledModules) {
    final result = <NavSectionGroup>[];
    for (final group in groups) {
      final filteredItems = group.items.where((item) {
        if (item.moduleKey == null) return true;
        // `regular_employees` hides regular worker views inside modules; `employees` hides menu item.
        return enabledModules.contains(item.moduleKey);
      }).toList();
      if (filteredItems.isNotEmpty) {
        result.add(NavSectionGroup(title: group.title, icon: group.icon, items: filteredItems));
      }
    }
    return result;
  }

  /// Resolves a clean Arabic page title for the current route path.
  static String titleForRoute(String location) {
    const standaloneTitles = <String, String>{
      '/employees/archived': 'أرشيف المحذوفين',
      '/attendance/paid-leaves': 'الإجازات مدفوعة الأجر',
      '/salaries/regular': 'الرواتب المنتظمة',
      '/salaries/fixed': 'المرتبات الثابتة',
      '/salaries/payments': 'سجل الصرف المدفوع',
      '/reports/fixed': 'تقرير الرواتب الثابتة (وقت القبض)',
      '/reports/fixed/view': 'تقرير الراتب الثابت',
      '/reports/overall/view': 'الملخص الشامل للإجماليات',
      '/reports/overall/print': 'تقرير الطباعة الرسمي',
    };
    final standaloneTitle = standaloneTitles[location];
    if (standaloneTitle != null) return standaloneTitle;
    if (location.startsWith('/reports/worker/')) return 'تقرير حساب العامل';

    if (location.endsWith('/outputs')) return 'الخروج (الصادر)';
    if (location.endsWith('/returns')) return 'الرجوع (الوارد)';
    if (location.endsWith('/advances')) return 'كشف سُلف ورصيد المصنع';
    if (location.endsWith('/rewards')) return 'مكافآت وحوافز المصنع';
    if (location.endsWith('/cash-advances')) return 'سُلف الخزينة';
    if (location.endsWith('/differences')) return 'حساب الفروق بين الخروج والرجوع';
    if (location.endsWith('/outputs/summary')) return 'كشف خروج وسُلف';
    if (location.endsWith('/returns/summary')) return 'كشف رجوع ومحاسبة';

    for (final group in groups) {
      for (final item in group.items) {
        if (location == item.route || location.startsWith('${item.route}/')) {
          // Prefer exact match when child route is also registered.
          if (location == item.route) return item.title;
        }
      }
    }
    for (final group in groups.reversed) {
      for (final item in group.items.reversed) {
        if (location.startsWith(item.route)) return item.title;
      }
    }
    return 'نظام إدارة مصنع الملابس';
  }
}
