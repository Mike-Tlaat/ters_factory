import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../data/providers/app_providers.dart';
import '../../../domain/logic/formatters.dart';
import '../../../l10n/app_localizations.dart';
import '../help/help_database.dart';
import '../theme/theme_presets.dart';
import 'navigation_registry.dart';

/// Responsive Enterprise ERP Shell adapting seamlessly across Windows Desktop, Tablet & Android.
class AdaptiveAppShell extends ConsumerStatefulWidget {
  const AdaptiveAppShell({
    super.key,
    required this.child,
    required this.location,
    this.onQuickSyncPressed,
    this.isSyncing = false,
  });

  final Widget child;
  final String location;
  final VoidCallback? onQuickSyncPressed;
  final bool isSyncing;

  @override
  ConsumerState<AdaptiveAppShell> createState() => _AdaptiveAppShellState();
}

class _AdaptiveAppShellState extends ConsumerState<AdaptiveAppShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _sidebarCollapsed = false;

  void _openHelpDrawer() {
    _scaffoldKey.currentState?.openEndDrawer();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final bool isExpanded = size.width > AppBreakpoints.mediumMax;
    final bool isMedium =
        size.width >= AppBreakpoints.compactMax && size.width <= AppBreakpoints.mediumMax;
    final bool isCompact = size.width < AppBreakpoints.compactMax;
    final setting = ref.watch(settingsStreamProvider).valueOrNull;
    final enabledModules = ref.watch(enabledModulesProvider);
    final themeState = ref.watch(themeControllerProvider);
    final auth = ref.watch(authControllerProvider);
    final groups = NavigationRegistry.visibleGroups(enabledModules);
    final pageTitle = NavigationRegistry.titleForRoute(widget.location);
    final todayStr = AppFormatters.formatArabicFullDate(DateTime.now());
    final helpTopic = HelpDatabase.resolveForLocation(widget.location);

    final Widget sidebarContent = _SidebarPanel(
      factoryName: setting?.factoryName ?? 'مصنع الملابس',
      groups: groups,
      currentLocation: widget.location,
      collapsed: isExpanded && _sidebarCollapsed,
      onToggleCollapse: isExpanded
          ? () => setState(() => _sidebarCollapsed = !_sidebarCollapsed)
          : null,
      onNavigate: (route) {
        if (!isExpanded) {
          Navigator.of(context).maybePop();
        }
        context.go(route);
      },
      onLogout: () async {
        await ref.read(authControllerProvider.notifier).logout();
        if (context.mounted) context.go('/login');
      },
      username: auth.username ?? 'مدير النظام',
    );

    final bool canLeaveDirectly = widget.location == '/home';

    return PopScope(
      canPop: canLeaveDirectly,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (widget.location.startsWith('/factories/')) {
          context.go('/factories');
        } else {
          context.go('/home');
        }
      },
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.f1): _openHelpDrawer,
        },
        child: Scaffold(
          key: _scaffoldKey,
          drawer: isExpanded ? null : Drawer(width: 285, child: sidebarContent),
          endDrawer: _HelpEndDrawer(topic: helpTopic),
          bottomNavigationBar: isCompact
              ? _MobileBottomBar(
                  currentLocation: widget.location,
                  onNavigate: (r) => context.go(r),
                )
              : null,
          body: Row(
            children: [
              if (isExpanded)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  width: _sidebarCollapsed ? 76 : 268,
                  child: sidebarContent,
                )
              else if (isMedium)
                _MediumNavRail(
                  currentLocation: widget.location,
                  onNavigate: (r) => context.go(r),
                  onOpenFullMenu: () => _scaffoldKey.currentState?.openDrawer(),
                ),
              Expanded(
                child: Column(
                  children: [
                    _TopEnterpriseHeader(
                      title: pageTitle,
                      todayLabel: todayStr,
                      showMenuButton: isCompact,
                      isDark: themeState.isDark,
                      isSyncing: widget.isSyncing,
                      onMenuPressed: () => _scaffoldKey.currentState?.openDrawer(),
                      onToggleDark: () =>
                          ref.read(themeControllerProvider.notifier).toggleDarkMode(),
                      onOpenHelp: _openHelpDrawer,
                      onQuickSync: widget.onQuickSyncPressed ?? () => context.go('/sync'),
                      onPresetSelected: (id) =>
                          ref.read(themeControllerProvider.notifier).selectPreset(id),
                      activePresetId: themeState.presetId,
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: SafeArea(
                        top: false,
                        bottom: !isCompact,
                        child: Container(
                          color: Theme.of(context).scaffoldBackgroundColor,
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1320),
                            child: widget.child,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SidebarPanel extends StatelessWidget {
  const _SidebarPanel({
    required this.factoryName,
    required this.groups,
    required this.currentLocation,
    required this.collapsed,
    required this.onNavigate,
    required this.onLogout,
    required this.username,
    this.onToggleCollapse,
  });

  final String factoryName;
  final List<NavSectionGroup> groups;
  final String currentLocation;
  final bool collapsed;
  final ValueChanged<String> onNavigate;
  final VoidCallback onLogout;
  final String username;
  final VoidCallback? onToggleCollapse;

  @override
  Widget build(BuildContext context) {
    final colors = context.erpColors;
    final theme = Theme.of(context);
    final sidebarDivider = colors.sidebarText.withValues(alpha: 0.12);

    return Material(
      color: colors.sidebarBg,
      child: SafeArea(
        child: Column(
          children: [
            // Brand header
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: collapsed ? AppSpacing.sm + 2 : AppSpacing.md - 2,
                vertical: AppSpacing.md - 2,
              ),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: sidebarDivider),
                ),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: AppRadius.card,
                    child: Image.asset(
                      'assets/images/logo.png',
                      width: 38,
                      height: 38,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        width: 38,
                        height: 38,
                        color: colors.sidebarActiveBg,
                        child: Icon(Icons.checkroom, color: colors.sidebarText),
                      ),
                    ),
                  ),
                  if (!collapsed) ...[
                    const SizedBox(width: AppSpacing.sm + 2),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            factoryName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: colors.sidebarText,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'TERS Factory ERP',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.sidebarText.withValues(alpha: 0.65),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (onToggleCollapse != null)
                      IconButton(
                        tooltip: 'طي القائمة',
                        onPressed: onToggleCollapse,
                        icon: Icon(Icons.menu_open_rounded, color: colors.sidebarText, size: 20),
                      ),
                  ],
                ],
              ),
            ),
            if (collapsed && onToggleCollapse != null)
              IconButton(
                tooltip: 'توسيع القائمة',
                onPressed: onToggleCollapse,
                icon: Icon(Icons.chevron_left_rounded, color: colors.sidebarText),
              ),

            // Navigation items
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: AppSpacing.xs,
                ),
                itemCount: groups.length,
                itemBuilder: (context, gIndex) {
                  final group = groups[gIndex];
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!collapsed)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.sm,
                            AppSpacing.xs + 2,
                            AppSpacing.sm,
                            AppSpacing.xxs,
                          ),
                          child: Text(
                            group.title,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.sidebarText.withValues(alpha: 0.55),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        )
                      else if (gIndex > 0)
                        Divider(color: sidebarDivider, height: 14),
                      ...group.items.map((item) {
                        final bool isActive =
                            currentLocation == item.route ||
                            (item.route != '/home' && currentLocation.startsWith('${item.route}/'));
                        return Tooltip(
                          message: collapsed ? item.title : '',
                          child: Container(
                            margin: const EdgeInsets.symmetric(vertical: 1.5),
                            decoration: BoxDecoration(
                              color: isActive ? colors.sidebarActiveBg : null,
                              borderRadius: AppRadius.card,
                            ),
                            child: InkWell(
                              borderRadius: AppRadius.card,
                              onTap: () => onNavigate(item.route),
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: collapsed ? 0 : AppSpacing.sm,
                                  vertical: AppSpacing.xs + 1,
                                ),
                                child: Row(
                                  mainAxisAlignment: collapsed
                                      ? MainAxisAlignment.center
                                      : MainAxisAlignment.start,
                                  children: [
                                    Icon(
                                      item.icon,
                                      size: 20,
                                      color: isActive
                                          ? colors.sidebarText
                                          : colors.sidebarText.withValues(alpha: 0.8),
                                    ),
                                    if (!collapsed) ...[
                                      const SizedBox(width: AppSpacing.sm),
                                      Expanded(
                                        child: Text(
                                          item.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodyMedium?.copyWith(
                                            height: 1.25,
                                            color: isActive
                                                ? colors.sidebarText
                                                : colors.sidebarText.withValues(alpha: 0.9),
                                            fontWeight: isActive
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ],
                  );
                },
              ),
            ),

            // Footer user + logout
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm + 2),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: sidebarDivider),
                ),
              ),
              child: collapsed
                  ? IconButton(
                      tooltip: 'تسجيل الخروج',
                      onPressed: onLogout,
                      icon: Icon(Icons.logout_rounded, color: colors.danger),
                    )
                  : Row(
                      children: [
                        CircleAvatar(
                          radius: 17,
                          backgroundColor: colors.sidebarActiveBg,
                          child: Icon(Icons.person, color: colors.sidebarText, size: 18),
                        ),
                        const SizedBox(width: AppSpacing.sm + 2),
                        Expanded(
                          child: Text(
                            'المستخدم: $username',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.sidebarText,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'تسجيل الخروج',
                          onPressed: onLogout,
                          icon: Icon(Icons.logout_rounded, color: colors.danger, size: 20),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopEnterpriseHeader extends StatelessWidget {
  const _TopEnterpriseHeader({
    required this.title,
    required this.todayLabel,
    required this.showMenuButton,
    required this.isDark,
    required this.isSyncing,
    required this.onMenuPressed,
    required this.onToggleDark,
    required this.onOpenHelp,
    required this.onQuickSync,
    required this.onPresetSelected,
    required this.activePresetId,
  });

  final String title;
  final String todayLabel;
  final bool showMenuButton;
  final bool isDark;
  final bool isSyncing;
  final VoidCallback onMenuPressed;
  final VoidCallback onToggleDark;
  final VoidCallback onOpenHelp;
  final VoidCallback onQuickSync;
  final ValueChanged<String> onPresetSelected;
  final String activePresetId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.erpColors;

    return Material(
      color: theme.appBarTheme.backgroundColor,
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final bool isCompact = constraints.maxWidth < 660;
            final bool showDateSubtitle = constraints.maxWidth >= 760;

            return Container(
              constraints: const BoxConstraints(minHeight: 60),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              child: Row(
                children: [
                  if (showMenuButton) ...[
                    IconButton(
                      tooltip: 'القائمة الرئيسية',
                      icon: const Icon(Icons.menu_rounded),
                      onPressed: onMenuPressed,
                    ),
                    const SizedBox(width: AppSpacing.xxs),
                  ],
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        if (showDateSubtitle)
                          Text(
                            todayLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),

                  // One-Click Google Drive Sync Pill / Compact Icon
                  if (isCompact)
                    IconButton(
                      tooltip: 'مزامنة Google Drive',
                      onPressed: isSyncing ? null : onQuickSync,
                      icon: isSyncing
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: colors.save),
                            )
                          : Icon(Icons.cloud_sync_rounded, color: colors.save),
                    )
                  else ...[
                    FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.save.withValues(alpha: 0.14),
                        foregroundColor: colors.save,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: AppSpacing.xs,
                        ),
                      ),
                      onPressed: isSyncing ? null : onQuickSync,
                      icon: isSyncing
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: colors.save),
                            )
                          : const Icon(Icons.cloud_sync_rounded, size: 19),
                      label: Text(AppLocalizations.of(context)?.syncNow ?? 'مزامنة Drive'),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                  ],

                  // Theme Preset Selector Menu
                  if (!isCompact)
                    PopupMenuButton<String>(
                      tooltip: 'تغيير الثيم',
                      icon: const Icon(Icons.palette_outlined),
                      onSelected: onPresetSelected,
                      itemBuilder: (ctx) => kThemePresets
                          .map(
                            (preset) => PopupMenuItem<String>(
                              value: preset.id,
                              child: Row(
                                children: [
                                  Container(
                                    width: 16,
                                    height: 16,
                                    decoration: BoxDecoration(
                                      color: preset.tokens.primary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(child: Text(preset.nameAr)),
                                  if (preset.id == activePresetId)
                                    const Icon(Icons.check, size: 16),
                                ],
                              ),
                            ),
                          )
                          .toList(),
                    ),

                  // Light / Dark Mode Switch
                  IconButton(
                    tooltip: isDark ? 'الوضع النهاري' : 'الوضع الليلي',
                    onPressed: onToggleDark,
                    icon: Icon(isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded),
                  ),

                  // F1 Context Help Drawer Button
                  IconButton(
                    tooltip: 'مساعدة سريعة (F1)',
                    onPressed: onOpenHelp,
                    icon: const Icon(Icons.help_outline_rounded),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _HelpEndDrawer extends StatelessWidget {
  const _HelpEndDrawer({required this.topic});

  final HelpTopic topic;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Drawer(
      width: 360,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: theme.colorScheme.primaryContainer,
                    child: Icon(Icons.menu_book_rounded, color: theme.colorScheme.primary),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      topic.title,
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(topic.summary, style: theme.textTheme.bodyMedium),
              const SizedBox(height: 16),
              Text(
                'خطوات الاستخدام:',
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView(
                  children: [
                    ...topic.steps.asMap().entries.map(
                      (entry) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              radius: 11,
                              child: Text(
                                '${entry.key + 1}',
                                style: theme.textTheme.labelSmall,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(child: Text(entry.value)),
                          ],
                        ),
                      ),
                    ),
                    if (topic.tips.isNotEmpty) ...[
                      const Divider(height: 24),
                      Text(
                        'ملاحظات محاسبية هامة:',
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      ...topic.tips.map(
                        (tip) => Card(
                          color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
                          margin: const EdgeInsets.only(bottom: 8),
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Text(tip, style: theme.textTheme.bodySmall),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

int _primaryNavIndex(String currentLocation) {
  if (currentLocation.startsWith('/expenses')) return 1;
  if (currentLocation.startsWith('/factories')) return 2;
  if (currentLocation.startsWith('/sales')) return 3;
  if (currentLocation.startsWith('/sync') || currentLocation.startsWith('/settings')) {
    return 4;
  }
  return 0;
}

void _navigatePrimaryIndex(int idx, ValueChanged<String> onNavigate) {
  switch (idx) {
    case 0:
      onNavigate('/home');
    case 1:
      onNavigate('/expenses');
    case 2:
      onNavigate('/factories');
    case 3:
      onNavigate('/sales');
    case 4:
      onNavigate('/sync');
  }
}

class _MediumNavRail extends StatelessWidget {
  const _MediumNavRail({
    required this.currentLocation,
    required this.onNavigate,
    required this.onOpenFullMenu,
  });

  final String currentLocation;
  final ValueChanged<String> onNavigate;
  final VoidCallback onOpenFullMenu;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      right: false,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          NavigationRail(
            selectedIndex: _primaryNavIndex(currentLocation),
            labelType: NavigationRailLabelType.all,
            leading: IconButton(
              tooltip: 'جميع الأقسام',
              icon: const Icon(Icons.menu_rounded),
              onPressed: onOpenFullMenu,
            ),
            onDestinationSelected: (idx) => _navigatePrimaryIndex(idx, onNavigate),
            destinations: const [
              NavigationRailDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded),
                label: Text('الرئيسية'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.receipt_long_outlined),
                selectedIcon: Icon(Icons.receipt_long_rounded),
                label: Text('الخزينة'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.factory_outlined),
                selectedIcon: Icon(Icons.factory_rounded),
                label: Text('المصانع'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.point_of_sale_outlined),
                selectedIcon: Icon(Icons.point_of_sale_rounded),
                label: Text('المبيعات'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.cloud_sync_outlined),
                selectedIcon: Icon(Icons.cloud_sync_rounded),
                label: Text('المزامنة'),
              ),
            ],
          ),
          const VerticalDivider(width: 1),
        ],
      ),
    );
  }
}

class _MobileBottomBar extends StatelessWidget {
  const _MobileBottomBar({
    required this.currentLocation,
    required this.onNavigate,
  });

  final String currentLocation;
  final ValueChanged<String> onNavigate;

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: _primaryNavIndex(currentLocation),
      onDestinationSelected: (idx) => _navigatePrimaryIndex(idx, onNavigate),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.home_rounded), label: 'الرئيسية'),
        NavigationDestination(icon: Icon(Icons.receipt_long_rounded), label: 'الخزينة'),
        NavigationDestination(icon: Icon(Icons.factory_rounded), label: 'المصانع'),
        NavigationDestination(icon: Icon(Icons.point_of_sale_rounded), label: 'المبيعات'),
        NavigationDestination(icon: Icon(Icons.cloud_sync_rounded), label: 'المزامنة'),
      ],
    );
  }
}
