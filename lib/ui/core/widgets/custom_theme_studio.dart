import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../data/providers/app_providers.dart';
import '../theme/theme_presets.dart';

/// Interactive gallery of all 10 themes + Light/Dark toggle + 25-token HSV Custom Color Studio.
class ThemeStudioPanel extends ConsumerWidget {
  const ThemeStudioPanel({super.key});

  static const List<({String key, String label})> _editableTokens = [
    (key: 'primary', label: 'اللون الأساسي (Primary)'),
    (key: 'primaryLight', label: 'درجة أساسية فاتحة'),
    (key: 'primaryDark', label: 'درجة أساسية داكنة'),
    (key: 'secondary', label: 'اللون الثانوي'),
    (key: 'background', label: 'خلفية الصفحات'),
    (key: 'surface', label: 'خلفية البطاقات'),
    (key: 'surfaceVariant', label: 'خلفية ثانوية'),
    (key: 'sidebarBg', label: 'خلفية القائمة الجانبية'),
    (key: 'sidebarText', label: 'نص القائمة الجانبية'),
    (key: 'sidebarActiveBg', label: 'تمييز العنصر النشط'),
    (key: 'headerBg', label: 'خلفية الشريط العلوي'),
    (key: 'headerText', label: 'نص الشريط العلوي'),
    (key: 'textPrimary', label: 'النص الرئيسي'),
    (key: 'textSecondary', label: 'النص الثانوي'),
    (key: 'textMuted', label: 'النص الخافت'),
    (key: 'border', label: 'لون الحدود والفواصل'),
    (key: 'danger', label: 'زر الحذف / الخطر'),
    (key: 'edit', label: 'زر التعديل'),
    (key: 'save', label: 'زر الحفظ / النجاح'),
    (key: 'add', label: 'زر الإضافة'),
    (key: 'warning', label: 'لون التنبيه'),
    (key: 'info', label: 'لون المعلومات'),
    (key: 'tableHeaderBg', label: 'رأس الجداول'),
    (key: 'tableHeaderText', label: 'نص رأس الجداول'),
    (key: 'badgeBg', label: 'خلفية الشارات'),
  ];

  Future<void> _pickTokenColor(
    BuildContext context,
    WidgetRef ref,
    String key,
    String label,
    Color currentColor,
  ) async {
    HSVColor hsv = HSVColor.fromColor(currentColor);
    final selected = await showDialog<Color>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final preview = hsv.toColor();
          return AlertDialog(
            title: Text('تعديل لون: $label'),
            content: SizedBox(
              width: 340,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    height: 54,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: preview,
                      borderRadius: AppRadius.card,
                      border: Border.all(color: Theme.of(ctx).colorScheme.outline),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      colorToHex(preview).toUpperCase(),
                      style: Theme.of(ctx).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: preview.computeLuminance() > 0.5
                            ? Theme.of(ctx).colorScheme.onSurface
                            : Theme.of(ctx).colorScheme.onPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _ColorSlider(
                    label: 'درجة اللون (Hue)',
                    value: hsv.hue,
                    max: 360,
                    onChanged: (v) => setState(() => hsv = hsv.withHue(v)),
                  ),
                  _ColorSlider(
                    label: 'التشبع (Saturation)',
                    value: hsv.saturation,
                    max: 1,
                    onChanged: (v) => setState(() => hsv = hsv.withSaturation(v)),
                  ),
                  _ColorSlider(
                    label: 'الإضاءة (Brightness)',
                    value: hsv.value,
                    max: 1,
                    onChanged: (v) => setState(() => hsv = hsv.withValue(v)),
                  ),
                ],
              ),
            ),
            actions: [
              OutlinedButton(
                onPressed: () => Navigator.of(ctx).pop(null),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(preview),
                child: const Text('تطبيق اللون'),
              ),
            ],
          );
        },
      ),
    );

    if (selected != null) {
      await ref.read(themeControllerProvider.notifier).updateCustomToken(key, selected);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeState = ref.watch(themeControllerProvider);
    final activeMap = themeState.activeTokens.toHexMap();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Icon(Icons.palette_outlined),
                    Text(
                      'السمات والألوان الجاهزة (10 ثيمات)',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    SegmentedButton<ThemeMode>(
                      segments: const [
                        ButtonSegment(
                          value: ThemeMode.system,
                          icon: Icon(Icons.brightness_auto_rounded, size: 16),
                          label: Text('النظام'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.light,
                          icon: Icon(Icons.light_mode_rounded, size: 16),
                          label: Text('نهاري'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          icon: Icon(Icons.dark_mode_rounded, size: 16),
                          label: Text('ليلي'),
                        ),
                      ],
                      selected: {themeState.themeMode},
                      onSelectionChanged: (s) =>
                          ref.read(themeControllerProvider.notifier).setThemeMode(s.first),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md - 2),
                Wrap(
                  spacing: AppSpacing.sm + 2,
                  runSpacing: AppSpacing.sm + 2,
                  children: kThemePresets.map((preset) {
                    final selected = themeState.presetId == preset.id;
                    return InkWell(
                      borderRadius: AppRadius.card,
                      onTap: () =>
                          ref.read(themeControllerProvider.notifier).selectPreset(preset.id),
                      child: Container(
                        width: 175,
                        padding: const EdgeInsets.all(AppSpacing.sm + 4),
                        decoration: BoxDecoration(
                          borderRadius: AppRadius.card,
                          color: selected
                              ? preset.tokens.primary.withValues(alpha: 0.1)
                              : Theme.of(context).colorScheme.surface,
                          border: Border.all(
                            color: selected
                                ? preset.tokens.primary
                                : Theme.of(context).colorScheme.outline,
                            width: selected ? 2 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: preset.tokens.primary,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Theme.of(context).colorScheme.surface,
                                  width: 2,
                                ),
                              ),
                              child: selected
                                  ? Icon(
                                      Icons.check,
                                      size: 16,
                                      color: Theme.of(context).colorScheme.onPrimary,
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                preset.nameAr,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.colorize_outlined),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'استوديو التخصيص الكامل (25 عنصر لوني)',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () =>
                          ref.read(themeControllerProvider.notifier).resetCustomTokens(),
                      icon: const Icon(Icons.restart_alt, size: 18),
                      label: const Text('استعادة الافتراضي'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: _editableTokens.map((entry) {
                    final hex = activeMap[entry.key] ?? '#1e3a8a';
                    final color = parseHexColor(hex) ?? Theme.of(context).colorScheme.primary;
                    return InkWell(
                      borderRadius: AppRadius.card,
                      onTap: () => _pickTokenColor(context, ref, entry.key, entry.label, color),
                      child: Container(
                        width: 210,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm + 2,
                          vertical: AppSpacing.sm,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: AppRadius.card,
                          border: Border.all(color: Theme.of(context).colorScheme.outline),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: color,
                                borderRadius: AppRadius.chip,
                                border: Border.all(color: Theme.of(context).colorScheme.outline),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    entry.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                                  Text(
                                    hex.toUpperCase(),
                                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ColorSlider extends StatelessWidget {
  const _ColorSlider({
    required this.label,
    required this.value,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final double value;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        Slider(
          value: value.clamp(0, max),
          min: 0,
          max: max,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
