import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';

/// Calm tonal surface card with standardized padding and optional tap interaction.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding,
    this.compact = false,
    this.onTap,
    this.color,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final bool compact;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: padding ?? (compact ? AppSpacing.cardCompact : AppSpacing.cardPadding),
      child: child,
    );

    return Card(
      color: color,
      clipBehavior: Clip.antiAlias,
      child: onTap != null
          ? InkWell(
              onTap: onTap,
              borderRadius: AppRadius.card,
              child: content,
            )
          : content,
    );
  }
}
