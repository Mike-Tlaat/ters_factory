import 'package:flutter/material.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../domain/logic/arabic_normalizer.dart';
import '../theme/theme_presets.dart';

/// Displays an enterprise confirmation dialog with clear destructive/non-destructive styling.
Future<bool> showConfirmActionDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'تأكيد',
  String cancelLabel = 'إلغاء',
  bool isDanger = false,
}) {
  return ConfirmDialog.show(
    context,
    title: title,
    message: message,
    confirmLabel: confirmLabel,
    cancelLabel: cancelLabel,
    isDanger: isDanger,
  );
}

/// Shows a clean floating status snackbar toast (success or error), with optional Undo action.
void showAppToast(
  BuildContext context, {
  required String message,
  bool isError = false,
  String? actionLabel,
  VoidCallback? onAction,
}) {
  if (!context.mounted) return;
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  _presentToastOnMessenger(
    messenger,
    theme: Theme.of(context),
    colors: context.erpColors,
    message: message,
    isError: isError,
    actionLabel: actionLabel,
    onAction: onAction,
  );
}

/// Safely pops a form route with [result] after capturing the active [ScaffoldMessengerState]
/// and theme tokens, avoiding ancestor lookups on a deactivated route context.
void popFormWithToast(
  BuildContext context, {
  required String message,
  bool result = true,
  bool isError = false,
}) {
  if (!context.mounted) return;
  final messenger = ScaffoldMessenger.maybeOf(context);
  final colors = context.erpColors;
  final theme = Theme.of(context);
  Navigator.of(context).pop(result);
  if (messenger != null) {
    _presentToastOnMessenger(
      messenger,
      theme: theme,
      colors: colors,
      message: message,
      isError: isError,
    );
  }
}

void _presentToastOnMessenger(
  ScaffoldMessengerState messenger, {
  required ThemeData theme,
  required ErpActionColors colors,
  required String message,
  bool isError = false,
  String? actionLabel,
  VoidCallback? onAction,
}) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        backgroundColor: isError ? colors.danger : colors.save,
        margin: AppSpacing.pageMobile,
        action: actionLabel != null && onAction != null
            ? SnackBarAction(
                label: actionLabel,
                textColor: theme.colorScheme.onPrimary,
                onPressed: onAction,
              )
            : null,
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              color: theme.colorScheme.onPrimary,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                message,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.onPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
}

/// Opens a password verification prompt matching `checkInvoicePassword`.
Future<String?> showPasswordVerifyDialog(
  BuildContext context, {
  String title = 'تحقق من كلمة المرور',
  String message = 'أدخل كلمة مرور الفواتير والحماية للمتابعة:',
}) async {
  final controller = TextEditingController();
  final result = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            obscureText: true,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'كلمة المرور',
              prefixIcon: Icon(Icons.lock_outline),
            ),
            onSubmitted: (v) => Navigator.of(ctx).pop(v),
          ),
        ],
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(ctx).pop(null),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(controller.text),
          child: const Text('تحقق'),
        ),
      ],
    ),
  );
  controller.dispose();
  return result;
}

/// Item descriptor for [showSearchableSelectDialog].
class SearchableOption<T> {
  const SearchableOption({
    required this.value,
    required this.label,
    this.subtitle,
  });

  final T value;
  final String label;
  final String? subtitle;
}

/// Modal searchable selector using Arabic normalization (`أ/إ/آ`, `ة`, `ى`, diacritics).
Future<T?> showSearchableSelectDialog<T>(
  BuildContext context, {
  required String title,
  required List<SearchableOption<T>> options,
  T? currentValue,
}) {
  return showDialog<T>(
    context: context,
    builder: (ctx) => _SearchableSelectDialog<T>(
      title: title,
      options: options,
      currentValue: currentValue,
    ),
  );
}

class _SearchableSelectDialog<T> extends StatefulWidget {
  const _SearchableSelectDialog({
    required this.title,
    required this.options,
    this.currentValue,
  });

  final String title;
  final List<SearchableOption<T>> options;
  final T? currentValue;

  @override
  State<_SearchableSelectDialog<T>> createState() => _SearchableSelectDialogState<T>();
}

class _SearchableSelectDialogState<T> extends State<_SearchableSelectDialog<T>> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final filtered = widget.options.where((opt) {
      if (_query.trim().isEmpty) return true;
      return ArabicNormalizer.containsNormalized(opt.label, _query) ||
          (opt.subtitle != null && ArabicNormalizer.containsNormalized(opt.subtitle!, _query));
    }).toList();

    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 440,
        height: 420,
        child: Column(
          children: [
            TextField(
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'ابحث بالاسم أو الكود...',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: filtered.isEmpty
                  ? const Center(child: Text('لا توجد نتائج مطابقة'))
                  : ListView.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, idx) {
                        final item = filtered[idx];
                        final selected = item.value == widget.currentValue;
                        return ListTile(
                          selected: selected,
                          title: Text(item.label),
                          subtitle: item.subtitle != null ? Text(item.subtitle!) : null,
                          trailing: selected ? const Icon(Icons.check_circle) : null,
                          onTap: () => Navigator.of(context).pop(item.value),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: const Text('إغلاق'),
        ),
      ],
    );
  }
}
